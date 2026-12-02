import 'dart:convert';

import 'package:test/test.dart';

import 'package:ruddr_server/src/agents/outside_sessions.dart';

import '../../tool/contract_live.dart' show hidesOf;
import '../../tool/sanitize_recording.dart' as sanitizer;

/// What the recordings' sanitizer keeps of a live run's recording (S179,
/// S183; tool/sanitize_recording.dart): what's of the owner's hidden
/// wherever it falls, and what a reader would read of its shape.
void main() {
  /// A terminal recording whose output came in [chunks].
  String terminalOf(List<String> chunks) => [
    for (final chunk in chunks)
      jsonEncode({'out': base64.encode(utf8.encode(chunk))}),
  ].join('\n');

  /// The output of [recording], a terminal's, chunk by chunk.
  List<String> outputOf(String recording) => [
    for (final line in const LineSplitter().convert(recording))
      utf8.decode(base64.decode((jsonDecode(line) as Map)['out'] as String)),
  ];

  /// Claude's usage reading, whose five hours' window is [window].
  String claudeUsage(Map<String, Object?> window) => [
    jsonEncode({
      'in': jsonEncode({
        'type': 'control_request',
        'request_id': 'ruddr-2',
        'request': {'subtype': 'get_usage'},
      }),
    }),
    jsonEncode({
      'out': jsonEncode({
        'type': 'control_response',
        'response': {
          'subtype': 'success',
          'request_id': 'ruddr-2',
          'response': {
            'rate_limits_available': true,
            'rate_limits': {'five_hour': window},
          },
        },
      }),
    }),
  ].join('\n');

  /// Claude's control request [id], a [subtype]'s, and its answer [body],
  /// as a recording's two lines.
  String claudeControl(
    String id,
    String subtype,
    Map<String, Object?> body,
  ) => [
    jsonEncode({
      'in': jsonEncode({
        'type': 'control_request',
        'request_id': id,
        'request': {'subtype': subtype},
      }),
    }),
    jsonEncode({
      'out': jsonEncode({
        'type': 'control_response',
        'response': {
          'subtype': 'success',
          'request_id': id,
          'response': body,
        },
      }),
    }),
  ].join('\n');

  /// What [recording], sanitized, answered to request [id].
  Object? answerTo(String recording, Object id) {
    for (final line in const LineSplitter().convert(recording)) {
      if (jsonDecode(line) case {'out': final String said}) {
        switch (jsonDecode(said)) {
          case {
                'response': {
                  'request_id': final Object of,
                  'response': final body,
                },
              }
              when of == id:
            return body;
          case {'id': final Object of, 'result': final result} when of == id:
            return result;
        }
      }
    }
    return null;
  }

  /// The five hours' window [recording], Claude's usage reading, holds.
  Object? fiveHoursIn(String recording) {
    final said =
        jsonDecode(
              (jsonDecode(const LineSplitter().convert(recording).last)
                      as Map)['out']
                  as String,
            )
            as Map;
    return (((said['response'] as Map)['response'] as Map)['rate_limits']
        as Map)['five_hour'];
  }

  group(
    'Given a terminal recording whose output splits an organisation\'s name, Madeup Org, across two chunks, "Account: Made" and "up Org",',
    () {
      late String recording;

      setUpAll(() {
        recording = terminalOf(['Account: Made', 'up Org']);
      });

      group('when it is sanitized with that name hidden,', () {
        late List<String> output;

        setUpAll(() {
          output = outputOf(
            sanitizer.terminal(recording, {'Madeup Org': 'Someone Co'}),
          );
        });

        test('then its output holds the name\'s stand-in, never the name.', () {
          expect(output.join(), 'Account: Someone Co');
        });

        test('then each chunk keeps its length.', () {
          expect(
            [for (final chunk in output) chunk.length],
            ['Account: Made'.length, 'up Org'.length],
          );
        });
      });
    },
  );

  test(
    'Given a home, /home/madeup, '
    'when a live run\'s hides are read for it, '
    'then the name Claude gives a project folder in it, -home-madeup, stands as the stand-in home\'s, -home-someone.',
    () {
      final hides = hidesOf('/home/madeup', '/nonexistent', const {});

      expect(
        hides[OutsideSessions.claudeProjectOf('/home/madeup')],
        OutsideSessions.claudeProjectOf('/home/someone'),
      );
    },
  );

  test(
    'Given a recording that ran its program with "--settings" and "/home/madeup/s.json", '
    'when it is sanitized with /home/madeup hidden as /home/someone, '
    'then it keeps the arguments, the home hidden in them.',
    () {
      final sanitized = sanitizer.conversation(
        jsonEncode({
          'argv': ['--settings', '/home/madeup/s.json'],
        }),
        const {'/home/madeup': '/home/someone'},
      );

      expect(jsonDecode(sanitized), {
        'argv': ['--settings', '/home/someone/s.json'],
      });
    },
  );

  test(
    'Given Claude\'s usage reading whose five hours\' utilization is a string, '
    'when it is sanitized, '
    'then its made-up utilization is a string too, and its reset a string.',
    () {
      final window = fiveHoursIn(
        sanitizer.conversation(
          claudeUsage({
            'utilization': '27',
            'resets_at': '2030-01-01T00:00:00Z',
          }),
          const {},
        ),
      );

      expect(
        switch (window) {
          {'utilization': final used, 'resets_at': final reset} => (
            used.runtimeType,
            reset.runtimeType,
          ),
          _ => window,
        },
        (String, String),
      );
    },
  );

  test(
    'Given Cursor\'s usage answer, its period from 1792612800000 to 1795204800000 ms and its auto and named models\' pools 38% and 12% used (S187), '
    'when it is sanitized, '
    'then its period ends at the first made-up reset, a month after it starts, and its pools\' shares are the first made-up figures, in order.',
    () {
      final sanitized = sanitizer.conversation(
        jsonEncode({
          'out': jsonEncode({
            'usage': {
              'billingCycleStart': '1792612800000',
              'billingCycleEnd': '1795204800000',
              'planUsage': {'autoPercentUsed': 38, 'apiPercentUsed': 12},
            },
          }),
        }),
        const {},
      );

      expect(jsonDecode((jsonDecode(sanitized) as Map)['out'] as String), {
        'usage': {
          'billingCycleStart':
              '${(sanitizer.madeUpResetEpoch - 30 * 24 * 3600) * 1000}',
          'billingCycleEnd': '${sanitizer.madeUpResetEpoch * 1000}',
          'planUsage': {
            'autoPercentUsed': sanitizer.madeUpUsed,
            'apiPercentUsed': sanitizer.madeUpUsed + 1,
          },
        },
      });
    },
  );

  test(
    'Given Claude\'s usage reading whose five hours\' window holds no reset, '
    'when it is sanitized, '
    'then its made-up window holds none either.',
    () {
      final window = fiveHoursIn(
        sanitizer.conversation(claudeUsage({'utilization': 27}), const {}),
      );

      expect((window as Map?)?.keys, ['utilization']);
    },
  );

  group(
    'Given the result of a token\'s check (S203), Claude\'s turn, with its session and its model\'s usage,',
    () {
      /// The check's result, its error [isError] with [status], its words
      /// [words], its session `0f1e` and its usage, as sanitized.
      Object? sanitizedResult({
        required bool isError,
        required int? status,
        required String words,
      }) => jsonDecode(
        (jsonDecode(
                  sanitizer.conversation(
                    jsonEncode({
                      'out': jsonEncode({
                        'type': 'result',
                        'subtype': 'success',
                        'is_error': isError,
                        'api_error_status': status,
                        'result': words,
                        'session_id': '0f1e',
                        'usage': {'input_tokens': 12},
                      }),
                    }),
                    const {},
                  ),
                )
                as Map)['out']
            as String,
      );

      test(
        'when one its login refused, 401 "Failed to authenticate.", is sanitized, '
        'then it keeps whether it failed, on what and Claude\'s words, and neither its session nor its usage.',
        () {
          expect(
            sanitizedResult(
              isError: true,
              status: 401,
              words: 'Failed to authenticate.',
            ),
            {
              'type': 'result',
              'subtype': 'success',
              'is_error': true,
              'api_error_status': 401,
              'result': 'Failed to authenticate.',
            },
          );
        },
      );

      test(
        'when one that went through, its model\'s words "OK", is sanitized, '
        'then its words are made up.',
        () {
          expect(
            (sanitizedResult(isError: false, status: null, words: 'OK')
                as Map)['result'],
            'made up',
          );
        },
      );
    },
  );

  test(
    'Given a token\'s check\'s turn reporting the account\'s week 64% used until a reset, its status allowed and its overage, in a rate_limit_event (L222), '
    'when it is sanitized, '
    'then it keeps the week alone, its share made up as the first window\'s figure and its reset as the first window\'s, both numbers.',
    () {
      final sanitized = sanitizer.conversation(
        jsonEncode({
          'out': jsonEncode({
            'type': 'rate_limit_event',
            'rate_limit_info': {
              'status': 'allowed',
              'rateLimitType': 'seven_day',
              'overageStatus': 'rejected',
              'unifiedWindows': {
                'seven_day': {'utilization': 0.64, 'resetsAt': 1796047200},
              },
            },
            'session_id': '0f1e',
          }),
        }),
        const {},
      );

      expect(
        jsonDecode((jsonDecode(sanitized) as Map)['out'] as String),
        {
          'type': 'rate_limit_event',
          'rate_limit_info': {
            'unifiedWindows': {
              'seven_day': {
                'utilization': sanitizer.madeUpUsed / 100,
                'resetsAt': sanitizer.madeUpResetEpoch,
              },
            },
          },
        },
      );
    },
  );

  /// Claude's initialize answer: its model haiku, and its command compact
  /// with its hint and a path, which its readers don't read.
  const claudeInitialize = {
    'models': [
      {
        'value': 'haiku',
        'displayName': 'Haiku',
        'supportsEffort': false,
        'supportedEffortLevels': <String>[],
      },
    ],
    'commands': [
      {
        'name': 'compact',
        'description': 'Clear the conversation, keeping a summary',
        'argumentHint': '<instructions>',
        'path': '/home/madeup/.claude/commands/compact.md',
      },
    ],
  };

  group(
    'Given Claude\'s lists\' talk (S230): its initialize answer holding its command compact, its /skills menu\'s row probe-pineapple from the project, advertised, and its built-in skill simplify, each with its path,',
    () {
      group('when it is sanitized,', () {
        late String sanitized;

        setUpAll(() {
          sanitized = sanitizer.conversation(
            [
              claudeControl('ruddr-1', 'initialize', claudeInitialize),
              claudeControl('ruddr-2', 'get_skills_dialog', {
                'skills': [
                  {
                    'name': 'probe-pineapple',
                    'display_name': 'probe-pineapple',
                    'advertised': true,
                    'source': 'project',
                    'path': '/home/madeup/work/.claude/skills/probe-pineapple',
                  },
                ],
              }),
              claudeControl('ruddr-3', 'reload_skills', {
                'skills': [
                  {
                    'name': 'simplify',
                    'builtin': true,
                    'path': '/home/madeup/.claude/skills/simplify',
                  },
                ],
              }),
            ].join('\n'),
            const {},
          );
        });

        test(
          'then its initialize keeps its command\'s name, description and hint, and not its path.',
          () {
            expect((answerTo(sanitized, 'ruddr-1') as Map)['commands'], [
              {
                'name': 'compact',
                'description': 'Clear the conversation, keeping a summary',
                'argumentHint': '<instructions>',
              },
            ]);
          },
        );

        test(
          'then its menu\'s row keeps its name, its display name, whether it\'s advertised and where it comes from, and not its path.',
          () {
            expect(answerTo(sanitized, 'ruddr-2'), {
              'skills': [
                {
                  'name': 'probe-pineapple',
                  'display_name': 'probe-pineapple',
                  'advertised': true,
                  'source': 'project',
                },
              ],
            });
          },
        );

        test(
          'then its built-in skill keeps its name and that it\'s built in, and not its path.',
          () {
            expect(answerTo(sanitized, 'ruddr-3'), {
              'skills': [
                {'name': 'simplify', 'builtin': true},
              ],
            });
          },
        );
      });
    },
  );

  test(
    'Given Claude\'s models\' talk, its initialize alone, answered with its model haiku and its command compact, '
    'when it is sanitized, '
    'then its initialize keeps its models alone, as it did before the lists (S230).',
    () {
      final sanitized = sanitizer.conversation(
        claudeControl('ruddr-1', 'initialize', claudeInitialize),
        const {},
      );

      expect(answerTo(sanitized, 'ruddr-1'), {
        'models': claudeInitialize['models'],
      });
    },
  );

  test(
    'Given Codex\'s skills/list answer (S230): for its folder, the skill probe-pineapple from the repository, on, with its path and its interface, '
    'when it is sanitized, '
    'then the skill keeps its name, description, short description, scope and whether it\'s on, and neither its folder nor its path.',
    () {
      final sanitized = sanitizer.conversation(
        [
          jsonEncode({
            'in': jsonEncode({'id': 2, 'method': 'skills/list', 'params': {}}),
          }),
          jsonEncode({
            'out': jsonEncode({
              'id': 2,
              'result': {
                'data': [
                  {
                    'cwd': '/home/madeup/work',
                    'skills': [
                      {
                        'name': 'probe-pineapple',
                        'description': 'Reply with the word PINEAPPLE.',
                        'shortDescription': 'PINEAPPLE',
                        'scope': 'repo',
                        'enabled': true,
                        'path':
                            '/home/madeup/work/.agents/skills/probe-pineapple/SKILL.md',
                        'interface': {'displayName': 'Pineapple'},
                      },
                    ],
                    'errors': <Object?>[],
                  },
                ],
              },
            }),
          }),
        ].join('\n'),
        const {},
      );

      expect(answerTo(sanitized, 2), {
        'data': [
          {
            'skills': [
              {
                'name': 'probe-pineapple',
                'description': 'Reply with the word PINEAPPLE.',
                'shortDescription': 'PINEAPPLE',
                'scope': 'repo',
                'enabled': true,
              },
            ],
          },
        ],
      });
    },
  );

  test(
    'Given Cursor\'s available_commands_update for its session (S230): its command probe-mango, with its description, its input\'s hint and a field it doesn\'t read, '
    'when it is sanitized, '
    'then the notification keeps the command\'s name, description and hint alone, and not its session.',
    () {
      final sanitized = sanitizer.conversation(
        jsonEncode({
          'out': jsonEncode({
            'jsonrpc': '2.0',
            'method': 'session/update',
            'params': {
              'sessionId': '0f1e',
              'update': {
                'sessionUpdate': 'available_commands_update',
                'availableCommands': [
                  {
                    'name': 'probe-mango',
                    'description': 'Reply with the word MANGO.',
                    'input': {'hint': '<fruit>'},
                    '_meta': {'source': 'project'},
                  },
                ],
              },
            },
          }),
        }),
        const {},
      );

      expect(jsonDecode((jsonDecode(sanitized) as Map)['out'] as String), {
        'method': 'session/update',
        'params': {
          'update': {
            'sessionUpdate': 'available_commands_update',
            'availableCommands': [
              {
                'name': 'probe-mango',
                'description': 'Reply with the word MANGO.',
                'input': {'hint': '<fruit>'},
              },
            ],
          },
        },
      });
    },
  );

  test(
    'Given Cursor\'s stop hook\'s input (S276): its conversation, generation, model, status, tokens, folders and your email, '
    'when it is sanitized as a hook\'s, '
    'then it keeps its event, its generation, its model and its tokens alone, which its hook reads.',
    () {
      final sanitized = sanitizer.hook({
        'conversation_id': 'c0ffee00-0000-4000-8000-000000000008',
        'generation_id': 'g1',
        'model': 'gpt-5.6-luna-low',
        'status': 'completed',
        'loop_count': 0,
        'input_tokens': 19560,
        'output_tokens': 92,
        'cache_read_tokens': 9672,
        'cache_write_tokens': 9882,
        'session_id': 'c0ffee00-0000-4000-8000-000000000008',
        'hook_event_name': 'stop',
        'cursor_version': '2026.11.22-e9042b2',
        'workspace_roots': ['/home/madeup/work'],
        'user_email': 'owner@example.com',
        'transcript_path': null,
      });

      expect(sanitized, {
        'hook_event_name': 'stop',
        'generation_id': 'g1',
        'model': 'gpt-5.6-luna-low',
        'input_tokens': 19560,
        'output_tokens': 92,
        'cache_read_tokens': 9672,
        'cache_write_tokens': 9882,
      });
    },
  );

  test(
    'Given Cursor\'s input to its hook as a shell command is about to run (S276): its command, folder, tool call, folders and your email, '
    'when it is sanitized as a hook\'s, '
    'then it keeps its event and its tool call alone, which its hook reads.',
    () {
      final sanitized = sanitizer.hook({
        'conversation_id': 'c0ffee00-0000-4000-8000-000000000008',
        'generation_id': 'g1',
        'model': 'gpt-5.6-luna',
        'command': 'ls -1 | wc -l',
        'cwd': '/home/madeup/work',
        'sandbox': false,
        'tool_use_id': 'c1',
        'session_id': 'c0ffee00-0000-4000-8000-000000000008',
        'hook_event_name': 'beforeShellExecution',
        'cursor_version': '2026.11.22-e9042b2',
        'workspace_roots': ['/home/madeup/work'],
        'user_email': 'owner@example.com',
        'transcript_path': null,
      });

      expect(sanitized, {
        'hook_event_name': 'beforeShellExecution',
        'tool_use_id': 'c1',
      });
    },
  );
}
