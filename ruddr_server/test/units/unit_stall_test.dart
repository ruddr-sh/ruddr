import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show StillRuns;
import 'package:ruddr_server/src/chats/auto_resume.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/resume_world.dart' show claudeApiError;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show HeldGit;
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/unit_world.dart';

/// A stall (S297; design page 52, The stall line): a member that holds a
/// unit and rests with no step for the settings' stall waits on nothing it
/// recorded. Its own shells running count as work, a task's notice
/// starting its next turn, which its stall counts from the end of; its
/// agent's open interruption holds it, a refused login's; a wake it asked
/// holds it until its line went in, `ruddr wake at` a set time
/// among them, one asked before the unit came too, and its stall counts
/// from a wake it drops. The coordinator's line says what it last waited
/// on, a wake it dropped included.
void main() {
  withServerpod(
    'A member\'s stall',
    (sessionBuilder, _) {
      const stall = Duration(minutes: 40);
      const gather = Duration(milliseconds: 300);
      final stallTeam = quietTeam.replaceFirst('stall: never', 'stall: 40m');

      /// Starts a world on [team] whose units' clock is [now] and whose
      /// timers are [timers], its reviews' worktrees made by [reviewGit]
      /// when given, as a HeldGit's, with a coordinator and its members
      /// implementer, named [member], and reviewer, named server-reviewer,
      /// all resting; returns the world, the coordinator, the implementer
      /// and the reviewer (mechanics only).
      Future<(UnitWorld, Teammate, Teammate, Teammate)> teamOf({
        required String team,
        required DateTime Function() now,
        required HeldTimers timers,
        required String member,
        HeldGit? reviewGit,
      }) async {
        final world = await UnitWorld.start(
          sessionBuilder,
          team: team,
          gather: gather,
          now: now,
          timers: timers,
          reviewGit: reviewGit?.git ?? 'git',
          reviewGitEnvironment: reviewGit?.environment ?? const {},
        );
        // Its hand lets go before the units close, which wait for it.
        if (reviewGit != null) addTearDown(reviewGit.release);
        final coordinator = await world.coordinator();
        final implementer = await world.member(
          coordinator,
          'implementer',
          name: member,
        );
        final reviewer = await world.member(
          coordinator,
          'reviewer',
          name: 'server-reviewer',
        );
        return (world, coordinator, implementer, reviewer);
      }

      /// Adds [unit] for [member], [implementer], and waits for its line
      /// (mechanics only).
      Future<void> handed(
        UnitWorld world,
        Teammate coordinator,
        Teammate implementer, {
        required String unit,
        required String member,
      }) async {
        await world.units.add(
          coordinator.token,
          member: member,
          brief: briefOf(unit, 'The first'),
        );
        await world.watchWith(implementer, 'unit $unit is yours');
      }

      /// Ends [teammate]'s turn and waits for its record to have hc say it
      /// rests, its runs going on or not (mechanics only).
      Future<void> rested(UnitWorld world, Teammate teammate) async {
        await world.endTurn(teammate);
        await until(
          () => world.chats.agents.rests(
            teammate.chatId,
            StillRuns.untold,
          ),
          what: 'its turn ended',
        );
      }

      /// Starts [teammate]'s background run [id] of [command], as
      /// [description], and waits for its record to hold it (mechanics
      /// only).
      Future<void> runs(
        UnitWorld world,
        Teammate teammate,
        String id, {
        required String command,
        required String description,
      }) async {
        await world.taskStarts(
          teammate,
          id,
          command: command,
          description: description,
        );
        await until(
          () =>
              world.chats.agents.backgroundRunning(teammate.chatId).isNotEmpty,
          what: 'its record to hold its run',
        );
      }

      /// Ends [teammate]'s background run [id], the turn its notice begins
      /// ending, and waits for it to rest with nothing running (mechanics
      /// only).
      Future<void> ran(UnitWorld world, Teammate teammate, String id) async {
        await world.taskEnds(teammate, id);
        await until(
          () =>
              world.chats.agents.backgroundRunning(teammate.chatId).isEmpty &&
              world.units.rests(teammate.chatId),
        );
      }

      /// Lets [stall] pass from when it's timed, [pass] moving the units'
      /// clock, then the gather of the wakes it starts, and returns every
      /// line of [coordinator]'s messages that tells of [unit]'s stall
      /// (mechanics only).
      Future<List<String>> stallsAfter(
        UnitWorld world,
        HeldTimers timers,
        Teammate coordinator,
        String unit,
        void Function(Duration) pass,
      ) async {
        await until(() => timers.running.contains(stall), what: 'its stall');
        pass(stall);
        timers.fireFor(stall);
        await until(
          () =>
              world.units.unitNamed(coordinator.chatId, unit).stalledAt != null,
          what: '$unit\'s stall',
        );
        await until(() => timers.running.contains(gather));
        pass(gather);
        timers.fireFor(gather);
        await world.watchWith(coordinator, 'unit $unit stalls');
        await until(() => world.units.owedTo(coordinator.chatId).isEmpty);
        return [
          for (final lines in world.watchesOf(coordinator))
            for (final line in lines)
              if (line.startsWith('unit $unit stalls')) line,
        ];
      }

      /// The wall clock now, in whole milliseconds, as a unit's line keeps
      /// its time.
      DateTime wholeNow() => DateTime.fromMillisecondsSinceEpoch(
        DateTime.now().millisecondsSinceEpoch,
        isUtc: true,
      );

      group(
        'Given settings whose stall is 40 minutes, the units\' clock and timers held by the test, and S79 handed to its server-implementer, which runs `dart test test/units` in the background as "Run the units\' tests",',
        () {
          late UnitWorld world;
          late Teammate implementer;
          late HeldTimers timers;

          setUpAll(() async {
            final clock = wholeNow();
            timers = HeldTimers();
            final Teammate coordinator;
            (world, coordinator, implementer, _) = await teamOf(
              team: stallTeam,
              now: () => clock,
              timers: timers,
              member: 'server-implementer',
            );
            await handed(
              world,
              coordinator,
              implementer,
              unit: 'S79',
              member: 'server-implementer',
            );
            await runs(
              world,
              implementer,
              'tests',
              command: 'dart test test/units',
              description: 'Run the units\' tests',
            );
          });

          test(
            'when the implementer ends its turn and rests with no step, '
            'then no stall is timed while its run goes on.',
            () async {
              await rested(world, implementer);

              expect(timers.running, isNot(contains(stall)));
            },
          );
        },
      );

      group(
        'Given settings whose stall is 40 minutes, the units\' clock and timers held by the test, and S79 handed to its server-implementer, which runs `dart test test/units` in the background as "Run the units\' tests" and has rested with no step for 41 minutes since,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late HeldTimers timers;

          setUpAll(() async {
            var clock = wholeNow();
            timers = HeldTimers();
            (world, coordinator, implementer, _) = await teamOf(
              team: stallTeam,
              now: () => clock,
              timers: timers,
              member: 'server-implementer',
            );
            await handed(
              world,
              coordinator,
              implementer,
              unit: 'S79',
              member: 'server-implementer',
            );
            await runs(
              world,
              implementer,
              'tests',
              command: 'dart test test/units',
              description: 'Run the units\' tests',
            );
            await rested(world, implementer);
            clock = clock.add(const Duration(minutes: 41));
          });

          group('when its run ends, the turn its notice begins ending,', () {
            late List<Duration> timed;
            late List<UnitStepKind> steps;

            setUpAll(() async {
              await ran(world, implementer, 'tests');
              timed = timers.running;
              steps = [
                for (final (kind, _) in await world.stepsOf(
                  coordinator,
                  'S79',
                ))
                  kind,
              ];
            });

            test(
              'then its stall is timed from that turn\'s end, the whole stall still to come.',
              () {
                expect(timed, contains(stall));
              },
            );

            test('then S79 holds no stall yet.', () {
              expect(steps, isNot(contains(UnitStepKind.stalled)));
            });
          });
        },
      );

      group(
        'Given settings whose stall is 40 minutes, the units\' clock and timers held by the test, and S79 handed to its server-implementer, whose background run of `dart test test/units` ended 41 minutes into its rest, the turn its notice began ending with no step,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late HeldTimers timers;
          late DateTime clock;

          setUpAll(() async {
            clock = wholeNow();
            timers = HeldTimers();
            final Teammate implementer;
            (world, coordinator, implementer, _) = await teamOf(
              team: stallTeam,
              now: () => clock,
              timers: timers,
              member: 'server-implementer',
            );
            await handed(
              world,
              coordinator,
              implementer,
              unit: 'S79',
              member: 'server-implementer',
            );
            await runs(
              world,
              implementer,
              'tests',
              command: 'dart test test/units',
              description: 'Run the units\' tests',
            );
            await rested(world, implementer);
            clock = clock.add(const Duration(minutes: 41));
            await ran(world, implementer, 'tests');
          });

          group('when its stall passes with no step,', () {
            late List<String> stalls;

            setUpAll(() async {
              stalls = await stallsAfter(
                world,
                timers,
                coordinator,
                'S79',
                (by) => clock = clock.add(by),
              );
            });

            test(
              'then the coordinator is woken with one stall, which says it waits on nothing it recorded.',
              () {
                expect(stalls, [
                  'unit S79 stalls: server-implementer rests with no step for '
                      '40m, waiting on nothing it recorded · it recorded no '
                      'wait for S79',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given settings whose stall is 40 minutes, the units\' clock and timers held by the test, Ruddr resuming what fails, and S79 handed to its server-implementer, which ended its turn and rests with no step, its stall timed,',
        () {
          late UnitWorld world;
          late Teammate implementer;
          late HeldTimers timers;

          setUpAll(() async {
            final clock = wholeNow();
            timers = HeldTimers();
            final Teammate coordinator;
            (world, coordinator, implementer, _) = await teamOf(
              team: stallTeam,
              now: () => clock,
              timers: timers,
              member: 'server-implementer',
            );
            final resume = AutoResume(
              agents: world.chats.agents,
              list: world.chats.list,
              decisions: world.decisions,
              now: () => clock,
            );
            addTearDown(resume.close);
            await resume.start();
            await handed(
              world,
              coordinator,
              implementer,
              unit: 'S79',
              member: 'server-implementer',
            );
            await rested(world, implementer);
            await until(
              () => timers.running.contains(stall),
              what: 'its stall',
            );
          });

          test(
            'when its transcript shows Claude refusing its login, "Invalid API key", and hc says it is idle, '
            'then no stall is timed while that interruption stays open.',
            () async {
              final path = (await world.chats.transcripts.transcriptsOf(
                implementer.chatId,
              )).last.path;
              await appendLines(path, [
                claudeApiError(
                  'login-refused',
                  'Invalid API key · Fix external API key',
                  DateTime.now().toUtc(),
                  error: 'authentication_failed',
                ),
              ]);
              await until(
                () =>
                    world.chats.agents
                        .recordOf(implementer.chatId)
                        ?.interruption !=
                    null,
                what: 'its interruption',
              );
              await world.status(implementer, 'idle');
              await until(() => world.units.rests(implementer.chatId));

              expect(timers.running, isNot(contains(stall)));
            },
          );
        },
      );

      group(
        'Given settings whose stall is 40 minutes, the units\' clock held at 10:00 on 2 December 2026 and their timers by the test, and S79 handed to its server-implementer,',
        () {
          late UnitWorld world;
          late Teammate implementer;
          late HeldTimers timers;

          setUpAll(() async {
            final clock = DateTime.utc(2026, 12, 2, 10);
            timers = HeldTimers();
            final Teammate coordinator;
            (world, coordinator, implementer, _) = await teamOf(
              team: stallTeam,
              now: () => clock,
              timers: timers,
              member: 'server-implementer',
            );
            await handed(
              world,
              coordinator,
              implementer,
              unit: 'S79',
              member: 'server-implementer',
            );
          });

          group(
            'when the implementer asks to be woken at 11:00, and ends its turn and rests with no step,',
            () {
              late String asked;
              late List<Duration> timed;

              setUpAll(() async {
                asked = await world.wakes.at(implementer.token, '11:00');
                await rested(world, implementer);
                timed = timers.running;
              });

              test('then the ask prints a wake that wakes it at 11:00.', () {
                expect(asked, matches(r'^w\d+ · wakes you at 11:00$'));
              });

              test(
                'then its wake is timed for 11:00, and no stall while it waits.',
                () {
                  expect(
                    [
                      timed.contains(const Duration(hours: 1)),
                      timed.contains(stall),
                    ],
                    [true, false],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given settings whose stall is 40 minutes, the units\' clock held at 10:00 on 2 December 2026 and their timers by the test, and S79 handed to its server-implementer, which asked to be woken at 11:00 and rests with no step,',
        () {
          late UnitWorld world;
          late Teammate implementer;
          late HeldTimers timers;
          late DateTime clock;
          late String code;

          setUp(() async {
            clock = DateTime.utc(2026, 12, 2, 10);
            timers = HeldTimers();
            final Teammate coordinator;
            (world, coordinator, implementer, _) = await teamOf(
              team: stallTeam,
              now: () => clock,
              timers: timers,
              member: 'server-implementer',
            );
            await handed(
              world,
              coordinator,
              implementer,
              unit: 'S79',
              member: 'server-implementer',
            );
            code = (await world.wakes.at(
              implementer.token,
              '11:00',
            )).split(' · ').first;
            await rested(world, implementer);
          });

          test(
            'when it is 11:00, '
            'then its line comes typed into the implementer, once.',
            () async {
              clock = DateTime.utc(2026, 12, 2, 11);
              timers.fireFor(const Duration(hours: 1));
              await world.watchWith(implementer, 'wake $code');
              await until(
                () =>
                    !world.wakes.waitsFor(implementer.chatId) &&
                    world.wakes.owedTo(implementer.chatId).isEmpty,
              );
              final lines = [
                for (final watch in world.watchesOf(implementer))
                  for (final line in watch)
                    if (line.startsWith('wake $code')) line,
              ];

              expect(lines, ['wake $code · it\'s 11:00']);
            },
          );

          test(
            'when 15 minutes pass and it drops that wake, '
            'then its stall is timed from the drop, the whole stall to come.',
            () async {
              clock = clock.add(const Duration(minutes: 15));
              await world.wakes.drop(implementer.token, code);

              expect(timers.running, contains(stall));
            },
          );
        },
      );

      group(
        'Given settings whose stall is 40 minutes, the units\' clock held at 10:00 on 2 December 2026 and their timers by the test, and S79 handed to its server-implementer, which asked to be woken at 11:00, rested with no step, and dropped that wake 15 minutes on,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late HeldTimers timers;
          late DateTime clock;
          late String code;

          setUpAll(() async {
            clock = DateTime.utc(2026, 12, 2, 10);
            timers = HeldTimers();
            final Teammate implementer;
            (world, coordinator, implementer, _) = await teamOf(
              team: stallTeam,
              now: () => clock,
              timers: timers,
              member: 'server-implementer',
            );
            await handed(
              world,
              coordinator,
              implementer,
              unit: 'S79',
              member: 'server-implementer',
            );
            code = (await world.wakes.at(
              implementer.token,
              '11:00',
            )).split(' · ').first;
            await rested(world, implementer);
            clock = clock.add(const Duration(minutes: 15));
            await world.wakes.drop(implementer.token, code);
          });

          group('when its stall passes with no step,', () {
            late List<String> stalls;

            setUpAll(() async {
              stalls = await stallsAfter(
                world,
                timers,
                coordinator,
                'S79',
                (by) => clock = clock.add(by),
              );
            });

            test(
              'then the coordinator is woken with the stall, which says it last waited on 11:00, by the wake it dropped.',
              () {
                expect(stalls, [
                  'unit S79 stalls: server-implementer rests with no step for '
                      '40m, waiting on nothing it recorded · it last waited on '
                      '11:00, by $code',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given settings whose stall is 40 minutes, the units\' clock held at 10:00 on 2 December 2026 and their timers by the test, and S79 handed to its server-implementer, which was told then that the code of its review can\'t be read, and the turn that began ended with no step,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late HeldTimers timers;
          late DateTime clock;

          setUpAll(() async {
            clock = DateTime.utc(2026, 12, 2, 10);
            timers = HeldTimers();
            final Teammate implementer;
            (world, coordinator, implementer, _) = await teamOf(
              team: stallTeam,
              now: () => clock,
              timers: timers,
              member: 'server-implementer',
            );
            await handed(
              world,
              coordinator,
              implementer,
              unit: 'S79',
              member: 'server-implementer',
            );
            await world.wakes.unread(
              implementer.chatId,
              'pr-rocket-sled-7',
              'https://github.com/acme/rocket-sled/pull/7 shares no commit '
                  'with main',
              cause: UnreadCause.apart,
            );
            await world.watchWith(implementer, 'review pr-rocket-sled-7');
            await until(
              () => !world.wakes.waitsFor(implementer.chatId),
              what: 'that line taken',
            );
            await rested(world, implementer);
          });

          group('when its stall passes with no step,', () {
            late List<String> stalls;

            setUpAll(() async {
              stalls = await stallsAfter(
                world,
                timers,
                coordinator,
                'S79',
                (by) => clock = clock.add(by),
              );
            });

            test(
              'then the coordinator is woken with the stall, which says it recorded no wait.',
              () {
                expect(stalls, [
                  'unit S79 stalls: server-implementer rests with no step for '
                      '40m, waiting on nothing it recorded · it recorded no '
                      'wait for S79',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given settings whose stall is 40 minutes, the units\' clock held at 10:00 on 2 December 2026 and their timers by the test, and S79 handed to its server-implementer, which asked to be woken at 11:00, its line come then, and the turn it began ended with no step,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late HeldTimers timers;
          late DateTime clock;
          late String code;

          setUpAll(() async {
            clock = DateTime.utc(2026, 12, 2, 10);
            timers = HeldTimers();
            final Teammate implementer;
            (world, coordinator, implementer, _) = await teamOf(
              team: stallTeam,
              now: () => clock,
              timers: timers,
              member: 'server-implementer',
            );
            await handed(
              world,
              coordinator,
              implementer,
              unit: 'S79',
              member: 'server-implementer',
            );
            code = (await world.wakes.at(
              implementer.token,
              '11:00',
            )).split(' · ').first;
            await rested(world, implementer);
            clock = DateTime.utc(2026, 12, 2, 11);
            timers.fireFor(const Duration(hours: 1));
            await world.watchWith(implementer, 'wake $code');
            await until(() => !world.wakes.waitsFor(implementer.chatId));
            await rested(world, implementer);
          });

          group('when its stall passes with no step,', () {
            late List<String> stalls;

            setUpAll(() async {
              stalls = await stallsAfter(
                world,
                timers,
                coordinator,
                'S79',
                (by) => clock = clock.add(by),
              );
            });

            test(
              'then the coordinator is woken with the stall, which says it last waited on 11:00, by its wake.',
              () {
                expect(stalls, [
                  'unit S79 stalls: server-implementer rests with no step for '
                      '40m, waiting on nothing it recorded · it last waited on '
                      '11:00, by $code',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given settings whose stall is 40 minutes, the units\' clock held at 10:00 on 2 December 2026 and their timers by the test, the server-implementer\'s ask to be woken at 11:00, then S79 handed to it at 10:05, its wake\'s line come at 11:00, and the turn it began ended with no step,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late HeldTimers timers;
          late DateTime clock;
          late String code;

          setUpAll(() async {
            clock = DateTime.utc(2026, 12, 2, 10);
            timers = HeldTimers();
            final Teammate implementer;
            (world, coordinator, implementer, _) = await teamOf(
              team: stallTeam,
              now: () => clock,
              timers: timers,
              member: 'server-implementer',
            );
            code = (await world.wakes.at(
              implementer.token,
              '11:00',
            )).split(' · ').first;
            clock = DateTime.utc(2026, 12, 2, 10, 5);
            await handed(
              world,
              coordinator,
              implementer,
              unit: 'S79',
              member: 'server-implementer',
            );
            await rested(world, implementer);
            clock = DateTime.utc(2026, 12, 2, 11);
            timers.fireFor(const Duration(hours: 1));
            await world.watchWith(implementer, 'wake $code');
            await until(() => !world.wakes.waitsFor(implementer.chatId));
            await rested(world, implementer);
          });

          group('when its stall passes with no step,', () {
            late List<String> stalls;

            setUpAll(() async {
              stalls = await stallsAfter(
                world,
                timers,
                coordinator,
                'S79',
                (by) => clock = clock.add(by),
              );
            });

            test(
              'then the coordinator is woken with the stall, which says it last waited on 11:00, by the wake it asked before S79 came.',
              () {
                expect(stalls, [
                  'unit S79 stalls: server-implementer rests with no step for '
                      '40m, waiting on nothing it recorded · it last waited on '
                      '11:00, by $code',
                ]);
              },
            );
          });
        },
      );

      /// Starts a world, as [teamOf] does, whose project app lands on main,
      /// with [passed] passed by its reviewer, [unit] handed to its
      /// server-implementer, and that one's ask to be woken once
      /// [passed]'s land ends; returns the world, the coordinator, the
      /// implementer and the ask's code (mechanics only).
      Future<(UnitWorld, Teammate, Teammate, String)> landWaitOf({
        required DateTime Function() now,
        required HeldTimers timers,
        required String passed,
        required String unit,
      }) async {
        final (world, coordinator, implementer, reviewer) = await teamOf(
          team: stallTeam,
          now: now,
          timers: timers,
          member: 'server-implementer',
        );
        await File(world.teamYaml).writeAsString('''
$stallTeam
projects:
  app:
    branch: main
''');
        await world.inReview(
          coordinator,
          implementer,
          reviewer,
          passed,
          round: 1,
        );
        await world.units.pass(reviewer.token, passed);
        await handed(
          world,
          coordinator,
          implementer,
          unit: unit,
          member: 'server-implementer',
        );
        final code = (await world.wakes.land(
          implementer.token,
          passed,
        )).split(' · ').first;
        return (world, coordinator, implementer, code);
      }

      group(
        'Given settings whose stall is 40 minutes, the units\' clock and timers held by the test, a team whose project app lands on main, S80 passed, S79 handed to its server-implementer, and its ask to be woken once S80\'s land ends,',
        () {
          late UnitWorld world;
          late Teammate implementer;
          late HeldTimers timers;
          late DateTime clock;

          setUpAll(() async {
            clock = wholeNow();
            timers = HeldTimers();
            (world, _, implementer, _) = await landWaitOf(
              now: () => clock,
              timers: timers,
              passed: 'S80',
              unit: 'S79',
            );
          });

          test(
            'when the implementer ends its turn and rests with no step, and 41 minutes pass, '
            'then no stall is timed while its wake waits.',
            () async {
              await rested(world, implementer);
              clock = clock.add(const Duration(minutes: 41));

              expect(timers.running, isNot(contains(stall)));
            },
          );
        },
      );

      group(
        'Given settings whose stall is 40 minutes, the units\' clock and timers held by the test, a team whose project app lands on main, S80 passed, S79 handed to its server-implementer, its ask to be woken once S80\'s land ends, S80 since landed, its wake\'s line gone into the implementer, and the turn it began ended with no step,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late HeldTimers timers;
          late DateTime clock;
          late String code;

          setUpAll(() async {
            clock = wholeNow();
            timers = HeldTimers();
            final Teammate implementer;
            (world, coordinator, implementer, code) = await landWaitOf(
              now: () => clock,
              timers: timers,
              passed: 'S80',
              unit: 'S79',
            );
            await rested(world, implementer);
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await world.units.lands;
            await world.watchWith(implementer, 'wake $code');
            await until(() => !world.wakes.waitsFor(implementer.chatId));
            await rested(world, implementer);
          });

          group('when its stall passes with no step,', () {
            late List<String> stalls;

            setUpAll(() async {
              stalls = await stallsAfter(
                world,
                timers,
                coordinator,
                'S79',
                (by) => clock = clock.add(by),
              );
            });

            test(
              'then the coordinator is woken with the stall, which says it last waited on S80\'s land, by its wake.',
              () {
                expect(stalls, [
                  'unit S79 stalls: server-implementer rests with no step for '
                      '40m, waiting on nothing it recorded · it last waited on '
                      'S80\'s land, by $code',
                ]);
              },
            );
          });
        },
      );

      /// A world whose stall is 40 minutes, its units' clock [now] and its
      /// timers [timers], whose S79 its server-implementer handed in, the
      /// git making S79's review worktree held by [git] as its
      /// server-reviewer comes to rest; returns the world, the coordinator
      /// and the reviewer (mechanics only).
      Future<(UnitWorld, Teammate, Teammate)> reviewHeld({
        required DateTime Function() now,
        required HeldTimers timers,
        required HeldGit git,
      }) async {
        final (world, coordinator, implementer, reviewer) = await teamOf(
          team: stallTeam,
          now: now,
          timers: timers,
          member: 'server-implementer',
          reviewGit: git,
        );
        await handed(
          world,
          coordinator,
          implementer,
          unit: 'S79',
          member: 'server-implementer',
        );
        // The reviewer works on a message till S79 is done, so its review
        // waits for its rest, after done's own check of the patch.
        await world.chats.team.send(
          coordinator.token,
          'server-reviewer',
          'Look at S78 first',
        );
        await until(
          () => world.typedInto(reviewer).contains('Look at S78 first'),
        );
        await world.units.done(
          implementer.token,
          'S79',
          await world.patchAdding(coordinator, 'from S79'),
          '',
        );
        // Its worktree is added at the coordinator's HEAD, git's last word.
        await git.holdLast(
          await world.git(world.repositoryOf(coordinator), [
            'rev-parse',
            'HEAD',
          ]),
        );
        await rested(world, reviewer);
        await until(() => git.held, what: 'S79\'s review worktree held');
        return (world, coordinator, reviewer);
      }

      group(
        'Given settings whose stall is 40 minutes, the units\' clock and timers held by the test, a tide-reviewer that rests, and S79 handed in by its server-implementer while its server-reviewer works on the coordinator\'s message "Look at S78 first", which it then rests from, the git making S79\'s review worktree held for 30 minutes since, so S79 isn\'t handed to it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late HeldTimers timers;

          setUpAll(() async {
            var clock = wholeNow();
            timers = HeldTimers();
            (world, coordinator, _) = await reviewHeld(
              now: () => clock,
              timers: timers,
              git: await HeldGit.make(),
            );
            await world.member(coordinator, 'reviewer', name: 'tide-reviewer');
            clock = clock.add(const Duration(minutes: 30));
          });

          group('when its review moves to the tide-reviewer,', () {
            late List<Duration> timed;

            setUpAll(() async {
              await world.units.move(
                coordinator.token,
                'S79',
                review: 'tide-reviewer',
              );
              timed = timers.running;
            });

            test('then its stall is timed whole, from its move.', () {
              expect(timed, contains(stall));
            });

            test(
              'then nothing is timed for the 10 minutes left of the server-reviewer\'s.',
              () {
                expect(timed, isNot(contains(const Duration(minutes: 10))));
              },
            );
          });
        },
      );

      group(
        'Given settings that never stall, the units\' clock and timers held by the test, and S79 in the hand of its server-implementer, which rests with no step,',
        () {
          late UnitWorld world;
          late Teammate reviewer;
          late HeldTimers timers;

          setUpAll(() async {
            final clock = wholeNow();
            timers = HeldTimers();
            final Teammate coordinator;
            final Teammate implementer;
            (world, coordinator, implementer, reviewer) = await teamOf(
              team: quietTeam,
              now: () => clock,
              timers: timers,
              member: 'server-implementer',
            );
            await handed(
              world,
              coordinator,
              implementer,
              unit: 'S79',
              member: 'server-implementer',
            );
            await rested(world, implementer);
          });

          test(
            'when the settings give a stall of 40 minutes, and the server-reviewer alone ends a turn, '
            'then the server-implementer\'s stall is timed.',
            () async {
              await File(world.teamYaml).writeAsString(stallTeam);
              await world.endTurn(reviewer);
              await until(
                () => timers.running.isNotEmpty,
                what: 'a stall timed',
              );

              expect(timers.running, contains(stall));
            },
          );
        },
      );

      group(
        'Given settings whose stall is 40 minutes, the units\' clock and timers held by the test, S79 in the hand of its server-implementer, which rests with no step, and its server-reviewer\'s question on it, "Which way?", which holds its stall,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;
          late HeldTimers timers;

          setUpAll(() async {
            final clock = wholeNow();
            timers = HeldTimers();
            final Teammate implementer;
            (world, coordinator, implementer, reviewer) = await teamOf(
              team: stallTeam,
              now: () => clock,
              timers: timers,
              member: 'server-implementer',
            );
            await handed(
              world,
              coordinator,
              implementer,
              unit: 'S79',
              member: 'server-implementer',
            );
            await rested(world, implementer);
            await world.units.ask(reviewer.token, 'S79', 'Which way?');
            await rested(world, reviewer);
            await until(
              () => !timers.running.contains(stall),
              what: 'its stall held by the question',
            );
          });

          test(
            'when the coordinator answers it, "This way", and a wake of the server-reviewer\'s moves as that answer is told, '
            'then the server-implementer\'s stall is timed.',
            () async {
              final moved = world.units.changes.first.then(
                (_) => world.units.wakesMoved([reviewer.chatId]),
              );
              await world.units.answer(coordinator.token, 'S79', 'This way');
              await untilDone(moved, 'the answer to be told');

              expect(timers.running, contains(stall));
            },
          );
        },
      );

      test(
        'Given settings whose stall is 40 minutes, the units\' clock and timers held by the test, S79 in the hand of its server-implementer, which asked "Which way?" and rests, and S80 in the hand of its light-implementer, which asked "Which colour?", was answered and rests, '
        'when the server starts again and 40 minutes pass, '
        'then S80 stalls, and S79, whose question waits still, doesn\'t.',
        () async {
          var clock = wholeNow();
          final timers = HeldTimers();
          final (world, coordinator, implementer, _) = await teamOf(
            team: stallTeam,
            now: () => clock,
            timers: timers,
            member: 'server-implementer',
          );
          final light = await world.member(
            coordinator,
            'implementer',
            name: 'light-implementer',
          );
          await handed(
            world,
            coordinator,
            implementer,
            unit: 'S79',
            member: 'server-implementer',
          );
          await handed(
            world,
            coordinator,
            light,
            unit: 'S80',
            member: 'light-implementer',
          );
          await world.units.ask(implementer.token, 'S79', 'Which way?');
          await rested(world, implementer);
          await world.units.ask(light.token, 'S80', 'Which colour?');
          await world.units.answer(coordinator.token, 'S80', 'Slate');
          await world.watchWith(light, 'unit S80 answer');
          await rested(world, light);

          await world.restart();
          await until(
            () => timers.running.contains(stall),
            what: 'a stall timed',
          );
          clock = clock.add(stall);
          timers.fireFor(stall);
          await until(
            () =>
                world.units.unitNamed(coordinator.chatId, 'S80').stalledAt !=
                null,
            what: 'S80\'s stall',
          );

          expect(
            world.units.unitNamed(coordinator.chatId, 'S79').stalledAt,
            isNull,
          );
        },
      );

      group(
        'Given settings whose stall is 40 minutes, the units\' clock and timers held by the test, and S79 handed in by its server-implementer while its server-reviewer works on the coordinator\'s message "Look at S78 first", which it then rests from, the git making S79\'s review worktree held, so S79 isn\'t handed to the reviewer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late HeldTimers timers;
          late DateTime clock;

          setUpAll(() async {
            clock = wholeNow();
            timers = HeldTimers();
            (world, coordinator, _) = await reviewHeld(
              now: () => clock,
              timers: timers,
              git: await HeldGit.make(),
            );
          });

          group('when its stall passes with no step,', () {
            late List<String> stalls;

            setUpAll(() async {
              stalls = await stallsAfter(
                world,
                timers,
                coordinator,
                'S79',
                (by) => clock = clock.add(by),
              );
            });

            test(
              'then the coordinator is woken with the stall, which says its reviewer has rested 40m and wasn\'t handed it, and how to look at the reviewer.',
              () {
                expect(stalls, [
                  'unit S79 stalls: server-reviewer has rested 40m and '
                      'wasn\'t handed it · ruddr agent peek server-reviewer',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given settings whose stall is 40 minutes, the units\' clock and timers held by the test, S79 handed in by its server-implementer while its server-reviewer works on the coordinator\'s message "Look at S78 first", which it then rests from, the git making S79\'s review worktree held, '
        'and S79\'s stall told, 40 minutes on,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;
          late HeldGit git;

          setUpAll(() async {
            var clock = wholeNow();
            final timers = HeldTimers();
            git = await HeldGit.make();
            (world, coordinator, reviewer) = await reviewHeld(
              now: () => clock,
              timers: timers,
              git: git,
            );
            await stallsAfter(
              world,
              timers,
              coordinator,
              'S79',
              (by) => clock = clock.add(by),
            );
          });

          group('when its git lets go,', () {
            late List<String> line;

            setUpAll(() async {
              await git.release();
              line = await world.watchWith(reviewer, 'unit S79 to review');
            });

            test('then S79\'s review line goes to the reviewer.', () {
              expect(line, [
                'unit S79 to review, round 1, from server-implementer · '
                    'ruddr unit next',
              ]);
            });

            test('then S79 stands stalled no more: its hand ended it.', () {
              expect(
                world.units.unitNamed(coordinator.chatId, 'S79').stalledAt,
                isNull,
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
