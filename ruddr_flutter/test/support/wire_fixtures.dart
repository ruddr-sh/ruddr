import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/agents.dart';

/// The server's envelopes for the backend's tests, in the shell page's own
/// words.

/// [agent]'s descriptor as the server's registry sends it (S180, L238).
wire.AgentDescriptor wireDescriptorOf(AgentDescriptor agent) =>
    wire.AgentDescriptor(
      kind: wire.AgentKind.fromJson(agent.kind.name),
      name: agent.name,
      mark: agent.mark,
      can: [
        for (final can in AgentCan.values)
          if (agent.can.contains(can)) wire.AgentCan.fromJson(can.name),
      ],
      program: agent.program,
      compactsWhenIdle: agent.compactsWhenIdle,
      goalsOn: agent.goalsOn?.toList(),
    );

/// When Retry fix's chat was made.
final createdAt = DateTime.utc(2026, 11, 6, 13);

/// Retry fix's row as the server lists it, in pebble_sync, its project 5,
/// with what [status], [stopped], [stopForward], [kind] and [approvals]
/// say, running [runningCommand] since [runningSince], or since the chat
/// was made, code as [runningCommandCode] marks it (S426).
wire.ChatListRow retryFixRow({
  String? name = 'Retry fix',
  wire.AgentKind kind = wire.AgentKind.claude,
  wire.AgentStatusView? status,
  wire.AgentStop? stopped,
  String? stopForward,
  List<wire.ApprovalRequest> approvals = const [],
  DateTime? latestLineAt,
  DateTime? latestMessageAt,
  String? runningCommand,
  DateTime? runningSince,
  bool? runningCommandCode,
}) => wire.ChatListRow(
  chatId: 1,
  name: name,
  projectId: 5,
  avatarSeed: 'aa53',
  cwd: '/home/you/code/pebble_sync',
  agentKind: kind,
  agentId: 't7',
  status: status,
  stopped: stopped,
  stopForward: stopForward,
  pendingApprovals: approvals,
  latestMessage: 'The push needs your OK, since it goes to a PR branch.',
  latestMessageAt: latestMessageAt,
  latestLineAt: latestLineAt,
  runningCommand: runningCommand,
  runningSince: runningCommand == null ? null : runningSince ?? createdAt,
  runningCommandCode: runningCommandCode,
  createdAt: createdAt,
);

/// The command [id] an agent left running since [since], as its chat's row lists
/// it, by [words], which are its agent's own for it, or [code] (S975).
wire.BackgroundRun commandRun(
  String id, {
  String? words,
  bool? code = false,
  required DateTime since,
  String? startedBy,
}) => wire.BackgroundRun(
  id: id,
  kind: wire.BackgroundRunKind.command,
  words: words,
  code: code,
  since: since,
  startedBy: startedBy,
);

/// The subagent [id] an agent started at [since] on [words], as its chat's row
/// lists it, of kind [type], on [model] (S975).
wire.BackgroundRun subagentRun(
  String id, {
  String? words,
  String? type = 'Explore',
  String? model,
  required DateTime since,
  String? startedBy,
}) => wire.BackgroundRun(
  id: id,
  kind: wire.BackgroundRunKind.subagent,
  words: words,
  agentType: type,
  model: model,
  since: since,
  startedBy: startedBy,
);

/// hc's status of an agent in [state], with its own [word].
wire.AgentStatusView statusOf(
  wire.AgentState state, {
  String? word,
  String? blockKind,
  String? message,
}) => wire.AgentStatusView(
  state: state,
  word: word ?? state.name,
  blockKind: blockKind,
  message: message,
  since: DateTime.utc(2026, 11, 6, 15, 28),
);

/// The push's Allow?, from the hook or from Claude's own dialog, with the
/// [forward] it carries, if any.
wire.ApprovalRequest pushRequest({
  wire.ApprovalKind kind = wire.ApprovalKind.hook,
  String? forward,
}) => wire.ApprovalRequest(
  id: 'push',
  agentId: 't7',
  kind: kind,
  tool: 'Bash',
  summary: 'git push origin fix/sync-retry',
  requestedAt: DateTime.utc(2026, 11, 6, 14, 30),
  forward: forward,
);

/// The line of the push's Allow? once it went with [end], as the server
/// pages it (S31): at 14:30:01, when the server first listed it pending, a
/// second after its hook asked, and gone a minute later.
wire.ChatItem pushLine({required wire.ApprovalEnd? end}) => wire.ChatItem(
  id: 'approval:push',
  kind: wire.ChatItemKind.approval,
  truncated: false,
  running: false,
  queued: false,
  approval: pushRequest(),
  approvalEnd: end,
  wentAt: DateTime.utc(2026, 11, 6, 14, 31),
  at: DateTime.utc(2026, 11, 6, 14, 30, 1),
);

/// A transcript item of [kind], as the server pages it.
wire.ChatItem itemOfKind(
  wire.ChatItemKind kind, {
  String? text,
  String? messageId,
  String? toolName,
  wire.ToolKind? toolKind,
  String? toolAsCalled,
  String? toolSummary,
  bool? toolSummaryCode,
  List<String>? toolFiles,
  String? artifactTitle,
  String? artifactUrl,
  bool queued = false,
  bool running = false,
  bool? noStep,
  String? waitsOn,
  bool? waitsOnCode,
  String? fromTerminal,
  String? fromName,
  int? fromChatId,
  String? runId,
  int? runAt,
  int? wholeLength,
}) => wire.ChatItem(
  id: 'i-1',
  kind: kind,
  messageId: messageId,
  text: text,
  truncated: false,
  toolName: toolName,
  toolKind: toolKind,
  toolAsCalled: toolAsCalled,
  toolSummary: toolSummary,
  toolSummaryCode: toolSummaryCode,
  toolFiles: toolFiles,
  artifactTitle: artifactTitle,
  artifactUrl: artifactUrl,
  running: running,
  noStep: noStep,
  waitsOn: waitsOn,
  waitsOnCode: waitsOnCode,
  queued: queued,
  fromTerminal: fromTerminal,
  fromName: fromName,
  fromChatId: fromChatId,
  runId: runId,
  runAt: runAt,
  wholeLength: wholeLength,
  at: DateTime.utc(2026, 11, 6, 14, 29),
);
