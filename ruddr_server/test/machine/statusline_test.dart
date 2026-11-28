import 'dart:convert';

import 'package:test/test.dart';

import 'support/status_line.dart';

/// Claude's status line (S47, S48; SPEC §23; machine.md, S47's and S48's
/// answers): in an agent the server launched, `hooks/statusline.sh` labels
/// its terminal `ruddr.limits` with its input's windows alone, at most once
/// a minute, and only as they change, dated then (S222), and `ruddr.model`
/// and `ruddr.effort` at once when either changed, and runs your own
/// status line, as your settings pick it, with the same input.
void main() {
  /// Claude's input with its five hours [fiveHours]% used and its week
  /// [week]%, Fable's own week 29%, and a field the windows aren't, in the
  /// project [project].
  Map<String, Object?> inputWith(
    String project, {
    required int fiveHours,
    required int week,
  }) => {
    'session_id': 'status-line',
    'cwd': project,
    'workspace': {'current_dir': project, 'project_dir': project},
    'model': {'id': 'claude-haiku-5-5', 'display_name': 'Haiku 5.5'},
    'rate_limits': {
      'five_hour': {'used_percentage': fiveHours, 'resets_at': 1794830400},
      'seven_day': {'used_percentage': week, 'resets_at': 1795132800},
      'model_scoped': [
        {
          'display_name': 'Fable',
          'utilization': 29,
          'resets_at': '2026-11-15T00:00:00Z',
        },
      ],
      'overage': {'enabled': false},
    },
  };

  const yours = r'cat > "$PROBE_ROOT/yours"; echo your line';

  /// Claude's input on [model] at [effort], none for a model that takes
  /// none, in the project [project], before its first answer: no rate
  /// limits yet.
  Map<String, Object?> onModel(
    String project, {
    required String model,
    required String? effort,
  }) => {
    'cwd': project,
    'workspace': {'project_dir': project},
    'model': {'id': model, 'display_name': model},
    'effort': effort == null ? null : {'level': effort},
    'rate_limits': null,
  };

  group(
    'Given the status line of an agent the server launched, with yours in your settings,',
    () {
      late StatusLine statusLine;
      late Map<String, Object?> input;
      late StatusLineRun run;

      setUpAll(() async {
        statusLine = await StatusLine.create(yours: yours);
        input = inputWith(statusLine.project, fiveHours: 12, week: 36);
      });

      group(
        'when Claude runs it at second 1000 with its five hours 12% used, its week 36% and Fable\'s 29%,',
        () {
          setUpAll(() async {
            run = await statusLine.run(input, now: 1000);
          });

          test(
            'then it labels its terminal `ruddr.limits` with the windows alone, at 1000.',
            () {
              expect(run.limits, [
                [
                  't7',
                  {
                    'at': 1000,
                    'five_hour': {
                      'used_percentage': 12,
                      'resets_at': 1794830400,
                    },
                    'seven_day': {
                      'used_percentage': 36,
                      'resets_at': 1795132800,
                    },
                    'model_scoped': [
                      {
                        'display_name': 'Fable',
                        'utilization': 29,
                        'resets_at': '2026-11-15T00:00:00Z',
                      },
                    ],
                  },
                ],
              ]);
            },
          );

          test('then yours gets the same input.', () {
            expect(jsonDecode(run.yours!), input);
          });

          test('then it prints your line, and ends as yours did.', () {
            expect([run.output, run.exitCode], ['your line\n', 0]);
          });
        },
      );
    },
  );

  group(
    'Given the status line of an agent the server launched, which labelled its windows at second 1000,',
    () {
      late StatusLine statusLine;

      setUp(() async {
        statusLine = await StatusLine.create(yours: yours);
        await statusLine.run(
          inputWith(statusLine.project, fiveHours: 12, week: 36),
          now: 1000,
        );
      });

      test(
        'when Claude runs it at second 1059 with its week at 37%, '
        'then it labels nothing, and still prints your line.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 37),
            now: 1059,
          );

          expect([run.calls, run.output], [<Object?>[], 'your line\n']);
        },
      );

      test(
        'when Claude runs it at second 1060 with its week at 37%, '
        'then it labels its week at 37%, a minute on.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 37),
            now: 1060,
          );

          expect(
            [
              for (final [_, limits as Map] in run.limits)
                [limits['at'], limits['seven_day']],
            ],
            [
              [
                1060,
                {'used_percentage': 37, 'resets_at': 1795132800},
              ],
            ],
          );
        },
      );

      test(
        'when Claude draws it again at second 1100 with the same windows, as an idle chat\'s line is drawn when a message goes into it, '
        'then it labels nothing: its label keeps second 1000, when its windows last changed.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 36),
            now: 1100,
          );

          expect([run.calls, run.output], [<Object?>[], 'your line\n']);
        },
      );

      test(
        'when Claude runs it at second 1100 with its week at 7%, as a plan raised within the week gives, '
        'then it labels its week at 7% at once, at 1100.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 7),
            now: 1100,
          );

          expect(
            [
              for (final [_, limits as Map] in run.limits)
                [limits['at'], limits['seven_day']],
            ],
            [
              [
                1100,
                {'used_percentage': 7, 'resets_at': 1795132800},
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the status lines of two chats the server launched, chat t8\'s, idle since, which labelled its week 37% used at second 1000, and chat t7\'s, at work, which labelled its week 38% at second 1030,',
    () {
      late StatusLine statusLine;

      setUp(() async {
        statusLine = await StatusLine.create(yours: yours);
        await statusLine.run(
          inputWith(statusLine.project, fiveHours: 12, week: 37),
          now: 1000,
          terminal: 't8',
        );
        await statusLine.run(
          inputWith(statusLine.project, fiveHours: 12, week: 38),
          now: 1030,
        );
      });

      test(
        'when chat t8\'s line is drawn again at second 1100 with its week still 37%, '
        'then it labels nothing, so chat t7\'s 38% of second 1030 stays the newest.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 37),
            now: 1100,
            terminal: 't8',
          );

          expect(run.limits, isEmpty);
        },
      );
    },
  );

  group(
    'Given the status lines of two chats the server launched, chat t8\'s, which labelled its week 70% used at second 1000 and drew it 71% at second 1020, within the minute, and chat t7\'s, which labelled its week 72% at second 1030,',
    () {
      late StatusLine statusLine;

      setUp(() async {
        statusLine = await StatusLine.create(yours: yours);
        await statusLine.run(
          inputWith(statusLine.project, fiveHours: 12, week: 70),
          now: 1000,
          terminal: 't8',
        );
        await statusLine.run(
          inputWith(statusLine.project, fiveHours: 12, week: 71),
          now: 1020,
          terminal: 't8',
        );
        await statusLine.run(
          inputWith(statusLine.project, fiveHours: 12, week: 72),
          now: 1030,
        );
      });

      test(
        'when chat t8\'s line is drawn again at second 1060 with its week still 71%, '
        'then it labels its week 71% at 1020, when it first drew it, older than chat t7\'s 72%.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 71),
            now: 1060,
            terminal: 't8',
          );

          expect(
            [
              for (final [terminal, limits as Map] in run.limits)
                [terminal, limits['at'], limits['seven_day']],
            ],
            [
              [
                't8',
                1020,
                {'used_percentage': 71, 'resets_at': 1795132800},
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the status line of an agent the server launched, which labelled its week 70% used at second 1000, and drew it 71% at second 1060 while hc refused its label,',
    () {
      late StatusLine statusLine;

      setUp(() async {
        statusLine = await StatusLine.create(yours: yours);
        await statusLine.run(
          inputWith(statusLine.project, fiveHours: 12, week: 70),
          now: 1000,
        );
        await statusLine.hcRefuses(true);
        await statusLine.run(
          inputWith(statusLine.project, fiveHours: 12, week: 71),
          now: 1060,
        );
        await statusLine.hcRefuses(false);
      });

      test(
        'when Claude draws it again at second 1120 with its week still 71%, hc taking labels again, '
        'then it labels its week 71% at 1060, when it first drew it.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 71),
            now: 1120,
          );

          expect(
            [
              for (final [_, limits as Map] in run.limits)
                [limits['at'], limits['seven_day']],
            ],
            [
              [
                1060,
                {'used_percentage': 71, 'resets_at': 1795132800},
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the status line of an agent the server launched, which labelled its week 36% used at second 1000, then took the update, its stamp holding that time alone, as one from before S222 holds it,',
    () {
      late StatusLine statusLine;

      setUp(() async {
        statusLine = await StatusLine.create(yours: yours);
        await statusLine.run(
          inputWith(statusLine.project, fiveHours: 12, week: 36),
          now: 1000,
        );
        await statusLine.stampedBeforeS222('t7', at: 1000);
      });

      test(
        'when Claude draws it at second 1100 with its week still 36% used, '
        'then it labels nothing: the label it left stands.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 36),
            now: 1100,
          );

          expect(run.limits, isEmpty);
        },
      );

      test(
        'when Claude draws it at second 1100 with its week at 37%, '
        'then it labels its week at 37%, at 1100.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 37),
            now: 1100,
          );

          expect(
            [
              for (final [_, limits as Map] in run.limits)
                [limits['at'], limits['seven_day']],
            ],
            [
              [
                1100,
                {'used_percentage': 37, 'resets_at': 1795132800},
              ],
            ],
          );
        },
      );

      test(
        'when Claude draws it at second 1100 with its week still 36% used, then at second 1200 with its week at 37%, '
        'then it labels its week at 37%, at 1200.',
        () async {
          await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 36),
            now: 1100,
          );
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 37),
            now: 1200,
          );

          expect(
            [
              for (final [_, limits as Map] in run.limits)
                [limits['at'], limits['seven_day']],
            ],
            [
              [
                1200,
                {'used_percentage': 37, 'resets_at': 1795132800},
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the status line of an agent the server launched, which labelled its week 70% used at second 1000, drew it 71% at second 1020, and 70% again at second 1040, within the minute,',
    () {
      late StatusLine statusLine;

      setUp(() async {
        statusLine = await StatusLine.create(yours: yours);
        for (final (week, now) in [(70, 1000), (71, 1020), (70, 1040)]) {
          await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: week),
            now: now,
          );
        }
      });

      test(
        'when Claude draws it again at second 1060 with its week still 70%, '
        'then it labels its week 70% at 1040, when it last changed.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 70),
            now: 1060,
          );

          expect(
            [
              for (final [_, limits as Map] in run.limits)
                [limits['at'], limits['seven_day']],
            ],
            [
              [
                1040,
                {'used_percentage': 70, 'resets_at': 1795132800},
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the status line of an agent the server launched, which labelled its week 70% used at second 1000, drew it 71% at second 1020, within the minute, and drew a line with no rate limits at second 1040,',
    () {
      late StatusLine statusLine;

      setUp(() async {
        statusLine = await StatusLine.create(yours: yours);
        await statusLine.run(
          inputWith(statusLine.project, fiveHours: 12, week: 70),
          now: 1000,
        );
        await statusLine.run(
          inputWith(statusLine.project, fiveHours: 12, week: 71),
          now: 1020,
        );
        await statusLine.run({
          'cwd': statusLine.project,
          'workspace': {'project_dir': statusLine.project},
          'rate_limits': null,
        }, now: 1040);
      });

      test(
        'when Claude draws it again at second 1060 with its week still 71%, '
        'then it labels its week 71% at 1020, when it first drew it.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 71),
            now: 1060,
          );

          expect(
            [
              for (final [_, limits as Map] in run.limits)
                [limits['at'], limits['seven_day']],
            ],
            [
              [
                1020,
                {'used_percentage': 71, 'resets_at': 1795132800},
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the status line of an agent the server launched, with yours in your settings,',
    () {
      late StatusLine statusLine;

      setUpAll(() async {
        statusLine = await StatusLine.create(yours: yours);
      });

      test(
        'when Claude runs it before its first answer, its rate limits null, '
        'then it labels nothing, and prints your line.',
        () async {
          final run = await statusLine.run({
            'cwd': statusLine.project,
            'workspace': {'project_dir': statusLine.project},
            'rate_limits': null,
          }, now: 1000);

          expect([run.calls, run.output], [<Object?>[], 'your line\n']);
        },
      );
    },
  );

  group(
    'Given the status line in a Claude session without RUDDR_AGENT, as one the server didn\'t launch, with yours in your settings,',
    () {
      late StatusLine statusLine;

      setUpAll(() async {
        statusLine = await StatusLine.create(yours: yours);
      });

      test(
        'when Claude runs it with its week 36% used, '
        'then it labels nothing, and prints your line.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 36),
            now: 1000,
            launched: false,
          );

          expect([run.calls, run.output], [<Object?>[], 'your line\n']);
        },
      );
    },
  );

  group(
    'Given the status line of an agent the server launched before the rename, '
    'as COMMAND_AGENT and COMMAND_HOOKS mark it,',
    () {
      late StatusLine statusLine;

      setUpAll(() async {
        statusLine = await StatusLine.create(yours: yours);
      });

      test(
        'when Claude runs it with its week 36% used, '
        'then it labels its terminal with its week.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 36),
            now: 1000,
            launchedBefore: true,
          );

          expect(
            [
              for (final [terminal, limits as Map] in run.limits)
                [terminal, limits['seven_day']],
            ],
            [
              [
                't7',
                {'used_percentage': 36, 'resets_at': 1795132800},
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the status line of an agent the server launched, with yours in your settings, '
    'and the project\'s own in its local settings,',
    () {
      late StatusLine statusLine;

      setUpAll(() async {
        statusLine = await StatusLine.create(
          yours: yours,
          projectsLocal: 'echo "the project\'s line"',
        );
      });

      test(
        'when Claude runs it, '
        'then it prints the project\'s line: Claude picks the project\'s first.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 36),
            now: 1000,
          );

          expect([run.output, run.yours], ["the project's line\n", null]);
        },
      );
    },
  );

  group(
    'Given the status line of an agent the server launched, with yours printing the input it gets, as `cat` does,',
    () {
      late StatusLine statusLine;

      setUpAll(() async {
        statusLine = await StatusLine.create(yours: 'cat');
      });

      test(
        'when Claude runs it on its input ending in two newlines, '
        'then it prints that input byte for byte, its newlines included.',
        () async {
          final input = inputWith(statusLine.project, fiveHours: 12, week: 36);

          final run = await statusLine.run(input, now: 1000, ending: '\n\n');

          expect(run.output, '${jsonEncode(input)}\n\n');
        },
      );
    },
  );

  group(
    'Given the status line of an agent the server launched, with no status line of yours,',
    () {
      late StatusLine statusLine;

      setUpAll(() async {
        statusLine = await StatusLine.create();
      });

      test(
        'when Claude runs it with its week 36% used, '
        'then it labels its week, prints nothing, and ends with 0.',
        () async {
          final run = await statusLine.run(
            inputWith(statusLine.project, fiveHours: 12, week: 36),
            now: 1000,
          );

          expect(
            [run.limits.length, run.output, run.exitCode],
            [1, '', 0],
          );
        },
      );
    },
  );

  group(
    'Given the status line of an agent the server launched, with yours in your settings,',
    () {
      late StatusLine statusLine;

      setUp(() async {
        statusLine = await StatusLine.create(yours: yours);
      });

      test(
        'when Claude first runs it on claude-haiku-5-5 at low, '
        'then it labels its terminal with that model and effort.',
        () async {
          final run = await statusLine.run(
            onModel(
              statusLine.project,
              model: 'claude-haiku-5-5',
              effort: 'low',
            ),
            now: 1000,
          );

          expect(run.choices, [
            ['t7', 'ruddr.model', 'claude-haiku-5-5'],
            ['t7', 'ruddr.effort', 'low'],
          ]);
        },
      );
    },
  );

  group(
    'Given the status line of an agent the server launched, which labelled claude-haiku-5-5 at low at second 1000,',
    () {
      late StatusLine statusLine;

      setUp(() async {
        statusLine = await StatusLine.create(yours: yours);
        await statusLine.run(
          onModel(statusLine.project, model: 'claude-haiku-5-5', effort: 'low'),
          now: 1000,
        );
      });

      test(
        'when Claude runs it at second 1001 at effort medium, as after /effort medium, '
        'then it labels that model and medium at once.',
        () async {
          final run = await statusLine.run(
            onModel(
              statusLine.project,
              model: 'claude-haiku-5-5',
              effort: 'medium',
            ),
            now: 1001,
          );

          expect(run.choices, [
            ['t7', 'ruddr.model', 'claude-haiku-5-5'],
            ['t7', 'ruddr.effort', 'medium'],
          ]);
        },
      );

      test(
        'when Claude runs it at second 1001 on claude-haiku-4-5, which takes no effort, as after /model, '
        'then it labels that model, and an empty effort, which removes its label.',
        () async {
          final run = await statusLine.run(
            onModel(
              statusLine.project,
              model: 'claude-haiku-4-5',
              effort: null,
            ),
            now: 1001,
          );

          expect(run.choices, [
            ['t7', 'ruddr.model', 'claude-haiku-4-5'],
            ['t7', 'ruddr.effort', ''],
          ]);
        },
      );

      test(
        'when Claude runs it at second 1001 on claude-haiku-5-5 at low again, '
        'then it labels nothing, and still prints your line.',
        () async {
          final run = await statusLine.run(
            onModel(
              statusLine.project,
              model: 'claude-haiku-5-5',
              effort: 'low',
            ),
            now: 1001,
          );

          expect([run.calls, run.output], [<Object?>[], 'your line\n']);
        },
      );
    },
  );
}
