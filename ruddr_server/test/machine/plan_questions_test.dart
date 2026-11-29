import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/claude/claude_program.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/machine_world.dart' show secondsOf;
import 'support/plan_world.dart';
import 'support/subscriptions.dart' show checkReportingWeek;

/// The server asks a subscription's plan (S222; subscriptions.md, A
/// subscription's plan; the coordinator's answer to S222's ask): an unset
/// one once, with nothing picked, at its first reading; a set one again
/// when its readings show its allowance changed, the plan its figures
/// point to first and recommended, never for its 5 hours going, which an
/// idle subscription shows (S235); once per change, kept across a
/// restart; in the chat that read it; your answer sets it, and its row
/// setting it withdraws the question.
void main() {
  final now = DateTime.utc(2026, 11, 27, 9, 30);
  final weekEnds = DateTime.utc(2026, 11, 29, 4);
  const token = 'sk-ant-oat01-second-made-up';

  /// A status line's label of its week [weekUsed]% used, ending at
  /// [weekEnds], and its 5 hours [hoursUsed]% used until [hoursEnd] when
  /// given, read at [at].
  Map<String, Object?> readingOf(
    DateTime at, {
    required int weekUsed,
    int? hoursUsed,
    DateTime? hoursEnd,
  }) => {
    'at': secondsOf(at),
    if (hoursUsed != null)
      'five_hour': {
        'used_percentage': hoursUsed,
        'resets_at': secondsOf(hoursEnd!),
      },
    'seven_day': {
      'used_percentage': weekUsed,
      'resets_at': secondsOf(weekEnds),
    },
  };

  withServerpod(
    'The server asks a subscription\'s plan',
    (builder, _) {
      group(
        'Given Second, added with no plan, as an app from before S222 adds one, and a coordinator\'s chat on it in a project,',
        () {
          late PlanWorld world;
          late int second;
          late String chat;

          setUp(() async {
            world = await PlanWorld.start(builder, now: () => now);
            second = (await world.subscriptions.add('Second', token)).id!;
            chat = await world.chatOn(second);
          });

          group(
            'when its chat\'s status line first reads its windows, at 09:00,',
            () {
              setUp(() async {
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9), weekUsed: 20),
                );
                await until(() => world.question('p1') != null, what: 'p1');
              });

              test(
                'then one question of its plan waits for you in that chat, Pro, Max and Ultra, none recommended.',
                () {
                  expect(
                    [
                      world.question('p1')?.state,
                      world.question('p1')?.chatId,
                      world.optionsOf('p1'),
                    ],
                    [
                      DecisionState.waiting,
                      world.coordinator.chatId,
                      [('Pro', false), ('Max', false), ('Ultra', false)],
                    ],
                  );
                },
              );
            },
          );

          group(
            'when its chat\'s status line reads its windows at 09:00, and again at 09:10, and you answer Max,',
            () {
              setUp(() async {
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9), weekUsed: 20),
                );
                await until(() => world.question('p1') != null, what: 'p1');
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 10), weekUsed: 21),
                );
                await world.decisions.decisions.answer(
                  world.question('p1')!.id!,
                  version: 1,
                  options: ['B'],
                );
                await until(
                  () => world.subscriptions.byId(second)?.plan != null,
                  what: 'Second\'s plan',
                );
              });

              test(
                'then Second is on Max, its one question settled, and no other asked.',
                () {
                  expect(
                    [
                      world.subscriptions.byId(second)?.plan,
                      world.question('p1')?.state,
                      world.question('p2'),
                    ],
                    [SubscriptionPlan.max, DecisionState.settled, isNull],
                  );
                },
              );
            },
          );

          group(
            'when its chat\'s status line first reads its windows at 09:00, the server starts again, its chat reads them at 09:10, and you then answer Max to the first question,',
            () {
              setUp(() async {
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9), weekUsed: 20),
                );
                await until(() => world.question('p1') != null, what: 'p1');
                await until(
                  () => world.subscriptions.byId(second)?.planAskedAt != null,
                  what: 'its ask kept',
                );
                await world.startAgain(now: () => now);
                chat = await world.chatOn(second);
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 10), weekUsed: 21),
                );
                await world.decisions.decisions.answer(
                  world.question('p1')!.id!,
                  version: 1,
                  options: ['B'],
                );
                await until(
                  () => world.subscriptions.byId(second)?.plan != null,
                  what: 'Second\'s plan',
                );
              });

              test('then the server asked it no second time.', () {
                expect(
                  [
                    world.subscriptions.byId(second)?.plan,
                    world.question('p2'),
                  ],
                  [SubscriptionPlan.max, isNull],
                );
              });
            },
          );
        },
      );

      group(
        'Given Second on Pro, a coordinator\'s chat on it in a project, its status line reading its week 60% used at 09:00,',
        () {
          late PlanWorld world;
          late int second;
          late String chat;

          setUp(() async {
            world = await PlanWorld.start(builder, now: () => now);
            second = (await world.subscriptions.add(
              'Second',
              token,
              plan: SubscriptionPlan.pro,
            )).id!;
            chat = await world.chatOn(second);
            world.machine.limits(
              chat,
              readingOf(DateTime.utc(2026, 11, 27, 9), weekUsed: 60),
            );
            await until(
              () => world.readAtOf(second) == DateTime.utc(2026, 11, 27, 9),
              what: 'its 09:00 reading',
            );
          });

          group(
            'when it reads its week 12% used at 09:10 with the same reset, fivefold the room, as a plan raised to Max gives,',
            () {
              setUp(() async {
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 10), weekUsed: 12),
                );
                await until(() => world.question('p1') != null, what: 'p1');
              });

              test(
                'then a question of its plan waits for you, Max first and recommended, then Pro and Ultra.',
                () {
                  expect(
                    [world.question('p1')?.state, world.optionsOf('p1')],
                    [
                      DecisionState.waiting,
                      [('Max', true), ('Pro', false), ('Ultra', false)],
                    ],
                  );
                },
              );
            },
          );

          group(
            'when it reads its week 59% used at 09:10, a point\'s change, and then 12% at 09:20, both with the same reset,',
            () {
              setUp(() async {
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 10), weekUsed: 59),
                );
                await until(
                  () =>
                      world.readAtOf(second) ==
                      DateTime.utc(2026, 11, 27, 9, 10),
                  what: 'its 09:10 reading',
                );
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 20), weekUsed: 12),
                );
                await until(() => world.question('p1') != null, what: 'p1');
              });

              test(
                'then the one question asked is 09:20\'s, Max recommended: a point\'s change asks nothing.',
                () {
                  expect(world.optionsOf('p1').first, ('Max', true));
                },
              );
            },
          );

          group(
            'when it reads its week 12% used at 09:10 with the same reset, and you answer Max,',
            () {
              setUp(() async {
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 10), weekUsed: 12),
                );
                await until(() => world.question('p1') != null, what: 'p1');
                await world.decisions.decisions.answer(
                  world.question('p1')!.id!,
                  version: 1,
                  options: ['A'],
                );
                await until(
                  () =>
                      world.subscriptions.byId(second)?.plan ==
                      SubscriptionPlan.max,
                  what: 'Second on Max',
                );
              });

              test('then Second is on Max, and its question settled.', () {
                expect(
                  [
                    world.subscriptions.byId(second)?.plan,
                    world.question('p1')?.state,
                  ],
                  [SubscriptionPlan.max, DecisionState.settled],
                );
              });
            },
          );

          group(
            'when it reads its week 12% used at 09:10 with the same reset, and its row then sets Max,',
            () {
              setUp(() async {
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 10), weekUsed: 12),
                );
                await until(
                  () =>
                      world.subscriptions.byId(second)?.planQuestionId != null,
                  what: 'its question kept',
                );
                await world.questions.setPlan(second, SubscriptionPlan.max);
              });

              test('then Second is on Max, and its question is withdrawn.', () {
                expect(
                  [
                    world.subscriptions.byId(second)?.plan,
                    world.question('p1')?.state,
                  ],
                  [SubscriptionPlan.max, DecisionState.withdrawn],
                );
              });
            },
          );
        },
      );

      group(
        'Given Second on Pro, added at 09:00 with its token check reading its week 60% used, and a coordinator\'s chat on it in a project,',
        () {
          late PlanWorld world;
          late String chat;

          setUp(() async {
            world = await PlanWorld.start(
              builder,
              now: () => now,
              check: checkReportingWeek(
                usedPercent: 60,
                weekEnds: weekEnds,
                now: () => DateTime.utc(2026, 11, 27, 9),
              ).checkClaudeToken,
            );
            final second = (await world.subscriptions.add(
              'Second',
              token,
              plan: SubscriptionPlan.pro,
            )).id!;
            chat = await world.chatOn(second);
          });

          group(
            'when its chat\'s status line first reads its week 12% used at 09:10 with the same reset,',
            () {
              setUp(() async {
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 10), weekUsed: 12),
                );
                await until(() => world.question('p1') != null, what: 'p1');
              });

              test(
                'then a question of its plan waits for you, Max first and recommended.',
                () {
                  expect(world.optionsOf('p1').first, ('Max', true));
                },
              );
            },
          );
        },
      );

      group(
        'Given Second on Max, a coordinator\'s chat on it in a project, its status line reading its 5 hours 30% used until 12:00 and its week 20% at 09:00,',
        () {
          late PlanWorld world;
          late int second;
          late String chat;

          setUp(() async {
            world = await PlanWorld.start(builder, now: () => now);
            second = (await world.subscriptions.add(
              'Second',
              token,
              plan: SubscriptionPlan.max,
            )).id!;
            chat = await world.chatOn(second);
            world.machine.limits(
              chat,
              readingOf(
                DateTime.utc(2026, 11, 27, 9),
                weekUsed: 20,
                hoursUsed: 30,
                hoursEnd: DateTime.utc(2026, 11, 27, 12),
              ),
            );
            await until(
              () => world.readAtOf(second) == DateTime.utc(2026, 11, 27, 9),
              what: 'its 09:00 reading',
            );
          });

          group(
            'when it reads its week 20% used and no 5 hours at 09:10, before their reset, and then its week 16% used at 09:20 with the same reset,',
            () {
              setUp(() async {
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 10), weekUsed: 20),
                );
                await until(
                  () =>
                      world.readAtOf(second) ==
                      DateTime.utc(2026, 11, 27, 9, 10),
                  what: 'its 09:10 reading',
                );
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 20), weekUsed: 16),
                );
                await until(() => world.question('p1') != null, what: 'p1');
                await until(
                  () =>
                      world.subscriptions.byId(second)?.planQuestionId != null,
                  what: 'its question kept',
                );
              });

              test(
                'then the one question asked is 09:20\'s, Max recommended: its 5 hours going asks nothing.',
                () {
                  expect(
                    [
                      world.subscriptions.byId(second)?.planAskedAt,
                      world.optionsOf('p1').first,
                      world.question('p2'),
                    ],
                    [DateTime.utc(2026, 11, 27, 9, 20), ('Max', true), isNull],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Main, whose login names its plan Ultra in Claude\'s config, Second, added with no plan, and a coordinator\'s chat on each in a project,',
        () {
          late PlanWorld world;
          late int second;
          late String onMain;
          late String onSecond;

          setUp(() async {
            final config = await Directory.systemTemp.createTemp('config.');
            addTearDown(() => config.delete(recursive: true));
            await File('${config.path}/.claude.json').writeAsString(
              jsonEncode({
                'oauthAccount': {
                  'planDisplayName': 'Ultra',
                  'organizationRateLimitTier': 'default_claude_max_20x',
                },
              }),
            );
            world = await PlanWorld.start(
              builder,
              now: () => now,
              loginPlan: () => const ClaudeProgram().loginPlanIn({
                'CLAUDE_CONFIG_DIR': config.path,
              }, null),
            );
            second = (await world.subscriptions.add('Second', token)).id!;
            onMain = await world.chatOnMain();
            onSecond = await world.chatOn(second);
          });

          group(
            'when Main\'s chat\'s status line reads its week 20% used at 09:00, and 16% used at 09:20 with the same reset, and then Second\'s chat first reads its windows at 09:25,',
            () {
              setUp(() async {
                world.machine.limits(
                  onMain,
                  readingOf(DateTime.utc(2026, 11, 27, 9), weekUsed: 20),
                );
                await until(
                  () => world.main?.readAt == DateTime.utc(2026, 11, 27, 9),
                  what: 'Main\'s 09:00 reading',
                );
                world.machine.limits(
                  onMain,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 20), weekUsed: 16),
                );
                await until(
                  () => world.main?.readAt == DateTime.utc(2026, 11, 27, 9, 20),
                  what: 'Main\'s 09:20 reading',
                );
                world.machine.limits(
                  onSecond,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 25), weekUsed: 20),
                );
                await until(() => world.question('p1') != null, what: 'p1');
                await until(
                  () =>
                      world.subscriptions.byId(second)?.planQuestionId != null,
                  what: 'its question kept',
                );
              });

              test('then Main is on Ultra, as its login names it.', () {
                expect(world.main?.plan, SubscriptionPlan.ultra);
              });

              test(
                'then the one question opened is Second\'s, after Main\'s readings: none is Main\'s.',
                () {
                  expect(
                    [
                      world.subscriptions.byId(second)?.planQuestionId,
                      world.question('p2'),
                    ],
                    [world.question('p1')?.id, isNull],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
