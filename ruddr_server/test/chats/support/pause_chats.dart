import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_rows.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../support/agent_state.dart';
import '../../team/support/team_support.dart' show tokenOf;
import '../../transcripts/support/fixtures.dart';
import 'compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeInterrupt,
        claudePrompt,
        claudeReply,
        claudeTaskStarted,
        claudeTurnEnd;
import 'pause_world.dart';

/// Whether [record] still owes a pause's or a resume's step: a pause
/// under way, or a move whose terminal isn't in yet (S168: what S161's
/// `Chat.pauseMarkOwed` told, the record holding it now).
bool owesStep(m.AgentRecord? record) =>
    record != null &&
    (record.openPause != null ||
        (record.openMove != null &&
            record.openMove!.step != m.MoveStep.joining));

/// Whether [chat]'s record, as stored, still owes such a step
/// ([owesStep]).
bool owesStepOnDisk(Chat chat) => owesStep(AgentRows.storedOf(chat));

/// Launches Claude in [world] reporting [session], at a transcript of one
/// turn at 40000 tokens that ended 5 seconds ago, idle; with [leftRunning],
/// it ended just now, that command left running in the background, which is
/// work that a pause ends (S783). Returns its agent and its transcript's
/// path.
Future<(AgentView, String)> idleChat(
  PauseWorld world,
  String session, {
  String? leftRunning,
}) async {
  final agent = await world.launch();
  final now = DateTime.now().toUtc();
  // A command is its process's own, so it starts after it did (S239).
  final at = leftRunning == null
      ? now.subtract(const Duration(seconds: 5))
      : now;
  final path = '${(await scratchFolder()).path}/$session.jsonl';
  await writeLines(path, [
    claudeReply('reply', 'Ready.', at, tokens: 40000),
    ..._leaves(leftRunning, at),
    claudeTurnEnd('end', at),
  ]);
  await world.labelSession(agent.id, sessionId: session, path: path);
  await rowRead(world.list, agent.chatId, (row) => row.lastTurnEndedAt == at);
  await world.status(agent.id, 'idle');
  if (leftRunning != null) await _untilLeftRunning(world, agent.chatId);
  return (agent, path);
}

/// The lines of [command] started in the background at [at], none for null.
List<String> _leaves(String? command, DateTime at, {String id = 'left'}) => [
  if (command != null) ...[
    claudeBackgroundCall(id, command, at),
    claudeTaskStarted(id, at),
  ],
];

/// Waits until chat [chatId]'s record in [world] holds the command its agent
/// left running, its turn over.
Future<void> _untilLeftRunning(PauseWorld world, int chatId) =>
    world.agents.until(
      chatId,
      (record) => switch (record.liveTerminal) {
        final terminal? => terminal.leftRunning && !terminal.inTurn,
        null => false,
      },
      timeout: hangAfter,
    );

/// Has [agent] of [world], back in its new terminal, take the line that
/// tells it what its pause ended into a turn, at [path], and leave
/// [leftRunning] running again as that turn ends.
Future<void> goesOnLeaving(
  PauseWorld world,
  AgentView agent,
  String path, {
  required String leftRunning,
}) async {
  await until(
    () => world.typedInto(agent.id).isNotEmpty,
    what: 'the line of what its pause ended',
  );
  await world.status(agent.id, 'working');
  final at = DateTime.now().toUtc();
  final id = '${at.microsecondsSinceEpoch}';
  await appendLines(path, [
    claudePrompt('told-$id', world.typedInto(agent.id).last, at),
    ..._leaves(leftRunning, at, id: 'again-$id'),
    claudeTurnEnd('end-$id', at),
  ]);
  await world.status(agent.id, 'idle');
  await _untilLeftRunning(world, agent.chatId);
}

/// Types [text] into [agent] in [world], as the server does, and has
/// Claude take it into a turn, as it does once idle: its line goes into
/// its transcript at [path] first (S207), and hc says it works.
Future<void> typedTurn(
  PauseWorld world,
  AgentView agent,
  String path,
  String text,
) async {
  await world.agents.sendToChat(agent.chatId, text);
  final at = DateTime.now().toUtc();
  await appendLines(path, [
    claudePrompt('prompt-${at.microsecondsSinceEpoch}', text, at),
  ]);
  await world.status(agent.id, 'working');
}

/// Has Claude in [world] stop its turn at the key, as it does: its
/// transcript at [path] records the interrupt, with no turn end after it,
/// and hc says it is idle.
void stopsAtTheKey(PauseWorld world, String path) {
  world.terminals.onInterrupt = (address) {
    final at = DateTime.now().toUtc();
    unawaited(
      appendLines(path, [
        claudeInterrupt('interrupt-${at.microsecondsSinceEpoch}', at),
      ]),
    );
    world.terminals.status(address, 'idle');
  };
}

/// Gives [agent] in [world] a transcript at [session] that records [task]
/// if given, then a turn that ended now, and waits for its row to tell it.
/// With [later], a transcript after the one its tail reads, which the tail
/// reads from its end, some time after its label ([PauseWorld.untilTailReads]):
/// its turn is written once the tail reads it. With [leftRunning], it leaves
/// that command running in the background, which is work that a pause ends
/// (S783).
Future<void> turnEnded(
  PauseWorld world,
  AgentView agent,
  String session, {
  String? task,
  bool later = false,
  String? leftRunning,
}) async {
  final path = '${(await scratchFolder()).path}/$session.jsonl';
  await writeLines(path, []);
  await world.labelSession(agent.id, sessionId: session, path: path);
  if (later) await world.untilTailReads(agent.chatId, path);
  final at = DateTime.now().toUtc();
  await appendLines(path, [
    if (task != null) claudePrompt('task', task, at),
    claudeReply('reply', 'Done.', at, tokens: 40000),
    ..._leaves(leftRunning, at),
    claudeTurnEnd('end', at),
  ]);
  await rowRead(world.list, agent.chatId, (row) => row.lastTurnEndedAt == at);
  if (leftRunning != null) await _untilLeftRunning(world, agent.chatId);
}

