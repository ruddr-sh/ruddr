import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../../grok/support/grok_lines.dart';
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
/// returns its agent once its chat's row has read the end of its last turn,
/// one of [lines]' where they end one, whatever each is dated.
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
  final written = [
    claudeReply(
      'reply-$session',
      'Ready.',
      at,
      tokens: 40000,
      model: replyModel,
    ),
    claudeTurnEnd('end-$session', at),
    ...lines,
  ];
  await writeLines(path, written);
  await world.labelSession(agent.id, sessionId: session, path: path);
  await world.status(agent.id, state);
  final ended = _lastEndIn(written);
  await rowRead(
    world.list,
    agent.chatId,
    (row) => row.lastTurnEndedAt == ended,
    what: 'chat ${agent.chatId}\'s row to read its last turn\'s end',
  );
  return agent;
}

/// Launches Codex with [model] and [effort], in [role] when given, in a
/// folder of its own, reporting thread [session], its rollout's one turn
/// that ended [at], five seconds ago when not given, hc saying [state]; returns
/// its agent once its chat's row has read that turn's end. A server whose clock
/// the test holds takes [at] by that clock: the machine's goes on meanwhile.
Future<AgentView> codexIn(
  PauseWorld world, {
  required String session,
  String? model,
  String? effort,
  String? role,
  required String state,
  DateTime? at,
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
  final ended =
      at?.toUtc() ??
      DateTime.now().toUtc().subtract(const Duration(seconds: 5));
  await writeLines(path, [
    codexPrompt('prompt-$session', 'Ready?', ended),
    codexReply('reply-$session', 'Ready.', ended),
    codexTurnEnd(ended),
  ]);
  await world.labelSession(agent.id, sessionId: session, path: path);
  await world.status(agent.id, state);
  await _turnRead(world, agent, ended);
  return agent;
}

/// Launches Grok with [model] and [effort], in [role] when given, in a
/// folder of its own, reporting session [session], its transcript, the
/// one the server writes (GrokMirror), one turn that ended, hc saying
/// [state]; returns its agent once its chat's row has read that turn's
/// end.
Future<AgentView> grokIn(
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
      kind: AgentKind.grok,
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
    grokUser(session, 0, 'Ready?', at),
    grokReply(session, 1, 'Ready.', at),
    grokTurn(session, 1, at, model: model),
  ]);
  await world.labelSession(agent.id, sessionId: session, path: path);
  await world.status(agent.id, state);
  await _turnRead(world, agent, at);
  return agent;
}

/// Launches Antigravity with [model] and [effort], in [role] when given,
/// in a folder of its own, reporting conversation [session], its steps' one
/// turn that ended,
/// whose reply's step names it ran on [model] at [effort], as agy's slug
/// does, hc saying [state]; returns its agent once its chat's row has read
/// that turn's end.
Future<AgentView> antigravityIn(
  PauseWorld world, {
  required String session,
  required String model,
  required String effort,
  String? role,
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
      role: role,
    ),
  );
  await until(() => world.agents.agents.containsKey(agent.id));
  final path = '${(await scratchFolder()).path}/$session.jsonl';
  final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
  await writeLines(path, [
    antigravityStep(0, 'USER_INPUT', at, content: 'Ready?'),
    antigravityStep(
      1,
      'PLANNER_RESPONSE',
      at,
      content: 'Ready.',
      model: '$model-$effort',
    ),
  ]);
  await world.labelSession(agent.id, sessionId: session, path: path);
  await world.status(agent.id, state);
  await _turnRead(world, agent, at.subtract(const Duration(seconds: 1)));
  return agent;
}

/// Antigravity's step [index] of [type], at [at] to the second, as agy
/// writes it: the model's when it names a [model], else yours, its words
/// [content], yours wrapped as agy wraps a request. A model's step that
/// calls no tool ends its turn.
String antigravityStep(
  int index,
  String type,
  DateTime at, {
  required String content,
  String? model,
}) => jsonEncode({
  'step_index': index,
  'source': model == null ? 'USER_EXPLICIT' : 'MODEL',
  'type': type,
  'status': 'DONE',
  'created_at': '${at.toUtc().toIso8601String().split('.').first}Z',
  'model': ?model,
  'content': model == null
      ? '<USER_REQUEST>\n$content\n</USER_REQUEST>'
      : content,
});

/// Antigravity's `ERROR_MESSAGE` step [index], at [at] to the second, in
/// agy's words of its failed try, [error], as its transcript writes one
/// (S359): "You have exhausted your quota on this model." for its spent
/// quota.
String antigravityErrorStep(int index, String error, DateTime at) =>
    jsonEncode({
      'step_index': index,
      'source': 'SYSTEM',
      'type': 'ERROR_MESSAGE',
      'status': 'DONE',
      'error': error,
      'created_at': '${at.toUtc().toIso8601String().split('.').first}Z',
    });

/// When the last of a Claude transcript's [lines] that ends a turn says it
/// ended.
DateTime _lastEndIn(List<String> lines) => [
  for (final line in lines)
    if (jsonDecode(line) case {
      'subtype': 'turn_duration',
      'timestamp': final String at,
    })
      DateTime.parse(at),
].last;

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

/// Gives [agent], at rest in [world], work: your message [words], once the
/// server knows of the launch it has for that agent, which goes ahead of it
/// (S782).
Future<void> workFor(
  PauseWorld world,
  AgentView agent, {
  String words = 'Go on.',
}) async {
  await owesLaunch(world, agent);
  await world.agents.sendToChat(agent.chatId, words);
}

/// Has a line come for [agent], at rest in [world], as a wake's does, once
/// the server knows of the launch it has for that agent: that launch goes,
/// and the line waits with whom it's of, typed again by nobody here (S782).
Future<void> lineFor(PauseWorld world, AgentView agent) async {
  await owesLaunch(world, agent);
  await world.agents.typeFor(
    agent.chatId,
    '<ruddr-watch>\nIt is 17:00.\n</ruddr-watch>',
  );
}

/// Waits until the server knows of a launch it has for [agent], which goes
/// with its next work (S782).
Future<void> owesLaunch(PauseWorld world, AgentView agent) => until(
  () => world.agents.recordOf(agent.chatId)?.launchesFirst ?? false,
  what: 'the launch chat ${agent.chatId} owes',
);

/// Waits until [old]'s agent is back in [world], in a terminal of its own
/// that its chat's row names.
Future<void> backAgain(PauseWorld world, AgentView old) => until(
  () => switch (world.resumedAgentOf(old)) {
    final back? => world.stateOf(old.chatId).hcAddress == back.id,
    null => false,
  },
  what: 'chat ${old.chatId}\'s agent back',
);
