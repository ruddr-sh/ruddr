import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/rows/rule_rows.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../units/support/unit_world.dart';

/// The settled rules as rows (S372; checks.md, 1 · A settled rule stays
/// open until it's built, and 3 · A rule for every place is checked in
/// each): the navigator writes a doc's rules, a row per place; a brief's
/// `Builds:` line names the rows its unit builds, and one naming a row
/// that doesn't exist is refused; a land marks its unit's rows landed and
/// tells the navigator which to check at which commit; a drop opens them
/// again; and the coordinator hears, once, of a row still open a day after
/// its decision settled, and of a gap.
void main() {
  withServerpod(
    'The settled rules as rows',
    (sessionBuilder, _) {
      /// state.md's one rule, for the desktop and the phone, from
      /// state-r3/p1's A: two rows.
      const stripRule =
          '| Section | Rule | Place | Decision |\n'
          '|---|---|---|---|\n'
          '| Strip | Headline under the head | desktop, phone | '
          'state-r3/p1 A |\n';

      /// [coordinator]'s navigator, started in the `navigator` role of
      /// [world]'s roles, named `navigator` (mechanics only).
      Future<Teammate> navigatorOf(
        UnitWorld world,
        Teammate coordinator,
      ) async {
        await File(
          '${world.roles}/navigator.md',
        ).writeAsString('---\nagent: claude\n---\nYou check the rows.\n');
        return world.member(coordinator, 'navigator', name: 'navigator');
      }

      /// Opens [coordinator]'s decision state-r3/p1, and settles it on A
      /// (mechanics only).
      Future<void> settledStrip(UnitWorld world, Teammate coordinator) async {
        await world.decisions.open(
          coordinator.token,
          topic: 'state-r3',
          kind: DecisionKind.one,
          waits: true,
          markdown:
              "# Where does the strip's headline go?\n"
              '## A. Under the head {rec}\n'
              '## B. Beside the head',
        );
        await world.decisions.settle(coordinator.token, 'state-r3/p1', ['A']);
      }

      group(
        "Given state.md's rule for the desktop and the phone, from state-r3/p1 A, written by the navigator as two rows,",
        () {
          Future<(UnitWorld, Teammate)> rowsForBothPlaces() async {
            final world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
            );
            final coordinator = await world.coordinator();
            final navigator = await navigatorOf(world, coordinator);
            await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await settledStrip(world, coordinator);
            await world.rows.add(navigator.token, 'state.md', stripRule);
            return (world, coordinator);
          }

          group(
            "when you add S79, whose brief's Builds: line names both,",
            () {
              late String printed;
              late String listed;

              setUpAll(() async {
                final (world, coordinator) = await rowsForBothPlaces();
                printed = await world.units.add(
                  coordinator.token,
                  member: 'light-implementer',
                  brief: briefOf(
                    'S79',
                    'The strip',
                    body: '**Builds:** state.md#1, state.md#2',
                  ),
                );
                listed = await world.rows.list(coordinator.token, 'state.md');
              });

              test('then the add prints that S79 builds 2 rows.', () {
                expect(
                  printed,
                  'S79 · queued for light-implementer · 1st · builds 2 rows',
                );
              });

              test(
                'then state.md lists both rows building by S79, in their order, with their places.',
                () {
                  expect(
                    listed,
                    'state.md#1 · building · Strip: Headline under the head · '
                    'desktop · state-r3/p1 A · S79\n'
                    'state.md#2 · building · Strip: Headline under the head · '
                    'phone · state-r3/p1 A · S79',
                  );
                },
              );
            },
          );

          group(
            "when you add S80, whose brief's Builds: line names state.md#3, which state.md hasn't,",
            () {
              late Object? refused;
              late List<String> queue;

              setUpAll(() async {
                final (world, coordinator) = await rowsForBothPlaces();
                try {
                  await world.units.add(
                    coordinator.token,
                    member: 'light-implementer',
                    brief: briefOf(
                      'S80',
                      'The read line',
                      body: '**Builds:** state.md#3',
                    ),
                  );
                  refused = null;
                } on AgentException catch (error) {
                  refused = (error.kind, error.message);
                }
                queue = await world.queueOf(coordinator, 'light-implementer');
              });

              test('then the add is refused, naming the row.', () {
                expect(refused, (AgentErrorKind.notFound, 'no row state.md#3'));
              });

              test('then S80 is in no queue.', () {
                expect(queue, isNot(contains('S80')));
              });
            },
          );
        },
      );

      test(
        "Given the project has state-r3/p1 settled on A and has no state-r3/p9, "
        "when the coordinator writes chat.md's rule from state-r3/p9 B, "
        'then it is refused, naming its line.',
        () async {
          final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
          await settledStrip(world, coordinator);

          final refused = await world.rows
              .add(
                coordinator.token,
                'chat.md',
                '| Rule | Decision |\n'
                    '|---|---|\n'
                    '| Copy floats beside the time | state-r3/p9 B |\n',
              )
              .then<Object?>(
                (_) => null,
                onError: (Object error) => switch (error) {
                  AgentException(:final kind, :final message) => (
                    kind,
                    message,
                  ),
                  _ => error,
                },
              );

          expect(refused, (
            AgentErrorKind.invalid,
            'row 1: no decision state-r3/p9 here',
          ));
        },
      );

      group(
        "Given S79 queued for its light-implementer, its brief's Builds: line naming state.md's rows for the desktop and the phone,",
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final navigator = await navigatorOf(world, coordinator);
            await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await settledStrip(world, coordinator);
            await world.rows.add(navigator.token, 'state.md', stripRule);
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf(
                'S79',
                'The strip',
                body: '**Builds:** state.md#1, state.md#2',
              ),
            );
          });

          group('when you drop S79,', () {
            late String listed;

            setUpAll(() async {
              await world.units.drop(coordinator.token, 'S79');
              listed = await world.rows.list(coordinator.token, 'state.md');
            });

            test('then both rows are open again, with no unit.', () {
              expect(
                listed,
                'state.md#1 · open · Strip: Headline under the head · '
                'desktop · state-r3/p1 A\n'
                'state.md#2 · open · Strip: Headline under the head · '
                'phone · state-r3/p1 A',
              );
            });
          });
        },
      );

      group(
        "Given a team whose project app lands on main, its navigator, S79 passed by its server-reviewer, its brief's Builds: line naming state.md's rows for the desktop and the phone, and S80 queued for the light-implementer, building state.md#3,",
        () {
          Future<(UnitWorld, Teammate, Teammate)> teamReadyForLand() async {
            final world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
            );
            final coordinator = await world.coordinator();
            final navigator = await navigatorOf(world, coordinator);
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(
              world.teamYaml,
            ).writeAsString(
              '$quietTeam\nprojects:\n  app:\n    branch: main\n',
            );
            await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await settledStrip(world, coordinator);
            await world.rows.add(
              navigator.token,
              'state.md',
              '$stripRule| Read | The read line glides | | |\n',
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S79',
              await world.patchAdding(coordinator, 'S79 round 1'),
              body: '**Builds:** state.md#1, state.md#2',
            );
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf(
                'S80',
                'The read line',
                body: '**Builds:** state.md#3',
              ),
            );
            return (world, coordinator, navigator);
          }

          group('when S79 lands,', () {
            late String commit;
            late String listed;
            late List<String> line;

            setUpAll(() async {
              final (world, coordinator, navigator) = await teamReadyForLand();
              await world.units.land(coordinator.token, [
                'S79',
              ], message: 'feat: The strip\'s headline');
              await world.units.lands;
              commit = (await world.git(world.repositoryOf(coordinator), [
                'rev-parse',
                'main',
              ])).substring(0, 7);
              listed = await world.rows.list(coordinator.token, 'state.md');
              line = await world.watchWith(navigator, 'unit S79 landed');
            });

            test(
              'then both of S79\'s rows are landed, as its commit, and S80\'s still building.',
              () {
                expect(
                  listed,
                  'state.md#1 · landed · Strip: Headline under the head · '
                  'desktop · state-r3/p1 A · S79 as $commit\n'
                  'state.md#2 · landed · Strip: Headline under the head · '
                  'phone · state-r3/p1 A · S79 as $commit\n'
                  'state.md#3 · building · Read: The read line glides · S80',
                );
              },
            );

            test(
              'then the navigator is typed which rows to check, at that commit.',
              () {
                expect(line, [
                  'unit S79 landed as $commit: check its rows state.md#1, '
                      'state.md#2 at $commit · ruddr rows mark <row> '
                      'built|gap|changed',
                ]);
              },
            );
          });

          group(
            'when S79 lands, the navigator marks the desktop\'s row built and the phone\'s a gap with evidence, and the server restarts,',
            () {
              late String commit;
              late List<String> told;

              setUpAll(() async {
                final (world, coordinator, navigator) =
                    await teamReadyForLand();
                await world.units.land(coordinator.token, [
                  'S79',
                ], message: 'feat: The strip\'s headline');
                await world.units.lands;
                commit = (await world.git(world.repositoryOf(coordinator), [
                  'rev-parse',
                  'main',
                ])).substring(0, 7);
                await world.watchWith(navigator, 'unit S79 landed');
                await world.rows.mark(
                  navigator.token,
                  'state.md#1',
                  'built',
                  'state_strip.dart:289',
                );
                await world.rows.mark(
                  navigator.token,
                  'state.md#2',
                  'gap',
                  'The phone keeps the headline beside the head.',
                );
                await world.restartServer();
                told = [
                  for (final wake in await world.wakesOf(coordinator))
                    if (wake.startsWith('rows found gaps')) wake,
                ];
              });

              test(
                'then the coordinator is woken once, by the phone\'s row and its evidence.',
                () {
                  expect(told, [
                    'rows found gaps: state.md#2\n'
                        'state.md#2 · gap · Strip: Headline under the head '
                        '· phone · state-r3/p1 A · S79 as $commit · The '
                        'phone keeps the headline beside the head.',
                  ]);
                },
              );
            },
          );

          group(
            'when the navigator is paused on session 5d0c7a21-0000-4000-8000-000000000372, and S79 then lands,',
            () {
              late String commit;
              late List<String> line;

              setUpAll(() async {
                final (world, coordinator, navigator) =
                    await teamReadyForLand();
                await world.chats.pause(
                  navigator.chatId,
                  session: '5d0c7a21-0000-4000-8000-000000000372',
                );
                await world.units.land(coordinator.token, [
                  'S79',
                ], message: 'feat: The strip\'s headline');
                await world.units.lands;
                commit = (await world.git(world.repositoryOf(coordinator), [
                  'rev-parse',
                  'main',
                ])).substring(0, 7);
                final back = await world.chats.readyBack(navigator.chatId);
                line = await world.watchWith((
                  agent: back,
                  chatId: navigator.chatId,
                  token: navigator.token,
                ), 'unit S79 landed');
              });

              test(
                'then the navigator comes back, and is typed which rows to check, at that commit.',
                () {
                  expect(line, [
                    'unit S79 landed as $commit: check its rows state.md#1, '
                        'state.md#2 at $commit · ruddr rows mark <row> '
                        'built|gap|changed',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        "Given a team whose project app lands on main and that has no navigator, and S79 passed by its server-reviewer, its brief's Builds: line naming state.md's rows for the desktop and the phone,",
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(
              world.teamYaml,
            ).writeAsString(
              '$quietTeam\nprojects:\n  app:\n    branch: main\n',
            );
            await settledStrip(world, coordinator);
            await world.rows.add(coordinator.token, 'state.md', stripRule);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S79',
              await world.patchAdding(coordinator, 'S79 round 1'),
              body: '**Builds:** state.md#1, state.md#2',
            );
          });

          test(
            'when S79 lands, then its coordinator is woken to check its rows at that commit itself.',
            () async {
              await world.units.land(coordinator.token, [
                'S79',
              ], message: 'feat: The strip\'s headline');
              await world.units.lands;
              final commit = (await world.git(world.repositoryOf(coordinator), [
                'rev-parse',
                'main',
              ])).substring(0, 7);
              final wakes = await world.wakesOf(coordinator);

              expect(
                wakes,
                contains(
                  'unit S79 landed as $commit: your team has no navigator, '
                  'so check its rows state.md#1, state.md#2 at $commit '
                  'yourself, or start one · ruddr rows mark <row> '
                  'built|gap|changed',
                ),
              );
            },
          );
        },
      );

      test(
        "Given startup.md's audit, a fenced example of its table, then its table of a rule built and a rule in flight with S301 and A212, "
        'when the navigator writes it, '
        'then both rules are rows, the one in flight open with its evidence, and the example none.',
        () async {
          final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
          final navigator = await navigatorOf(world, coordinator);

          final printed = await world.rows.add(
            navigator.token,
            'startup.md',
            '# Startup audit\n'
                '\n'
                'A row reads as:\n'
                '\n'
                '```md\n'
                '| Section and rule | Status | Evidence |\n'
                '|---|---|---|\n'
                '| Example: a rule | built | example.dart:1 |\n'
                '```\n'
                '\n'
                '| Section and rule | Status | Evidence |\n'
                '|---|---|---|\n'
                '| Restart window: a send waits for the server | built | '
                '`startup_test.dart:12` |\n'
                '| Restart window: streams keep their snapshots | in flight '
                '· S301, A212 | S301 builds the server half. |\n',
          );
          final listed = await world.rows.list(navigator.token, 'startup.md');

          expect(
            (printed, listed),
            (
              'startup.md · 2 rows · #1 to #2',
              'startup.md#1 · built · Restart window: a send waits for the '
                  'server · startup_test.dart:12\n'
                  'startup.md#2 · open · Restart window: streams keep their '
                  'snapshots · S301 builds the server half.',
            ),
          );
        },
      );

      test(
        "Given agents.md's audit, a table of a rule built, then a blank line, then a later pass's rule built under the same header, "
        'when the navigator writes it, '
        'then both rules are rows, in their order.',
        () async {
          final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
          final navigator = await navigatorOf(world, coordinator);

          final printed = await world.rows.add(
            navigator.token,
            'agents.md',
            '| Section and rule | Status | Evidence |\n'
                '|---|---|---|\n'
                '| Agents: Paused agents keep their session | built | '
                'pause.dart:18 |\n'
                '\n'
                '| Agents: Open agents follow their launch | built | '
                'launch.dart:42 |\n',
          );
          final listed = await world.rows.list(navigator.token, 'agents.md');

          expect(
            (printed, listed),
            (
              'agents.md · 2 rows · #1 to #2',
              'agents.md#1 · built · Agents: Paused agents keep their '
                  'session · pause.dart:18\n'
                  'agents.md#2 · built · Agents: Open agents follow their '
                  'launch · launch.dart:42',
            ),
          );
        },
      );

      test(
        "Given navigation.md's audit, a table of a rule built, then a blank line, then a table of its own, of a rule and its status, "
        'when the navigator writes it, '
        'then both rules are rows, the second read by its own header.',
        () async {
          final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
          final navigator = await navigatorOf(world, coordinator);

          final printed = await world.rows.add(
            navigator.token,
            'navigation.md',
            '| Section and rule | Status | Evidence |\n'
                '|---|---|---|\n'
                '| Phone: Long press opens the menu | built | '
                'chat_menu.dart:481 |\n'
                '\n'
                '| Rule | Status |\n'
                '|---|---|\n'
                '| Plus makes a chat at once | open |\n',
          );
          final listed = await world.rows.list(
            navigator.token,
            'navigation.md',
          );

          expect(
            (printed, listed),
            (
              'navigation.md · 2 rows · #1 to #2',
              'navigation.md#1 · built · Phone: Long press opens the menu · '
                  'chat_menu.dart:481\n'
                  'navigation.md#2 · open · Plus makes a chat at once',
            ),
          );
        },
      );

      test(
        "Given state.md's rule for the desktop and the phone, written by its coordinator with no decision, due a day after its writing, "
        'when the rows close as a look of theirs reads it, '
        'then they leave no look timed.',
        () async {
          final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
          await world.rows.add(
            coordinator.token,
            'state.md',
            '| Section | Rule | Place |\n'
                '|---|---|---|\n'
                '| Strip | Headline under the head | desktop, phone |\n',
          );
          final timers = HeldTimers();
          final read = Completer<void>();
          final release = Completer<void>();
          // The look's read held once it returns, till the rows close.
          Future<T> heldOnce<T>(Future<T> Function(Session) action) async {
            final result = await action(sessionBuilder.build());
            if (!read.isCompleted) {
              read.complete();
              await release.future;
            }
            return result;
          }

          final rows = RuleRows(
            withSession: heldOnce,
            team: world.chats.team,
            wake: world.units.wakeWith,
            decisionIn: world.decisions.decisionIn,
            timer: timers.create,
          );
          rows.changed();
          await read.future;
          final closed = rows.close();
          release.complete();
          await closed;

          expect(timers.running, isEmpty);
        },
      );

      test(
        "Given state.md's rule for the phone, from state-r3/p1 A, written as a gap with its evidence, and S80 queued for the light-implementer, building it, "
        'when the navigator marks it a gap again, '
        "then it is refused, and the row stays S80's to build.",
        () async {
          final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
          final navigator = await navigatorOf(world, coordinator);
          await world.member(
            coordinator,
            'implementer',
            name: 'light-implementer',
          );
          await settledStrip(world, coordinator);
          await world.rows.add(
            navigator.token,
            'state.md',
            '| Section | Rule | Place | Decision | Status | Evidence |\n'
                '|---|---|---|---|---|---|\n'
                '| Strip | Headline under the head | phone | state-r3/p1 A '
                '| gap | Beside the head. |\n',
          );
          await world.units.add(
            coordinator.token,
            member: 'light-implementer',
            brief: briefOf(
              'S80',
              'The phone\'s strip',
              body: '**Builds:** state.md#1',
            ),
          );

          final refused = await world.rows
              .mark(navigator.token, 'state.md#1', 'gap', 'Beside it still.')
              .then<Object?>(
                (_) => null,
                onError: (Object error) => switch (error) {
                  AgentException(:final kind, :final message) => (
                    kind,
                    message,
                  ),
                  _ => error,
                },
              );
          final listed = await world.rows.list(coordinator.token, 'state.md');

          expect(
            (refused, listed),
            (
              (
                AgentErrorKind.invalid,
                "state.md#1 is S80's to build: mark it once S80 lands",
              ),
              'state.md#1 · building · Strip: Headline under the head · phone '
                  '· state-r3/p1 A · S80 · Beside the head.',
            ),
          );
        },
      );

      group(
        "Given state-r3/p1 settled on A, state.md's rows for the desktop and the phone from it written by the navigator 12 hours later, and S79 queued, its brief's Builds: line naming the phone's,",
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late HeldTimers timers;
          var shift = Duration.zero;

          setUpAll(() async {
            timers = HeldTimers();
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              now: () => DateTime.now().add(shift),
              timers: timers,
            );
            coordinator = await world.coordinator();
            final navigator = await navigatorOf(world, coordinator);
            await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await settledStrip(world, coordinator);
            shift = const Duration(hours: 12);
            await world.rows.add(navigator.token, 'state.md', stripRule);
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf(
                'S79',
                'The phone\'s strip',
                body: '**Builds:** state.md#2',
              ),
            );
          });

          group(
            'when a day passes after state-r3/p1 settled, the rows look again, and the server then restarts,',
            () {
              late List<String> before;
              late List<String> told;

              /// The coordinator's wakes that name rows with no unit.
              Future<List<String>> unbuilt() async => [
                for (final wake in await world.wakesOf(coordinator))
                  if (wake.startsWith('rows with no unit')) wake,
              ];

              setUpAll(() async {
                before = await unbuilt();
                shift = const Duration(days: 1, minutes: 1);
                timers.fireAll();
                await until(
                  () => world.logLines.contains(
                    'chat ${coordinator.chatId} hears of its rows state.md#1',
                  ),
                  what: 'the open row to wake the coordinator',
                );
                await world.restartServer();
                told = await unbuilt();
              });

              test('then no such line came before the day passed.', () {
                expect(before, isEmpty);
              });

              test(
                'then the coordinator is woken once, by the desktop\'s row alone.',
                () {
                  expect(told, [
                    'rows with no unit a day after they settled: state.md#1 · '
                        'a brief names the rows its unit builds in its '
                        'Builds: line',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        "Given state.md's rows for the desktop and the phone written by the navigator from state-r3/p1, which the owner hasn't answered yet,",
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late HeldTimers timers;
          var shift = Duration.zero;

          setUpAll(() async {
            timers = HeldTimers();
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              now: () => DateTime.now().add(shift),
              timers: timers,
            );
            coordinator = await world.coordinator();
            final navigator = await navigatorOf(world, coordinator);
            await world.decisions.open(
              coordinator.token,
              topic: 'state-r3',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  "# Where does the strip's headline go?\n"
                  '## A. Under the head {rec}\n'
                  '## B. Beside the head',
            );
            await world.rows.add(navigator.token, 'state.md', stripRule);
          });

          group(
            'when the coordinator settles it on A, and a day passes, the rows looking again,',
            () {
              late List<String> told;

              setUpAll(() async {
                await world.decisions.settle(coordinator.token, 'state-r3/p1', [
                  'A',
                ]);
                await until(
                  () => timers.running.any((timer) => timer.inHours == 23),
                  what: 'the settled rows to schedule their next check',
                );
                shift = const Duration(days: 1, minutes: 1);
                timers.fireAll();
                await until(
                  () => world.logLines.contains(
                    'chat ${coordinator.chatId} hears of its rows state.md#1, '
                    'state.md#2',
                  ),
                  what: 'the open rows to wake the coordinator',
                );
                told = [
                  for (final wake in await world.wakesOf(coordinator))
                    if (wake.startsWith('rows with no unit')) wake,
                ];
              });

              test('then the coordinator is woken by both rows.', () {
                expect(told, [
                  'rows with no unit a day after they settled: state.md#1, '
                      'state.md#2 · a brief names the rows its unit builds in '
                      'its Builds: line',
                ]);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
