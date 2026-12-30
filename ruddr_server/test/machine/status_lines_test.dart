import 'dart:async';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/status_lines.dart';

/// Claude's status line as the server takes it (S268; S222, S48; SPEC §23):
/// its hook sends each line as it came, and the server labels the line's
/// terminal `ruddr.limits` with its windows alone, at most once a minute,
/// and only as they change or a newer answer brings the same, dated by that
/// answer (S823; figures_dated_test.dart), as the line first drew them where
/// none is known, as here unless said, and `ruddr.model` and `ruddr.effort`
/// at once when either changed, with when that line came (S989). A line drawn again with
/// nothing changed labels nothing.
void main() {
  /// Claude's line with its five hours [fiveHours]% used and its week
  /// [week]%, Fable's own week 29%, a field the windows aren't, on
  /// claude-haiku-5-5, which names no effort; its five hours end at second
  /// [resets].
  Map<String, Object?> lineWith({
    required int fiveHours,
    required int week,
    int resets = 1794830400,
  }) => {
    'session_id': 'status-line',
    'cwd': '/work',
    'workspace': {'current_dir': '/work', 'project_dir': '/work'},
    'model': {'id': 'claude-haiku-5-5', 'display_name': 'Haiku 5.5'},
    'rate_limits': {
      'five_hour': {'used_percentage': fiveHours, 'resets_at': resets},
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

  /// Claude's line on [model] at [effort], none for a model that takes
  /// none, before its first answer: no rate limits yet.
  Map<String, Object?> onModel({
    required String model,
    required String? effort,
  }) => {
    'cwd': '/work',
    'workspace': {'project_dir': '/work'},
    'model': {'id': model, 'display_name': model},
    'effort': effort == null ? null : {'level': effort},
    'rate_limits': null,
  };

  /// [limits]' time and week, as `[at, seven_day]` each.
  List<List<Object?>> weeksOf(List<List<Object?>> limits) => [
    for (final [_, limits as Map] in limits)
      [limits['at'], limits['seven_day']],
  ];

  group('Given the status lines the server takes, none yet from terminal t7,', () {
    late StatusLineWorld world;
    late List<List<Object>> calls;

    setUpAll(() async {
      world = StatusLineWorld();
    });

    group(
      'when its first line comes at second 1000 with its five hours 12% used, its week 36% and Fable\'s 29%, on claude-haiku-5-5,',
      () {
        setUpAll(() async {
          calls = await world.take(
            lineWith(fiveHours: 12, week: 36),
            at: 1000,
            terminal: 't7',
          );
        });

        test(
          'then it labels t7 `ruddr.limits` with the windows alone, at 1000.',
          () {
            expect(limitsOf(calls), [
              [
                't7',
                {
                  'at': 1000,
                  'five_hour': {'used_percentage': 12, 'resets_at': 1794830400},
                  'seven_day': {'used_percentage': 36, 'resets_at': 1795132800},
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

        test(
          'then it labels t7 with claude-haiku-5-5 and an empty effort, in the same call.',
          () {
            expect(
              [
                for (final [_, labels as Map] in calls)
                  [labels['ruddr.model'], labels['ruddr.effort']],
              ],
              [
                ['claude-haiku-5-5', ''],
              ],
            );
          },
        );
      },
    );
  });

  group(
    'Given the status line of terminal t7, which the server labelled with its week 36% at second 1000,',
    () {
      late StatusLineWorld world;

      setUp(() async {
        world = StatusLineWorld();
        await world.take(
          lineWith(fiveHours: 12, week: 36),
          at: 1000,
          terminal: 't7',
        );
      });

      test(
        'when its line comes at second 1059 with its week at 37%, '
        'then it labels nothing.',
        () async {
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 37),
            at: 1059,
            terminal: 't7',
          );

          expect(calls, isEmpty);
        },
      );

      test(
        'when its line comes at second 1060 with its week at 37%, '
        'then it labels its week at 37%, a minute on.',
        () async {
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 37),
            at: 1060,
            terminal: 't7',
          );

          expect(weeksOf(limitsOf(calls)), [
            [
              1060,
              {'used_percentage': 37, 'resets_at': 1795132800},
            ],
          ]);
        },
      );

      test(
        'when its line is drawn again at second 1100 with the same windows, as an idle chat\'s line is drawn when a message goes into it, '
        'then it labels nothing: its label keeps second 1000, when its windows last changed.',
        () async {
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 36),
            at: 1100,
            terminal: 't7',
          );

          expect(calls, isEmpty);
        },
      );

      test(
        'when its line comes at second 1100 with its week at 7%, as a plan raised within the week gives, '
        'then it labels its week at 7% at once, at 1100.',
        () async {
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 7),
            at: 1100,
            terminal: 't7',
          );

          expect(weeksOf(limitsOf(calls)), [
            [
              1100,
              {'used_percentage': 7, 'resets_at': 1795132800},
            ],
          ]);
        },
      );

      test(
        'when a line that isn\'t JSON comes at second 1100, '
        'then it labels nothing.',
        () async {
          final calls = await world.take(
            '{"model": ',
            at: 1100,
            terminal: 't7',
          );

          expect(calls, isEmpty);
        },
      );
    },
  );

  group(
    'Given the status lines of two chats, t8\'s, idle since, which the server labelled with its week 37% at second 1000, and t7\'s, at work, labelled with its week 38% at second 1030,',
    () {
      late StatusLineWorld world;

      setUp(() async {
        world = StatusLineWorld();
        await world.take(
          lineWith(fiveHours: 12, week: 37),
          at: 1000,
          terminal: 't8',
        );
        await world.take(
          lineWith(fiveHours: 12, week: 38),
          at: 1030,
          terminal: 't7',
        );
      });

      test(
        'when t8\'s line is drawn again at second 1100 with its week still 37%, '
        'then it labels nothing, so t7\'s 38% of second 1030 stays the newest.',
        () async {
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 37),
            at: 1100,
            terminal: 't8',
          );

          expect(calls, isEmpty);
        },
      );
    },
  );

  group(
    'Given the status line of terminal t7, which the server labelled with its week 36% at second 1000, the second of its agent\'s last answer, its five hours begun at 600,',
    () {
      late StatusLineWorld world;
      late int answered;

      setUp(() async {
        answered = 1000;
        world = StatusLineWorld(
          answeredAt: (_, _) async => DateTime.fromMillisecondsSinceEpoch(
            answered * 1000,
            isUtc: true,
          ),
        );
        await world.take(
          lineWith(fiveHours: 12, week: 36, resets: 18600),
          at: 1000,
          terminal: 't7',
        );
      });

      test(
        'when its line is drawn again at second 1100 with the same windows and no answer since, '
        'then it labels nothing.',
        () async {
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 36, resets: 18600),
            at: 1100,
            terminal: 't7',
          );

          expect(calls, isEmpty);
        },
      );

      test(
        'when its agent\'s answer of second 1090 leaves its windows the same, and its line is drawn at 1100, '
        'then it labels its week 36% at 1090.',
        () async {
          answered = 1090;
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 36, resets: 18600),
            at: 1100,
            terminal: 't7',
          );

          expect(weeksOf(limitsOf(calls)), [
            [
              1090,
              {'used_percentage': 36, 'resets_at': 1795132800},
            ],
          ]);
        },
      );
    },
  );

  group(
    'Given the status line of terminal t7, drawn at second 1000 with its week 20%, and labelled only at 1060, once its agent\'s transcript was read,',
    () {
      late StatusLineWorld world;

      setUp(() async {
        final read = Completer<DateTime?>();
        final asked = Completer<void>();
        world = StatusLineWorld(
          answeredAt: (terminal, _) {
            if (terminal != 't7') return Future.value();
            if (!asked.isCompleted) asked.complete();
            return read.future;
          },
        );
        final first = world.take(
          lineWith(fiveHours: 12, week: 20),
          at: 1000,
          terminal: 't7',
        );
        await untilDone(asked.future, 't7\'s transcript to be asked for');
        // Another terminal's line, by which its clock comes to 1060.
        await world.take('{}', at: 1060, terminal: 't8');
        read.complete(
          DateTime.fromMillisecondsSinceEpoch(1000000, isUtc: true),
        );
        await first;
      });

      test(
        'when its line comes at second 1070 with its week at 22%, '
        'then it labels nothing: a minute hasn\'t passed since hc took its label.',
        () async {
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 22),
            at: 1070,
            terminal: 't7',
          );

          expect(limitsOf(calls), isEmpty);
        },
      );
    },
  );

  group(
    'Given the status lines of two chats, t8\'s, which the server labelled with its week 70% at second 1000 and which drew it 71% at second 1020, within the minute, and t7\'s, labelled with its week 72% at second 1030,',
    () {
      late StatusLineWorld world;

      setUp(() async {
        world = StatusLineWorld();
        await world.take(
          lineWith(fiveHours: 12, week: 70),
          at: 1000,
          terminal: 't8',
        );
        await world.take(
          lineWith(fiveHours: 12, week: 71),
          at: 1020,
          terminal: 't8',
        );
        await world.take(
          lineWith(fiveHours: 12, week: 72),
          at: 1030,
          terminal: 't7',
        );
      });

      test(
        'when t8\'s line is drawn again at second 1060 with its week still 71%, '
        'then it labels t8\'s week 71% at 1020, when it first drew it, older than t7\'s 72%.',
        () async {
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 71),
            at: 1060,
            terminal: 't8',
          );

          expect(
            [
              for (final [terminal, limits as Map] in limitsOf(calls))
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
    'Given the status line of terminal t7, which the server labelled with its week 70% at second 1000, and which drew it 71% at second 1060 while hc refused its label,',
    () {
      late StatusLineWorld world;

      setUp(() async {
        world = StatusLineWorld();
        await world.take(
          lineWith(fiveHours: 12, week: 70),
          at: 1000,
          terminal: 't7',
        );
        world.refuses = true;
        await world.take(
          lineWith(fiveHours: 12, week: 71),
          at: 1060,
          terminal: 't7',
        );
        world.refuses = false;
      });

      test(
        'when its line is drawn again at second 1120 with its week still 71%, hc taking labels again, '
        'then it labels its week 71% at 1060, when it first drew it.',
        () async {
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 71),
            at: 1120,
            terminal: 't7',
          );

          expect(weeksOf(limitsOf(calls)), [
            [
              1060,
              {'used_percentage': 71, 'resets_at': 1795132800},
            ],
          ]);
        },
      );
    },
  );

  group(
    'Given the status line of terminal t7, which the server labelled with its week 70% at second 1000, and which drew it 71% at second 1020, and 70% again at second 1040, within the minute,',
    () {
      late StatusLineWorld world;

      setUp(() async {
        world = StatusLineWorld();
        await world.take(
          lineWith(fiveHours: 12, week: 70),
          at: 1000,
          terminal: 't7',
        );
        await world.take(
          lineWith(fiveHours: 12, week: 71),
          at: 1020,
          terminal: 't7',
        );
        await world.take(
          lineWith(fiveHours: 12, week: 70),
          at: 1040,
          terminal: 't7',
        );
      });

      test(
        'when its line is drawn again at second 1060 with its week still 70%, '
        'then it labels its week 70% at 1040, when it last changed.',
        () async {
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 70),
            at: 1060,
            terminal: 't7',
          );

          expect(weeksOf(limitsOf(calls)), [
            [
              1040,
              {'used_percentage': 70, 'resets_at': 1795132800},
            ],
          ]);
        },
      );
    },
  );

  group(
    'Given the status line of terminal t7, which the server labelled with its week 70% at second 1000, and which drew it 71% at second 1020, within the minute, and a line with no rate limits at second 1040,',
    () {
      late StatusLineWorld world;

      setUp(() async {
        world = StatusLineWorld();
        await world.take(
          lineWith(fiveHours: 12, week: 70),
          at: 1000,
          terminal: 't7',
        );
        await world.take(
          lineWith(fiveHours: 12, week: 71),
          at: 1020,
          terminal: 't7',
        );
        await world.take(
          {'cwd': '/work', 'rate_limits': null},
          at: 1040,
          terminal: 't7',
        );
      });

      test(
        'when its line is drawn again at second 1060 with its week still 71%, '
        'then it labels its week 71% at 1020, when it first drew it.',
        () async {
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 71),
            at: 1060,
            terminal: 't7',
          );

          expect(weeksOf(limitsOf(calls)), [
            [
              1020,
              {'used_percentage': 71, 'resets_at': 1795132800},
            ],
          ]);
        },
      );
    },
  );

  group(
    'Given the status lines the server takes, none yet from terminal t7,',
    () {
      late StatusLineWorld world;

      setUp(() async {
        world = StatusLineWorld();
      });

      test(
        'when its first line comes before Claude\'s first answer, its rate limits null and no model named, '
        'then it labels nothing.',
        () async {
          final calls = await world.take(
            {'cwd': '/work', 'rate_limits': null},
            at: 1000,
            terminal: 't7',
          );

          expect(calls, isEmpty);
        },
      );

      test(
        'when its first line comes on claude-haiku-5-5 at low, '
        'then it labels t7 with that model and effort, and when it came.',
        () async {
          final calls = await world.take(
            onModel(model: 'claude-haiku-5-5', effort: 'low'),
            at: 1000,
            terminal: 't7',
          );

          expect(calls, [
            [
              't7',
              {
                'ruddr.model': 'claude-haiku-5-5',
                'ruddr.effort': 'low',
                'ruddr.model-at': '1970-01-01T00:16:40.000Z',
              },
            ],
          ]);
        },
      );
    },
  );

  group(
    'Given the status line of terminal t7, which the server labelled with claude-haiku-5-5 at low at second 1000,',
    () {
      late StatusLineWorld world;

      setUp(() async {
        world = StatusLineWorld();
        await world.take(
          onModel(model: 'claude-haiku-5-5', effort: 'low'),
          at: 1000,
          terminal: 't7',
        );
      });

      test(
        'when its line comes at second 1001 at effort medium, as after /effort medium, '
        'then it labels that model and medium at once, and when it came.',
        () async {
          final calls = await world.take(
            onModel(model: 'claude-haiku-5-5', effort: 'medium'),
            at: 1001,
            terminal: 't7',
          );

          expect(calls, [
            [
              't7',
              {
                'ruddr.model': 'claude-haiku-5-5',
                'ruddr.effort': 'medium',
                'ruddr.model-at': '1970-01-01T00:16:41.000Z',
              },
            ],
          ]);
        },
      );

      test(
        'when its line comes at second 1001 on claude-haiku-4-5, which takes no effort, as after /model, '
        'then it labels that model, an empty effort, which removes its label, and when it came.',
        () async {
          final calls = await world.take(
            onModel(model: 'claude-haiku-4-5', effort: null),
            at: 1001,
            terminal: 't7',
          );

          expect(calls, [
            [
              't7',
              {
                'ruddr.model': 'claude-haiku-4-5',
                'ruddr.effort': '',
                'ruddr.model-at': '1970-01-01T00:16:41.000Z',
              },
            ],
          ]);
        },
      );

      test(
        'when its line comes at second 1001 on claude-haiku-5-5 at low again, '
        'then it labels nothing.',
        () async {
          final calls = await world.take(
            onModel(model: 'claude-haiku-5-5', effort: 'low'),
            at: 1001,
            terminal: 't7',
          );

          expect(calls, isEmpty);
        },
      );
    },
  );

  group(
    'Given terminal t7, which a server before this one labelled with its week 36% at second 1000, on claude-haiku-5-5 with no effort, as after the server\'s restart,',
    () {
      late StatusLineWorld world;

      setUp(() async {
        world = StatusLineWorld();
        world.labels['t7'] = {
          'ruddr.limits':
              '{"at":1000,'
              '"five_hour":{"used_percentage":12,"resets_at":1794830400},'
              '"seven_day":{"used_percentage":36,"resets_at":1795132800},'
              '"model_scoped":[{"display_name":"Fable","utilization":29,'
              '"resets_at":"2026-11-15T00:00:00Z"}]}',
          'ruddr.model': 'claude-haiku-5-5',
        };
      });

      test(
        'when its line comes at second 1100 with the same windows and model, '
        'then it labels nothing: the labels it has stand.',
        () async {
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 36),
            at: 1100,
            terminal: 't7',
          );

          expect(calls, isEmpty);
        },
      );

      test(
        'when its line comes at second 1030 with its week at 37%, '
        'then it labels nothing: a minute hasn\'t passed since its label.',
        () async {
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 37),
            at: 1030,
            terminal: 't7',
          );

          expect(calls, isEmpty);
        },
      );
    },
  );

  group(
    'Given terminal t7, which a server before this one labelled with its week 36% at second 1000, on claude-haiku-5-5 with no effort, as after the server\'s restart, and whose line drew its week 37% at second 1030,',
    () {
      late StatusLineWorld world;

      setUp(() async {
        world = StatusLineWorld();
        world.labels['t7'] = {
          'ruddr.limits':
              '{"at":1000,'
              '"five_hour":{"used_percentage":12,"resets_at":1794830400},'
              '"seven_day":{"used_percentage":36,"resets_at":1795132800},'
              '"model_scoped":[{"display_name":"Fable","utilization":29,'
              '"resets_at":"2026-11-15T00:00:00Z"}]}',
          'ruddr.model': 'claude-haiku-5-5',
        };
        await world.take(
          lineWith(fiveHours: 12, week: 37),
          at: 1030,
          terminal: 't7',
        );
      });

      test(
        'when its line is drawn again at second 1100 with its week still 37%, '
        'then it labels its week at 37% at 1030, when it first drew it.',
        () async {
          final calls = await world.take(
            lineWith(fiveHours: 12, week: 37),
            at: 1100,
            terminal: 't7',
          );

          expect(weeksOf(limitsOf(calls)), [
            [
              1030,
              {'used_percentage': 37, 'resets_at': 1795132800},
            ],
          ]);
        },
      );
    },
  );

  group(
    'Given terminal t7, started at 1, which the server labelled with claude-haiku-5-5 at low, then gone, and a terminal hc started at 2 under the same address, with no labels,',
    () {
      late StatusLineWorld world;

      setUp(() async {
        world = StatusLineWorld();
        await world.take(
          onModel(model: 'claude-haiku-5-5', effort: 'low'),
          at: 1000,
          terminal: 't7',
        );
        world.labels['t7'] = {};
      });

      test(
        'when the new terminal\'s first line comes on claude-haiku-5-5 at low, '
        'then it labels the new terminal with that model and effort, and when it came.',
        () async {
          final calls = await world.take(
            onModel(model: 'claude-haiku-5-5', effort: 'low'),
            at: 1100,
            terminal: 't7',
            started: 2,
          );

          expect(calls, [
            [
              't7',
              {
                'ruddr.model': 'claude-haiku-5-5',
                'ruddr.effort': 'low',
                'ruddr.model-at': '1970-01-01T00:18:20.000Z',
              },
            ],
          ]);
        },
      );
    },
  );
}
