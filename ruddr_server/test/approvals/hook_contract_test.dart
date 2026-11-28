import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/codex/codex_hooks.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';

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
              'ruddr.ack.a1794038400000000000': 'allow',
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
                'ruddr.ack.a1794038400000000000': 'expired',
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

  group(
    'Given the real permission hook and hc replying on its second poll, in an agent started before the rename, with only COMMAND_AGENT and COMMAND_HOOKS,',
    () {
      late HookHarness harness;

      setUpAll(() async {
        harness = await HookHarness.create('reply');
      });

      group('when its settings entry runs it,', () {
        late HookResult result;

        setUpAll(() async {
          result = await harness.run(
            'ls -la',
            agent: 'COMMAND_AGENT',
            hooks: 'COMMAND_HOOKS',
          );
        });

        test('then it asks under ruddr.ask.', () {
          final asked = result.calls.firstWhere(
            (call) => call.first == 'label',
          )[2];
          expect(asked, startsWith('ruddr.ask.a1794038400000000000='));
        });

        test(
          'then it takes the reply under ruddr.reply and returns Allow.',
          () {
            expect(jsonDecode(result.output), {
              'hookSpecificOutput': {
                'hookEventName': 'PermissionRequest',
                'decision': {'behavior': 'allow'},
              },
            });
          },
        );
      });
    },
  );

  group(
    'Given the real permission hook run by Codex\'s PermissionRequest entry, as the installer writes it, '
    'and Codex\'s transcript, whose newest turn context names you as its reviewer, after one naming auto-review, '
    'and hc replying allow on its second poll,',
    () {
      late HookHarness harness;
      late String transcript;

      setUpAll(() async {
        harness = await HookHarness.create('reply', entry: _codexEntry);
        transcript = await harness.transcript([
          _turnContext('turn-1', reviewer: 'auto_review'),
          _turnContext('turn-2', reviewer: 'user'),
        ]);
      });

      group(
        'when Codex asks it to run `touch notes.txt` with its own request,',
        () {
          late HookResult result;

          setUpAll(() async {
            result = await harness.run(
              'touch notes.txt',
              input: _codexRequest('touch notes.txt', transcript: transcript),
            );
          });

          test('then it asks for Bash on that command.', () {
            final asked = result.calls.firstWhere(
              (call) => call.first == 'label',
            )[2];
            expect(jsonDecode(asked.substring(asked.indexOf('=') + 1)), {
              'tool': 'Bash',
              'what': 'touch notes.txt',
            });
          });

          test('then it gives Codex its allow.', () {
            expect(jsonDecode(result.output), {
              'hookSpecificOutput': {
                'hookEventName': 'PermissionRequest',
                'decision': {'behavior': 'allow'},
              },
            });
          });
        },
      );
    },
  );

  group(
    'Given the real permission hook run by Codex\'s PermissionRequest entry, '
    'and Codex\'s transcript, whose turn context names you as its reviewer, '
    'and hc replying deny with your words "Use the fixture." on its second poll,',
    () {
      late HookHarness harness;
      late String transcript;

      setUpAll(() async {
        harness = await HookHarness.create('deny', entry: _codexEntry);
        transcript = await harness.transcript([
          _turnContext('turn-1', reviewer: 'user'),
        ]);
      });

      test(
        'when Codex asks it to run `touch notes.txt` with its own request, '
        'then it gives Codex its deny, with your words.',
        () async {
          final result = await harness.run(
            'touch notes.txt',
            input: _codexRequest('touch notes.txt', transcript: transcript),
          );

          expect(jsonDecode(result.output), {
            'hookSpecificOutput': {
              'hookEventName': 'PermissionRequest',
              'decision': {'behavior': 'deny', 'message': 'Use the fixture.'},
            },
          });
        },
      );
    },
  );

  group(
    'Given the real permission hook run by Codex\'s PermissionRequest entry, '
    'and Codex\'s transcript, whose newest turn context names auto-review as its reviewer, after one naming you, '
    'and hc replying allow on its second poll,',
    () {
      late HookHarness harness;
      late String transcript;

      setUpAll(() async {
        harness = await HookHarness.create('reply', entry: _codexEntry);
        transcript = await harness.transcript([
          _turnContext('turn-1', reviewer: 'user'),
          _turnContext('turn-2', reviewer: 'auto_review'),
        ]);
      });

      group(
        'when Codex asks it to run `touch notes.txt` with its own request,',
        () {
          late HookResult result;

          setUpAll(() async {
            result = await harness.run(
              'touch notes.txt',
              input: _codexRequest('touch notes.txt', transcript: transcript),
            );
          });

          test('then it asks the chat nothing.', () {
            expect(result.calls, isEmpty);
          });

          test(
            'then it gives Codex no decision, so its reviewer decides.',
            () {
              expect((result.exitCode, result.output), (0, ''));
            },
          );
        },
      );
    },
  );

  group(
    'Given the real permission hook run by Codex\'s PermissionRequest entry, '
    'and Codex\'s transcript, which holds no turn context, '
    'and hc replying allow on its second poll,',
    () {
      late HookHarness harness;
      late String transcript;

      setUpAll(() async {
        harness = await HookHarness.create('reply', entry: _codexEntry);
        transcript = await harness.transcript([]);
      });

      test(
        'when Codex asks it to run `touch notes.txt` with its own request, '
        'then it asks the chat nothing, and gives Codex no decision.',
        () async {
          final result = await harness.run(
            'touch notes.txt',
            input: _codexRequest('touch notes.txt', transcript: transcript),
          );

          expect((result.calls.length, result.output), (0, ''));
        },
      );
    },
  );

  test(
    'Given the real SessionStart hook in an agent started before the rename, with only COMMAND_AGENT and COMMAND_HOOKS, '
    'when its settings entry runs it, '
    'then it labels the session under ruddr.*.',
    () async {
      final harness = await HookHarness.create('reply');

      final labels = await harness.startSession(
        agent: 'COMMAND_AGENT',
        hooks: 'COMMAND_HOOKS',
      );

      expect(labels.keys, [
        'ruddr.session',
        'ruddr.transcript',
        'ruddr.source',
        'ruddr.s.s-1',
      ]);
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
  HookHarness(
    this.root,
    this.hooks,
    this.mode,
    this.settingsEntry,
    this.sessionEntry,
  );

  final Directory root;
  final Directory hooks;
  final String mode;
  final Map<String, dynamic> settingsEntry;

  /// The settings' SessionStart entry.
  final Map<String, dynamic> sessionEntry;

  /// A harness whose hc answers as [mode] says, the permission hook run
  /// through Claude's settings entry, or [entry] when given, as Codex's
  /// hooks.json holds it (S189).
  static Future<HookHarness> create(
    String mode, {
    Map<String, dynamic>? entry,
  }) async {
    final root = await Directory.systemTemp.createTemp('hook-contract.');
    addTearDown(() => root.delete(recursive: true));
    final hooks = await Directory(
      "${root.path}/hooks with spaces and 'quotes'",
    ).create();
    final script = await File(
      'hooks/on-permission.sh',
    ).copy('${hooks.path}/on-permission.sh');
    final sessionScript = await File(
      'hooks/on-session-start.sh',
    ).copy('${hooks.path}/on-session-start.sh');
    final settings =
        jsonDecode(await File('hooks/claude-settings.json').readAsString())
            as Map;
    final claudeEntry =
        (settings['hooks']['PermissionRequest'][0]['hooks'][0] as Map)
            .cast<String, dynamic>();
    final sessionEntry =
        (settings['hooks']['SessionStart'][0]['hooks'][0] as Map)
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
            labels['ruddr.reply.a1794038400000000000'] = 'allow'
        if mode == 'deny' and count('polls') >= 1:
            labels['ruddr.reply.a1794038400000000000'] = 'deny'
            labels['ruddr.why.a1794038400000000000'] = 'Use the fixture.'
        print(json.dumps({'labels': labels}))
    file.write_text(json.dumps(labels))
''');
    await Process.run('/bin/chmod', [
      '+x',
      script.path,
      sessionScript.path,
      fake.path,
    ]);
    for (final name in ['hc', 'date', 'sleep']) {
      await Link('${bin.path}/$name').create(fake.path);
    }
    return HookHarness(root, hooks, mode, entry ?? claudeEntry, sessionEntry);
  }

  /// Runs the permission hook on a request for Bash on [command], in an
  /// agent whose environment marks it with [agent]=1 and names the hooks'
  /// folder in [hooks]; with [input], the agent's own request, as Codex's.
  Future<HookResult> run(
    String command, {
    String agent = 'RUDDR_AGENT',
    String hooks = 'RUDDR_HOOKS',
    Map<String, Object?>? input,
  }) async {
    final process = await Process.start(
      '/bin/sh',
      ['-c', settingsEntry['command'] as String],
      includeParentEnvironment: false,
      environment: _environment(agent: agent, hooks: hooks),
    );
    var ended = false;
    addTearDown(() {
      if (!ended) process.kill();
    });
    final stdout = process.stdout.transform(utf8.decoder).join();
    final stderr = process.stderr.transform(utf8.decoder).join();
    process.stdin.write(
      jsonEncode(
        input ??
            {
              'tool_name': 'Bash',
              'tool_input': {'command': command},
            },
      ),
    );
    await process.stdin.close();
    final code = await process.exitCode.timeout(hangAfter);
    ended = true;
    final output = await stdout;
    final errors = await stderr;
    if (errors.isNotEmpty) throw StateError(errors);
    // A hook that asked nothing called nothing: none of its files.
    List<String> lines(String name) {
      final file = File('${root.path}/$name');
      return file.existsSync() ? file.readAsLinesSync() : const [];
    }

    final labels = File('${root.path}/labels');
    return HookResult(
      code,
      output.trim(),
      [
        for (final line in lines('calls'))
          (jsonDecode(line) as List).cast<String>(),
      ],
      labels.existsSync()
          ? (jsonDecode(labels.readAsStringSync()) as Map)
                .cast<String, String>()
          : const {},
      lines('sleeps'),
    );
  }

  /// Writes Codex's transcript of [lines], each a line of its rollout, in
  /// the harness's folder; its path.
  Future<String> transcript(List<Map<String, Object?>> lines) async {
    final file = File('${root.path}/rollout.jsonl');
    await file.writeAsString(
      [for (final line in lines) '${jsonEncode(line)}\n'].join(),
    );
    return file.path;
  }

  /// Runs the SessionStart hook on a session's start, in an agent marked
  /// as [run]'s is, and returns the labels it left in hc.
  Future<Map<String, String>> startSession({
    String agent = 'RUDDR_AGENT',
    String hooks = 'RUDDR_HOOKS',
  }) async {
    final process = await Process.start(
      '/bin/sh',
      ['-c', sessionEntry['command'] as String],
      includeParentEnvironment: false,
      environment: _environment(agent: agent, hooks: hooks),
    );
    final stderr = process.stderr.transform(utf8.decoder).join();
    process.stdin.write(
      jsonEncode({
        'session_id': 's-1',
        'transcript_path': '/work/s-1.jsonl',
        'source': 'startup',
      }),
    );
    await process.stdin.close();
    await process.exitCode.timeout(hangAfter);
    final errors = await stderr;
    if (errors.isNotEmpty) throw StateError(errors);
    return (jsonDecode(await File('${root.path}/labels').readAsString()) as Map)
        .cast<String, String>();
  }

  Map<String, String> _environment({
    required String agent,
    required String hooks,
  }) => {
    'HOME': root.path,
    'PATH': '${root.path}/bin:/usr/bin:/bin',
    agent: '1',
    hooks: this.hooks.path,
    'HC_TERMINAL_ID': 't7',
    'PROBE_ROOT': root.path,
    'PROBE_MODE': mode,
  };
}

/// Codex's PermissionRequest entry, as the installer writes it (S189).
final _codexEntry = <String, dynamic>{
  'type': 'command',
  'command': codexPermissionEntry.command,
  'timeout': codexPermissionEntry.timeout,
};

/// Codex's request to run [command] with its shell, as its
/// PermissionRequest hook takes it, its rollout at [transcript]: no
/// tool_use_id, its turn's id (S189's probe, Codex 0.169).
Map<String, Object?> _codexRequest(
  String command, {
  required String transcript,
}) => {
  'hook_event_name': 'PermissionRequest',
  'session_id': 'session-1',
  'turn_id': 'turn-1',
  'cwd': '/work',
  'transcript_path': transcript,
  'model': 'gpt-6-luna',
  'permission_mode': 'default',
  'tool_name': 'Bash',
  'tool_input': {'command': command},
};

/// The turn context Codex writes in its rollout as turn [turn] starts, its
/// reviewer [reviewer] as it resolved it, `user` or `auto_review`
/// (TurnContextItem, Codex 0.169).
Map<String, Object?> _turnContext(String turn, {required String reviewer}) => {
  'timestamp': '2026-11-28T10:00:00.000Z',
  'type': 'turn_context',
  'payload': {
    'turn_id': turn,
    'cwd': '/work',
    'approval_policy': 'on-request',
    'approvals_reviewer': reviewer,
    'model': 'gpt-6-luna',
  },
};