/// A coordinator in [world] reporting `[prefix]-c` and its Claude member
/// `implementer` reporting `[prefix]-m`, both idle, their turns ended, the
/// member's task typed in. The coordinator reports no session when
/// [coordinatorSession] is false. With [leftRunning], each left that command
/// running in the background (S783).
Future<(AgentView, AgentView)> teamOf(
  PauseWorld world,
  String prefix, {
  bool coordinatorSession = true,
  String? leftRunning,
}) async {
  final coordinator = await world.launch();
  await world.status(coordinator.id, 'idle');
  if (coordinatorSession) {
    await turnEnded(
      world,
      coordinator,
      '$prefix-c',
      leftRunning: leftRunning,
    );
  }
  final name = await world.team.start(
    tokenOf(world.core, coordinator.chatId),
    role: 'implementer',
    task: 'Fix the parser',
  );
  final chat = world.agents.chats.values.singleWhere(
    (chat) =>
        chat.coordinatorChatId == coordinator.chatId && chat.memberName == name,
  );
  await until(() => world.agentOf(chat.id!) != null);
  final member = world.agentOf(chat.id!)!;
  await world.status(member.id, 'idle');
  await until(() => world.agents.waitingCount(chat.id!) == 0);
  await turnEnded(
    world,
    member,
    '$prefix-m',
    task: 'Fix the parser',
    leftRunning: leftRunning,
  );
  // Its task went in: its transcript holds it.
  await until(() => world.agents.heldOf(chat.id!).isEmpty);
  return (coordinator, member);
}

/// Starts [coordinator]'s Claude member named [name] in [world], as
/// [idleMember] does, then pauses it (SPEC §21). Returns its chat, paused.
Future<Chat> pausedMember(
  PauseWorld world,
  AgentView coordinator,
  String name,
  String session,
) async {
  final chatId = (await idleMember(world, coordinator, name, session)).id!;
  await world.pauses.pause(chatId);
  return world.chatOf(chatId);
}

/// Starts [coordinator]'s Claude member named [name] in [world], in the
/// implementer's role, its task "Review the change" typed in and in its
/// transcript, its turn ended, reporting [session], idle; with [leftRunning],
/// that command left running in the background (S783). Returns its chat.
Future<Chat> idleMember(
  PauseWorld world,
  AgentView coordinator,
  String name,
  String session, {
  String? leftRunning,
}) async {
  final named = await world.team.start(
    tokenOf(world.core, coordinator.chatId),
    role: 'implementer',
    name: name,
    task: 'Review the change',
  );
  final member = world.agents.chats.values.singleWhere(
    (chat) =>
        chat.coordinatorChatId == coordinator.chatId &&
        chat.memberName == named,
  );
  final chatId = member.id!;
  await until(() => world.agentOf(chatId) != null);
  final agent = world.agentOf(chatId)!;
  await world.status(agent.id, 'idle');
  await until(() => world.agents.waitingCount(chatId) == 0);
  final path = '${(await scratchFolder()).path}/$session.jsonl';
  await writeLines(path, []);
  await world.labelSession(agent.id, sessionId: session, path: path);
  final ended = DateTime.now().toUtc();
  await appendLines(path, [
    claudePrompt('task', 'Review the change', ended),
    claudeReply('reviewed', 'Reviewed.', ended, tokens: 40000),
    ..._leaves(leftRunning, ended),
    claudeTurnEnd('reviewed-end', ended),
  ]);
  await rowRead(world.list, chatId, (row) => row.lastTurnEndedAt == ended);
  // Its task went in: its transcript holds it.
  await until(() => world.agents.heldOf(chatId).isEmpty);
  if (leftRunning != null) await _untilLeftRunning(world, chatId);
  return world.chatOf(chatId);
}

/// Takes the chats of the scenarios before away, as a deletion does, so
/// that Pause all, which stands while it holds any and holds each one that
/// would come back by itself (S696), meets this scenario's alone. Call it
/// before the scenario's server starts, and before it makes a chat.
Future<void> noEarlierChats(TestSessionBuilder builder) async {
  final session = builder.build();
  final at = DateTime.now().toUtc();
  await Chat.db.update(session, [
    for (final chat in await Chat.db.find(
      session,
      where: (t) => t.deletedAt.equals(null),
    ))
      chat.copyWith(deletedAt: at),
  ]);
}

/// Lets go of each chat the scenarios before left held by Pause all
/// (S161, rule B), so that none is: the hold, and a restart's recovery,
/// read every chat's record. Its record is written by hand, as its columns
/// were (S170). Call it before the scenario's server starts.
Future<void> holdNoChat(TestSessionBuilder builder) async {
  final session = builder.build();
  for (final chat in await Chat.db.find(
    session,
    where: (t) => t.agentRecord.notEquals(null),
  )) {
    final state = chat.agentState;
    if (!state.inPauseAll) continue;
    await Chat.db.updateRow(
      session,
      withState(chat, state.copyWith(inPauseAll: false)),
      columns: (t) => [t.agentRecord],
    );
  }
}
