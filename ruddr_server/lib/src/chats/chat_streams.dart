import 'dart:async';
import 'dart:convert';

import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import '../transcripts/chat_tail.dart';
import '../transcripts/transcript_service.dart';

/// One chat as the app reads it (SPEC §12.3, §12.4): its history in pages,
/// and its live stream: `resync` first, then the transcript's new items,
/// the agent's status and the turns it finishes.
final class ChatStreams {
  ChatStreams({required this.agents, required this.transcripts});

  final AgentService agents;
  final TranscriptService transcripts;

  /// The page of [chatId]'s history ending at the cursor [before], or its
  /// newest.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have, `invalid` for a cursor it didn't make.
  Future<ChatPage> page(int chatId, {String? before}) async {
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

  /// [chatId]'s live stream. Its `resync` holds the agent's status, its
  /// pending approvals and the messages queued now; items come as the
  /// agent writes them, and every id matches the pages'.
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't have.
  Stream<ChatEvent> watch(int chatId) {
    final chat = _chat(chatId);
    final subscriptions = <StreamSubscription<Object?>>[];
    ChatTail? tail;
    var cancelled = false;
    late final StreamController<ChatEvent> controller;
    controller = StreamController<ChatEvent>(
      onListen: () async {
        try {
          tail = await transcripts.follow(chatId);
        } on Object catch (error, stack) {
          controller.addError(error, stack);
        }
        if (cancelled) {
          await tail?.close();
          return;
        }
        final agentId = agents.agentOf(chatId)?.id ?? chat.hcAddress;
        AgentStatusView? lastStatus = agents.agents[agentId]?.status;
        controller.add(
          ChatEvent(
            kind: ChatEventKind.resync,
            status: lastStatus,
            approvals: agents.agents[agentId]?.pendingApprovals ?? [],
            items: [
              if (agentId != null) ...agents.held(agentId),
              ...?tail?.queued,
            ],
          ),
        );
        if (agentId == null) return;
        subscriptions
          ..add(
            agents.watchFleet().listen((event) {
              final AgentStatusView? status = switch (event.kind) {
                FleetEventKind.snapshot =>
                  event.agents
                      ?.where((agent) => agent.id == agentId)
                      .firstOrNull
                      ?.status,
                // An agent that moved to another chat is gone from this one.
                FleetEventKind.added || FleetEventKind.changed
                    when event.agent?.id == agentId =>
                  event.agent!.chatId == chatId ? event.agent!.status : null,
                FleetEventKind.removed when event.agentId == agentId => null,
                _ => lastStatus,
              };
              if (_same(status, lastStatus)) return;
              lastStatus = status;
              controller.add(
                ChatEvent(kind: ChatEventKind.status, status: status),
              );
            }),
          )
          ..add(
            agents.heldChanges
                .where((change) => change.agentId == agentId)
                .listen((change) {
                  controller.add(
                    ChatEvent(
                      kind: ChatEventKind.items,
                      items: [?change.held],
                      removedIds: [?change.goneId],
                    ),
                  );
                }),
          );
        final events = tail?.events;
        if (events == null) return;
        subscriptions.add(
          events.listen((event) {
            final out = switch (event) {
              TailItems(:final items, :final removedIds) => ChatEvent(
                kind: ChatEventKind.items,
                items: items,
                removedIds: removedIds,
              ),
              TailTurnFinished(:final duration) => ChatEvent(
                kind: ChatEventKind.turnFinished,
                duration: duration,
              ),
              TailSwitched() => ChatEvent(
                kind: ChatEventKind.transcriptSwitched,
              ),
              TailTitle() || TailWrote() => null,
            };
            if (out != null) controller.add(out);
          }),
        );
      },
      onCancel: () async {
        cancelled = true;
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        await tail?.close();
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

  static bool _same(AgentStatusView? a, AgentStatusView? b) =>
      jsonEncode(a?.toJson()) == jsonEncode(b?.toJson());
}
