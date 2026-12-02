import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../cursor/support/hook_run.dart' show macSystem;

/// One call of `ruddr` the hook made: its arguments, what it piped in, and
/// the token it carried.
typedef RuddrCall = ({List<String> args, String input, String? token});

/// What one run of the hook did: its exit code, what it printed and wrote
/// to stderr, and its calls of `ruddr`, each as the fake CLI kept it.
typedef AskHookRun = ({
  int exitCode,
  String stdout,
  String stderr,
  List<RuddrCall> calls,
});

/// Claude's PreToolUse hooks as its settings run them: AskUserQuestion's
/// (S66) and Artifact's (L227), the real `claude-settings.json`,
/// `on-ask.sh`, `on-artifact.sh`, the `json.sh` they read with and the
/// `cli.sh` that finds the CLI, copied into a hooks folder of its own, in
/// a scratch root removed after the test or group, which stands as Ruddr's
/// data folder, with a `ruddr` on PATH, a Mac's PATH, with neither GNU's
/// `date` nor jq (S268). No real agent is contacted.
final class AskHook {
  AskHook._(this.root, this.hooks);

  /// The scratch root, which holds `bin/ruddr`.
  final String root;

  /// The hooks folder, as a launch names it in `RUDDR_HOOKS`.
  final String hooks;

  /// With a fake `ruddr` that keeps each call and prints [answer], exiting
  /// [exitCode], as the agents' CLI prints the hook's answer or its
  /// refusal.
  static Future<AskHook> withFakeCli({
    required String answer,
    int exitCode = 0,
  }) async {
    final hook = await _create();
    await hook._writeCli('''#!/usr/bin/python3
import json
import os
import sys

with open(${jsonEncode('${hook.root}/calls')}, 'a') as log:
    log.write(json.dumps({
        'args': sys.argv[1:],
        'input': sys.stdin.read(),
        'token': os.environ.get('RUDDR_TOKEN'),
    }) + '\\n')
print(${jsonEncode(answer)})
sys.exit($exitCode)
''');
    return hook;
  }

  /// With no `ruddr` on PATH, for a hook that calls none, as the Artifact
  /// hook (L227).
  static Future<AskHook> withNoCli() => _create();

  /// With `ruddr` running [command] and its arguments, as the agents' CLI
  /// on PATH does.
  static Future<AskHook> withCli(List<String> command) async {
    final hook = await _create();
    String quoted(String word) => "'${word.replaceAll("'", r"'\''")}'";
    await hook._writeCli(
      '#!/bin/sh\nexec ${command.map(quoted).join(' ')} "\$@"\n',
    );
    return hook;
  }

  static Future<AskHook> _create() async {
    final root = await Directory.systemTemp.createTemp('ask-hook.');
    addTearDown(() => root.delete(recursive: true));
    final hooks = await Directory('${root.path}/hooks with spaces').create();
    for (final name in [
      'claude-settings.json',
      'on-ask.sh',
      'on-artifact.sh',
      'json.sh',
      'cli.sh',
    ]) {
      await File('hooks/$name').copy('${hooks.path}/$name');
    }
    await Process.run('/bin/chmod', [
      '+x',
      '${hooks.path}/on-ask.sh',
      '${hooks.path}/on-artifact.sh',
    ]);
    await Directory('${root.path}/bin').create();
    await macSystem('${root.path}/system');
    return AskHook._(root.path, hooks.path);
  }

  Future<void> _writeCli(String script) async {
    await File('$root/bin/ruddr').writeAsString(script);
    await Process.run('/bin/chmod', ['+x', '$root/bin/ruddr']);
  }

  /// The PreToolUse entries of the settings at [settings], else of the
  /// hooks folder's.
  List<Map<String, Object?>> preToolUseIn([String? settings]) {
    final read =
        jsonDecode(
              File(
                settings ?? '$hooks/claude-settings.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    return [
      for (final entry in (read['hooks'] as Map)['PreToolUse'] as List)
        (entry as Map).cast<String, Object?>(),
    ];
  }

  /// Runs the command of the settings' PreToolUse hook on [matcher],
  /// AskUserQuestion's unless given, from [settings] when given, as Claude
  /// runs it on a call of [tool], the matcher's unless given, with [input],
  /// the call's input, in session [session], in an agent whose environment
  /// is [environment], on a Mac's PATH with this root's `ruddr`.
  Future<AskHookRun> run(
    Map<String, Object?> input, {
    required Map<String, String> environment,
    String? settings,
    String matcher = 'AskUserQuestion',
    String? tool,
    String session = 's-1',
  }) async {
    final entry = preToolUseIn(
      settings,
    ).singleWhere((entry) => entry['matcher'] == matcher);
    final command =
        ((entry['hooks'] as List).single as Map)['command'] as String;
    final process = await Process.start(
      '/bin/sh',
      ['-c', command],
      includeParentEnvironment: false,
      environment: {
        'HOME': root,
        'PATH': '$root/bin:$root/system',
        ...environment,
      },
    );
    final stdout = process.stdout.transform(utf8.decoder).join();
    final stderr = process.stderr.transform(utf8.decoder).join();
    process.stdin.write(
      jsonEncode({
        'session_id': session,
        'hook_event_name': 'PreToolUse',
        'tool_name': tool ?? matcher,
        'tool_input': input,
        'tool_use_id': 'toolu_1',
      }),
    );
    await process.stdin.close();
    final exitCode = await process.exitCode.timeout(
      const Duration(seconds: 60),
    );
    final calls = File('$root/calls');
    return (
      exitCode: exitCode,
      stdout: (await stdout).trim(),
      stderr: (await stderr).trim(),
      calls: [
        if (calls.existsSync())
          for (final line in calls.readAsLinesSync())
            if (jsonDecode(line) case {
              'args': final List<Object?> args,
              'input': final String input,
              'token': final String? token,
            })
              (args: args.cast<String>(), input: input, token: token),
      ],
    );
  }
}
