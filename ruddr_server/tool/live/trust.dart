// What a live run records of an agent's own trust dialog, the one Allow?'s
// dialog card answers before its session starts (S226; S246 made it a step
// of the run): its screen as hc reads it, and the keys its program reads
// off that screen for each answer (AgentProgram.dialogAnswer), pressed on
// the live agent and seen to take: Allow's once it rests at its prompt;
// Deny's once it quits, the folder untrusted. Each runs on a scratch core of
// its own (AGENTS.md, hc), in a folder of its own repository, so no folder
// above it trusts it, launched as the server launches a chat on the agent's
// cheapest model. Allow trusts its scratch folder in the owner's
// `~/.claude.json`, as a probe's folder is trusted; the folder goes with its
// core.
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/approvals/pending_approvals.dart';

import 'agents.dart';
import 'probe_core.dart';

/// Records [agent]'s trust dialog into [out], run by [cli], the run's
/// resolved CLI: `screen.json`, the screen hc read, and `allow.json` and
/// `deny.json`, the keys that answered it each way; the folders of the
/// cores it ran on, each holding its home and the folder it ran in, which
/// its screen names: the run's own, wherever its temporary folder is
/// (hidesOf's stand-ins).
Future<List<String>> recordTrust(
  LiveAgent agent,
  String out, {
  required String cli,
  void Function(String line) note = print,
}) async {
  await Directory(out).create(recursive: true);
  final allowed = await _answered(agent, cli, allow: true);
  final denied = await _answered(agent, cli, allow: false);
  for (final (name, json) in [
    ('screen', allowed.screen),
    ('allow', allowed.keys),
    ('deny', denied.keys),
  ]) {
    await File('$out/$name.json').writeAsString('${jsonEncode(json)}\n');
  }
  note('${agent.name}: its trust dialog, answered each way');
  return [allowed.core, denied.core];
}

/// Launches [agent], run by [cli], in a scratch folder it doesn't trust,
/// as the server launches a chat, and answers its trust dialog as [allow]
/// says, by the keys its program reads off its screen once its card would
/// show; that screen, as hc read it, and those keys, once they took: the
/// agent at its prompt for Allow, ended for Deny; and its core's folder.
///
/// Throws [StateError] when its dialog never comes, its screen shows no
/// option for the answer, or the answer doesn't take.
Future<({Map<String, Object?> screen, List<String> keys, String core})>
_answered(LiveAgent agent, String cli, {required bool allow}) async {
  final probe = await ProbeCore.start(cli: cli);
  try {
    final hooks = '${probe.root}/hooks';
    final copied = await Process.run('cp', [
      '-r',
      '${Directory.current.path}/hooks',
      hooks,
    ]);
    if (copied.exitCode != 0) throw StateError('cp: ${copied.stderr}');
    // A repository of its own: no trusted folder above it counts.
    final init = await Process.run('git', ['init', '-q', probe.work]);
    if (init.exitCode != 0) throw StateError('git init: ${init.stderr}');
    final terminal = await probe.run(
      LaunchRecipe.forAgent(
        kind: agent.kind,
        chatId: 1,
        hooksDirectory: hooks,
        model: agent.model,
        effort: 'low',
      ),
    );
    await until(
      () async {
        final status = (await probe.get(terminal))['status'] as Map?;
        return status?['state'] == 'blocked' &&
                status?['kind'] == 'permission' &&
                (await probe.screenText(terminal)).contains('trust')
            ? true
            : null;
      },
      'its trust dialog',
      within: const Duration(minutes: 2),
    );
    // As long as its card waits to show.
    await Future<void>.delayed(defaultDialogAfter);
    final screen = await probe.read(terminal);
    final text = HcScreen.fromJson(screen).text;
    final keys =
        programOf(agent.kind)!.dialogAnswer(allow: allow, screen: text)?.keys ??
        (throw StateError(
          'its trust dialog shows no option for ${allow ? 'Allow' : 'Deny'}:'
          '\n$text',
        ));
    await probe.keys(terminal, keys);
    if (allow) {
      await until(
        () async => switch (await probe.stateOf(terminal)) {
          'idle' || 'done' => true,
          _ when (await probe.get(terminal))['state'] != 'live' =>
            throw StateError(
              'it ended after Allow\'s keys $keys:\n'
              '${await probe.screenText(terminal)}',
            ),
          _ => null,
        },
        'its prompt after Allow\'s keys $keys',
        within: const Duration(minutes: 2),
      );
    } else {
      final ended = await until(
        () async => switch (await probe.get(terminal)) {
          final record when record['state'] != 'live' => record,
          _ => null,
        },
        'its end after Deny\'s keys $keys',
        within: const Duration(minutes: 1),
      );
      if (ended['exit_code'] != 1) {
        throw StateError('it ended with ${ended['exit_code']}, not 1');
      }
    }
    return (screen: screen, keys: keys, core: probe.root);
  } finally {
    await probe.stop();
  }
}
