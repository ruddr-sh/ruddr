import 'dart:convert';

import 'package:test/test.dart';

import 'support/status_line.dart';

/// Claude's status line (S47, S48; SPEC §23; machine.md, S47's and S48's
/// answers): in an agent the server launched, `hooks/statusline.sh` labels
/// its terminal `ruddr.limits` with its input's windows alone, at most once
/// a minute, and `ruddr.model` and `ruddr.effort` at once when either
/// changed, and runs your own status line, as your settings pick it, with
/// the same input.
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
