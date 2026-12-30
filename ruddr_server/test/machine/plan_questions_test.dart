import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/claude/claude_program.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/plan_questions.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/machine_world.dart' show secondsOf;
import 'support/plan_world.dart';

/// The server asks a subscription's plan (S222; subscriptions.md, A
/// subscription's plan; the coordinator's answer to S222's ask): an unset
/// one once, with nothing picked, at its first reading, kept across a
/// restart; in the chat that read it; no reading asks a set one, neither a
/// week with more room nor 5 hours coming or going (S245, subscriptions/p3
/// A); your answer sets it, a question a change opened before S245's too,
/// and its row setting it withdraws the question; Main's follows its login.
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

  /// A question of Second's plan as a change opened it before S245: Max
  /// recommended, then Pro and Ultra.
  const changedPlan =
      '# What plan is Second on now?\n'
      'Second\'s allowance changed: its week shows more room than before '
      'with the same reset.\n'
      '## A. Max {rec}\n'
      '## B. Pro\n'
      '## C. Ultra\n';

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
            'when its chat\'s status line first reads its windows at 09:00, and its row then sets Max,',
            () {
              setUp(() async {
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9), weekUsed: 20),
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

          group(
            'when its chat\'s status line first reads its windows at 09:00, you answer Max, then note "It moved to Ultra this morning" on its question and answer Ultra,',
            () {
              setUp(() async {
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9), weekUsed: 20),
                );
                await until(() => world.question('p1') != null, what: 'p1');
                final question = world.question('p1')!.id!;
                await world.decisions.decisions.answer(
                  question,
                  version: 1,
                  options: ['B'],
                );
                await until(
                  () =>
                      world.subscriptions.byId(second)?.plan ==
                      SubscriptionPlan.max,
                  what: 'Second on Max',
                );
                await world.decisions.decisions.note(
                  question,
                  version: 1,
                  pin: 'q',
                  text: 'It moved to Ultra this morning',
                );
                await world.decisions.decisions.answer(
                  question,
                  version: 1,
                  options: ['C'],
                );
                await until(
                  () =>
                      world.subscriptions.byId(second)?.plan ==
                      SubscriptionPlan.ultra,
                  what: 'Second on Ultra',
                );
              });

              test(
                'then Second is on Ultra, its question settled again (A383).',
                () {
                  expect(
                    [
                      world.subscriptions.byId(second)?.plan,
                      world.question('p1')?.state,
                    ],
                    [SubscriptionPlan.ultra, DecisionState.settled],
                  );
                },
              );
            },
          );

          group(
            'when its chat\'s status line first reads its windows at 09:00, you answer Max, its row lets its question go as a server before A383 did, the server starts again, and you note "It moved to Ultra this morning" on its question and answer Ultra,',
            () {
              setUp(() async {
                world.machine.limits(
                  chat,
                  readingOf(DateTime.utc(2026, 11, 27, 9), weekUsed: 20),
                );
                await until(() => world.question('p1') != null, what: 'p1');
                final question = world.question('p1')!.id!;
                await world.decisions.decisions.answer(
                  question,
                  version: 1,
                  options: ['B'],
                );
                await until(
                  () =>
                      world.subscriptions.byId(second)?.plan ==
                      SubscriptionPlan.max,
                  what: 'Second on Max',
                );
                final session = builder.build();
                final row = (await AgentSubscription.db.findById(
                  session,
                  second,
                ))!;
                await AgentSubscription.db.updateRow(
                  session,
                  row.copyWith(planQuestionId: null),
                  columns: (t) => [t.planQuestionId],
                );
                await world.startAgain(now: () => now);
                await world.decisions.decisions.note(
                  question,
                  version: 1,
                  pin: 'q',
                  text: 'It moved to Ultra this morning',
                );
                await world.decisions.decisions.answer(
                  question,
                  version: 1,
                  options: ['C'],
                );
                await until(
                  () =>
                      world.subscriptions.byId(second)?.plan ==
                      SubscriptionPlan.ultra,
                  what: 'Second on Ultra',
                );
              });

              test(
                'then Second is on Ultra, its question kept again and settled (A383).',
                () {
                  expect(
                    [
                      world.subscriptions.byId(second)?.plan,
                      world.subscriptions.byId(second)?.planQuestionId,
                      world.question('p1')?.state,
                    ],
                    [
                      SubscriptionPlan.ultra,
                      world.question('p1')?.id,
                      DecisionState.settled,
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Second, added with no plan, whose question of its plan waits for you in a coordinator\'s chat,',
        () {
          late PlanWorld world;
          late int second;

          setUp(() async {
            world = await PlanWorld.start(builder, now: () => now);
            second = (await world.subscriptions.add('Second', token)).id!;
            world.machine.limits(
              await world.chatOn(second),
              readingOf(DateTime.utc(2026, 11, 27, 9), weekUsed: 20),
            );
            await until(
              () => world.subscriptions.byId(second)?.planQuestionId != null,
              what: 'its question kept',
            );
          });

          group(
            'when the server starts again, and you answer Max while it still starts,',
            () {
              setUp(() async {
                await world.startAgain(
                  now: () => now,
                  meanwhile: () => world.decisions.decisions.answer(
                    world.question('p1')!.id!,
                    version: 1,
                    options: ['B'],
                  ),
                );
                await until(
                  () => world.subscriptions.byId(second)?.plan != null,
                  what: 'Second\'s plan',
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
        },
      );

      group(
        'Given Second and Third, added with no plan, in a coordinator\'s project, and Second\'s first reading, at 09:00, from the terminal of a chat the server doesn\'t have, so no question of its plan could open,',
        () {
          late PlanWorld world;
          late int second;
          late int third;

          setUp(() async {
            world = await PlanWorld.start(builder, now: () => now);
            second = (await world.subscriptions.add('Second', token)).id!;
            third = (await world.subscriptions.add('Third', token)).id!;
            final stray = await world.machine.agent(
              AgentKind.claude,
              chatId: 999999,
              subscription: second,
            );
            world.machine.limits(
              stray,
              readingOf(DateTime.utc(2026, 11, 27, 9), weekUsed: 20),
            );
            await until(
              () => world.subscriptions.byId(second)?.planAskedAt != null,
              what: 'its ask kept',
            );
          });

          group(
            'when the server starts again, the coordinator\'s chat on Second reads its windows at 09:10, and then its chat on Third first reads its windows at 09:15,',
            () {
              setUp(() async {
                await world.startAgain(now: () => now);
                final onSecond = await world.chatOn(second);
                final onThird = await world.chatOn(third);
                world.machine.limits(
                  onSecond,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 10), weekUsed: 21),
                );
                await until(
                  () =>
                      world.readAtOf(second) ==
                      DateTime.utc(2026, 11, 27, 9, 10),
                  what: 'its 09:10 reading',
                );
                world.machine.limits(
                  onThird,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 15), weekUsed: 20),
                );
                await until(
                  () => world.subscriptions.byId(third)?.planQuestionId != null,
                  what: 'Third\'s question kept',
                );
              });

              test(
                'then the one question opened is Third\'s: Second is asked no second time.',
                () {
                  expect(
                    [
                      world.subscriptions.byId(third)?.planQuestionId,
                      world.question('p2'),
                      world.subscriptions.byId(second)?.planQuestionId,
                    ],
                    [world.question('p1')?.id, isNull, isNull],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Second on Pro and Third added with no plan, a coordinator\'s chat on each in a project, Second\'s status line reading its week 60% used at 09:00,',
        () {
          late PlanWorld world;
          late int second;
          late int third;
          late String onSecond;
          late String onThird;

          setUp(() async {
            world = await PlanWorld.start(builder, now: () => now);
            second = (await world.subscriptions.add(
              'Second',
              token,
              plan: SubscriptionPlan.pro,
            )).id!;
            third = (await world.subscriptions.add('Third', token)).id!;
            onSecond = await world.chatOn(second);
            onThird = await world.chatOn(third);
            world.machine.limits(
              onSecond,
              readingOf(DateTime.utc(2026, 11, 27, 9), weekUsed: 60),
            );
            await until(
              () => world.readAtOf(second) == DateTime.utc(2026, 11, 27, 9),
              what: 'its 09:00 reading',
            );
          });

          group(
            'when Second\'s reads its week 12% used at 09:10 with the same reset, fivefold the room, as a plan raised to Max would give, and then Third\'s chat first reads its windows at 09:15,',
            () {
              setUp(() async {
                world.machine.limits(
                  onSecond,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 10), weekUsed: 12),
                );
                await until(
                  () =>
                      world.readAtOf(second) ==
                      DateTime.utc(2026, 11, 27, 9, 10),
                  what: 'its 09:10 reading',
                );
                world.machine.limits(
                  onThird,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 15), weekUsed: 20),
                );
                await until(
                  () => world.subscriptions.byId(third)?.planQuestionId != null,
                  what: 'Third\'s question kept',
                );
              });

              test(
                'then the one question opened is Third\'s, and Second, still on Pro, is asked nothing.',
                () {
                  expect(
                    [
                      world.subscriptions.byId(third)?.planQuestionId,
                      world.question('p2'),
                      world.subscriptions.byId(second)?.plan,
                      world.subscriptions.byId(second)?.planAskedAt,
                    ],
                    [
                      world.question('p1')?.id,
                      isNull,
                      SubscriptionPlan.pro,
                      isNull,
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Second on Max and Third added with no plan, a coordinator\'s chat on each in a project, Second\'s status line reading its 5 hours 30% used until 12:00 and its week 20% at 09:00,',
        () {
          late PlanWorld world;
          late int second;
          late int third;
          late String onSecond;
          late String onThird;

          setUp(() async {
            world = await PlanWorld.start(builder, now: () => now);
            second = (await world.subscriptions.add(
              'Second',
              token,
              plan: SubscriptionPlan.max,
            )).id!;
            third = (await world.subscriptions.add('Third', token)).id!;
            onSecond = await world.chatOn(second);
            onThird = await world.chatOn(third);
            world.machine.limits(
              onSecond,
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
            'when Second\'s reads its week 20% used and no 5 hours at 09:10, before their reset, and then Third\'s chat first reads its windows at 09:15,',
            () {
              setUp(() async {
                world.machine.limits(
                  onSecond,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 10), weekUsed: 20),
                );
                await until(
                  () =>
                      world.readAtOf(second) ==
                      DateTime.utc(2026, 11, 27, 9, 10),
                  what: 'its 09:10 reading',
                );
                world.machine.limits(
                  onThird,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 15), weekUsed: 20),
                );
                await until(
                  () => world.subscriptions.byId(third)?.planQuestionId != null,
                  what: 'Third\'s question kept',
                );
              });

              test(
                'then the one question opened is Third\'s: Second\'s 5 hours going asks nothing.',
                () {
                  expect(
                    [
                      world.subscriptions.byId(third)?.planQuestionId,
                      world.question('p2'),
                      world.subscriptions.byId(second)?.planAskedAt,
                    ],
                    [world.question('p1')?.id, isNull, isNull],
                  );
                },
              );
            },
          );

          group(
            'when Second\'s reads its week 20% used and no 5 hours at 09:10, then its 5 hours 5% used until 14:20 and its week 20% at 09:20, and then Third\'s chat first reads its windows at 09:25,',
            () {
              setUp(() async {
                world.machine.limits(
                  onSecond,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 10), weekUsed: 20),
                );
                await until(
                  () =>
                      world.readAtOf(second) ==
                      DateTime.utc(2026, 11, 27, 9, 10),
                  what: 'its 09:10 reading',
                );
                world.machine.limits(
                  onSecond,
                  readingOf(
                    DateTime.utc(2026, 11, 27, 9, 20),
                    weekUsed: 20,
                    hoursUsed: 5,
                    hoursEnd: DateTime.utc(2026, 11, 27, 14, 20),
                  ),
                );
                await until(
                  () =>
                      world.readAtOf(second) ==
                      DateTime.utc(2026, 11, 27, 9, 20),
                  what: 'its 09:20 reading',
                );
                world.machine.limits(
                  onThird,
                  readingOf(DateTime.utc(2026, 11, 27, 9, 25), weekUsed: 20),
                );
                await until(
                  () => world.subscriptions.byId(third)?.planQuestionId != null,
                  what: 'Third\'s question kept',
                );
              });

              test(
                'then the one question opened is Third\'s: Second\'s 5 hours appearing asks nothing.',
                () {
                  expect(
                    [
                      world.subscriptions.byId(third)?.planQuestionId,
                      world.question('p2'),
                      world.subscriptions.byId(second)?.planAskedAt,
                    ],
                    [world.question('p1')?.id, isNull, isNull],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Second on Pro, a coordinator\'s chat on it in a project, and plan/p1, a question of its plan a change opened at 09:00 before S245, Max recommended, still open,',
        () {
          late PlanWorld world;
          late int second;

          setUp(() async {
            world = await PlanWorld.start(builder, now: () => now);
            second = (await world.subscriptions.add(
              'Second',
              token,
              plan: SubscriptionPlan.pro,
            )).id!;
            await world.chatOn(second);
            final question = await world.decisions.decisions.openServerDecision(
              world.coordinator.chatId,
              topic: PlanQuestions.topic,
              kind: DecisionKind.one,
              markdown: changedPlan,
            );
            await world.subscriptions.asked(
              second,
              at: DateTime.utc(2026, 11, 27, 9),
              questionId: question,
            );
          });

          group('when the server starts again, and you answer Max,', () {
            setUp(() async {
              await world.startAgain(now: () => now);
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
          });
        },
      );

      group(
        'Given Second\'s plan question answered Max, Second removed and added again an hour later on Pro, and Third\'s question open, on a server whose clock the decisions share,',
        () {
          late PlanWorld world;
          late DateTime clock;
          late int replacement;
          late int third;
          late int secondQuestion;
          late int thirdQuestion;

          setUp(() async {
            // The decisions open on the machine's clock, which the
            // subscriptions' must keep up with for "added after" to read
            // as the server's own.
            clock = DateTime.now().toUtc();
            world = await PlanWorld.start(builder, now: () => clock);
            final second = (await world.subscriptions.add(
              'Second',
              token,
            )).id!;
            third = (await world.subscriptions.add(
              'Third',
              'sk-ant-oat01-third-made-up',
            )).id!;
            final decisions = world.decisions.decisions;
            secondQuestion = await decisions.openServerDecision(
              world.coordinator.chatId,
              topic: PlanQuestions.topic,
              kind: DecisionKind.one,
              markdown: '# What plan is Second on?\n## A. Max\n## B. Ultra',
            );
            await world.subscriptions.asked(
              second,
              at: clock,
              questionId: secondQuestion,
            );
            thirdQuestion = await decisions.openServerDecision(
              world.coordinator.chatId,
              topic: PlanQuestions.topic,
              kind: DecisionKind.one,
              markdown: '# What plan is Third on?\n## A. Max\n## B. Ultra',
            );
            await world.subscriptions.asked(
              third,
              at: clock,
              questionId: thirdQuestion,
            );
            await decisions.answer(secondQuestion, version: 1, options: ['A']);
            await until(
              () =>
                  world.subscriptions.byId(second)?.plan ==
                  SubscriptionPlan.max,
              what: 'Second on Max',
            );
            await world.subscriptions.remove(second);
            clock = clock.add(const Duration(hours: 1));
            replacement = (await world.subscriptions.add(
              'Second',
              'sk-ant-oat01-second-again-made-up',
              plan: SubscriptionPlan.pro,
            )).id!;
          });

          group(
            'when the server starts again, you note "It moved to Ultra this morning" on the removed Second\'s question and answer Ultra, then answer Third\'s Max,',
            () {
              setUp(() async {
                await world.startAgain(now: () => clock);
                final decisions = world.decisions.decisions;
                await decisions.note(
                  secondQuestion,
                  version: 1,
                  pin: 'q',
                  text: 'It moved to Ultra this morning',
                );
                await decisions.answer(
                  secondQuestion,
                  version: 1,
                  options: ['B'],
                );
                // Third's answer goes through PlanQuestions after Second's,
                // so once it's taken, Second's was too.
                await decisions.answer(
                  thirdQuestion,
                  version: 1,
                  options: ['A'],
                );
                await until(
                  () =>
                      world.subscriptions.byId(third)?.plan ==
                      SubscriptionPlan.max,
                  what: 'Third on Max',
                );
              });

              test(
                'then the Second added again stays on Pro, with no question linked, and the removed one\'s question is settled (A383, the coordinator\'s ruling on round 3).',
                () {
                  expect(
                    [
                      world.subscriptions.byId(replacement)?.plan,
                      world.subscriptions.byId(replacement)?.planQuestionId,
                      world.question('p1')?.state,
                    ],
                    [SubscriptionPlan.pro, isNull, DecisionState.settled],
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
