import 'dart:async';
import 'dart:convert';

import '../agents/agent_service.dart';
import '../approvals/approval_lines.dart';
import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import '../threads/thread_service.dart';
import '../transcripts/chat_tail.dart';
import '../transcripts/transcript_service.dart';
import 'chat_list.dart';
import 'history_expiry.dart';

/// One chat as the app reads it (SPEC §12.3, §12.4): its history in pages,
/// and its live stream: `resync` first, then the transcript's new items,
/// the agent's status, its approvals, what else blocks it, the turns it
/// finishes, and when Claude starts deleting the chat's history.
final class ChatStreams {
  ChatStreams({
    required this.agents,
    required this.transcripts,
    this.history,
    this.list,
    this.decisions,
    this.threads,
    this.approvalLines,
    this.screenWait = const Duration(seconds: 2),
  });

  final AgentService agents;
  final TranscriptService transcripts;

  /// The decisions, whose cards and lines a stream brings as each comes
  /// (§25); without it, a stream brings none.
  final DecisionService? decisions;

  /// The chat's threads (S94), whose lines and agent's messages through
  /// `ruddr thread` a stream brings as each comes; without it, none.
  final ThreadService? threads;

  /// The lines of the Allow?s that went (S31): a resync brings a chat's
  /// newest, and each approvalResolved its own; without it, none.
  final ApprovalLines? approvalLines;

  /// The rail's rows, whose context a stream sends (§22); without it, a
  /// stream tells none.
  final ChatList? list;

  /// When Claude deletes each chat's history (§9.1); without it, a chat
  /// says nothing of it.
  final HistoryExpiry? history;

  /// How long an event waits for the agent's screen text before it goes
  /// without it.
  final Duration screenWait;

