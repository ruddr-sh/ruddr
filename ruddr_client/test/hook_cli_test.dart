@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'support/cli_harness.dart';

/// The CLI's calls for Ruddr's hooks (S268; platform.md, What every machine
/// needs: hooks need neither GNU's `date` nor jq, the server stamps the
/// time), each with the hook's input piped in as it came, against a fake
/// server. `hook statusline` sends Claude's line to the server, in an agent
/// it launched, and runs your own status line with the same input, as
/// Claude would pick it, whatever the server says; `hook ask` sends the
/// AskUserQuestion call whole and prints the hook's denial with the
/// server's words. All data is synthetic, and every folder a scratch one.
void main() {
  late CliHarness cli;

  setUpAll(() async {
    cli = await CliHarness.build();
  });

  tearDownAll(() async {
    await cli.close();
  });

  /// A scratch home whose `~/.claude/settings.json` sets your status line
  /// to [yours], none when null, whose agy settings,
  /// `~/.gemini/antigravity-cli/settings.json`, set [agys], none when null,
  /// and a project beside it whose local settings set [projectsLocal], none
  /// when null: its folder (mechanics only).
  Future<String> homeWith({
    String? yours,
    String? projectsLocal,
    String? agys,
  }) async {
    final root = (await Directory.systemTemp.createTemp('hook-cli.')).path;
    addTearDown(() => Directory(root).delete(recursive: true));
    for (final (file, command) in [
      ('$root/home/.claude/settings.json', yours),
      ('$root/project/.claude/settings.local.json', projectsLocal),
      ('$root/home/.gemini/antigravity-cli/settings.json', agys),
    ]) {
      await File(file).create(recursive: true);
      if (command != null) {
        await File(file).writeAsString(
          jsonEncode({
            'statusLine': {'type': 'command', 'command': command},
          }),
        );
      }
    }
    return root;
  }

  /// Claude's line in [root]'s project, its week 36% used, on
  /// claude-haiku-5-5, as JSON.
  String lineIn(String root) => jsonEncode({
    'session_id': 'status-line',
    'cwd': '$root/project',
    'workspace': {'project_dir': '$root/project'},
    'model': {'id': 'claude-haiku-5-5', 'display_name': 'Haiku 5.5'},
    'rate_limits': {
      'seven_day': {'used_percentage': 36, 'resets_at': 1795132800},
    },
  });

  /// What an agent's environment gives the CLI in [root]'s home, in hc
  /// terminal t7: [agent], its mark, `RUDDR_AGENT` unless given.
  Map<String, String> agentIn(String root, {String agent = 'RUDDR_AGENT'}) => {
    'HOME': '$root/home',
    'PATH': '/usr/bin:/bin',
    'PROBE_ROOT': root,
    'HC_TERMINAL_ID': 't7',
    agent: '1',
  };

  const yours = r'cat > "$PROBE_ROOT/yours"; echo your line';

  group(
    'Given an agent the server launched, with the token "test-token", in hc terminal t7, and your status line in your settings,',
    () {
      late String root;
      late String line;
      late Map<String, Object?> ran;

      setUpAll(() async {
        root = await homeWith(yours: yours);
        line = lineIn(root);
      });

      group('when Claude runs its status line on a line,', () {
        setUpAll(() async {
          ran = await cli.run(
            ['hook', 'statusline'],
            replies: [null],
            input: line,
            environment: agentIn(root),
          );
        });

        test(
          'then it sends the server the line as it came, with its token and terminal.',
          () {
            expect(ran['requests'], [
              {
                'path': '/hooks/statusLine',
                'body': {
                  'token': 'test-token',
                  'terminal': 't7',
                  'input': line,
                },
              },
            ]);
          },
        );

        test('then yours gets the same input.', () {
          expect(File('$root/yours').readAsStringSync(), line);
        });

        test('then it prints your line, and ends as yours did.', () {
          expect([ran['out'], ran['code']], ['your line\n', 0]);
        });
      });
    },
  );

  group(
    'Given an agent the server launched, in hc terminal t7, with your status line, and a server that refuses its line,',
    () {
      late String root;

      setUpAll(() async {
        root = await homeWith(yours: yours);
      });

      group('when Claude runs its status line,', () {
        late Map<String, Object?> ran;

        setUpAll(() async {
          ran = await cli.run(
            ['hook', 'statusline'],
            replies: [<String, Object?>{}],
            status: HttpStatus.internalServerError,
            input: lineIn(root),
            environment: agentIn(root),
          );
        });

        test('then it sends the server the line, which refuses it.', () {
          expect(
            [
              for (final request in ran['requests']! as List)
                (request as Map)['path'],
            ],
            ['/hooks/statusLine'],
          );
        });

        test('then it prints your line all the same, and ends with 0.', () {
          expect([ran['out'], ran['code']], ['your line\n', 0]);
        });
      });
    },
  );

  test(
    'Given a Claude session the server didn\'t launch, with no RUDDR_AGENT, in hc terminal t7, with your status line, '
    'when Claude runs its status line, '
    'then it sends the server nothing, and prints your line.',
    () async {
      final root = await homeWith(yours: yours);

      final ran = await cli.run(
        ['hook', 'statusline'],
        replies: [],
        input: lineIn(root),
        environment: {...agentIn(root)}..remove('RUDDR_AGENT'),
      );

      expect([ran['requests'], ran['out']], [<Object?>[], 'your line\n']);
    },
  );

  test(
    'Given an agent the server launched before the rename, as COMMAND_AGENT marks it, in hc terminal t7, with your status line, '
    'when Claude runs its status line, '
    'then it sends the server the line.',
    () async {
      final root = await homeWith(yours: yours);

      final ran = await cli.run(
        ['hook', 'statusline'],
        replies: [null],
        input: lineIn(root),
        environment: agentIn(root, agent: 'COMMAND_AGENT'),
      );

      expect(
        [
          for (final request in ran['requests']! as List)
            (request as Map)['path'],
        ],
        ['/hooks/statusLine'],
      );
    },
  );

  test(
    'Given a Cursor agent the server launched, as RUDDR_AGENT_KIND cursor names it, in hc terminal t7, with your status line, '
    'when Claude\'s status line runs in it, '
    'then it sends the server nothing, and prints your line.',
    () async {
      final root = await homeWith(yours: yours);

      final ran = await cli.run(
        ['hook', 'statusline'],
        replies: [],
        input: lineIn(root),
        environment: {...agentIn(root), 'RUDDR_AGENT_KIND': 'cursor'},
      );

      expect([ran['requests'], ran['out']], [<Object?>[], 'your line\n']);
    },
  );

  group(
    'Given an Antigravity agent the server launched, as RUDDR_AGENT_KIND antigravity names it, in hc terminal t7, with your status line in agy\'s settings, and another in Claude\'s,',
    () {
      late String root;
      late String line;
      late Map<String, Object?> ran;

      setUpAll(() async {
        root = await homeWith(
          yours: 'echo "Claude\'s line"',
          agys: r'''cat > "$PROBE_ROOT/yours"; echo "agy's line"''',
        );
        line = jsonEncode({
          'conversation_id': 'c0ffee00-0000-4000-8000-000000000259',
          'model': {'id': 'Gemini 3.8 Flash (Low)'},
          'agent_state': 'idle',
        });
      });

      group('when agy runs its status line on a line,', () {
        setUpAll(() async {
          ran = await cli.run(
            ['hook', 'statusline'],
            replies: [],
            input: line,
            environment: {...agentIn(root), 'RUDDR_AGENT_KIND': 'antigravity'},
          );
        });

        test('then it sends the server nothing.', () {
          expect(ran['requests'], isEmpty);
        });

        test('then agy\'s line gets the same input.', () {
          expect(File('$root/yours').readAsStringSync(), line);
        });

        test('then it prints agy\'s line, and ends as it did.', () {
          expect([ran['out'], ran['code']], ['agy\'s line\n', 0]);
        });
      });
    },
  );

  test(
    'Given an Antigravity agent the server launched, with your status line in Claude\'s settings, and none in agy\'s, '
    'when agy runs its status line, '
    'then it prints nothing, and ends with 0.',
    () async {
      final root = await homeWith(yours: 'echo "Claude\'s line"');

      final ran = await cli.run(
        ['hook', 'statusline'],
        replies: [],
        input: jsonEncode({'conversation_id': '', 'agent_state': 'idle'}),
        environment: {...agentIn(root), 'RUDDR_AGENT_KIND': 'antigravity'},
      );

      expect([ran['out'], ran['code']], ['', 0]);
    },
  );

  test(
    'Given an agent the server launched, with your status line in your settings, and the project\'s own in its local settings, '
    'when Claude runs its status line in that project, '
    'then it prints the project\'s line: Claude picks the project\'s first.',
    () async {
      final root = await homeWith(
        yours: 'echo your line',
        projectsLocal: 'echo "the project\'s line"',
      );

      final ran = await cli.run(
        ['hook', 'statusline'],
        replies: [null],
        input: lineIn(root),
        environment: agentIn(root),
      );

      expect(ran['out'], 'the project\'s line\n');
    },
  );

  test(
    'Given an agent the server launched, with yours printing the input it gets, as `cat` does, '
    'when Claude runs its status line on its line ending in two newlines, '
    'then it prints that line byte for byte, its newlines included.',
    () async {
      final root = await homeWith(yours: 'cat');
      final line = '${lineIn(root)}\n\n';

      final ran = await cli.run(
        ['hook', 'statusline'],
        replies: [null],
        input: line,
        environment: agentIn(root),
      );

      expect(ran['out'], line);
    },
  );

  test(
    'Given an agent the server launched, with yours ending with 3, '
    'when Claude runs its status line, '
    'then it ends with 3, as yours did.',
    () async {
      final root = await homeWith(yours: 'echo your line; exit 3');

      final ran = await cli.run(
        ['hook', 'statusline'],
        replies: [null],
        input: lineIn(root),
        environment: agentIn(root),
      );

      expect([ran['out'], ran['code']], ['your line\n', 3]);
    },
  );

  test(
    'Given an agent the server launched, with no status line of yours, '
    'when Claude runs its status line, '
    'then it sends the server the line, prints nothing, and ends with 0.',
    () async {
      final root = await homeWith();

      final ran = await cli.run(
        ['hook', 'statusline'],
        replies: [null],
        input: lineIn(root),
        environment: agentIn(root),
      );

      expect(
        [(ran['requests']! as List).length, ran['out'], ran['code']],
        [1, '', 0],
      );
    },
  );

  group(
    'Given an agent the server launched, with the token "test-token", and a server that opens button-color/p1 for its question,',
    () {
      final call = jsonEncode({
        'session_id': 's-1',
        'hook_event_name': 'PreToolUse',
        'tool_name': 'AskUserQuestion',
        'tool_input': {
          'questions': [
            {'question': 'Should the button be red or blue?'},
          ],
        },
      });
      const opened =
          'The owner answers in Ruddr: your question is the decision '
          'button-color/p1.';
      late Map<String, Object?> ran;

      group(
        'when its AskUserQuestion hook runs on a call asking "Should the button be red or blue?",',
        () {
          setUpAll(() async {
            ran = await cli.run(
              ['hook', 'ask'],
              replies: [opened],
              input: call,
            );
          });

          test(
            'then it sends the server the hook\'s input, whole, as it came, with its token.',
            () {
              expect(ran['requests'], [
                {
                  'path': '/decisions/ask',
                  'body': {'token': 'test-token', 'input': call},
                },
              ]);
            },
          );

          test(
            'then it prints the hook\'s denial of the call with the server\'s words, and ends with 0.',
            () {
              expect(
                [jsonDecode(ran['out']! as String), ran['code']],
                [
                  {
                    'hookSpecificOutput': {
                      'hookEventName': 'PreToolUse',
                      'permissionDecision': 'deny',
                      'permissionDecisionReason': opened,
                    },
                  },
                  0,
                ],
              );
            },
          );
        },
      );
    },
  );

  test(
    'Given an agent the server launched, with the token "test-token", and a server that opens button-color/p1 for its question, '
    'when its AskUserQuestion hook runs on a call that ends in two newlines, '
    'then it sends the server the call whole, its newlines too.',
    () async {
      final call =
          '${jsonEncode({
            'tool_name': 'AskUserQuestion',
            'tool_input': {
              'questions': [
                {'question': 'Should the button be red or blue?'},
              ],
            },
          })}\n\n';

      final ran = await cli.run(
        ['hook', 'ask'],
        replies: ['The owner answers in Ruddr: button-color/p1.'],
        input: call,
      );

      expect(ran['requests'], [
        {
          'path': '/decisions/ask',
          'body': {'token': 'test-token', 'input': call},
        },
      ]);
    },
  );

  test(
    'Given an agent the server launched, and a server that refuses its question, as it refuses a member\'s, '
    'when its AskUserQuestion hook runs on a call, '
    'then it prints the refusal, and ends with 1.',
    () async {
      final ran = await cli.run(
        ['hook', 'ask'],
        replies: [
          {
            '__className__': 'AgentException',
            'kind': 'invalid',
            'message': 'a member opens no decisions',
          },
        ],
        status: HttpStatus.internalServerError,
        input: '{"tool_name":"AskUserQuestion","tool_input":{"questions":[]}}',
      );

      expect(
        [ran['out'], ran['code']],
        [
          'refused: a member opens no decisions\n',
          1,
        ],
      );
    },
  );
}
