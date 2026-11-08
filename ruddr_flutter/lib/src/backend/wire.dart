import 'package:ruddr_client/ruddr_client.dart' as wire;

import '../model/chat.dart';
import '../model/role.dart';
import '../model/thread.dart';

/// The app's own types from the server's envelopes (SPEC §12.1): the window
/// switches over its sealed types, and a kind the server adds later maps to
/// nothing, or to its nearest.

/// [row] as a chat in the rail, with [screen], what its agent's screen showed
/// when its chat's stream last sent it.
Chat chatOf(wire.ChatListRow row, {String? screen}) {
  final approvals = [
    for (final request in row.pendingApprovals)
      approvalOf(request, screen: screen),
  ];
  final status = row.status;
  // Claude's own dialog, and a block no Allow? answers, stop the agent until
  // you answer it on its screen.
  final dialog = approvals.any(
    (approval) => approval.kind == ApprovalKind.dialog,
  );
  final blocked = switch (status) {
    wire.AgentStatusView(state: wire.AgentState.blocked, :final blockKind) =>
      blockKind != 'permission' || row.agentKind != wire.AgentKind.claude,
    _ => false,
  };
  final stop = switch (row.stopped) {
    wire.AgentStop.exited => AgentStop.exited,
    wire.AgentStop.noStatus => AgentStop.noStatus,
    wire.AgentStop.ownDialog => AgentStop.ownDialog,
    wire.AgentStop.error || wire.AgentStop.unknown => AgentStop.error,
    null when dialog || blocked => AgentStop.ownDialog,
    null => null,
  };
  return Chat(
    id: ChatId(row.chatId),
    name: row.name ?? 'New chat',
    titled: row.name != null,
    project: projectOf(row.cwd),
    folder: row.cwd,
    seed: row.avatarSeed,
    kind: kindOf(row.agentKind),
    agentId: row.agentId,
    // Blocked never counts as working: its avatar rests until you answer.
    state: switch (status?.state) {
      _ when stop != null => AgentState.stopped,
      wire.AgentState.working => AgentState.working,
      _ => AgentState.idle,
    },
    stop: stop,
    word: status?.word,
    status: status?.message,
    since: status?.since,
    approvals: approvals,
    attention: stop == null ? null : screen,
    latest: row.latestMessage,
    latestAt: row.latestLineAt ?? row.latestMessageAt ?? row.createdAt,
    running: row.runningCommand != null,
  );
}

/// [request] as an Allow? of its chat; Claude's own dialog shows [screen].
Approval approvalOf(wire.ApprovalRequest request, {String? screen}) {
  final kind = switch (request.kind) {
    wire.ApprovalKind.dialog => ApprovalKind.dialog,
    wire.ApprovalKind.hook || wire.ApprovalKind.unknown => ApprovalKind.hook,
  };
  return Approval(
    id: request.id,
    summary: request.summary,
    requestedAt: request.requestedAt,
    kind: kind,
    tool: request.tool,
    screen: kind == ApprovalKind.dialog ? screen : null,
  );
}

/// The program [kind] names; one the app doesn't know yet runs as Claude.
AgentKind kindOf(wire.AgentKind kind) => switch (kind) {
  wire.AgentKind.codex => AgentKind.codex,
  wire.AgentKind.claude || wire.AgentKind.unknown => AgentKind.claude,
};

/// The server's name for [kind].
wire.AgentKind wireKindOf(AgentKind kind) => switch (kind) {
  AgentKind.claude => wire.AgentKind.claude,
  AgentKind.codex => wire.AgentKind.codex,
};

/// [role] as New chat's role chip offers it: its name, and the agent its file
/// names.
Role roleOf(wire.AgentRole role) =>
    Role(name: role.name, agent: kindOf(role.agent));

/// [item] as the thread draws it, or null for what it doesn't: a call's
/// result, which ends the call it names, and a kind the app doesn't know.
ThreadItem? itemOf(wire.ChatItem item) {
  final wire.ChatItem(:id, :at, :text) = item;
  return switch (item.kind) {
    wire.ChatItemKind.userText => YourMessage(
      id: id,
      at: at,
      text: text ?? '',
      queued: item.queued,
    ),
    wire.ChatItemKind.assistantText => AgentMessage(
      id: id,
      at: at,
      text: text ?? '',
      messageId: item.messageId,
    ),
    wire.ChatItemKind.thinking => Thinking(id: id, at: at, text: text ?? ''),
    wire.ChatItemKind.toolCall => ToolCall(
      id: id,
      at: at,
      name: item.toolName ?? '',
      summary: item.toolSummary,
    ),
    wire.ChatItemKind.artifact => Artifact(
      id: id,
      at: at,
      title: item.artifactTitle ?? item.artifactUrl ?? '',
    ),
    // Only the live tail brings an item whose id starts with `live:` (SPEC
    // §12.3), such as the line of a key you pressed, `live:key:…`, or of a
    // first message that didn't go in, `live:task:…`.
    wire.ChatItemKind.notice => Notice(
      id: id,
      at: at,
      text: text ?? '',
      live: id.startsWith('live:'),
    ),
    wire.ChatItemKind.tooLarge => TooLarge(id: id, at: at),
    // hc names the terminal of each message it wraps (SPEC §9.4).
    wire.ChatItemKind.fromAgent => FromAgent(
      id: id,
      at: at,
      text: text ?? '',
      terminal: item.fromTerminal ?? '',
      name: item.fromName,
      chat: switch (item.fromChatId) {
        final chat? => ChatId(chat),
        null => null,
      },
    ),
    wire.ChatItemKind.compaction => Compaction(
      id: id,
      at: at,
      cause: switch (text) {
        'manual' => CompactionCause.you,
        'auto' => CompactionCause.fullWindow,
        _ => null,
      },
    ),
    wire.ChatItemKind.toolResult || wire.ChatItemKind.unknown => null,
  };
}

/// [items] as the thread draws them, in their order.
List<ThreadItem> itemsOf(List<wire.ChatItem>? items) => [
  for (final item in items ?? const <wire.ChatItem>[]) ?itemOf(item),
];

/// [page] as a page of the thread.
ThreadPage pageOf(wire.ChatPage page) =>
    ThreadPage(items: itemsOf(page.items), before: page.before);

/// What the thread's last line says of [error], the server's answer that
/// ended a chat's stream: what the server said, in the window's words where
/// it has them.
String refusalOf(wire.AgentException error) => switch (error.kind) {
  wire.AgentErrorKind.notFound => 'The server has no such chat',
  _ => 'The server said: ${error.message}',
};