  /// The page of [chatId]'s history ending at the cursor [before], or its
  /// newest.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have, `invalid` for a cursor it didn't make. While the server starts,
  /// it waits for the chat rows.
  Future<ChatPage> page(int chatId, {String? before}) async {
    if (!agents.isLoaded) await agents.loaded;
    _chat(chatId);
    try {
      return await transcripts.page(chatId, before: before);
    } on FormatException catch (error) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'not a page cursor of chat $chatId: ${error.message}',
      );
    }
  }

  /// [chatId]'s artifacts and every link that went by in it, each once, the
  /// newest first, read from its agent's record (S103; live.md, The chat's
  /// Pages); none you removed from its Pages, until it goes by again.
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't
  /// have. While the server starts, it waits for the chat rows.
  Future<ChatLinks> links(int chatId) async {
    if (!agents.isLoaded) await agents.loaded;
    _chat(chatId);
    return transcripts.links(chatId);
  }

  /// [chatId]'s live stream. Its `resync` holds the agent's status, its
  /// pending approvals and the messages in Claude's queue now, as its
  /// transcript records them (§9.4); items come as the
  /// agent writes them, and every id matches the pages'. Each approval
  /// comes as `approval` and goes as `approvalResolved`, with its line
  /// (S31), as the resync brings the newest of those that went; Claude's own
  /// dialog brings its screen's text, and so does `needsAttention`, sent
  /// when the agent blocks on anything but a permission, or when an agent
  /// other than Claude blocks on one (§10). The `resync` says when Claude
  /// starts deleting the chat's history, and `historyExpiry` each time that
  /// moves, whether the chat's agent is live or not (§9.1). It holds the
  /// chat's draft too, and `draft` brings each one a write or clear stores
  /// (§6).
  ///
  /// A chat whose agent hasn't come, as a session coming in waits to stop
  /// outside, has its line in the `resync` (§8.5); its stream ends when the
  /// agent comes, for the app to watch it again with its agent. So does a
  /// stream that began with no live agent to follow, once one is live.
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't have.
  /// While the server starts, the stream waits for the chat rows; if the
  /// server stops first, it ends with no error, as when its connection
  /// drops, for the app to open it again, and if their read fails, it
  /// brings that failure and ends.
  Stream<ChatEvent> watch(int chatId) {
    if (!agents.isLoaded) return _onceLoaded(() => watch(chatId));
    final chat = _chat(chatId);
    final subscriptions = <StreamSubscription<Object?>>[];
    ChatTail? tail;
    HistoryFollow? expiry;
    var cancelled = false;
    late final StreamController<ChatEvent> controller;
    // Events go out in the order they happen, an event that reads the
    // screen holding back those after it.
    var sent = Future<void>.value();
    void send(FutureOr<ChatEvent> Function() event) {
      sent = sent.then((_) async {
        final out = await event();
        if (!cancelled) controller.add(out);
      });
    }

    controller = StreamController<ChatEvent>(
      onListen: () async {
        try {
          tail = await transcripts.follow(chatId);
          expiry = await history?.follow(chatId);
        } on Object catch (error, stack) {
          controller.addError(error, stack);
        }
        if (cancelled) {
          await tail?.close();
          await expiry?.close();
          return;
        }
        final agentId = agents.agentOf(chatId)?.id ?? chat.hcAddress;
        final view = agents.agents[agentId];
        AgentStatusView? lastStatus = view?.status;
        var shown = {
          for (final approval in view?.pendingApprovals ?? <ApprovalRequest>[])
            approval.id: approval,
        };
        var attention = _attentionOf(view);
        // A session coming in: waiting to stop outside, or a bring-in that
        // didn't finish (§8.5); then Claude's own queue, as its transcript
        // records it (§9.4); then what the server holds for a paused agent,
        // or one resuming (§21).
        final queued = [
          ?agents.bringLine(chatId),
          ...?tail?.queued,
          ...agents.heldOf(chatId),
        ];
        var context = switch (list?.rowOf(chatId)) {
          final row? => _contextOf(row),
          null => null,
        };
        // The date as the moves start flowing: each move after it comes
        // after the resync, which must not read a later one.
        final historyAt = expiry?.current;
        // The draft as its changes start flowing, for the same reason.
        final draft = agents.draftOf(chatId);
        send(
          () async => ChatEvent(
            kind: ChatEventKind.resync,
            status: lastStatus,
            approvals: shown.values.toList(),
            approvalLines: await _recentLinesOf(chatId),
            items: queued,
            screenText:
                attention != null ||
                    shown.values.any((a) => a.kind == ApprovalKind.dialog)
                ? await _screenOf(agentId!)
                : null,
            historyExpiresAt: historyAt,
            contextTokens: context?.tokens,
            contextWindow: context?.window,
            lastTurnEndedAt: context?.endedAt,
            cacheWarmUntil: context?.warmUntil,
            draft: draft,
          ),
        );
        // The chat's draft, each time a write or clear stores it (§6).
        subscriptions.add(
          agents.draftChanges.where((change) => change.chatId == chatId).listen(
            (change) {
              send(
                () => ChatEvent(kind: ChatEventKind.draft, draft: change.draft),
              );
            },
          ),
        );
        // The context as the rail's row tells it (§22), each time it moves.
        if (list case final list?) {
          subscriptions.add(
            list.changes.listen((event) {
              final row = event.row;
              if (row == null || row.chatId != chatId) return;
              final now = _contextOf(row);
              if (now == context) return;
              context = now;
              send(
                () => ChatEvent(
                  kind: ChatEventKind.context,
                  contextTokens: now.tokens,
                  contextWindow: now.window,
                  lastTurnEndedAt: now.endedAt,
                  cacheWarmUntil: now.warmUntil,
                ),
              );
            }),
          );
        }
        if (expiry case final expiry?) {
          subscriptions.add(
            expiry.moves.listen((at) {
              send(
                () => ChatEvent(
                  kind: ChatEventKind.historyExpiry,
                  historyExpiresAt: at,
                ),
              );
            }),
          );
        }
        // The lines only the live tail brings. Then those of the server's
        // records its pages hold too: its decisions' cards and lines, as
        // each comes (§25).
        List<StreamSubscription<Object?>> liveLines() => [
          agents.liveLines.where((live) => live.chatId == chatId).listen((
            live,
          ) {
            send(
              () => ChatEvent(kind: ChatEventKind.items, items: [live.line]),
            );
          }),
          if (decisions case final decisions?)
            decisions.chatLines
                .where((recorded) => recorded.chatId == chatId)
                .listen((recorded) {
                  send(
                    () => ChatEvent(
                      kind: ChatEventKind.items,
                      items: [recorded.line],
                    ),
                  );
                }),
          // Its threads' lines, and their agent's messages, marked (S94).
          if (threads case final threads?)
            threads.chatLines
                .where((recorded) => recorded.chatId == chatId)
                .listen((recorded) {
                  send(
                    () => ChatEvent(
                      kind: ChatEventKind.items,
                      items: [recorded.line],
                    ),
                  );
                }),
        ];
        // A held message goes once it went in, or was dropped (§21); a
        // line of the records once it's taken away, as Undo takes a Start
        // fresh's (S101).
        subscriptions.addAll([
          for (final gone in [agents.heldGone, agents.linesGone])
            gone.where((gone) => gone.chatId == chatId).listen((gone) {
              send(
                () => ChatEvent(
                  kind: ChatEventKind.items,
                  items: [],
                  removedIds: [gone.id],
                ),
              );
            }),
        ]);
        if (agentId == null) {
          // A chat whose agent hasn't come: a session coming in that stops
          // outside first (§8.5), or a launch whose answer hc lost (§12.3).
          // Its stream ends when the agent comes, and the app watches again
          // with it.
          subscriptions
            ..addAll(liveLines())
            ..add(
              agents.watchFleet().listen((event) {
                final comes = switch (event.kind) {
                  FleetEventKind.snapshot =>
                    event.agents?.any((agent) => agent.chatId == chatId) ??
                        false,
                  FleetEventKind.added ||
                  FleetEventKind.changed => event.agent?.chatId == chatId,
                  _ => false,
                };
                if (!comes) return;
                sent = sent.then((_) {
                  if (!cancelled && !controller.isClosed) controller.close();
                });
              }),
            );
          return;
        }
        subscriptions
          ..add(
            agents.watchFleet().listen((event) {
              final (ours, agent) = switch (event.kind) {
                FleetEventKind.snapshot => (
                  true,
                  event.agents
                      ?.where((agent) => agent.id == agentId)
                      .firstOrNull,
                ),
                // An agent that moved to another chat is gone from this one.
                FleetEventKind.added || FleetEventKind.changed
                    when event.agent?.id == agentId =>
                  (true, event.agent!.chatId == chatId ? event.agent : null),
                FleetEventKind.removed when event.agentId == agentId => (
                  true,
                  null,
                ),
                _ => (false, null),
              };
              if (!ours) return;
              final status = agent?.status;
              if (!_same(status, lastStatus)) {
                lastStatus = status;
                send(
                  () => ChatEvent(kind: ChatEventKind.status, status: status),
                );
              }
              final now = {
                for (final approval
                    in agent?.pendingApprovals ?? <ApprovalRequest>[])
                  approval.id: approval,
              };
              for (final id in shown.keys) {
                if (!now.containsKey(id)) {
                  send(
                    () => ChatEvent(
                      kind: ChatEventKind.approvalResolved,
                      approvalId: id,
                      items: switch (approvalLines?.wentLine(chatId, id)) {
                        final line? => [line],
                        null => null,
                      },
                    ),
                  );
                }
              }
              for (final approval in now.values) {
                if (shown.containsKey(approval.id)) continue;
                send(
                  () async => ChatEvent(
                    kind: ChatEventKind.approval,
                    approval: approval,
                    screenText: approval.kind == ApprovalKind.dialog
                        ? await _screenOf(agentId)
                        : null,
                  ),
                );
              }
              shown = now;
              final blocked = _attentionOf(agent);
              if (blocked != null && blocked != attention) {
                send(
                  () async => ChatEvent(
                    kind: ChatEventKind.needsAttention,
                    screenText: await _screenOf(agentId),
                  ),
                );
              }
              attention = blocked;
            }),
          )
          ..addAll(liveLines());
        // With no transcript to follow, the stream ends once its chat's
        // agent is live, for the app to watch it again and follow it: it
        // never stays open without following its transcript.
        void endOnceLive() {
          subscriptions.add(
            agents.watchFleet().listen((event) {
              final live = switch (event.kind) {
                FleetEventKind.snapshot =>
                  event.agents?.any(
                        (agent) => agent.chatId == chatId && agent.live,
                      ) ??
                      false,
                FleetEventKind.added || FleetEventKind.changed =>
                  event.agent?.chatId == chatId && event.agent!.live,
                _ => false,
              };
              if (!live) return;
              sent = sent.then((_) {
                if (!cancelled && !controller.isClosed) controller.close();
              });
            }),
          );
        }

        final events = tail?.events;
        if (events == null) {
          // No live agent when the tail was asked for: an ended chat, or an
          // agent that came while the stream opened.
          endOnceLive();
          return;
        }
        subscriptions.add(
          events.listen(
            (event) {
              final out = switch (event) {
                TailItems(
                  :final items,
                  :final removedIds,
                  :final pulledIds,
                ) =>
                  ChatEvent(
                    kind: ChatEventKind.items,
                    items: items,
                    removedIds: removedIds,
                    pulledIds: pulledIds,
                  ),
                TailTurnFinished(:final duration) => ChatEvent(
                  kind: ChatEventKind.turnFinished,
                  duration: duration,
                ),
                TailSwitched() => ChatEvent(
                  kind: ChatEventKind.transcriptSwitched,
                ),
                // The rail's row tells the context, the window with it; the
                // queue's moves come as items.
                TailTitle() ||
                TailRunsOn() ||
                TailWrote() ||
                TailContext() ||
                TailDequeued() ||
                TailThreadSpan() => null,
              };
              if (out != null) send(() => out);
            },
            onDone: () {
              // The tail ended, its terminal gone from the chat, before or
              // after the stream began to listen to it.
              if (!cancelled) endOnceLive();
            },
          ),
        );
      },
      onCancel: () async {
        cancelled = true;
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        await tail?.close();
        await expiry?.close();
        await sent;
      },
    );
    return controller.stream;
  }

  /// What [row] tells of its agent's context, as the stream sends it.
  static _ContextNow _contextOf(ChatListRow row) => (
    tokens: row.contextTokens,
    window: row.contextWindow,
    endedAt: row.lastTurnEndedAt,
    warmUntil: row.cacheWarmUntil,
  );

  /// The stream [open] opens once the chat rows are read. A cancel while
  /// it waits finishes at once, and opens nothing.
  Stream<ChatEvent> _onceLoaded(Stream<ChatEvent> Function() open) {
    StreamSubscription<ChatEvent>? opened;
    var cancelled = false;
    late final StreamController<ChatEvent> controller;
    controller = StreamController<ChatEvent>(
      onListen: () async {
        try {
          await agents.loaded;
        } on AgentException {
          // The server stopped before it read the rows.
          if (!cancelled) await controller.close();
          return;
        } on Object catch (error, stack) {
          // The read failed: the watch gets why, and ends.
          if (!cancelled) {
            controller.addError(error, stack);
            await controller.close();
          }
          return;
        }
        if (cancelled) return;
        try {
          opened = open().listen(
            controller.add,
            onError: controller.addError,
            onDone: controller.close,
          );
        } on Object catch (error, stack) {
          controller.addError(error, stack);
          await controller.close();
        }
      },
      onPause: () => opened?.pause(),
      onResume: () => opened?.resume(),
      onCancel: () {
        cancelled = true;
        return opened?.cancel();
      },
    );
    return controller.stream;
  }

  Chat _chat(int chatId) =>
      agents.chat(chatId) ??
      (throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      ));

  /// Chat [chatId]'s newest lines of the Allow?s that went (S31), or null
  /// when there's no record of them, or its read fails: the next resync
  /// brings them.
  Future<List<ChatItem>?> _recentLinesOf(int chatId) async {
    try {
      return await approvalLines?.recentOf(chatId);
    } on Object {
      return null;
    }
  }

  /// What [agentId]'s screen shows now, or null when hc can't say within
  /// [screenWait].
  Future<String?> _screenOf(String agentId) async {
    try {
      return (await agents.gateway.read(agentId).timeout(screenWait)).text;
    } on Object {
      return null;
    }
  }

  /// The block of [agent] that needs you outside an approval card, told
  /// apart by its kind and since when: `blocked` on anything but a
  /// permission, and a permission of an agent other than Claude, whose
  /// prompt and keys the card doesn't know (§10, §17.1).
  static String? _attentionOf(AgentView? agent) {
    final status = agent?.status;
    if (status == null ||
        status.state != AgentState.blocked ||
        (status.blockKind == 'permission' && agent!.kind == AgentKind.claude)) {
      return null;
    }
    return '${status.blockKind} ${status.since?.microsecondsSinceEpoch}';
  }

  static bool _same(AgentStatusView? a, AgentStatusView? b) =>
      jsonEncode(a?.toJson()) == jsonEncode(b?.toJson());
}

/// A chat's context as its stream sends it (§22).
typedef _ContextNow = ({
  int? tokens,
  int? window,
  DateTime? endedAt,
  DateTime? warmUntil,
});
