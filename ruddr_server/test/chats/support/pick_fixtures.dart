import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentMachine;
import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

import '../../agents/support/fleet_shows.dart';
import '../../hc/support/waits.dart';
import '../../transcripts/support/fixtures.dart';
import 'pause_world.dart';

/// How long a pick waits in these tests: for its compaction's proof, the
/// one limit of every compaction (compaction-path/p2 A), and for its agent
/// to name what it runs on after each command.
const picking = (
  compactionLimit: Duration(milliseconds: 300),
  takeWithin: Duration(milliseconds: 300),
);

/// The waits of a pick whose compaction is proven and whose commands are
/// taken: none runs out, however slow the machine, so the pick goes on by
/// what its agent does alone (S695).
const unhurried = (
  compactionLimit: AgentMachine.notSeenWithin,
  takeWithin: Duration(minutes: 10),
);

/// The server's lists, [text], in a scratch file of their own, beside what
/// [reads] read of the agents' own lists, when given.
Future<ModelLists> listing(String text, {ModelReads? reads}) async {
  final path = '${(await scratchFolder()).path}/models.yaml';
  await File(path).writeAsString(text);
  return ModelLists(path: path, reads: reads);
}

/// When a line of Claude's status line comes, as its label tells it beside what
/// it runs on (S989).
String _now() => DateTime.now().toUtc().toIso8601String();

/// Labels [agent]'s terminal as Claude's status line does, with what it
/// runs on, [model] at [effort], and when, and waits for its row to say it.
Future<void> statusLine(
  PauseWorld world,
  AgentView agent, {
  required String model,
  required String effort,
}) async {
  world.terminals.label(agent.id, {
    'ruddr.model': model,
    'ruddr.effort': effort,
    'ruddr.model-at': _now(),
  });
  await until(() => world.chatOf(agent.chatId).model == model);
}

/// The work of [agent]'s compaction once the server typed `/compact` and
/// its row says it compacts: hc tells it working, then idle, as Claude's
/// and Codex's do (mechanics only).
Future<void> compacting(PauseWorld world, AgentView agent) async {
  await until(
    () => world.list.rowOf(agent.chatId)?.compactingSince != null,
  );
  await statusShown(world.agents, world.terminals, agent.id, 'working');
  world.terminals.status(agent.id, 'idle');
}

/// [lines] as (kind, model, effort).
List<(ChatItemKind, String?, String?)> said(List<ChatItem> lines) => [
  for (final line in lines)
    (line.kind, line.runsOn?.model, line.runsOn?.effort),
];

/// Has [agent]'s Claude answer what a pick types, as Claude does: its
/// compaction on `/compact`, and on its status line what `/model` and
/// `/effort` set, a model of [takingNoEffort] with no effort, its label
/// gone, as the line names one that takes none (S324) (mechanics only).
void takesPicks(
  PauseWorld world,
  AgentView agent, {
  Set<String> takingNoEffort = const {},
}) {
  world.terminals.answeringSend = (terminal, text) {
    if (text == '/compact') unawaited(compacting(world, agent));
    if (text.startsWith('/model ')) {
      final model = text.substring('/model '.length);
      world.terminals.label(terminal, {
        'ruddr.model': model,
        'ruddr.model-at': _now(),
        if (takingNoEffort.contains(model)) 'ruddr.effort': '',
      });
    }
    if (text.startsWith('/effort ')) {
      world.terminals.label(terminal, {
        'ruddr.effort': text.substring('/effort '.length),
        'ruddr.model-at': _now(),
      });
    }
  };
}
