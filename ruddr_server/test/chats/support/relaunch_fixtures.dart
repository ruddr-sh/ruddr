import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../transcripts/support/fixtures.dart';
import '../../team/support/team_support.dart' show tokenOf;
import 'compaction_world.dart'
    show
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexReply,
        codexTurnEnd;
import 'pause_world.dart';

/// Launches Claude with [model] and [effort], in [role] when given, in a
/// folder of its own, reporting [session], its transcript's [lines] after
/// one turn that ended, its reply by [replyModel], hc saying [state];
/// returns its agent once its chat's row has read that turn's end.
Future<AgentView> claudeIn(
  PauseWorld world, {
  required String session,
  String? model,
  String? effort,
  String? role,
  String replyModel = 'claude-haiku-5-5',
  required String state,
  List<String> lines = const [],
}) async {
  final folder = await Directory.systemTemp.createTemp('work.');
  addTearDown(() => folder.delete(recursive: true));
  final agent = await world.agents.launch(
    LaunchRequest(
      kind: AgentKind.claude,
      cwd: folder.path,
      model: model,
      effort: effort,
      role: role,
    ),
  );
  await until(() => world.agents.agents.containsKey(agent.id));
  final path = '${(await scratchFolder()).path}/$session.jsonl';
  final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
  await writeLines(path, [
    claudeReply(
      'reply-$session',
      'Ready.',
      at,
      tokens: 40000,
      model: replyModel,
    ),
    claudeTurnEnd('end-$session', at),
    ...lines,
  ]);
  await world.labelSession(agent.id, sessionId: session, path: path);
  await world.status(agent.id, state);
  await _turnRead(world, agent, at);
  return agent;
}

/// Launches Codex with [model] and [effort], in [role] when given, in a
/// folder of its own, reporting thread [session], its rollout's one turn
/// that ended, hc saying [state]; returns its agent once its chat's row
/// has read that turn's end.
Future<AgentView> codexIn(
  PauseWorld world, {
  required String session,
  String? model,
  String? effort,
  String? role,
  required String state,
}) async {
  final folder = await Directory.systemTemp.createTemp('work.');
  addTearDown(() => folder.delete(recursive: true));
  final agent = await world.agents.launch(
    LaunchRequest(
      kind: AgentKind.codex,
      cwd: folder.path,
      model: model,
      effort: effort,
      role: role,
    ),
  );
  await until(() => world.agents.agents.containsKey(agent.id));
  final path = '${(await scratchFolder()).path}/$session.jsonl';
  final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
  await writeLines(path, [
    codexPrompt('prompt-$session', 'Ready?', at),
    codexReply('reply-$session', 'Ready.', at),
    codexTurnEnd(at),
  ]);
  await world.labelSession(agent.id, sessionId: session, path: path);
  await world.status(agent.id, state);
  await _turnRead(world, agent, at);
  return agent;
}

/// Launches Cursor with [model] and [effort], in a folder of its own,
/// reporting chat [session], its transcript's one turn that ended, which
/// its stop's hook said ran on [model] at [effort], hc saying [state];
/// returns its agent once its chat's row has read that turn's end.
Future<AgentView> cursorIn(
  PauseWorld world, {
  required String session,
  required String model,
  required String effort,
  required String state,
}) async {
  final folder = await Directory.systemTemp.createTemp('work.');
  addTearDown(() => folder.delete(recursive: true));
  final agent = await world.agents.launch(
    LaunchRequest(
      kind: AgentKind.cursor,
      cwd: folder.path,
      model: model,
      effort: effort,
    ),
  );
  await until(() => world.agents.agents.containsKey(agent.id));
  final path = '${(await scratchFolder()).path}/$session.jsonl';
  final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
  final time = at.toIso8601String();
  await writeLines(path, [
    jsonEncode({
      'type': 'userText',
      'id': 'prompt-$session',
      'at': time,
      'text': 'Ready?',
    }),
    jsonEncode({
      'type': 'assistantText',
      'id': 'reply-$session',
      'at': time,
      'text': 'Ready.',
    }),
    jsonEncode({
      'type': 'runsOn',
      'id': 'runsOn:g-$session',
      'model': '$model-$effort',
    }),
    jsonEncode({'type': 'turnEnded', 'id': 'end-$session', 'at': time}),
  ]);
  await world.labelSession(agent.id, sessionId: session, path: path);
  await world.status(agent.id, state);
  await _turnRead(world, agent, at);
  return agent;
}

