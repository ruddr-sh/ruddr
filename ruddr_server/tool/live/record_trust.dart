// Records Claude's own trust dialog, the one Allow?'s dialog card answers
// before its session starts (S226), into Claude's kit: its screen as hc
// reads it, `screens/trust.json`, and the keys its program reads off that
// screen for each answer (AgentProgram.dialogAnswer), pressed on a live
// Claude and seen to take: Allow's, `keys/trust_allow.json`, once Claude
// rests at its prompt; Deny's, `keys/trust_deny.json`, once it quits,
// the folder untrusted. Each runs on a scratch core of its own (AGENTS.md,
// hc), in a folder of its own repository, so no folder above it trusts
// it, launched as the server launches a chat on Haiku; each sanitized as
// the live run sanitizes every recording (contract_live.dart, hidesOf),
// each core's home read as the stand-in's, stamped by the installed CLI's
// version and its SHA-256.
//
// Allow trusts its scratch folder in the owner's `~/.claude.json`, as a
// probe's folder is trusted; the folder goes with its core.
//
//   dart run tool/live/record_trust.dart
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/approvals/pending_approvals.dart';
import 'package:ruddr_server/src/claude/claude_program.dart';

import '../../test/contract/support/kit.dart';
import '../contract_live.dart' show hidesOf, homeStandIn;
import '../sanitize_recording.dart' as recording;
import 'agents.dart';
import 'into_kit.dart';
import 'probe_core.dart';

Future<void> main() async {
  final kit = Kit.named('claude');
  final home = Platform.environment['HOME']!;
  final cli =
      Kit.resolve(kit.program, home: home) ??
      (throw StateError('no ${kit.program} to record'));
  final installed =
      kit.installed(cli: cli, home: home) ??
      (throw StateError('$cli names no version'));
  final scratch = await Directory.systemTemp.createTemp('ruddr-live-trust.');
  try {
    final allowed = await _answered(cli, allow: true);
    final denied = await _answered(cli, allow: false);
    final hides = hidesOf(home, scratch.path, {
      allowed.home: homeStandIn,
      denied.home: homeStandIn,
    });
    String hidden(Object? json) =>
        '${recording.hidden(jsonEncode(json), hides)}\n';
    for (final (path, json) in [
      ('screens/trust.json', allowed.screen),
      ('keys/trust_allow.json', allowed.keys),
      ('keys/trust_deny.json', denied.keys),
    ]) {
      await intoKitAlone(kit, path, hidden(json), installed: installed);
      stdout.writeln('$path recorded by Claude $installed');
    }
  } finally {
    await scratch.delete(recursive: true);
  }
}

/// Launches Claude, run by [cli], in a scratch folder it doesn't trust,
/// as the server launches a chat, and answers its trust dialog as [allow]
/// says, by the keys its program reads off its screen once its card would
/// show; that screen, as hc read it, and those keys, once they took:
/// Claude at its prompt for Allow, ended for Deny; and its core's home.
///
/// Throws [StateError] when its dialog never comes, its screen shows no
/// option for the answer, or the answer doesn't take.
Future<({Map<String, Object?> screen, List<String> keys, String home})>
_answered(String cli, {required bool allow}) async {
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
        kind: LiveAgent.claude.kind,
        chatId: 1,
        hooksDirectory: hooks,
        model: LiveAgent.claude.model,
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
        const ClaudeProgram().dialogAnswer(allow: allow, screen: text)?.keys ??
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
    return (screen: screen, keys: keys, home: probe.core.home);
  } finally {
    await probe.stop();
  }
}
