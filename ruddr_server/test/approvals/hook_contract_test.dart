import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  group(
    'Given the real permission hook in a folder with spaces and quotes and hc replying on its second poll,',
    () {
      late HookHarness harness;

      setUpAll(() async {
        harness = await HookHarness.create('reply');
      });

      group(
        'when the settings entry runs the hook with a command containing shell syntax,',
        () {
          late HookResult result;

          setUpAll(() async {
            result = await harness.run(
              "printf 'hello'\nls \"\$HOME\"; echo \$(whoami)",
            );
          });

          test(
            'then the hook preserves the request as one label argument and returns Allow.',
            () {
              final asked = result.calls.firstWhere(
                (call) => call.first == 'label',
              )[2];
              final value = jsonDecode(asked.substring(asked.indexOf('=') + 1));

              expect(result.exitCode, 0);
              expect(value, {
                'tool': 'Bash',
                'what': "printf 'hello' ls \"\$HOME\"; echo \$(whoami)",
              });
              expect(jsonDecode(result.output), {
                'hookSpecificOutput': {
                  'hookEventName': 'PermissionRequest',
                  'decision': {'behavior': 'allow'},
                },
              });
            },
          );

          test(
            'then the empty first poll waits 300 milliseconds before the next poll.',
            () {
              expect(result.sleeps, ['0.3']);
              expect(
                result.calls.where((call) => call.first == 'get').length,
                2,
              );
            },
          );

          test('then the ack remains and the ask and reply are cleared.', () {
            expect(result.labels, {
              'command.ack.a1794038400000000000': 'allow',
            });
          });
        },
      );
    },
  );

  group(
    'Given the real permission hook and a clock advancing through its default give-up time,',
    () {
      late HookHarness harness;

      setUpAll(() async {
        harness = await HookHarness.create('deadline');
      });

      group(
        'when it starts at second 1000 and still has no reply at second 4500,',
        () {
          late HookResult result;

          setUpAll(() async {
            result = await harness.run('ls -la');
          });

          test(
            'then it stops after 3500 seconds without a decision and clears its ask.',
            () {
              expect(result.exitCode, 0);
              expect(result.output, isEmpty);
              expect(
                result.calls.where((call) => call.first == 'get').length,
                1,
              );
              expect(result.labels, {
                'command.ack.a1794038400000000000': 'expired',
              });
            },
          );

          test(
            'then the settings entry allows 3600 seconds for that hook.',
            () {
              expect(harness.settingsEntry['timeout'], 3600);
            },
          );
        },
      );
    },
  );
}

class HookResult {
  HookResult(this.exitCode, this.output, this.calls, this.labels, this.sleeps);

  final int exitCode;
  final String output;
  final List<List<String>> calls;
  final Map<String, String> labels;
  final List<String> sleeps;
}

/// Runs the actual hook through its actual settings command, with fake hc,
/// date and sleep executables in a clean scratch environment. No real core
/// or agent is contacted; the clock makes the 3500-second boundary immediate.
class HookHarness {
  HookHarness(this.root, this.hooks, this.mode, this.settingsEntry);

  final Directory root;
  final Directory hooks;
  final String mode;
  final Map<String, dynamic> settingsEntry;

  static Future<HookHarness> create(String mode) async {
    final root = await Directory.systemTemp.createTemp('hook-contract.');
    addTearDown(() => root.delete(recursive: true));
    final hooks = await Directory(
      "${root.path}/hooks with spaces and 'quotes'",
    ).create();
    final script = await File(
      'hooks/on-permission.sh',
    ).copy('${hooks.path}/on-permission.sh');
    final settings =
        jsonDecode(await File('hooks/claude-settings.json').readAsString())
            as Map;
    final entry = (settings['hooks']['PermissionRequest'][0]['hooks'][0] as Map)
        .cast<String, dynamic>();
    final bin = await Directory('${root.path}/bin').create();
    final fake = File('${bin.path}/fake');
    await fake.writeAsString(r'''#!/usr/bin/python3
import json
import os
from pathlib import Path
import sys

root = Path(os.environ['PROBE_ROOT'])
name = Path(sys.argv[0]).name
mode = os.environ['PROBE_MODE']

def count(key):
    path = root / key
    n = int(path.read_text()) if path.exists() else 0
    path.write_text(str(n + 1))
    return n

if name == 'date':
    if sys.argv[1] == '+%s%N':
        print('1794038400000000000')
    else:
        n = count('clock')
        values = [1000, 4499, 4500, 4501, 100000]
        print(values[min(n, len(values) - 1)] if mode == 'deadline' else 1000)
elif name == 'sleep':
    with (root / 'sleeps').open('a') as log:
        log.write(sys.argv[1] + '\n')
else:
    with (root / 'calls').open('a') as log:
        log.write(json.dumps(sys.argv[1:]) + '\n')
    file = root / 'labels'
    labels = json.loads(file.read_text()) if file.exists() else {}
    if sys.argv[1] == 'label':
        for argument in sys.argv[3:]:
            key, value = argument.split('=', 1)
            if value:
                labels[key] = value
            else:
                labels.pop(key, None)
    elif sys.argv[1] == 'get':
        if mode == 'reply' and count('polls') >= 1:
            labels['command.reply.a1794038400000000000'] = 'allow'
        print(json.dumps({'labels': labels}))
    file.write_text(json.dumps(labels))
''');
    await Process.run('/bin/chmod', ['+x', script.path, fake.path]);
    for (final name in ['hc', 'date', 'sleep']) {
      await Link('${bin.path}/$name').create(fake.path);
    }
    return HookHarness(root, hooks, mode, entry);
  }

  Future<HookResult> run(String command) async {
    final process = await Process.start(
      '/bin/sh',
      ['-c', settingsEntry['command'] as String],
      includeParentEnvironment: false,
      environment: {
        'HOME': root.path,
        'PATH': '${root.path}/bin:/usr/bin:/bin',
        'COMMAND_AGENT': '1',
        'COMMAND_HOOKS': hooks.path,
        'HC_TERMINAL_ID': 't7',
        'PROBE_ROOT': root.path,
        'PROBE_MODE': mode,
      },
    );
    var ended = false;
    addTearDown(() {
      if (!ended) process.kill();
    });
    final stdout = process.stdout.transform(utf8.decoder).join();
    final stderr = process.stderr.transform(utf8.decoder).join();
    process.stdin.write(
      jsonEncode({
        'tool_name': 'Bash',
        'tool_input': {'command': command},
      }),
    );
    await process.stdin.close();
    final code = await process.exitCode.timeout(const Duration(seconds: 5));
    ended = true;
    final output = await stdout;
    final errors = await stderr;
    if (errors.isNotEmpty) throw StateError(errors);
    return HookResult(
      code,
      output.trim(),
      [
        for (final line in await File('${root.path}/calls').readAsLines())
          (jsonDecode(line) as List).cast<String>(),
      ],
      (jsonDecode(await File('${root.path}/labels').readAsString()) as Map)
          .cast<String, String>(),
      await File('${root.path}/sleeps').readAsLines(),
    );
  }
}
