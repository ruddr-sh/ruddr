import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_versions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart'
    show TailTurnFinished;
import 'package:test/test.dart';

import '../../hc/support/fake_core.dart';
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
import 'installed_programs.dart';
import 'pause_world.dart';
import 'relaunch_fixtures.dart' show transcriptOf;

/// The versions installed as [programs] prints them (S147), read once,
/// closed after the test or group that read them.
Future<AgentVersions> versionsOf(InstalledPrograms programs) async {
  final versions = AgentVersions(run: programs.run);
  addTearDown(versions.close);
  await versions.read();
  return versions;
}

/// Ends a turn of [agent] now, as its agent does: hc says working, its
/// transcript writes your [words], its reply by [replyModel] and its end,
/// its row reads that end, then hc says [state]: waits for the fleet to
/// show it, or for its terminal to be stopped, as a move may stop it at
/// once. Returns when the turn ended.
Future<DateTime> turnEnds(
  PauseWorld world,
  AgentView agent, {
  required String replyModel,
  String words = 'Go on.',
  String state = 'idle',
}) => _turnEndsWith(
  world,
  agent,
  (id, at) => [
    claudePrompt('$id-ask', words, at),
    claudeReply('$id-reply', 'Done.', at, tokens: 41000, model: replyModel),
    claudeTurnEnd('$id-end', at),
  ],
  state: state,
);

/// Ends a turn of Codex's [agent] now, as [turnEnds] ends Claude's: its
/// rollout writes your [words], its reply and its end (S436).
Future<DateTime> codexTurnEnds(
  PauseWorld world,
  AgentView agent, {
  String words = 'Go on.',
  String state = 'idle',
}) => _turnEndsWith(
  world,
  agent,
  (id, at) => [
    codexPrompt('$id-ask', words, at),
    codexReply('$id-reply', 'Done.', at),
    codexTurnEnd(at),
  ],
  state: state,
);

/// Ends a turn of [agent] now, its transcript writing the [lines] made
/// from an id and the turn's time, as [turnEnds] says.
Future<DateTime> _turnEndsWith(
  PauseWorld world,
  AgentView agent,
  List<String> Function(String id, DateTime at) lines, {
  required String state,
}) async {
  await world.status(agent.id, 'working');
  final at = DateTime.now().toUtc();
  final id = '${agent.id}-${at.microsecondsSinceEpoch}';
  await appendLines(transcriptOf(world, agent), lines(id, at));
  await rowRead(
    world.list,
    agent.chatId,
    (row) => row.lastTurnEndedAt == at,
    what: 'chat ${agent.chatId}\'s row to read its turn\'s end',
  );
  // One that pauses may be stopped by its turn's end already (S685).
  if (!stopped(world, agent.id)) world.terminals.status(agent.id, state);
  await until(
    () =>
        world.agents.agents[agent.id]?.status?.state.name == state ||
        stopped(world, agent.id),
    what: 'the fleet to show ${agent.id} $state',
  );
  return at;
}

/// Whether hc was asked to stop [agentId]'s terminal, as a move's relaunch
/// stops it.
bool stopped(PauseWorld world, String agentId) =>
    world.callsTo(agentId).contains('terminal.kill');

/// Leaves hc's answer to the next terminal it runs unsent, as when its
/// connection drops as it runs one (S147): hc goes down, and runs it all
/// the same. Returns how to answer again from then on.
void Function() runAnswerLost(PauseWorld world) {
  final answer = world.core.onCall;
  world.core.onCall = (method, params) async {
    if (method != 'terminal.run') return answer(method, params);
    await world.core.down();
    await Future<Object?>.value(answer(method, params));
    return FakeHcCore.noReply;
  };
  return () => world.core.onCall = answer;
}

/// Holds hc's answer to the next terminal it runs, as a slow hc does
/// (S147): hc runs it at once, and answers once [release] is called.
/// [ran] is done once it ran.
({Future<void> ran, void Function() release}) runAnswerHeld(
  PauseWorld world,
) {
  final answer = world.core.onCall;
  final ran = Completer<void>();
  final released = Completer<void>();
  world.core.onCall = (method, params) async {
    final result = await Future<Object?>.value(answer(method, params));
    if (method == 'terminal.run' && !ran.isCompleted) {
      ran.complete();
      await released.future;
    }
    return result;
  };
  addTearDown(() {
    if (!released.isCompleted) released.complete();
  });
  return (ran: ran.future, release: released.complete);
}

/// Waits for [agent]'s record to hold its move's launch lost, as hc's lost
/// answer leaves it: its terminal joins once hc reports it.
Future<void> launchLost(PauseWorld world, AgentView agent) => until(
  () => switch (world.agents.recordOf(agent.chatId)?.stand) {
    m.Moving(:final lost) => lost,
    _ => false,
  },
  what: 'the move\'s launch lost',
);

/// [agent]'s latest move onto a newer version, as its record keeps it.
m.VersionRec? versionMoveOf(PauseWorld world, AgentView agent) =>
    world.agents.recordOf(agent.chatId)?.versionMoves.lastOrNull;

/// Brings hc back, its snapshot holding every terminal it keeps as it
/// keeps it.
Future<void> hcBack(PauseWorld world) => world.core.restart(
  seq: 0,
  terminals: world.terminals.records.values.toList(),
);

/// Writes a turn of [agent]'s chat into [path], its transcript, whose lines
/// are dated [at] and name [version], as a resumed session's earlier lines
/// or its new terminal's own do (S147). Returns once its tail read the
/// turn's end, and its record took what the tail told.
Future<void> turnNaming(
  PauseWorld world,
  AgentView agent,
  String path, {
  required String version,
  required DateTime at,
}) async {
  final read = Completer<void>();
  final told = world.list.tailEvents.listen((it) {
    if (it.chatId == agent.chatId &&
        it.event is TailTurnFinished &&
        !read.isCompleted) {
      read.complete();
    }
  });
  try {
    final id = 'named-${at.microsecondsSinceEpoch}';
    await appendLines(path, [
      claudePrompt('$id-ask', 'Go on.', at),
      claudeReply('$id-reply', 'Done.', at, tokens: 41000),
      claudeTurnEndOn('$id-end', at, version),
    ]);
    await read.future.timeout(hangAfter);
  } finally {
    await told.cancel();
  }
  await world.agents.versionLinesWritten(agent.chatId);
}
