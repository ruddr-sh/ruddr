import 'dart:async';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:flutter_test/flutter_test.dart';

/// A server for the backend's own tests: each stream the backend opens is
/// one the test drives, each page it reads is one the test set, and each
/// call it makes stays on record.
class FakeApi implements ServerApi {
  /// Each opening of the rail's rows, in order.
  final lists = <StreamController<wire.ChatListEvent>>[];

  /// Each opening of each chat's stream, in order.
  final chats = <int, List<StreamController<wire.ChatEvent>>>{};

  /// The page each chat's [page] reads, by where it ends.
  final pages = <(int, String?), wire.ChatPage>{};

  /// What the backend called, in order, with what it passed.
  final calls = <List<Object?>>[];

  /// The roles in the server's roles/ folder, which [roles] reads.
  var roleFiles = <wire.AgentRole>[];

  @override
  Stream<wire.ChatListEvent> watchList() {
    final stream = StreamController<wire.ChatListEvent>();
    lists.add(stream);
    return stream.stream;
  }

  @override
  Stream<wire.ChatEvent> watchChat(int chatId) {
    final stream = StreamController<wire.ChatEvent>();
    (chats[chatId] ??= []).add(stream);
    return stream.stream;
  }

  @override
  Future<wire.ChatPage> page(int chatId, {String? before}) async {
    calls.add(['page', chatId, before]);
    return pages[(chatId, before)] ?? wire.ChatPage(items: []);
  }

  @override
  Future<bool> sendToChat(int chatId, String text) async {
    calls.add(['sendToChat', chatId, text]);
    return false;
  }

  @override
  Future<void> cancel(int chatId, String messageId) async =>
      calls.add(['cancel', chatId, messageId]);

  @override
  Future<void> pause(int chatId) async => calls.add(['pause', chatId]);

  @override
  Future<wire.AgentView> resume(int chatId) async {
    calls.add(['resume', chatId]);
    return wire.AgentView(
      id: 't14',
      chatId: chatId,
      kind: wire.AgentKind.codex,
      cwd: '/home/you/code/larch',
      live: true,
      pendingApprovals: [],
    );
  }

  @override
  Future<void> interrupt(String agentId) async =>
      calls.add(['interrupt', agentId]);

  @override
  Future<wire.ApprovalAnswer> answer(
    String approvalId, {
    required bool allow,
  }) async {
    calls.add(['answer', approvalId, allow]);
    return wire.ApprovalAnswer(
      outcome: wire.ApprovalOutcome.done,
      allow: allow,
    );
  }

  @override
  Future<wire.ScreenView> screen(String agentId) async {
    calls.add(['screen', agentId]);
    return wire.ScreenView(
      text: '⏺ Pushed.',
      readAt: DateTime.utc(2026, 11, 6, 15, 28, 1),
    );
  }

  @override
  Future<void> keys(String agentId, String key) async =>
      calls.add(['keys', agentId, key]);

  @override
  Future<wire.AgentView> launch(wire.LaunchRequest request) async {
    calls.add([
      'launch',
      request.kind,
      request.cwd,
      request.task,
      request.avatarSeed,
      request.role,
    ]);
    return wire.AgentView(
      id: 't9',
      chatId: 9,
      kind: request.kind,
      cwd: request.cwd,
      live: true,
      pendingApprovals: [],
    );
  }

  @override
  Future<List<wire.AgentRole>> roles() async {
    calls.add(['roles']);
    return [...roleFiles];
  }

  @override
  Future<void> rename(int chatId, String? name) async =>
      calls.add(['rename', chatId, name]);

  @override
  Future<void> compact(int chatId) async => calls.add(['compact', chatId]);

  @override
  Future<void> setAutoCompact(int chatId, bool on) async =>
      calls.add(['setAutoCompact', chatId, on]);

  /// The number of each chat's last draft, by chat, which [setDraft]
  /// numbers the next one after.
  final draftVersions = <int, int>{};

  @override
  Future<wire.ChatDraft> setDraft(int chatId, String text) async {
    calls.add(['setDraft', chatId, text]);
    final version = draftVersions[chatId] = (draftVersions[chatId] ?? 0) + 1;
    return wire.ChatDraft(
      text: text,
      at: DateTime.utc(2026, 11, 9, 14, 2),
      version: version,
    );
  }

  /// Sends [event] on the rail's rows opened last, and lets it arrive.
  Future<void> list(wire.ChatListEvent event) async {
    lists.last.add(event);
    await pumpEventQueue();
  }

  /// Sends [event] on [chatId]'s stream opened last, and lets it arrive.
  Future<void> tell(int chatId, wire.ChatEvent event) async {
    chats[chatId]!.last.add(event);
    await pumpEventQueue();
  }

  /// Drops every stream open now, as a closed WebSocket does, and lets the
  /// backend open them again.
  Future<void> drop() async {
    for (final stream in [...lists, for (final each in chats.values) ...each]) {
      if (stream.isClosed) continue;
      stream.addError(const wire.WebSocketClosedException());
      await stream.close();
    }
    await pumpEventQueue();
  }
}
