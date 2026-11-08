import 'package:ruddr_server/src/generated/protocol.dart';

import '../../hc/support/waits.dart';
import '../../team/support/team_support.dart' show tokenOf;
import '../../transcripts/support/fixtures.dart';
import 'compaction_world.dart' show claudePrompt, claudeReply, claudeTurnEnd;
import 'pause_world.dart';

/// Launches Claude in [world] reporting [session], at a transcript of one
/// turn at 40000 tokens that ended 5 seconds ago, idle. Returns its agent
/// and its transcript's path.
Future<(AgentView, String)> idleChat(PauseWorld world, String session) async {
  final agent = await world.launch();
  final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
  final path = '${(await scratchFolder()).path}/$session.jsonl';
  await writeLines(path, [
    claudeReply('reply', 'Ready.', at, tokens: 40000),
    claudeTurnEnd('end', at),
  ]);
  await world.labelSession(agent.id, sessionId: session, path: path);
  await until(() => world.list.rowOf(agent.chatId)?.lastTurnEndedAt == at);
  await world.status(agent.id, 'idle');
  return (agent, path);
}

/// Starts [coordinator]'s Claude member named [name] in [world], in the
/// implementer's role, its task "Review the change" typed in and in its
/// transcript, its turn ended, reporting [session]; then pauses it (SPEC
/// §21). Returns its chat, paused.
Future<Chat> pausedMember(
  PauseWorld world,
  AgentView coordinator,
  String name,
  String session,
) async {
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
    claudeTurnEnd('reviewed-end', ended),
  ]);
  await until(() => world.list.rowOf(chatId)?.lastTurnEndedAt == ended);
  // Its task went in: its transcript holds it.
  await until(() => world.agents.heldOf(chatId).isEmpty);
  await world.pauses.pause(chatId);
  return world.chatOf(chatId);
}
