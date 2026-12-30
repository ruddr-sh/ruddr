import 'package:ruddr_server/src/generated/protocol.dart';

import '../../hc/support/waits.dart';
import '../../transcripts/support/fixtures.dart';
import 'compaction_world.dart'
    show
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexReply,
        codexTurnEnd;
import 'pause_world.dart';
import 'relaunch_fixtures.dart';

/// Claude's Haiku and Opus, at low, high and max; Codex's luna and terra,
/// at low, high and xhigh; Grok's grok-4.7 at low and high; and
/// Antigravity's flash at low and high.
const handoverModels = '''
claude:
  models:
    Haiku: claude-haiku-5-5
    Opus: claude-opus-5-5
  efforts: [low, high, max]
codex:
  models:
    luna: gpt-6-luna
    terra: gpt-6.1-terra
  efforts: [low, high, xhigh]
grok:
  models:
    grok-4.7: grok-4.7
  efforts: [low, high]
antigravity:
  models:
    flash: gemini-4-flash
  efforts: [low, high]
''';

/// [kind]'s agent in a chat of [world], idle after a turn on [session], on
/// a model of [handoverModels] where its launch names one.
Future<AgentView> idleIn(
  PauseWorld world,
  AgentKind kind, {
  required String session,
}) => switch (kind) {
  AgentKind.claude => claudeIn(world, session: session, state: 'idle'),
  AgentKind.codex => codexIn(world, session: session, state: 'idle'),
  AgentKind.grok => grokIn(
    world,
    session: session,
    model: 'grok-4.7',
    state: 'idle',
  ),
  AgentKind.antigravity => antigravityIn(
    world,
    session: session,
    model: 'gemini-4-flash',
    effort: 'high',
    state: 'idle',
  ),
  _ => throw UnsupportedError('no agent of $kind here'),
};

/// The agent chat [chatId] moved to once its launch is in, a terminal
/// other than [left]'s, as its SessionStart hook and hc tell it: on
/// session [session], whose transcript is at [path], empty when it's new,
/// labelled with the time it's in when [labelledNow], as its hook labels
/// it at its start, hc saying [state]. Returns it once the fleet shows
/// that.
Future<AgentView> movedAgentIn(
  PauseWorld world,
  int chatId, {
  required AgentView left,
  required String session,
  required String path,
  String state = 'idle',
  bool labelledNow = false,
}) async {
  await until(
    () => world.agentOf(chatId) != null && world.agentOf(chatId)!.id != left.id,
    what: 'chat $chatId\'s next agent',
  );
  final agent = world.agentOf(chatId)!;
  await world.labelSession(
    agent.id,
    sessionId: session,
    path: path,
    at: labelledNow ? DateTime.now().toUtc() : null,
  );
  await world.status(agent.id, state);
  return agent;
}

/// A new, empty transcript for session [session], in a scratch folder of
/// its own: its path.
Future<String> newTranscript(String session) async {
  final path = '${(await scratchFolder()).path}/$session.jsonl';
  await writeLines(path, []);
  return path;
}

/// [at] as the note of a move names it, in local time: `21:40 on
/// 22 December` (L721; design page 112, `#gets-a`).
String noteClock(DateTime at) {
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  final local = at.toLocal();
  final minute = local.minute.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  return '$hour:$minute on ${local.day} ${months[local.month - 1]}';
}

/// Moves chat [chatId], whose agent is [left], to [kind] as you would:
/// [kind] picked, its model and effort left out, then your [message] sent,
/// and [kind]'s agent in on [session], whose transcript is at [path], once
/// it's typed what it's owed, its turn on it ended with the reply "Done.",
/// [reply] when given, idle. Its session is labelled as its hook labels it
/// at its start, with that time, when [labelledNow]. Returns that agent.
Future<AgentView> moveTo(
  PauseWorld world,
  int chatId, {
  required AgentView left,
  required AgentKind kind,
  required String message,
  required String session,
  required String path,
  String reply = 'Done.',
  bool labelledNow = false,
}) async {
  await world.agents.pickAgent(chatId, NextAgent(agentKind: kind));
  await world.agents.sendToChat(chatId, message);
  final agent = await movedAgentIn(
    world,
    chatId,
    left: left,
    session: session,
    path: path,
    labelledNow: labelledNow,
  );
  await until(
    () => world.typedInto(agent.id).isNotEmpty,
    what: 'its first message',
  );
  final at = DateTime.now().toUtc();
  final id = '$session-${at.microsecondsSinceEpoch}';
  await appendLines(path, switch (kind) {
    AgentKind.claude => [
      claudePrompt(
        'prompt-$id',
        message,
        at,
      ),
      claudeReply(
        'reply-$id',
        reply,
        at,
        tokens: 10,
      ),
      claudeTurnEnd('end-$id', at),
    ],
    AgentKind.codex => [
      codexPrompt(
        'prompt-$id',
        message,
        at,
      ),
      codexReply(
        'reply-$id',
        reply,
        at,
      ),
      codexTurnEnd(at),
    ],
    _ => throw UnsupportedError('no turn lines of $kind here'),
  });
  await world.status(agent.id, 'idle');
  return agent;
}
