import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'package:ruddr_server/src/agents/outside_sessions.dart';

import '../../tool/contract_live.dart' show hidesOf, machineZone;
import '../../tool/sanitize_recording.dart' as sanitizer;
import '../chats/support/chat_world.dart' show scratchGit;
import '../support/scratch_files.dart';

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
    () async {
      final hides = await hidesOf('/home/madeup', '/nonexistent', const {});

      expect(
        hides[OutsideSessions.claudeProjectOf('/home/madeup')],
        OutsideSessions.claudeProjectOf('/home/someone'),
      );
    },
  );

  test(
    "Given this machine's time zone, "
    "when a live run's hides are read, "
    'then that zone stands as the stand-in, Europe/Luxembourg, in every recording they hide (L467).',
    () async {
      final zone = machineZone();
      if (zone == null) {
        markTestSkipped('this machine names no time zone');
        return;
      }

      final hides = await hidesOf('/home/madeup', '/nonexistent', const {});

      expect(hides[zone], 'Europe/Luxembourg');
    },
  );

  group('Given a home whose folders src/repos hold the project atlas,', () {
    late String home;
    late String atlas;

    setUp(() async {
      final scratch = Directory(await newScratch('sanitize-home'));
      home = '${scratch.resolveSymbolicLinksSync()}/madeup';
      atlas = '$home/src/repos/atlas';
      await Directory(atlas).create(recursive: true);
    });

    test(
      'and atlas a checkout of its own, '
      'when a recording that a live run in atlas made, naming atlas\'s notes by their path, atlas from ~ and Claude\'s name of a folder of atlas, is sanitized with that run\'s hides, '
      'then each names atlas in /home/someone/code, never src/repos (S441).',
      () async {
        await git(['init', '--quiet', atlas]);

        final hides = await hidesOf(
          home,
          '/nonexistent',
          const {},
          checkout: atlas,
        );
        final sanitized = sanitizedArguments([
          '$atlas/notes.txt',
          '~/src/repos/atlas',
          '/tmp/claude-1000/${OutsideSessions.claudeProjectOf(atlas)}/scratchpad',
        ], hides);

        expect(sanitized, [
          '/home/someone/code/atlas/notes.txt',
          '~/code/atlas',
          '/tmp/claude-1000/-home-someone-code-atlas/scratchpad',
        ]);
      },
    );

    test(
      'and atlas a checkout whose git directory is kept apart, in gitdirs/atlas.git, '
      'when a recording that a live run in atlas made, naming atlas\'s notes by their path, atlas from ~ and Claude\'s name of a folder of atlas, is sanitized with that run\'s hides, '
      'then each names atlas in /home/someone/code, never src/repos (S441).',
      () async {
        await Directory('$home/gitdirs').create();
        await git([
          'init',
          '--quiet',
          '--separate-git-dir=$home/gitdirs/atlas.git',
          atlas,
        ]);

        final hides = await hidesOf(
          home,
          '/nonexistent',
          const {},
          checkout: atlas,
        );
        final sanitized = sanitizedArguments([
          '$atlas/notes.txt',
          '~/src/repos/atlas',
          '/tmp/claude-1000/${OutsideSessions.claudeProjectOf(atlas)}/scratchpad',
        ], hides);

        expect(sanitized, [
          '/home/someone/code/atlas/notes.txt',
          '~/code/atlas',
          '/tmp/claude-1000/-home-someone-code-atlas/scratchpad',
        ]);
      },
    );

    test(
      'and atlas a checkout with a worktree inside it, at .ruddr/scratch/s1, '
      'when a recording that a live run in the worktree made, naming atlas\'s notes by their path, atlas from ~ and Claude\'s name of a folder of atlas, is sanitized with that run\'s hides, '
      'then each names atlas in /home/someone/code, never src/repos (S441).',
      () async {
        await git(['init', '--quiet', atlas]);
        await git([
          '-C',
          atlas,
          '-c',
          'user.name=Some One',
          '-c',
          'user.email=someone@example.com',
          'commit',
          '--quiet',
          '--allow-empty',
          '--message=First',
        ]);
        await git([
          '-C',
          atlas,
          'worktree',
          'add',
          '--quiet',
          '$atlas/.ruddr/scratch/s1',
        ]);

        final hides = await hidesOf(
          home,
          '/nonexistent',
          const {},
          checkout: '$atlas/.ruddr/scratch/s1',
        );
        final sanitized = sanitizedArguments([
          '$atlas/notes.txt',
          '~/src/repos/atlas',
          '/tmp/claude-1000/${OutsideSessions.claudeProjectOf(atlas)}/scratchpad',
        ], hides);

        expect(sanitized, [
          '/home/someone/code/atlas/notes.txt',
          '~/code/atlas',
          '/tmp/claude-1000/-home-someone-code-atlas/scratchpad',
        ]);
      },
    );
  });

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
    'Given Grok\'s whoami answer, printed over its lines after a line its login shell printed, naming the account it\'s logged in as, '
    'when it is sanitized, '
    'then its answer stays over its lines, indented as Grok indents it, its status and whether it\'s logged in alone, and the shell\'s line holds nothing.',
    () {
      final answer = const JsonEncoder.withIndent('  ').convert({
        'status': 'authenticated',
        'isAuthenticated': true,
        'hasAccessToken': true,
        'userInfo': {'email': 'madeup@example.com', 'firstName': 'Made'},
      });
      final recording = [
        jsonEncode({
          'argv': ['whoami', '--format', 'json'],
        }),
        jsonEncode({'out': 'Welcome to the probe\'s shell'}),
        for (final line in const LineSplitter().convert(answer))
          jsonEncode({'out': line}),
        jsonEncode({'exit': 0}),
      ].join('\n');

      final sanitized = sanitizer.conversation(recording, const {});

      expect(const LineSplitter().convert(sanitized), [
        '{"argv":["whoami","--format","json"]}',
        '{"out":""}',
        '{"out":"{"}',
        '{"out":"  \\"status\\": \\"authenticated\\","}',
        '{"out":"  \\"isAuthenticated\\": true"}',
        '{"out":"}"}',
        '{"exit":0}',
      ]);
    },
  );

  test(
    'Given Claude\'s auth status answer (S710), printed over its lines, logged in until a time, naming the account, its organisation, its plan and its folder, '
    'when it is sanitized, '
    'then its answer stays over its lines, whether it\'s logged in and a made-up time it runs out alone.',
    () {
      final answer = const JsonEncoder.withIndent('  ').convert({
        'loggedIn': true,
        'authMethod': 'made-up',
        'configDirectory': '/home/madeup/.claude',
        'loginExpiresAt': '2026-12-31T08:15:00.123Z',
        'email': 'madeup@example.com',
        'orgName': 'Madeup Org',
        'subscriptionType': 'madeup',
      });
      final recording = [
        jsonEncode({
          'argv': ['auth', 'status', '--json'],
        }),
        for (final line in const LineSplitter().convert(answer))
          jsonEncode({'out': line}),
        jsonEncode({'exit': 0}),
      ].join('\n');

      final sanitized = sanitizer.conversation(recording, const {});

      expect(const LineSplitter().convert(sanitized), [
        '{"argv":["auth","status","--json"]}',
        '{"out":"{"}',
        '{"out":"  \\"loggedIn\\": true,"}',
        '{"out":"  \\"loginExpiresAt\\": \\"2027-01-05T19:49:13.255Z\\""}',
        '{"out":"}"}',
        '{"exit":0}',
      ]);
    },
  );

  test(
    'Given Claude\'s auth status answer (S710), logged out, with no time it runs out, '
    'when it is sanitized, '
    'then it says so still.',
    () {
      final recording = jsonEncode({
        'out': jsonEncode({
          'loggedIn': false,
          'authMethod': 'none',
          'configDirectory': '/home/madeup/.claude',
          'loginExpiresAt': null,
        }),
      });

      final sanitized = sanitizer.conversation(recording, const {});

      expect(
        sanitized,
        '{"out":"{\\"loggedIn\\":false,\\"loginExpiresAt\\":null}"}\n',
      );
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
    'Given Codex\'s account/rateLimits/read answer (S363): its resets\' count, 2, and their credits, one available, expiring on 2027-01-05, with its id, title, words and when it was granted, and one redeemed that never expires, '
    'when it is sanitized, '
    'then each credit keeps its status alone, the first\'s expiry made up as a month after the first window\'s made-up reset, the second\'s null.',
    () {
      final sanitized = sanitizer.conversation(
        [
          jsonEncode({
            'in': jsonEncode({
              'id': 2,
              'method': 'account/rateLimits/read',
              'params': {'excludeResetCreditDetails': false},
            }),
          }),
          jsonEncode({
            'out': jsonEncode({
              'id': 2,
              'result': {
                'rateLimitResetCredits': {
                  'availableCount': 2,
                  'credits': [
                    {
                      'id': 'credit-made-up-1',
                      'status': 'available',
                      'resetType': 'codexRateLimits',
                      'expiresAt':
                          DateTime.utc(2027, 1, 5).millisecondsSinceEpoch ~/
                          1000,
                      'grantedAt':
                          DateTime.utc(2026, 12, 6).millisecondsSinceEpoch ~/
                          1000,
                      'title': 'A made-up reset',
                      'description': 'Made up for the test.',
                    },
                    {
                      'id': 'credit-made-up-2',
                      'status': 'redeemed',
                      'resetType': 'codexRateLimits',
                      'expiresAt': null,
                      'grantedAt':
                          DateTime.utc(2026, 11, 6).millisecondsSinceEpoch ~/
                          1000,
                    },
                  ],
                },
              },
            }),
          }),
        ].join('\n'),
        const {},
      );

      expect((answerTo(sanitized, 2) as Map)['rateLimitResetCredits'], {
        'availableCount': 2,
        'credits': [
          {
            'status': 'available',
            'expiresAt': sanitizer.madeUpResetEpoch + 30 * 86400,
          },
          {'status': 'redeemed', 'expiresAt': null},
        ],
      });
    },
  );

  test(
    'Given Codex\'s account/rateLimits/read answer (S363) whose one credit\'s status is no word but an object holding the words "Made up for the test.", '
    'when it is sanitized, '
    'then that credit keeps no status, and none of its words.',
    () {
      final sanitized = sanitizer.conversation(
        [
          jsonEncode({
            'in': jsonEncode({
              'id': 2,
              'method': 'account/rateLimits/read',
              'params': {'excludeResetCreditDetails': false},
            }),
          }),
          jsonEncode({
            'out': jsonEncode({
              'id': 2,
              'result': {
                'rateLimitResetCredits': {
                  'availableCount': 1,
                  'credits': [
                    {
                      'status': {'description': 'Made up for the test.'},
                      'expiresAt': null,
                    },
                  ],
                },
              },
            }),
          }),
        ].join('\n'),
        const {},
      );

      expect(
        ((answerTo(sanitized, 2) as Map)['rateLimitResetCredits']
            as Map)['credits'],
        [
          {'expiresAt': null},
        ],
      );
    },
  );

  group(
    'Given Antigravity\'s ACP lists\' talk (S389), its session/new answering session s-389 with its account\'s tier "Made-up Tier" and a model, '
    'and its commands\' update naming goal with its words and a made-up input hint,',
    () {
      late String recording;

      setUpAll(() {
        recording = [
          jsonEncode({
            'argv': const ['acp'],
          }),
          jsonEncode({
            'in': jsonEncode({
              'id': 2,
              'method': 'session/new',
              'params': {'cwd': '.', 'mcpServers': <Object?>[]},
            }),
          }),
          jsonEncode({
            'out': jsonEncode({
              'jsonrpc': '2.0',
              'id': 2,
              'result': {
                'sessionId': 's-389',
                '_meta': {
                  'antigravity': {
                    'tier': {'name': 'Made-up Tier', 'id': 'made-up'},
                  },
                },
                'models': {'currentModelId': 'made-up-model'},
              },
            }),
          }),
          jsonEncode({
            'out': jsonEncode({
              'jsonrpc': '2.0',
              'method': 'session/update',
              'params': {
                'sessionId': 's-389',
                'update': {
                  'sessionUpdate': 'available_commands_update',
                  'availableCommands': [
                    {
                      'name': 'goal',
                      'description': 'Run until the goal is done.',
                      'input': {'hint': 'a made-up hint'},
                    },
                  ],
                },
              },
            }),
          }),
        ].join('\n');
      });

      group('when it is sanitized,', () {
        late String sanitized;

        setUpAll(() {
          sanitized = sanitizer.conversation(recording, const {});
        });

        test('then its session/new answer keeps its session\'s id alone.', () {
          expect(answerTo(sanitized, 2), {'sessionId': 's-389'});
        });

        test(
          'then its commands\' update keeps its session and each command\'s name and words alone.',
          () {
            expect(
              jsonDecode(
                (jsonDecode(const LineSplitter().convert(sanitized).last)
                        as Map)['out']
                    as String,
              ),
              {
                'method': 'session/update',
                'params': {
                  'sessionId': 's-389',
                  'update': {
                    'sessionUpdate': 'available_commands_update',
                    'availableCommands': [
                      {
                        'name': 'goal',
                        'description': 'Run until the goal is done.',
                      },
                    ],
                  },
                },
              },
            );
          },
        );
      });
    },
  );
}

/// [arguments], a recording's program's, as the sanitizer keeps them with
/// [hides] (mechanics only).
List<Object?> sanitizedArguments(
  List<String> arguments,
  Map<String, String> hides,
) =>
    (jsonDecode(
              sanitizer.conversation(jsonEncode({'argv': arguments}), hides),
            )
            as Map)['argv']
        as List<Object?>;

/// Runs git with no settings of the machine's (mechanics only).
Future<void> git(List<String> arguments) async {
  final result = await Process.run('git', arguments, environment: scratchGit);
  if (result.exitCode != 0) {
    throw StateError('git ${arguments.join(' ')}: ${result.stderr}');
  }
}
