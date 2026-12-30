import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart' show addTearDown;

import '../../agents/support/fleet_shows.dart';
import '../../agents/support/pull_world.dart' show claudeScreen;
import '../../chats/support/compaction_world.dart'
    show
        claudeDequeue,
        claudeEnqueue,
        claudePopAll,
        claudePrompt,
        claudeRemove,
        claudeTakenMidTurn,
        claudeTurnEnd;
import '../../hc/support/waits.dart';
import '../../transcripts/support/fixtures.dart';
import 'thread_world.dart';

/// A [ThreadWorld]'s Claude that writes its transcript as Claude Code does
/// around its own queue (S57's probe): what's typed into it as it works, an
/// `enqueue` each; its whole queue as Up takes it out, a `popAll` each; and
/// what's typed at its rest, a turn's prompt. Mechanics only: what is queued,
/// and what comes as Up goes in, are each test's own.
final class QueueingClaude {
  QueueingClaude._(this.world, this.chat, {required this.atRest});

  /// [chat]'s, at work on "Run the long task.", its box empty.
  static Future<QueueingClaude> atWork(
    ThreadWorld world,
    ThreadChat chat,
  ) async {
    final claude = QueueingClaude._(world, chat, atRest: false).._answers();
    await statusShown(
      world.chats.agents,
      world.chats.terminals,
      chat.agent.id,
      'working',
    );
    await world.write(chat, [
      claudePrompt('task', 'Run the long task.', claude._next()),
    ], read: () => world.toldItem(chat, 'task'));
    return claude;
  }

  /// [chat]'s on [world], a server started again as it worked, its queue empty,
  /// or, [atRest], once its turn ended ([endsTurn]).
  static QueueingClaude goingOn(
    ThreadWorld world,
    ThreadChat chat, {
    bool atRest = false,
  }) => QueueingClaude._(world, chat, atRest: atRest).._answers();

  final ThreadWorld world;
  final ThreadChat chat;
  bool atRest;

  /// Its own queue now, oldest first, each message as it recorded it.
  final queue = <String>[];

  /// What began a turn of its own, in order.
  final taken = <String>[];

  /// Runs as Up goes in, before it gives anything back.
  Future<void> Function()? asUp;

  /// Runs once Up has its queue out, before hc answers the keys.
  Future<void> Function()? onceOut;

  Completer<void>? _held;
  var _last = DateTime.now().millisecondsSinceEpoch;
  var _turns = 0;

  void _answers() => world.chats.terminals
    ..screens[chat.agent.id] = claudeScreen('Press up to edit queued messages')
    ..drawing[chat.agent.id] = 0
    ..answeringSend = ((terminal, text) =>
        terminal == chat.agent.id ? _typed(text) : null)
    ..onKeys = ((terminal, keys) =>
        terminal == chat.agent.id && keys.first == 'up' ? _givesBack() : null);

  /// Takes nothing that's typed into it from now on, until the test or group
  /// ends or [takesTyping].
  void holdsTyping() {
    final held = _held = Completer<void>();
    addTearDown(() {
      if (!held.isCompleted) held.complete();
    });
  }

  void takesTyping() => _held?.complete();

  /// Takes [message] of its queue into the turn under way.
  Future<void> takes(String message) async {
    queue.remove(message);
    final id = 'mid-turn-${++_turns}';
    await appendLines(chat.path, [
      claudeRemove(message, _next()),
      claudeTakenMidTurn(id, message, _next()),
    ]);
  }

  /// Ends its turn, takes what its queue holds, each in a turn of its own, and
  /// rests.
  Future<void> rests() async {
    await endsTurn();
    await tellsRest();
  }

  /// Ends its turn in its transcript, and takes what its queue holds, each in a
  /// turn of its own: hc's word that it rests is [tellsRest]'s.
  Future<void> endsTurn() async {
    atRest = true;
    final next = [...queue];
    queue.clear();
    taken.addAll(next);
    await appendLines(chat.path, [
      claudeTurnEnd('end-${++_turns}', _next()),
      for (final message in next) ...[
        claudeDequeue(_next()),
        claudePrompt('taken-${++_turns}', message, _next()),
        claudeTurnEnd('end-$_turns', _next()),
      ],
    ]);
  }

