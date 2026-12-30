import 'dart:async';

import '../generated/protocol.dart';
import '../reads_aside.dart' show CouldNot, ReadsOver;
import '../refusals.dart';
import '../transcripts/chat_tail.dart';
import '../transcripts/transcript_service.dart';
import 'agent_programs.dart';
import 'agent_service.dart';
import 'server_hc.dart';

/// Up in an empty composer takes a chat's queued messages back into it, as
/// Up does in Claude's own box (S57, shell.md's "Up takes the queue back").
///
/// A pull takes its agent's queue back into its empty box, then empties
/// the box, in one `terminal.keys` call, with the keys its agent's part
/// gives (AgentProgram.queuePull): Claude's Up, then Ctrl+U and Backspace
/// in pairs. What it answers comes from the transcript's lines, never from
/// the box.
final class QueuePulls {
  QueuePulls({
    required this.agents,
    required this.transcripts,
    this.accountWait = const Duration(seconds: 2),
    this.boxWait = const Duration(milliseconds: 500),
    this.boxEvery = const Duration(milliseconds: 100),
    this.log,
  });

  final void Function(String message)? log;

  final AgentService agents;
  final TranscriptService transcripts;

  /// How long a pull waits for each message queued at Up to be accounted
  /// for, pulled or taken; one still unaccounted then counts as pulled, as
  /// Up takes the whole queue. Its lines came in 0.14 s (S57's probe).
  final Duration accountWait;

  /// How long a pull reads Claude's screen for an empty box, every
  /// [boxEvery]: a message hc just typed sits in the box until Claude takes
  /// it into its queue, within 0.1 s (S57's probe).
  final Duration boxWait;
  final Duration boxEvery;

  /// The empty lines a pull's emptying clears past those it expects back:
  /// what Up recalls from history when nothing came back, a prompt of a
  /// line or a few.
  static const spareLines = 6;

  /// Pulls back what you queued in chat [chatId], as Up does in Claude's box,
  /// from every box of it, and answers your messages that came back, oldest
  /// first, each as you sent it (SPEC §9.4, pastes whole), joined with a line
  /// break as Claude's box holds them, with the images they carried (S72): each
  /// one's words as its queued item shows them, Claude's placeholders left out.
  /// Answers null when none came back: the agent took them first, or nothing of
  /// yours was queued, and then no key is pressed. What an app from before
  /// [pullOf] asks for.
  ///
  /// Throws as [pullOf] does.
  Future<PulledMessages?> pull(int chatId) async {
    final (:back, :over) = await _pullOf(chatId, comesBack: (_) => true);
    final yours = await back;
    // Yours are out whatever came of the rest.
    await over.then<void>((_) {}, onError: (_) {});
    return yours.isEmpty
        ? null
        : PulledMessages(
            text: [for (final message in yours) message.text].join('\n'),
            images: [for (final message in yours) ...message.images],
          );
  }

  /// Pulls back what you queued in chat [chatId] from one box of it alone, its
  /// composer's messages, or, with a [threadId], that thread's replies (S934),
  /// oldest first, each by its queued item's id, answered as soon as they're out.
  /// None when the agent took them first, or when nothing from that box was
  /// queued, though others are, and then no key is pressed.
  ///
  /// Claude gives its queue whole, so the rest goes out with it, and is put back
  /// at once, in its order, ahead of anything new: yours from the other boxes,
  /// another agent's, the server's typed note or hc's notice
  /// ([AgentService.typeBack]). It's on disk before Up is pressed
  /// ([AgentService.keepRest]), and shows as queued all the while
  /// ([TailView.staysShown]). One pull at a time: a second waits until the first's
  /// rest is queued again, then takes what of yours its box has queued.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have; `invalid` for a chat whose agent's queue isn't verified, as
  /// Codex's ([AgentCan.queuePull]); `stopped` with no live agent;
  /// `blocked` while a dialog is open, as Up would move its choice;
  /// `failed` when Claude's box holds text typed in its terminal, or the
  /// screen shows no box; `unavailable` when hc can't be reached.
  Future<List<PulledMessage>> pullOf(int chatId, {int? threadId}) async {
    final (:back, over: _) = await _pullOf(
      chatId,
      // An ask of yours on a review or an issue came from its own sheet's box,
      // and draws your words alone here (S900).
      comesBack: (message) =>
          message.ask == null && message.item?.threadId == threadId,
    );
    return await back;
  }

