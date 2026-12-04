// What a live run records of an agent's models (L274; other-agents.md,
// *Models from the agent*, Contract tests): its models list, asked as the
// server asks it (ModelReads), run by the run's CLI through the recorder,
// into `<out>/models.jsonl`. Claude's and Codex's talk runs as their
// account's read runs, in a clean environment with the run's exports;
// Antigravity's in a home of the run's, logged in as the owner's, whose
// update it checked just now (LiveAgent.talkHome). An agent whose list
// isn't read (AgentProgram.models) records none.
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';

import 'accounts.dart' show clean;
import 'agents.dart';

/// Records [agent]'s models list into [out]'s `models.jsonl`, run by
/// [cli], with [exports] where its talk runs in a clean environment.
///
/// Records nothing for an agent whose list isn't read.
///
/// Throws [StateError] when it lists no model.
Future<void> recordModels(
  LiveAgent agent,
  String out, {
  required String cli,
  Map<String, String> exports = const {},
  void Function(String line) note = print,
}) async {
  if (programOf(agent.kind)?.models == null) {
    note('${agent.name}: no models list of its own is read');
    return;
  }
  await Directory(out).create(recursive: true);
  final owner = Platform.environment['HOME']!;
  final List<String> through;
  if (agent.talkHome case final talkHome?) {
    // Its login under a home of the run's, where alone it finds it.
    final home = '$out/models-home';
    await talkHome(home, owner);
    through = ['env', 'HOME=$home'];
  } else {
    through = clean(exports);
  }
  final reads = ModelReads(
    programs: {
      agent.kind: [
        ...through,
        Platform.resolvedExecutable,
        '${Directory.current.path}/tool/live/record_process.dart',
        '$out/models.jsonl',
        cli,
      ],
    },
    wait: const Duration(minutes: 1),
    log: note,
  );
  try {
    final models = await reads.read(agent.kind);
    if (models == null || models.isEmpty) {
      throw StateError('${agent.name} listed no model');
    }
    note('${agent.name}: its models list, ${models.length} models');
  } finally {
    await reads.close();
  }
}
