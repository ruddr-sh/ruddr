import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show wakesEndedIn, wakesSetIn;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeCommandCall,
        claudeCommandEnded,
        claudePrompt,
        claudeReply,
        claudeTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/turn_chats.dart' show itemsToldBy;
import 'support/unit_world.dart';

/// An agent's asks to be woken (S157; protocol/p1 A): no agent holds a call
/// to wait. `ruddr wake land` asks the server to wake it once that
/// unit of its team has landed or its land has failed, `ruddr wake rest`
/// once the agent it names ends its turn and rests; each answers at once.
/// The server keeps each ask and fires it once: its line is typed in as a
/// line of a `<ruddr-watch>` message, once, after a pause or a restart too,
/// a failed land's with its coordinator's wake. An ask for what already
/// happened answers so and keeps nothing. `ruddr wake at` asks for a set
/// time, its next one for a time of day, in the zone a date and time
/// names, and refuses one passed or one that doesn't exist (S297).
void main() {
  withServerpod(
    'An agent\'s asks to be woken',
    (sessionBuilder, _) {
      /// The lines of [teammate]'s typed `<ruddr-watch>` messages that a
      /// fired ask wrote, in order.
      List<String> wakeLinesOf(UnitWorld world, Teammate teammate) => [
        for (final lines in world.watchesOf(teammate))
          for (final line in lines)
            if (line.startsWith('wake w')) line,
      ];

      /// [world]'s team on the quiet team's settings, its coordinator's
      /// project `app` landing on main as [projects] says, its unit S80
      /// passed in round 1; returns the coordinator and its member
      /// server-implementer.
      Future<(Teammate, Teammate)> passedIn(
        UnitWorld world, {
        String projects = '',
      }) async {
        final coordinator = await world.coordinator();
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
        await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
$projects''');
        await world.inReview(
          coordinator,
          implementer,
          reviewer,
          'S80',
          round: 1,
        );
        await world.units.pass(reviewer.token, 'S80');
        return (coordinator, implementer);
      }

      /// Starts [world]'s units again on a database that holds its answer
      /// to the first write of an ask of [asker]'s, then asks with [ask],
      /// once that ask is written: returns it, its answer still held, and
      /// what lets that answer go (mechanics only).
      Future<({Future<String> asking, Completer<void> release})> writeHeld(
        UnitWorld world,
        Teammate asker,
        Future<String> Function() ask,
      ) async {
        final written = Completer<void>();
        final release = Completer<void>();
        addTearDown(() {
          if (!release.isCompleted) release.complete();
        });
        await world.restartAnsweringAfter(() async {
          if (written.isCompleted) return;
          final asks = await WakeAsk.db.find(
            sessionBuilder.build(),
            where: (t) => t.chatId.equals(asker.chatId),
          );
          if (asks.isEmpty) return;
          written.complete();
          await release.future;
        });
        final asking = ask();
        await untilDone(written.future, 'the ask written');
        return (asking: asking, release: release);
      }

      group(
        'Given a team whose project app lands on main, S80 passed, and the coordinator\'s ask to be woken once S80\'s land ends,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String asked;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            (coordinator, _) = await passedIn(world);
            asked = await world.wakes.land(coordinator.token, 'S80');
          });

          group('when S80 lands,', () {
            late String tip;
            late List<String> lines;
            late String listed;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              tip = await world.git(world.repositoryOf(coordinator), [
                'rev-parse',
                '--short=7',
                'main',
              ]);
              await world.watchWith(coordinator, 'wake w');
              lines = wakeLinesOf(world, coordinator);
              listed = await world.wakes.list(coordinator.token);
            });

            test(
              'then the ask printed a wake that wakes you once S80\'s land ends.',
              () {
                expect(
                  asked,
                  matches(r"^w\d+ · wakes you once S80's land ends$"),
                );
              },
            );

            test(
              'then the coordinator is typed its line once: S80 landed as its commit.',
              () {
                expect(lines, [
                  'wake ${asked.split(' · ').first} · S80 landed as $tip',
                ]);
              },
            );

            test('then no wake of the coordinator\'s waits.', () {
              expect(listed, 'no wakes asked');
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a check that fails with exit 3, S80 passed, its coordinator\'s state open in the app, and the coordinator\'s ask to be woken once S80\'s land ends,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String code;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            (coordinator, _) = await passedIn(
              world,
              projects: '    check: exit 3\n',
            );
            await world.watching(coordinator);
            code = (await world.wakes.land(
              coordinator.token,
              'S80',
            )).split(' · ').first;
          });

          group('when S80\'s land fails,', () {
            late List<String> message;
            late List<String> lines;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              message = await world.watchWith(coordinator, 'wake $code');
              lines = wakeLinesOf(world, coordinator);
            });

            test(
              'then the coordinator\'s wake of S80 gone back and the ask\'s line come in the same message.',
              () {
                expect(
                  [
                    message.any(
                      (line) => line.startsWith(
                        'unit S80 went back to server-implementer, round 1: '
                        'the project\'s check failed with exit 3',
                      ),
                    ),
                    message.any(
                      (line) => line.startsWith(
                        'wake $code · S80 not landed: the project\'s check '
                        'failed with exit 3',
                      ),
                    ),
                  ],
                  [true, true],
                );
              },
            );

            test('then the ask\'s line is typed once.', () {
              expect(lines.length, 1);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed, its member server-implementer\'s ask to be woken once S80\'s land ends, and server-implementer paused,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String code;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            (coordinator, implementer) = await passedIn(world);
            code = (await world.wakes.land(
              implementer.token,
              'S80',
            )).split(' · ').first;
            await world.chats.pause(
              implementer.chatId,
              session: '5d0c7a21-0000-4000-8000-000000000157',
            );
          });

          group(
            'when S80 lands, and server-implementer is resumed and ready,',
            () {
              late List<String> whilePaused;
              late List<String> lines;

              setUpAll(() async {
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
                await world.units.lands;
                whilePaused = [
                  for (final (terminal, text, _) in sends(world.chats.core))
                    if (terminal == implementer.agent.id &&
                        '$text'.contains('wake $code'))
                      '$text',
                ];
                await world.chats.agents.resume(implementer.chatId);
                final back = await world.chats.readyBack(implementer.chatId);
                final resumed = (
                  agent: back,
                  chatId: implementer.chatId,
                  token: implementer.token,
                );
                await world.watchWith(resumed, 'wake $code');
                lines = wakeLinesOf(world, resumed);
              });

              test('then nothing of it went in while it was paused.', () {
                expect(whilePaused, isEmpty);
              });

              test(
                'then its line went in once it was back and ready, once.',
                () {
                  expect(lines.length, 1);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed, the coordinator\'s ask to be woken once S80\'s land ends, and the server started again,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String code;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            (coordinator, _) = await passedIn(world);
            code = (await world.wakes.land(
              coordinator.token,
              'S80',
            )).split(' · ').first;
            await world.restart();
          });

          group('when S80 lands,', () {
            late List<String> lines;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              await world.watchWith(coordinator, 'wake $code');
              lines = wakeLinesOf(world, coordinator);
            });

            test('then its line is typed into the coordinator, once.', () {
              expect(
                [
                  lines.length,
                  lines.single.startsWith('wake $code · S80 landed as '),
                ],
                [1, true],
              );
            });
          });
        },
      );

      group(
        'Given a team whose member server-implementer works, and the coordinator\'s ask to be woken once it rests,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String asked;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.status(implementer, 'working');
            asked = await world.wakes.rest(
              coordinator.token,
              'server-implementer',
            );
          });

          group('when its turn ends and it rests,', () {
            late List<String> lines;
            late String listed;

            setUpAll(() async {
              await world.status(implementer, 'idle');
              await world.endTurn(implementer);
              await world.watchWith(coordinator, 'wake w');
              lines = wakeLinesOf(world, coordinator);
              listed = await world.wakes.list(coordinator.token);
            });

            test(
              'then the ask printed a wake that wakes you once server-implementer rests.',
              () {
                expect(
                  asked,
                  matches(r'^w\d+ · wakes you once server-implementer rests$'),
                );
              },
            );

            test(
              'then the coordinator is typed its line once: server-implementer rests.',
              () {
                expect(lines, [
                  'wake ${asked.split(' · ').first} · server-implementer rests',
                ]);
              },
            );

            test('then no wake of the coordinator\'s waits.', () {
              expect(listed, 'no wakes asked');
            });
          });
        },
      );

      group(
        'Given a team whose S80 landed as its commit, and whose member server-implementer rests, its turn on the land\'s line ended (L228),',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String tip;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final Teammate implementer;
            (coordinator, implementer) = await passedIn(world);
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await world.units.lands;
            await world.watchWith(implementer, 'S80 landed as');
            await world.endTurn(implementer);
            tip = await world.git(world.repositoryOf(coordinator), [
              'rev-parse',
              '--short=7',
              'main',
            ]);
          });

          group(
            'when the coordinator asks to be woken once S80\'s land ends,',
            () {
              late String asked;
              late String listed;

              setUpAll(() async {
                asked = await world.wakes.land(coordinator.token, 'S80');
                listed = await world.wakes.list(coordinator.token);
              });

              test(
                'then it answers that S80 landed already, as its commit.',
                () {
                  expect(asked, 'S80 landed already as $tip');
                },
              );

              test('then it keeps nothing.', () {
                expect(listed, 'no wakes asked');
              });
            },
          );

          group(
            'when the coordinator asks to be woken once server-implementer rests,',
            () {
              late String asked;
              late String listed;

              setUpAll(() async {
                asked = await world.wakes.rest(
                  coordinator.token,
                  'server-implementer',
                );
                listed = await world.wakes.list(coordinator.token);
              });

              test('then it answers that server-implementer rests now.', () {
                expect(asked, 'server-implementer rests now');
              });

              test('then it keeps nothing.', () {
                expect(listed, 'no wakes asked');
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a check that fails with exit 3, and S80 passed, whose land failed,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            (coordinator, _) = await passedIn(
              world,
              projects: '    check: exit 3\n',
            );
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await world.units.lands;
          });

          group(
            'when the coordinator asks to be woken once S80\'s land ends,',
            () {
              late String asked;
              late String listed;
              late UnitLand land;

              setUpAll(() async {
                asked = await world.wakes.land(coordinator.token, 'S80');
                listed = await world.wakes.list(coordinator.token);
                land = (await world.landsOf(coordinator)).single;
              });

              test(
                'then it answers that S80\'s land ended already, not landed as the project\'s check failed with exit 3, with its log and its worktree, named by its land (S469).',
                () {
                  final repository = world.repositoryOf(coordinator);
                  expect(
                    asked,
                    'S80\'s land ended already: not landed: the project\'s '
                    'check failed with exit 3, so nothing was committed · its '
                    'log '
                    '$repository/.ruddr/land_${land.key}.log · its worktree '
                    '$repository/.ruddr/land_${land.key}',
                  );
                },
              );

              test('then it keeps nothing.', () {
                expect(listed, 'no wakes asked');
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a check that fails with exit 3, and S80 passed, whose land failed, and the server started again,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            (coordinator, _) = await passedIn(
              world,
              projects: '    check: exit 3\n',
            );
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await world.units.lands;
            await world.restart();
          });

          group(
            'when the coordinator asks to be woken once S80\'s land ends,',
            () {
              late String asked;
              late String listed;
              late UnitLand land;

              setUpAll(() async {
                asked = await world.wakes.land(coordinator.token, 'S80');
                listed = await world.wakes.list(coordinator.token);
                land = (await world.landsOf(coordinator)).single;
              });

              test(
                'then it answers that S80\'s land ended already, not landed as the project\'s check failed with exit 3, with its log and its worktree, named by its land (S469).',
                () {
                  final repository = world.repositoryOf(coordinator);
                  expect(
                    asked,
                    'S80\'s land ended already: not landed: the project\'s '
                    'check failed with exit 3, so nothing was committed · its '
                    'log '
                    '$repository/.ruddr/land_${land.key}.log · its worktree '
                    '$repository/.ruddr/land_${land.key}',
                  );
                },
              );

              test('then it keeps nothing.', () {
                expect(listed, 'no wakes asked');
              });
            },
          );
        },
      );

      group(
        'Given a team whose member server-implementer works, and the coordinator\'s ask to be woken once it rests, the database\'s answer to that ask\'s write held,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late ({Future<String> asking, Completer<void> release}) held;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.status(implementer, 'working');
            held = await writeHeld(
              world,
              coordinator,
              () => world.wakes.rest(coordinator.token, 'server-implementer'),
            );
          });

          group(
            'when its turn ends and it rests before that answer, and the answer comes,',
            () {
              late String asked;
              late List<String> lines;
              late String listed;

              setUpAll(() async {
                await world.status(implementer, 'idle');
                await world.endTurn(implementer);
                held.release.complete();
                asked = await held.asking;
                await world.watchWith(coordinator, 'wake w');
                lines = wakeLinesOf(world, coordinator);
                listed = await world.wakes.list(coordinator.token);
              });

              test(
                'then the coordinator is typed its line once: server-implementer rests.',
                () {
                  expect(lines, [
                    'wake ${asked.split(' · ').first} · server-implementer rests',
                  ]);
                },
              );

              test('then no wake of the coordinator\'s waits.', () {
                expect(listed, 'no wakes asked');
              });
            },
          );
        },
      );

      group(
        'Given a team whose member server-implementer works, and the coordinator\'s ask to be woken once it rests, the database\'s answer to that ask\'s write held,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late ({Future<String> asking, Completer<void> release}) held;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.status(implementer, 'working');
            held = await writeHeld(
              world,
              coordinator,
              () => world.wakes.rest(coordinator.token, 'server-implementer'),
            );
          });

          group(
            'when its turn ends, it rests and starts another turn before that answer, and the answer comes,',
            () {
              late String asked;
              late List<String> lines;
              late String listed;

              setUpAll(() async {
                await world.status(implementer, 'idle');
                await world.endTurn(implementer);
                await until(() => world.units.rests(implementer.chatId));
                await world.status(implementer, 'working');
                held.release.complete();
                asked = await held.asking;
                await world.watchWith(coordinator, 'wake w');
                lines = wakeLinesOf(world, coordinator);
                listed = await world.wakes.list(coordinator.token);
              });

              test(
                'then the coordinator is typed its line once: server-implementer rests.',
                () {
                  expect(lines, [
                    'wake ${asked.split(' · ').first} · server-implementer rests',
                  ]);
                },
              );

              test('then no wake of the coordinator\'s waits.', () {
                expect(listed, 'no wakes asked');
              });
            },
          );
        },
      );

      group(
        'Given a team whose member first works, the coordinator\'s ask to be woken once it rests, and a database that refuses the units\' writes for a while,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate first;
          late String asked;
          var down = false;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            first = await world.member(
              coordinator,
              'implementer',
              name: 'first',
            );
            await world.status(first, 'working');
            await world.restartRefusingWhile(() => down);
            asked = await world.wakes.rest(coordinator.token, 'first');
          });

          group(
            'when first rests while the database refuses its write, works again, the database is back, and the coordinator works and is ready again,',
            () {
              late List<String> lines;
              late String listed;

              setUpAll(() async {
                down = true;
                await world.status(first, 'idle');
                await world.endTurn(first);
                await until(
                  () => world.logLines.any(
                    (line) => line.startsWith('could not fire the wakes'),
                  ),
                );
                await world.status(first, 'working');
                await world.units.locked(() async {});
                down = false;
                await world.status(coordinator, 'working');
                await world.status(coordinator, 'idle');
                await world.watchWith(coordinator, 'wake w');
                lines = wakeLinesOf(world, coordinator);
                listed = await world.wakes.list(coordinator.token);
              });

              test(
                'then the coordinator is typed its line once: first rests.',
                () {
                  expect(lines, [
                    'wake ${asked.split(' · ').first} · first rests',
                  ]);
                },
              );

              test('then no wake of the coordinator\'s waits.', () {
                expect(listed, 'no wakes asked');
              });
            },
          );
        },
      );

      group(
        'Given a team whose members first and second work, the coordinator\'s asks to be woken once each rests, and a database that refuses the units\' writes for a while,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate first;
          late Teammate second;
          late String firstAsked;
          late String secondAsked;
          var down = false;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            first = await world.member(
              coordinator,
              'implementer',
              name: 'first',
            );
            second = await world.member(
              coordinator,
              'implementer',
              name: 'second',
            );
            await world.status(first, 'working');
            await world.status(second, 'working');
            await world.restartRefusingWhile(() => down);
            firstAsked = await world.wakes.rest(coordinator.token, 'first');
            secondAsked = await world.wakes.rest(coordinator.token, 'second');
          });

          group(
            'when first rests while the database refuses its write, works again, the database is back, and second rests,',
            () {
              late List<String> lines;
              late String listed;

              setUpAll(() async {
                down = true;
                await world.status(first, 'idle');
                await world.endTurn(first);
                await until(
                  () => world.logLines.any(
                    (line) => line.startsWith('could not fire the wakes'),
                  ),
                );
                await world.status(first, 'working');
                await world.units.locked(() async {});
                down = false;
                await world.status(second, 'idle');
                await world.endTurn(second);
                await until(() => wakeLinesOf(world, coordinator).length > 1);
                lines = wakeLinesOf(world, coordinator);
                listed = await world.wakes.list(coordinator.token);
              });

              test(
                'then the coordinator is typed both lines once: first rests, then second rests.',
                () {
                  expect(lines, [
                    'wake ${firstAsked.split(' · ').first} · first rests',
                    'wake ${secondAsked.split(' · ').first} · second rests',
                  ]);
                },
              );

              test('then no wake of the coordinator\'s waits.', () {
                expect(listed, 'no wakes asked');
              });
            },
          );
        },
      );

      group(
        'Given a team whose members first and second rest with no unit, the coordinator\'s wakes saying so kept 200 ms apart and gathering for 300 ms, second then working, the coordinator\'s ask to be woken once second rests, the units\' clock and timers held by the test, and a database that refuses the units\' writes for a while (L434),',
        () {
          const gather = Duration(milliseconds: 300);
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate second;
          late DateTime clock;
          late HeldTimers timers;
          late String asked;
          var down = false;

          setUpAll(() async {
            // Whole milliseconds, as a unit's line keeps its time.
            clock = DateTime.fromMillisecondsSinceEpoch(
              DateTime.now().millisecondsSinceEpoch,
              isUtc: true,
            );
            timers = HeldTimers();
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              gather: gather,
              now: () => clock,
              timers: timers,
            );
            coordinator = await world.coordinator();
            await world.restartRefusingWhile(() => down);
            await world.member(coordinator, 'implementer', name: 'first');
            await until(
              () => timers.running.contains(gather),
              what: 'first\'s wake to gather',
            );
            clock = clock.add(const Duration(milliseconds: 200));
            second = await world.member(
              coordinator,
              'implementer',
              name: 'second',
            );
            await untilDone(() async {
              while ((await world.wakesOf(coordinator)).length < 2) {}
            }(), 'second\'s wake to be kept');
            await world.status(second, 'working');
            asked = await world.wakes.rest(coordinator.token, 'second');
          });

          group(
            'when their gather\'s time passes while the database refuses to keep its wakes told, the database is back, and second rests,',
            () {
              late List<String> lines;
              late String listed;

              setUpAll(() async {
                down = true;
                clock = clock.add(const Duration(milliseconds: 100));
                timers.fireFor(gather);
                await world.watchWith(coordinator, 'second rests with no unit');
                await until(
                  () => !world.decisions.typingInto(coordinator.chatId),
                  what: 'the wakes\' told write to end',
                );
                down = false;
                await world.status(second, 'idle');
                await world.endTurn(second);
                await world.watchWith(coordinator, 'wake w');
                lines = wakeLinesOf(world, coordinator);
                listed = await world.wakes.list(coordinator.token);
              });

              test(
                'then the coordinator is typed its line once: second rests.',
                () {
                  expect(lines, [
                    'wake ${asked.split(' · ').first} · second rests',
                  ]);
                },
              );

              test(
                'then that line reads as the end of the wake its ask printed (S966).',
                () {
                  final wake = asked.split(' · ').first;

                  expect(
                    [wakesSetIn(asked), wakesEndedIn(lines)],
                    [
                      [wake],
                      [wake],
                    ],
                  );
                },
              );

              test('then no wake of the coordinator\'s waits.', () {
                expect(listed, 'no wakes asked');
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed, whose member server-implementer works, and the coordinator\'s asks to be woken once S80\'s land ends, then once server-implementer rests,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String land;
          late String rest;

          setUp(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            (coordinator, implementer) = await passedIn(world);
            await world.status(implementer, 'working');
            land = await world.wakes.land(coordinator.token, 'S80');
            rest = await world.wakes.rest(
              coordinator.token,
              'server-implementer',
            );
          });

          test(
            'when the coordinator lists its wakes, then it prints each as its ask did, oldest first.',
            () async {
              final listed = await world.wakes.list(coordinator.token);

              expect(listed, '$land\n$rest');
            },
          );

          group(
            'when the coordinator drops the land\'s, and S80 lands (L228),',
            () {
              late String dropped;
              late String listed;
              late List<String> lines;

              setUp(() async {
                final code = land.split(' · ').first;
                dropped = await world.wakes.drop(coordinator.token, code);
                listed = await world.wakes.list(coordinator.token);
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
                await world.units.lands;
                // Its line asking it to remove what it made goes in as it works
                // (L228); the rest's fires after it: the land's would have come
                // first.
                await world.watchWith(implementer, 'S80 landed as');
                await world.status(implementer, 'idle');
                await world.endTurn(implementer);
                await world.watchWith(coordinator, 'wake w');
                lines = wakeLinesOf(world, coordinator);
              });

              test(
                'then the drop prints it dropped, the list holds the rest\'s alone, and only the rest\'s line is typed.',
                () {
                  expect(
                    [dropped, listed, lines],
                    [
                      '${land.split(' · ').first} · dropped',
                      rest,
                      [
                        'wake ${rest.split(' · ').first} · server-implementer rests',
                      ],
                    ],
                  );
                },
              );
            },
          );
        },
      );
      group(
        'Given a coordinator at work on the wake it asked for in the turn your "Tell me once the reviewer rests." began, none left to come,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.firstTurnEnds(coordinator);
            // A reviewer's rest types no line but the wake's (S439).
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.status(reviewer, 'working');
            final asked = await world.wakes.rest(
              coordinator.token,
              'server-reviewer',
            );
            final now = DateTime.now();
            await world.recordedLines(coordinator, [
              claudePrompt('p1', 'Tell me once the reviewer rests.', now),
              claudeCommandCall(
                'c1',
                'ruddr wake rest server-reviewer',
                now,
              ),
              claudeCommandEnded('c1', asked, now),
              claudeTurnEnd('e1', now),
            ]);
            await world.status(reviewer, 'idle');
            await world.endTurn(reviewer);
            await world.watchWith(coordinator, 'wake w');
            await world.takeTyped(coordinator);
            await world.status(coordinator, 'working');
            await until(
              () => !world.wakes.waitsFor(coordinator.chatId),
              what: 'the wake given',
            );
          });

          test(
            'when the server starts again, and then the coordinator says "It rests.", '
            'then those words are a message to you (S966).',
            () async {
              await world.restartServer();
              final tail = (await world.chats.transcripts.follow(
                coordinator.chatId,
              ))!;
              final told = await itemsToldBy(tail);
              final now = DateTime.now();
              await world.recordedLines(coordinator, [
                claudeReply('r1', 'It rests.', now, tokens: 3000),
                claudeTurnEnd('e2', now),
              ]);
              await tail.caughtUp();

              expect(told['r1']?.toYou, isTrue);
            },
          );
        },
      );

      group(
        'Given a team, its member server-implementer, and the units\' clock held at 10:00 on 2 December 2026,',
        () {
          late UnitWorld world;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              now: () => DateTime.utc(2026, 12, 2, 10),
            );
            final coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
          });

          test(
            'when it asks to be woken at 9:30, '
            'then the ask prints a wake at tomorrow\'s 9:30, its date first.',
            () async {
              final printed = await world.wakes.at(implementer.token, '9:30');

              expect(
                printed,
                matches(r'^w\d+ · wakes you at 2026-12-03 09:30$'),
              );
            },
          );

          test(
            'when it asks to be woken at 11:00, '
            'then it waits for a wake since 10:00 (S966).',
            () async {
              await world.wakes.at(implementer.token, '11:00');

              expect(
                world.wakes.askedSince(implementer.chatId),
                DateTime.utc(2026, 12, 2, 10),
              );
            },
          );

          test(
            'when it asks to be woken at 25:00, '
            'then it is refused, with how a time is named.',
            () async {
              final failure = await failureOf(
                () => world.wakes.at(implementer.token, '25:00'),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'no time 25:00: name a time of day, as 11:00, or a date and '
                  'time, as 2026-12-02T11:00',
                ),
              );
            },
          );

          test(
            'when it asks to be woken at 2026-12-02T25:00, '
            'then it is refused, with how a time is named, its hour rolled over to no other day.',
            () async {
              final failure = await failureOf(
                () => world.wakes.at(implementer.token, '2026-12-02T25:00'),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'no time 2026-12-02T25:00: name a time of day, as 11:00, or '
                  'a date and time, as 2026-12-02T11:00',
                ),
              );
            },
          );

          test(
            'when it asks to be woken at 2026-12-02T12:00+01:00, '
            'then the ask prints a wake at 11:00, by the units\' clock.',
            () async {
              final printed = await world.wakes.at(
                implementer.token,
                '2026-12-02T12:00+01:00',
              );

              expect(printed, matches(r'^w\d+ · wakes you at 11:00$'));
            },
          );

          test(
            'when it asks to be woken at 2026-12-01T11:00, '
            'then it is refused: that time has passed.',
            () async {
              final failure = await failureOf(
                () => world.wakes.at(implementer.token, '2026-12-01T11:00'),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  '2026-12-01T11:00 has passed',
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
