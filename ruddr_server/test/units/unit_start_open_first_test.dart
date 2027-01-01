import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/work_events.dart';
import '../support/refusals.dart';
import '../team/support/team_support.dart';
import 'support/team_reviews.dart';
import 'support/unit_world.dart';

/// A start reads the units still open first (S1040; startup.md, *What's over is
/// read after what isn't*): those that landed or were dropped, most of a team's,
/// come once the chats' list is out, or as something asks for one.
void main() {
  withServerpod(
    'The units as a server starts',
    (sessionBuilder, _) {
      group(
        'Given a team whose S78, S79 and S81 landed, and whose S80 waits to start after S79\'s land, its implementer at work on something else, '
        'and its server stopped,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUp(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.status(implementer, 'working');
            for (final (name, first) in [
              ('S78', null),
              ('S79', null),
              ('S80', 'S79'),
              ('S81', null),
            ]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, 'One of four'),
                afterLand: first,
              );
            }
            await world.units.landed(coordinator.chatId, [
              'S78',
              'S79',
              'S81',
            ], commit: 'abc1234');
          });

          group('when it starts, and nothing asked for the others yet,', () {
            late List<String> known;
            late bool hands;

            setUp(() async {
              await world.restart(
                beforeFollow: () async {
                  known = [
                    for (final unit in world.units.unitsOf(coordinator.chatId))
                      unit.name,
                  ];
                  hands = world.units.handsNext(implementer.chatId);
                },
              );
            });

            test('then it knows S80, and S79, which S80 names.', () {
              expect(known, ['S79', 'S80']);
            });

            test('then S80 is its implementer\'s next, as S79 landed.', () {
              expect(hands, isTrue);
            });

            test('then it knows all four once it follows its members.', () {
              expect(
                [
                  for (final unit in world.units.unitsOf(coordinator.chatId))
                    unit.name,
                ],
                ['S78', 'S79', 'S80', 'S81'],
              );
            });
          });

          group('when it starts, and S78 is asked for by its name,', () {
            late String shown;
            late List<String> known;

            setUp(() async {
              await world.restart(
                beforeFollow: () async {
                  shown = await world.units.show(coordinator.token, 'S78');
                  known = [
                    for (final unit in world.units.unitsOf(coordinator.chatId))
                      unit.name,
                  ];
                },
              );
            });

            test('then it\'s shown, with the commit it landed as.', () {
              expect(shown, contains(' landed by ruddr: abc1234\n'));
            });

            test('then it\'s read by itself: S81, landed too, isn\'t.', () {
              expect(known, ['S78', 'S79', 'S80']);
            });
          });

          group(
            'when it starts, and its implementer rests before its chats\' list is out,',
            () {
              late List<String> before;
              late UnitStatus handed;

              setUp(() async {
                await world.restart(
                  beforeListed: () async {
                    await world.status(implementer, 'idle');
                    await world.endTurn(implementer);
                    // What it asked the database for by now has come.
                    for (var asked = 0; asked < 5; asked++) {
                      await world.unitOf(coordinator, 'S80');
                    }
                    before = [
                      for (final unit in world.units.unitsOf(
                        coordinator.chatId,
                      ))
                        unit.name,
                    ];
                  },
                );
                await world.watchWith(implementer, 'unit S80 is yours');
                handed = (await world.unitOf(coordinator, 'S80')).status;
              });

              test('then S78 and S81 aren\'t read before it is.', () {
                expect(before, ['S79', 'S80']);
              });

              test('then S80 is handed to it after.', () {
                expect(handed, UnitStatus.working);
              });
            },
          );

          test(
            'when it starts, and its project\'s work is read before the others are, '
            'then its team\'s row counts the three that landed today.',
            () async {
              late List<WorkEvent> work;
              await world.restart(
                beforeListed: () async => work = await followingWork(
                  world.decisions.reviews.work(
                    world.chats.agents.chat(coordinator.chatId)!.projectId!,
                  ),
                ),
              );
              await until(
                () => rowsHeld(work).containsKey('team:${coordinator.chatId}'),
                what: 'the team\'s row',
              );

              expect(
                rowsHeld(work)['team:${coordinator.chatId}']!.landedToday,
                3,
              );
            },
          );

          test(
            'when it starts, and its report is asked for before the others are read, '
            'then S78 is in it, as landed.',
            () async {
              late String report;
              await world.restart(
                beforeFollow: () async =>
                    report = await world.units.report(coordinator.token, null),
              );

              expect(report, contains('S78 · landed'));
            },
          );

          test(
            'when it starts, and a new S78 is added before the others are read, '
            'then it\'s refused, as the name is taken.',
            () async {
              late AgentException? refused;
              await world.restart(
                beforeFollow: () async => refused = await refusalOf(
                  world.units.add(
                    coordinator.token,
                    member: 'server-implementer',
                    brief: briefOf('S78', 'Another'),
                  ),
                ),
              );

              expect(
                refused?.message,
                'S78 is added already: landed',
              );
            },
          );
        },
      );

      group(
        'Given a team whose S78 landed, its coordinator asking at 19:00 to be woken at 19:05, and its server stopped until 19:20,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUp(() async {
            var clock = DateTime(2026, 12, 30, 19);
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              now: () => clock,
            );
            coordinator = await world.coordinator();
            await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S78', 'One'),
            );
            await world.units.landed(coordinator.chatId, [
              'S78',
            ], commit: 'abc1234');
            await world.wakes.at(coordinator.token, '19:05');
            clock = DateTime(2026, 12, 30, 19, 20);
          });

          test(
            'when it starts, and then its chats\' list comes out, '
            'then S78 isn\'t read for the wake before it is, and the wake comes after.',
            () async {
              late List<TeamUnit> before;
              await world.restart(
                beforeListed: () async {
                  // What it asked the database for by now has come.
                  for (var asked = 0; asked < 5; asked++) {
                    await world.unitOf(coordinator, 'S78');
                  }
                  before = world.units.unitsOf(coordinator.chatId);
                },
              );
              final wake = await world.watchWith(coordinator, 'wake w');

              expect(before, isEmpty);
              expect(wake.single, contains('it was due at 19:05'));
            },
          );
        },
      );

      test(
        'Given a team whose S78a landed, and its server stopped, '
        'when it starts, and it\'s asked for as S78A before the others are read, '
        'then S78a is shown.',
        () async {
          final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
          await world.member(
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
          await world.member(coordinator, 'reviewer', name: 'server-reviewer');
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S78a', 'One'),
          );
          await world.units.landed(coordinator.chatId, [
            'S78a',
          ], commit: 'abc1234');

          late String shown;
          await world.restart(
            beforeFollow: () async =>
                shown = await world.units.show(coordinator.token, 'S78A'),
          );

          expect(shown, startsWith('unit S78a · One · landed'));
        },
      );

      test(
        'Given a team whose S79 ended in a report, and its server stopped, '
        'when it starts, and Files lists its project\'s worktrees before the units over are read, '
        'then the team\'s reports are among them.',
        () async {
          final (:world, :coordinator, :implementer, :reviewer) =
              await teamNamed(sessionBuilder, 'Payments', settings: quietTeam);
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S79', 'How long a start takes'),
          );
          await world.watchWith(implementer, 'unit S79 is yours');
          await world.units.done(
            implementer.token,
            'S79',
            null,
            '',
            report: await world.reportSaying('# Starts\n\n2.1 s.\n'),
          );
          await world.endTurn(implementer);
          await world.watchWith(reviewer, 'unit S79 to review');
          await world.units.pass(reviewer.token, 'S79');
          // Told to its coordinator, no line names it as the server starts.
          await world.lineIn(coordinator, 'unit S79 reported');

          late List<FilesWorktree> worktrees;
          await world.restart(
            beforeListed: () async =>
                worktrees = await (await world.files()).worktrees(
                  world.chats.agents.chat(coordinator.chatId)!.projectId!,
                ),
          );

          expect(
            [for (final each in worktrees) each.path],
            contains('${world.directory}/units/${coordinator.chatId}/reports'),
          );
        },
      );

      test(
        'Given a team whose S78 landed, and its server stopped, '
        'when it starts on a database that refuses it as its chats\' list comes out, and 10 seconds pass, the database back, '
        'then it knows S78.',
        () async {
          final timers = HeldTimers();
          final world = await UnitWorld.start(
            sessionBuilder,
            team: quietTeam,
            timers: timers,
          );
          final coordinator = await world.coordinator();
          await world.member(
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
          await world.member(coordinator, 'reviewer', name: 'server-reviewer');
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S78', 'One'),
          );
          await world.units.landed(coordinator.chatId, [
            'S78',
          ], commit: 'abc1234');
          final stopped = world.units;
          var back = false;

          final starting = world.restartRefusingWhile(
            () => !back && !identical(world.units, stopped),
          );
          const later = Duration(seconds: 10);
          await until(
            () => timers.running.contains(later),
            what: 'it to wait to ask again',
          );
          back = true;
          timers.fireWithin(later);
          await starting;

          expect(
            [
              for (final unit in world.units.unitsOf(coordinator.chatId))
                unit.name,
            ],
            ['S78'],
          );
        },
      );

      group(
        'Given a team of 2,500 units, S1 and 2,497 more landed, S2 and S3 queued, and its server stopped,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          List<String> known() => [
            for (final unit in world.units.unitsOf(coordinator.chatId))
              unit.name,
          ];

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.status(implementer, 'working');
            for (final name in ['S1', 'S2', 'S3']) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, 'One of many'),
              );
            }
            await world.units.landed(coordinator.chatId, [
              'S1',
            ], commit: 'abc1234');
            await world.manyAs(coordinator, 'S1', 2497);
          });

          group('when it starts, and then its chats\' list comes out,', () {
            late List<String> before;
            late List<String> after;

            setUpAll(() async {
              await world.restart(
                beforeListed: () async {
                  // What it asked the database for by now has come.
                  for (var asked = 0; asked < 5; asked++) {
                    await world.unitOf(coordinator, 'S2');
                  }
                  before = known();
                },
              );
              after = known();
            });

            test('then it knows S2 and S3 alone before the list is out.', () {
              expect(before, ['S2', 'S3']);
            });

            test('then it knows all 2,500 after.', () {
              expect(after, hasLength(2500));
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