  /// The ids each of yours in a chat's queue stood under before its own, the
  /// oldest first, by chat and by that id, as the chat's last pull found them
  /// ([PulledMessage.was]): each item names the last alone ([ChatItem.was]).
  final _stood = <int, Map<String, List<String>>>{};

  /// The ids [item] stood under before its own, [before] the last pull's.
  static List<String> _stoodAs(
    ChatItem item,
    Map<String, List<String>> before,
  ) => before[item.id] ?? [...?before[item.was], ?item.was];

  /// Pulls back your messages queued in chat [chatId] that [comesBack]: they're
  /// [back] once its agent's queue is accounted for, and the pull is over once
  /// the rest is queued again.
  Future<({Future<List<PulledMessage>> back, Future<void> over})> _pullOf(
    int chatId, {
    required bool Function(QueuedMessage message) comesBack,
  }) async {
    if (!agents.isLoaded) await agents.loaded;
    final chat = agents.chat(chatId);
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final program = programOf(chat.agentKind);
    final queue = program?.queuePull;
    if (program == null || queue == null) {
      final name = program?.name ?? 'Its agent';
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: '$name\'s queue isn\'t verified: Up takes nothing back yet',
      );
    }
    final agent = agents.agentOf(chatId);
    if (agent == null || !agent.live) {
      throw refusal(
        AgentErrorKind.stopped,
        'chat $chatId has no live agent',
        says: 'This chat has no agent running.',
      );
    }
    final back = Completer<List<PulledMessage>>();
    final over = agents.pulling(
      agent.id,
      () => _pull(
        chatId,
        agent.id,
        program.name,
        queue,
        comesBack: comesBack,
        back: back,
      ),
    );
    unawaited(
      over.then<void>(
        (_) {},
        // Before it's answered, it's the asker's to be told.
        onError: (Object error) {
          if (!back.isCompleted) return back.completeError(error);
          log?.couldNot('put back what chat $chatId had queued', error);
        },
      ),
    );
    return (back: back.future, over: over);
  }

  /// Takes the queue of chat [chatId]'s agent out, completing [back] with yours
  /// that [comesBack], and puts the rest back.
  Future<void> _pull(
    int chatId,
    String agentId,
    String name,
    QueuePull queue, {
    required bool Function(QueuedMessage message) comesBack,
    required Completer<List<PulledMessage>> back,
  }) async {
    // The chat's one tail, its rail's, from where it stands (S520): what
    // was queued is never read back again for a pull.
    final tail = await transcripts.tailOf(chatId);
    if (tail == null) {
      // Its agent runs on: the server stops.
      if (transcripts.isStopping) throw ReadsOver();
      throw refusal(
        AgentErrorKind.stopped,
        'chat $chatId has no live agent',
        says: 'This chat has no agent running.',
      );
    }
    bool isAsked(QueuedMessage message) =>
        message.item != null && comesBack(message);
    // What left the queue since it was looked at, and whether Up pulled it.
    final left = <QueuedMessage, bool>{};
    var looked = false;
    void Function()? moved;
    final subscription = tail.events.listen((event) {
      if (!looked) return;
      if (event case TailDequeued(:final message, :final pulled)) {
        left[message] = pulled;
        moved?.call();
      }
    });
    var rest = const <GoesBack>[];
    try {
      final before = _stood[chatId] ?? const {};
      final stood = {
        for (final item in tail.queued) item.id: _stoodAs(item, before),
      };
      stood.isEmpty ? _stood.remove(chatId) : _stood[chatId] = stood;
      if (!tail.queuedMessages.any(isAsked)) return back.complete(const []);
      // A dialog's screen holds no box: it answers blocked at once, and
      // again should one open as the box empties.
      _refuseBlocked(chatId, agentId);
      await _emptyBox(agentId, name, queue);
      // Up takes what is queued now, but a background task's notice.
      final queued = [
        for (final message in tail.queuedMessages)
          if (!message.taskNotice) message,
      ];
      looked = true;
      rest = agents.restOf(chatId, agentId, queued, comesBack: comesBack);
      final kept = agents.keptOf(chatId, agentId, queued);
      await agents.keepRest(chatId, agentId, rest);
      _refuseBlocked(chatId, agentId);
      // Its agent may have taken them as the rest was kept.
      if (!queued.any((it) => isAsked(it) && !left.containsKey(it))) {
        return back.complete(const []);
      }
      tail.staysShown((message) => !comesBack(message));
      final accounted = Completer<void>();
      moved = () {
        if (!accounted.isCompleted && queued.every(left.containsKey)) {
          accounted.complete();
        }
      };
      final lines = queued.fold(0, (sum, message) => sum + message.boxLines);
      // hc may have pressed them, its answer lost: their lines tell.
      final lost = await agents.pressAll(
        agentId,
        queue.keysFor(lines + spareLines),
      );
      moved();
      // Its queue goes with its agent, which accounts for none of it then.
      await Future.any([
        accounted.future,
        agents.gateway.whileRuns(agentId, within: accountWait),
      ]);
      if (lost != null && !left.containsValue(true)) throw lost;
      // Each queued at Up that Up pulled or that never left, then any
      // other it pulled, in the order they came.
      final since = [
        for (final MapEntry(key: message, value: wasPulled) in left.entries)
          if (wasPulled && !queued.contains(message)) message,
      ];
      final yours = [
        for (final message in queued)
          if (left[message] ?? lost == null) message,
        ...since,
      ].where(isAsked).toList();
      back.complete([
        for (final message in yours)
          if (message.item case final item?)
            PulledMessage(
              id: item.id,
              text: item.text ?? '',
              images: [...?item.images],
              was: _stoodAs(item, stood),
            ),
      ]);
      await agents.cameBack(chatId, [
        for (final message in yours) ?kept[message],
      ]);
      rest = [
        ...rest,
        ...agents.restOf(chatId, agentId, since, comesBack: comesBack),
      ];
      // One on disk goes back only once its own line says it's out, whenever
      // that comes: its queue may have it still.
      final out = [
        for (final each in rest)
          if (left[each.message] ?? lost == null && each.row == null) each,
      ];
      await agents.typeBack(chatId, agentId, out);
      await agents.untilQueued(chatId, agentId, out, within: accountWait);
    } finally {
      agents.endRest(chatId, rest);
      tail.staysNoMore(held: agents.shownOf(chatId, rest));
      await subscription.cancel();
      await tail.close();
    }
  }

  /// Throws [AgentException] `blocked` while a dialog is open in chat
  /// [chatId]'s agent [agentId]: Up would move its choice.
  void _refuseBlocked(int chatId, String agentId) {
    if (agents.agentOf(chatId)?.status?.state == AgentState.blocked) {
      throw refusal(
        AgentErrorKind.blocked,
        'a dialog is open in $agentId: Up would move its choice',
        says: 'Its agent is asking something. Answer it first.',
      );
    }
  }

  /// Waits, up to [boxWait], for the box of [name], the agent on
  /// [agentId]'s screen, to be empty, as [queue] reads it. Throws
  /// [AgentException] `failed` when it holds text throughout, as one typed
  /// in its terminal does, or when the screen shows no box.
  Future<void> _emptyBox(String agentId, String name, QueuePull queue) async {
    final waited = Stopwatch()..start();
    while (true) {
      final box = queue.boxOn(await agents.screen(agentId));
      if (box != null && box.isEmpty) return;
      if (waited.elapsed >= boxWait) {
        throw refusal(
          AgentErrorKind.failed,
          box == null
              ? '$name\'s box isn\'t on $agentId\'s screen'
              : '$name\'s box holds text typed in its terminal',
          says: box == null
              ? '$name\'s box isn\'t on its screen. Try again.'
              : '$name\'s box holds text typed in its terminal. Clear it there first.',
        );
      }
      await Future<void>.delayed(boxEvery);
    }
  }
}