/// Launches Antigravity with [model] and [effort], in a folder of its
/// own, reporting conversation [session], its steps' one turn that ended,
/// whose reply's step names it ran on [model] at [effort], as agy's slug
/// does, hc saying [state]; returns its agent once its chat's row has read
/// that turn's end.
Future<AgentView> antigravityIn(
  PauseWorld world, {
  required String session,
  required String model,
  required String effort,
  required String state,
}) async {
  final folder = await Directory.systemTemp.createTemp('work.');
  addTearDown(() => folder.delete(recursive: true));
  final agent = await world.agents.launch(
    LaunchRequest(
      kind: AgentKind.antigravity,
      cwd: folder.path,
      model: model,
      effort: effort,
    ),
  );
  await until(() => world.agents.agents.containsKey(agent.id));
  final path = '${(await scratchFolder()).path}/$session.jsonl';
  final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
  final time = '${at.toIso8601String().split('.').first}Z';
  await writeLines(path, [
    jsonEncode({
      'step_index': 0,
      'source': 'USER_EXPLICIT',
      'type': 'USER_INPUT',
      'status': 'DONE',
      'created_at': time,
      'content': '<USER_REQUEST>\nReady?\n</USER_REQUEST>',
    }),
    jsonEncode({
      'step_index': 1,
      'source': 'MODEL',
      'type': 'PLANNER_RESPONSE',
      'status': 'DONE',
      'created_at': time,
      'model': '$model-$effort',
      'content': 'Ready.',
    }),
  ]);
  await world.labelSession(agent.id, sessionId: session, path: path);
  await world.status(agent.id, state);
  await _turnRead(world, agent, at.subtract(const Duration(seconds: 1)));
  return agent;
}

/// Waits until [agent]'s chat's row has read its transcript's turn that
/// ended at [at], or a later one.
Future<void> _turnRead(PauseWorld world, AgentView agent, DateTime at) =>
    rowRead(
      world.list,
      agent.chatId,
      (row) => !(row.lastTurnEndedAt?.isBefore(at) ?? true),
      what: 'chat ${agent.chatId}\'s row to read its turn\'s end',
    );

/// The transcript [agent]'s terminal is labelled with.
String transcriptOf(PauseWorld world, AgentView agent) =>
    world.agents.gateway.terminals[agent.id]!.labels['ruddr.transcript']!;

/// Makes [agent] look launched under launch [version] (SPEC §8.6): its
/// terminal labelled with it.
void asLaunchedUnder(PauseWorld world, AgentView agent, int version) {
  final record = world.terminals.records[agent.id]!;
  record['labels'] = {
    ...(record['labels'] as Map).cast<String, String>(),
    'ruddr.launch': '$version',
  };
}

/// Makes [agent] look launched before the launch's version and, unless
/// [token], before the token (SPEC §8.6): its terminal without the
/// version label, its chat without the token's hash, and without its
/// launch kept, as rows from then are.
Future<void> asLaunchedBefore(
  TestSessionBuilder builder,
  PauseWorld world,
  AgentView agent, {
  bool token = false,
}) async {
  final record = world.terminals.records[agent.id]!;
  record['labels'] = {
    ...(record['labels'] as Map).cast<String, String>(),
  }..remove('ruddr.launch');
  final chat = (await Chat.db.findById(builder.build(), agent.chatId))!;
  await Chat.db.updateRow(
    builder.build(),
    chat.copyWith(
      tokenHash: token ? chat.tokenHash : null,
      launchKept: false,
      model: null,
      effort: null,
    ),
    columns: (t) => [t.tokenHash, t.launchKept, t.model, t.effort],
  );
}

/// Starts [coordinator]'s member in [role] in its folder, named [name]
/// when given, else after its role, its [task] typed in and in its
/// transcript, its turn ended, reporting [session], idle (mechanics only).
/// Returns its agent.
Future<AgentView> memberIn(
  PauseWorld world,
  AgentView coordinator, {
  required String role,
  required String task,
  required String session,
  String? name,
}) async {
  final named = await world.team.start(
    tokenOf(world.core, coordinator.chatId),
    role: role,
    task: task,
    name: name,
  );
  final chat = world.agents.chats.values.singleWhere(
    (chat) =>
        chat.coordinatorChatId == coordinator.chatId &&
        chat.memberName == named,
  );
  await until(() => world.agentOf(chat.id!) != null);
  final member = world.agentOf(chat.id!)!;
  await world.status(member.id, 'idle');
  await until(() => world.agents.waitingCount(chat.id!) == 0);
  final path = '${(await scratchFolder()).path}/$session.jsonl';
  await writeLines(path, []);
  await world.labelSession(member.id, sessionId: session, path: path);
  final at = DateTime.now().toUtc();
  await appendLines(path, [
    claudePrompt('task-$session', task, at),
    claudeReply('reply-$session', 'Done.', at, tokens: 40000),
    claudeTurnEnd('end-$session', at),
  ]);
  await rowRead(world.list, chat.id!, (row) => row.lastTurnEndedAt == at);
  await until(() => world.agents.heldOf(chat.id!).isEmpty);
  return member;
}