  /// hc tells the server that it rests.
  Future<void> tellsRest() => statusShown(
    world.chats.agents,
    world.chats.terminals,
    chat.agent.id,
    'idle',
  );

  /// Waits until its chat shows [count] of yours queued.
  Future<void> showsQueued(int count) => until(
    () => world.chats.transcripts.queuedOf(chat.chatId).length == count,
    what: '$count of yours queued',
  );

  /// Waits until its chat's record has [count] messages in its queue, whoever
  /// wrote each.
  Future<void> hasQueued(int count) => until(
    () {
      final record = world.chats.agents.recordOf(chat.chatId);
      return record?.liveAsks.where((ask) => ask.waiting).length == count;
    },
    what: '$count in its queue',
  );

  /// Waits until hc owes the answer to [count] of what goes into it.
  Future<void> isOwed(int count) => until(
    () => world.chats.agents.unansweredIn(chat.agent.id) == count,
    what: '$count of its answers to come',
  );

  /// Waits until a pull under way is over, all it took out in again or waiting.
  Future<void> allBack() =>
      world.chats.agents.pulling(chat.agent.id, () async {});

  Future<void> _typed(String text) async {
    await _held?.future;
    final recorded = _recorded(text);
    (atRest ? taken : queue).add(recorded);
    await appendLines(chat.path, [
      atRest
          ? claudePrompt('taken-${++_turns}', recorded, _next())
          : claudeEnqueue(recorded, _next()),
    ]);
  }

  Future<void> _givesBack() async {
    await asUp?.call();
    final out = [...queue];
    queue.clear();
    await appendLines(chat.path, [
      for (final message in out) claudePopAll(message, _next()),
    ]);
    await onceOut?.call();
  }

  /// [text] as it records one it queues: a placeholder ahead of its words for
  /// each picture named on a line of its own, and none of the zero-width
  /// spaces that Ruddr types on its blank lines, as Claude's line drops them
  /// (S369).
  static String _recorded(String text) {
    final lines = text.replaceAll('\u200B', '').split('\n');
    bool isPicture(String line) =>
        line.startsWith('/') && line.endsWith('.png');
    final pictures = lines.where(isPicture).length;
    return [
      for (var n = 1; n <= pictures; n++) '[Image #$n]',
      lines.where((line) => !isPicture(line)).join('\n'),
    ].join();
  }

  /// The time of its next line: now, and past the one before.
  DateTime _next() {
    final now = DateTime.now().millisecondsSinceEpoch;
    _last = now > _last ? now : _last + 1;
    return DateTime.fromMillisecondsSinceEpoch(_last, isUtc: true);
  }
}

/// What a device that opens a chat shows queued there, as its stream tells it.
final class QueueShown {
  QueueShown._();

  /// A device's that opens [chat] now, once its stream began; it closes after
  /// the test or group.
  static Future<QueueShown> on(ThreadWorld world, ThreadChat chat) async {
    final shown = QueueShown._();
    final watching = world.streams.watch(chat.chatId).listen(shown._take);
    addTearDown(watching.cancel);
    await until(() => shown.changes.isNotEmpty, what: 'its stream');
    return shown;
  }

  /// What it showed after each change of its stream, oldest first.
  final changes = <List<ChatItem>>[];

  List<ChatItem> get now => changes.last;

  /// The id its message [text] stands under now.
  String idOf(String text) => now.singleWhere((item) => item.text == text).id;

  void _take(ChatEvent event) {
    final before = switch (event.kind) {
      ChatEventKind.resync => const <ChatItem>[],
      ChatEventKind.items => now,
      _ => null,
    };
    if (before == null) return;
    final items = event.items ?? const <ChatItem>[];
    final gone = {...?event.removedIds, for (final item in items) item.id};
    changes.add([
      for (final item in before)
        if (!gone.contains(item.id)) item,
      for (final item in items)
        if (item.queued) item,
    ]);
  }
}
