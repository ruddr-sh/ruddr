import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/unit_world.dart';

/// Each land checks alone (S243; team/p28 A): only the units its own call
/// names. A land that touches no part goes next, after the check under
/// way, ahead even of those moved or called first (S311), and one called
/// `--first` goes next after those, each kind in its order; a land that
/// waits moves with `ruddr unit move`, whole, first or after another, or
/// out of the queue with `--out` (L276), and one under way doesn't; and a
/// restart keeps the queue's order. `--out` reaches the units endpoint as
/// the CLI calls it (L318).
void main() {
  withServerpod(
    'Lands alone',
    (sessionBuilder, endpoints) {
      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, writing notes/s80.txt, landing, its check waiting at the gate, S81 and S82 passed, in that order, writing notes/s81.txt and notes/s82.txt, and D90 passed, writing docs/d90.md,',
        () {
          late _Queue queue;

          setUpAll(() async {
            queue = await _Queue.start(
              sessionBuilder,
              part: 'notes/',
              passingWord: 'long',
              passed: {
                'S80': 'notes/s80.txt',
                'S81': 'notes/s81.txt',
                'S82': 'notes/s82.txt',
                'D90': 'docs/d90.md',
              },
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(queue.scripts);
          });

          group(
            'when you land S82, then S81, then D90, while S80\'s check waits, and the gate then says long to each check of notes,',
            () {
              late String line;
              late List<String> landed;

              setUpAll(() async {
                await queue.world.units.land(queue.coordinator.token, [
                  'S82',
                ], message: 'feat: Add S82');
                await queue.world.units.land(queue.coordinator.token, [
                  'S81',
                ], message: 'feat: Add S81');
                line = await queue.world.units.land(queue.coordinator.token, [
                  'D90',
                ], message: 'docs: Add D90');
                await sayToEach(queue.scripts, 'long', checks: 3);
                await queue.world.units.lands;
                landed = await queue.landed();
              });

              test(
                'then main holds S80, then D90, which touches no part, then S82 and S81, in the order they were called, each a commit of its own.',
                () {
                  expect(landed, [
                    'feat: Add S80',
                    'docs: Add D90',
                    'feat: Add S82',
                    'feat: Add S81',
                  ]);
                },
              );

              test(
                'then D90\'s call printed that it lands behind S80 alone.',
                () {
                  expect(line, 'D90 · queued to land on main, behind S80');
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, writing notes/s80.txt, landing, its check waiting at the gate, S81 and S82 passed, writing notes/s81.txt and notes/s82.txt, landing behind it, called in that order, and S83 passed, writing notes/s83.txt,',
        () {
          late _Queue queue;

          setUpAll(() async {
            queue = await _Queue.start(
              sessionBuilder,
              part: 'notes/',
              passingWord: 'long',
              passed: {
                'S80': 'notes/s80.txt',
                'S81': 'notes/s81.txt',
                'S82': 'notes/s82.txt',
                'S83': 'notes/s83.txt',
              },
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(queue.scripts);
            await queue.world.units.land(queue.coordinator.token, [
              'S81',
            ], message: 'feat: Add S81');
            await queue.world.units.land(queue.coordinator.token, [
              'S82',
            ], message: 'feat: Add S82');
          });

          group(
            'when you hold S81, then land S83, and the gate then says long to each check,',
            () {
              late List<String> wake;
              late String line;
              late List<String> landed;
              late UnitLand s81;
              late TeamUnit unit;

              setUpAll(() async {
                await queue.world.units.hold(queue.coordinator.token, ['S81']);
                wake = await queue.world.lineIn(
                  queue.coordinator,
                  'unit S81 not landed',
                );
                line = await queue.world.units.land(queue.coordinator.token, [
                  'S83',
                ], message: 'feat: Add S83');
                await sayToEach(queue.scripts, 'long', checks: 3);
                await queue.world.units.lands;
                landed = await queue.landed();
                unit = await queue.world.unitOf(queue.coordinator, 'S81');
                s81 = (await queue.world.landsOf(
                  queue.coordinator,
                )).singleWhere((land) => land.units.contains(unit.id));
              });

              test(
                'then you are woken at once: S81 is held, so nothing was checked.',
                () {
                  expect(wake, [
                    'unit S81 not landed: S81 is held, so nothing was checked',
                  ]);
                },
              );

              test(
                'then S81\'s land ended, never checked, and S81 stays held.',
                () {
                  expect(
                    [s81.phase, s81.checkingAt, unit.status],
                    [LandPhase.failed, isNull, UnitStatus.held],
                  );
                },
              );

              test(
                'then S83\'s call printed that it lands behind S80 and S82, S81 gone from the queue.',
                () {
                  expect(
                    line,
                    'S83 · queued to land on main, behind S80 and S82',
                  );
                },
              );

              test('then main holds S80, then S82, then S83.', () {
                expect(landed, [
                  'feat: Add S80',
                  'feat: Add S82',
                  'feat: Add S83',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, writing notes/s80.txt, landing, its check waiting at the gate, and S81 passed, writing notes/s81.txt, landing behind it,',
        () {
          late _Queue queue;

          setUpAll(() async {
            queue = await _Queue.start(
              sessionBuilder,
              part: 'notes/',
              passingWord: 'long',
              passed: {'S80': 'notes/s80.txt', 'S81': 'notes/s81.txt'},
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(queue.scripts);
            await queue.world.units.land(queue.coordinator.token, [
              'S81',
            ], message: 'feat: Add S81');
          });

          group('when you drop S81, and the gate then says long,', () {
            late List<String> wake;
            late List<String> landed;
            late UnitLand s81;

            setUpAll(() async {
              await queue.world.units.drop(queue.coordinator.token, 'S81');
              wake = await queue.world.lineIn(
                queue.coordinator,
                'unit S81 not landed',
              );
              await say(queue.scripts, 'long');
              await queue.world.units.lands;
              landed = await queue.landed();
              final unit = await queue.world.unitOf(queue.coordinator, 'S81');
              s81 = (await queue.world.landsOf(
                queue.coordinator,
              )).singleWhere((land) => land.units.contains(unit.id));
            });

            test(
              'then you are woken at once: S81 is dropped, so nothing was checked.',
              () {
                expect(wake, [
                  'unit S81 not landed: S81 is dropped, so nothing was checked',
                ]);
              },
            );

            test(
              'then main holds S80 alone, S81\'s land ended, never checked.',
              () {
                expect(
                  [landed, s81.phase, s81.checkingAt],
                  [
                    ['feat: Add S80'],
                    LandPhase.failed,
                    isNull,
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, writing notes/s80.txt, landing, its check waiting at the gate, and S81 passed, writing notes/s81.txt, landing behind it,',
        () {
          late _Queue queue;

          setUpAll(() async {
            queue = await _Queue.start(
              sessionBuilder,
              part: 'notes/',
              passingWord: 'long',
              passed: {'S80': 'notes/s80.txt', 'S81': 'notes/s81.txt'},
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(queue.scripts);
            await queue.world.units.land(queue.coordinator.token, [
              'S81',
            ], message: 'feat: Add S81');
          });

          group(
            'when you give S81 back with findings, and the gate then says long,',
            () {
              late String line;
              late List<String> wake;
              late List<String> landed;

              setUpAll(() async {
                line = await queue.world.units.findings(
                  queue.coordinator.token,
                  'S81',
                  'blocker: two tests fail.',
                );
                wake = await queue.world.lineIn(
                  queue.coordinator,
                  'unit S81 not landed',
                );
                await say(queue.scripts, 'long');
                await queue.world.units.lands;
                landed = await queue.landed();
              });

              test(
                'then its call printed that S81 went back to its member.',
                () {
                  expect(line, 'S81 · findings to server-implementer, round 1');
                },
              );

              test(
                'then you are woken at once: S81 is fixing its findings, so nothing was checked.',
                () {
                  expect(wake, [
                    'unit S81 not landed: S81 is fixing round 1\'s findings, '
                        'so nothing was checked',
                  ]);
                },
              );

              test('then main holds S80 alone.', () {
                expect(landed, ['feat: Add S80']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, writing notes/s80.txt, landing, its check waiting at the gate,',
        () {
          late _Queue queue;

          setUpAll(() async {
            queue = await _Queue.start(
              sessionBuilder,
              part: 'notes/',
              passingWord: 'long',
              passed: {'S80': 'notes/s80.txt'},
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(queue.scripts);
          });

          group('when you hold S80, and the gate then says long,', () {
            late List<String> wake;
            late List<String> landed;

            setUpAll(() async {
              await queue.world.units.hold(queue.coordinator.token, ['S80']);
              await say(queue.scripts, 'long');
              await queue.world.units.lands;
              wake = await queue.world.lineIn(
                queue.coordinator,
                'unit S80 not landed',
              );
              landed = (await queue.landed())
                  .where((s) => s.isNotEmpty)
                  .toList();
            });

            test(
              'then you are woken once its check ended: S80 is held now, so nothing was committed.',
              () {
                expect(wake, [
                  'unit S80 not landed: S80 is held now, so nothing was '
                      'committed · ruddr unit findings S80 gives it back',
                ]);
              },
            );

            test('then main holds nothing new.', () {
              expect(landed, isEmpty);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, writing notes/s80.txt, landing, its check waiting at the gate, and S81, S82, S83 and S84 passed, in that order, each writing notes/<its name>.txt,',
        () {
          late _Queue queue;

          setUpAll(() async {
            queue = await _Queue.start(
              sessionBuilder,
              part: 'notes/',
              passingWord: 'long',
              passed: {
                'S80': 'notes/s80.txt',
                'S81': 'notes/s81.txt',
                'S82': 'notes/s82.txt',
                'S83': 'notes/s83.txt',
                'S84': 'notes/s84.txt',
              },
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(queue.scripts);
          });

          group(
            'when you land S82, then S81, then S84 first, then S83 first, while S80\'s check waits, and the gate then says long to each check,',
            () {
              late String line;
              late List<String> landed;

              setUpAll(() async {
                await queue.world.units.land(queue.coordinator.token, [
                  'S82',
                ], message: 'feat: Add S82');
                await queue.world.units.land(queue.coordinator.token, [
                  'S81',
                ], message: 'feat: Add S81');
                await queue.world.units.land(
                  queue.coordinator.token,
                  ['S84'],
                  message: 'fix: Add S84',
                  first: true,
                );
                line = await queue.world.units.land(
                  queue.coordinator.token,
                  ['S83'],
                  message: 'fix: Add S83',
                  first: true,
                );
                await sayToEach(queue.scripts, 'long', checks: 5);
                await queue.world.units.lands;
                landed = await queue.landed();
              });

              test(
                'then main holds S80, then S84 and S83, in the order they were put first, then S82 and S81, in the order they were called.',
                () {
                  expect(landed, [
                    'feat: Add S80',
                    'fix: Add S84',
                    'fix: Add S83',
                    'feat: Add S82',
                    'feat: Add S81',
                  ]);
                },
              );

              test(
                'then S83\'s call printed that it lands behind S80 and S84.',
                () {
                  expect(
                    line,
                    'S83 · queued to land on main, behind S80 and S84',
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, writing notes/s80.txt, landing, its check waiting at the gate, and S81, S82 and S83, passed in that order, each writing notes/<its name>.txt, landing behind it, called S82, then S81, then S83,',
        () {
          late _Queue queue;

          setUpAll(() async {
            queue = await _Queue.start(
              sessionBuilder,
              part: 'notes/',
              passingWord: 'long',
              passed: {
                'S80': 'notes/s80.txt',
                'S81': 'notes/s81.txt',
                'S82': 'notes/s82.txt',
                'S83': 'notes/s83.txt',
              },
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(queue.scripts);
            for (final name in ['S82', 'S81', 'S83']) {
              await queue.world.units.land(queue.coordinator.token, [
                name,
              ], message: 'feat: Add $name');
            }
          });

          group(
            'when you move S83 first, and the gate then says long to each check,',
            () {
              late String line;
              late List<String> landed;

              setUpAll(() async {
                line = await queue.world.units.move(
                  queue.coordinator.token,
                  'S83',
                  first: true,
                );
                await sayToEach(queue.scripts, 'long', checks: 4);
                await queue.world.units.lands;
                landed = await queue.landed();
              });

              test(
                'then main holds S80, then S83, then S82 and S81, in the order they were called.',
                () {
                  expect(landed, [
                    'feat: Add S80',
                    'feat: Add S83',
                    'feat: Add S82',
                    'feat: Add S81',
                  ]);
                },
              );

              test(
                'then the move printed that S83 lands behind S80 alone.',
                () {
                  expect(line, 'S83 · queued to land on main, behind S80');
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, writing notes/s80.txt, landing, its check waiting at the gate, then S81 and S82 landing behind it in one call, then S83 alone, each writing notes/<its name>.txt,',
        () {
          late _Queue queue;

          setUpAll(() async {
            queue = await _Queue.start(
              sessionBuilder,
              part: 'notes/',
              passingWord: 'long',
              passed: {
                'S80': 'notes/s80.txt',
                'S81': 'notes/s81.txt',
                'S82': 'notes/s82.txt',
                'S83': 'notes/s83.txt',
              },
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(queue.scripts);
            await queue.world.units.land(
              queue.coordinator.token,
              ['S81', 'S82'],
              message: 'feat: Add S81\nfeat: Add S82',
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S83',
            ], message: 'feat: Add S83');
          });

          group(
            'when you move S81 after S83, and the gate then says long to each check,',
            () {
              late String line;
              late List<String> landed;

              setUpAll(() async {
                line = await queue.world.units.move(
                  queue.coordinator.token,
                  'S81',
                  after: 'S83',
                );
                await sayToEach(queue.scripts, 'long', checks: 3);
                await queue.world.units.lands;
                landed = await queue.landed();
              });

              test(
                'then main holds S80, then S83, then S81 and S82, their land moved whole.',
                () {
                  expect(landed, [
                    'feat: Add S80',
                    'feat: Add S83',
                    'feat: Add S81',
                    'feat: Add S82',
                  ]);
                },
              );

              test(
                'then the move printed that S81 and S82 land behind S80 and S83.',
                () {
                  expect(
                    line,
                    'S81 and S82 · queued to land on main, behind S80 and S83',
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, writing notes/s80.txt, landing, its check waiting at the gate, S81, writing notes/s81.txt, landing behind it, and S82, writing notes/s82.txt, passed and not landing,',
        () {
          late _Queue queue;

          setUpAll(() async {
            queue = await _Queue.start(
              sessionBuilder,
              part: 'notes/',
              passingWord: 'long',
              passed: {
                'S80': 'notes/s80.txt',
                'S81': 'notes/s81.txt',
                'S82': 'notes/s82.txt',
              },
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(queue.scripts);
            await queue.world.units.land(queue.coordinator.token, [
              'S81',
            ], message: 'feat: Add S81');
            RuddrServices.units = queue.world.units;
            addTearDown(() => RuddrServices.units = null);
          });

          test(
            'when you move S80 first, then the move is refused, as S80\'s land checks.',
            () async {
              final refused = await _refusal(
                queue.world.units.move(
                  queue.coordinator.token,
                  'S80',
                  first: true,
                ),
              );

              expect(
                refused,
                'S80 lands now: only a land that waits its turn moves',
              );
            },
          );

          test(
            'when you move S82 first, then the move is refused, as S82 is neither queued to start nor queued to land.',
            () async {
              final refused = await _refusal(
                queue.world.units.move(
                  queue.coordinator.token,
                  'S82',
                  first: true,
                ),
              );

              expect(
                refused,
                'S82 is passed, round 1: only a unit not started, or one '
                'queued to land, moves',
              );
            },
          );

          test(
            'when you move S80 out, then the move is refused, as S80\'s land checks.',
            () async {
              final refused = await _refusal(
                queue.world.units.move(
                  queue.coordinator.token,
                  'S80',
                  out: true,
                ),
              );

              expect(
                refused,
                'S80 lands now: only a land that waits its turn comes out',
              );
            },
          );

          test(
            'when you move S82 out, then the move is refused, as S82 isn\'t queued to land.',
            () async {
              final refused = await _refusal(
                queue.world.units.move(
                  queue.coordinator.token,
                  'S82',
                  out: true,
                ),
              );

              expect(
                refused,
                'S82 is passed, round 1, not queued to land: --out takes a '
                'land that waits out of the queue',
              );
            },
          );

          test(
            'when you move S82 out through the units endpoint, then the move is refused, as S82 isn\'t queued to land.',
            () async {
              final refused = await _refusal(
                endpoints.units.move(
                  sessionBuilder,
                  queue.coordinator.token,
                  'S82',
                  null,
                  false,
                  null,
                  out: true,
                ),
              );

              expect(
                refused,
                'S82 is passed, round 1, not queued to land: --out takes a '
                'land that waits out of the queue',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, writing notes/s80.txt, landing, its check waiting at the gate, then S81, S82 and S83 landing behind it, each alone, each writing notes/<its name>.txt,',
        () {
          late _Queue queue;

          setUpAll(() async {
            queue = await _Queue.start(
              sessionBuilder,
              part: 'notes/',
              passingWord: 'long',
              passed: {
                'S80': 'notes/s80.txt',
                'S81': 'notes/s81.txt',
                'S82': 'notes/s82.txt',
                'S83': 'notes/s83.txt',
              },
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(queue.scripts);
            for (final name in ['S81', 'S82', 'S83']) {
              await queue.world.units.land(queue.coordinator.token, [
                name,
              ], message: 'feat: Add $name');
            }
          });

          group(
            'when you move S82 out, and the gate then says long to each check,',
            () {
              late String line;
              late List<String> landed;
              late TeamUnit s82;
              late List<UnitLand> lands;

              setUpAll(() async {
                line = await queue.world.units.move(
                  queue.coordinator.token,
                  'S82',
                  out: true,
                );
                await sayToEach(queue.scripts, 'long', checks: 3);
                await queue.world.units.lands;
                landed = await queue.landed();
                s82 = await queue.world.unitOf(queue.coordinator, 'S82');
                lands = await queue.world.landsOf(queue.coordinator);
              });

              test(
                'then main holds S80, then S81, then S83, the lands after S82\'s keeping their order.',
                () {
                  expect(landed, [
                    'feat: Add S80',
                    'feat: Add S81',
                    'feat: Add S83',
                  ]);
                },
              );

              test(
                'then the move printed that S82 is out of the land queue, passed.',
                () {
                  expect(line, 'S82 · out of the land queue, passed');
                },
              );

              test('then S82 is passed still, and no land takes it.', () {
                expect(s82.status, UnitStatus.passed);
                expect(
                  lands.where((land) => land.units.contains(s82.id)),
                  isEmpty,
                );
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, writing notes/s80.txt, landing, its check waiting at the gate, and S81, S82 and S83, each writing notes/<its name>.txt, landing behind it, called in that order, then S83 moved first and S82 moved after it,',
        () {
          late _Queue queue;

          setUpAll(() async {
            queue = await _Queue.start(
              sessionBuilder,
              part: 'notes/',
              passingWord: 'long',
              passed: {
                'S80': 'notes/s80.txt',
                'S81': 'notes/s81.txt',
                'S82': 'notes/s82.txt',
                'S83': 'notes/s83.txt',
              },
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(queue.scripts);
            for (final name in ['S81', 'S82', 'S83']) {
              await queue.world.units.land(queue.coordinator.token, [
                name,
              ], message: 'feat: Add $name');
            }
            await queue.world.units.move(
              queue.coordinator.token,
              'S83',
              first: true,
            );
            await queue.world.units.move(
              queue.coordinator.token,
              'S82',
              after: 'S83',
            );
          });

          group(
            'when the server restarts while S80\'s check waits, and the gate then says long to each check,',
            () {
              late List<String> landed;

              setUpAll(() async {
                await queue.world.restart();
                await sayToEach(queue.scripts, 'long', checks: 4);
                await queue.world.units.lands;
                landed = await queue.landed();
              });

              test(
                'then main holds S80, then S83, then S82, then S81, in the order the moves left them.',
                () {
                  expect(landed, [
                    'feat: Add S80',
                    'feat: Add S83',
                    'feat: Add S82',
                    'feat: Add S81',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, writing notes/s80.txt, landing, its check waiting at the gate, and S81, S82 and S83, each writing notes/<its name>.txt, landing behind it, called in that order, then S83 moved first and S82 moved after it, and docs.txt staged in your tree,',
        () {
          late _Queue queue;

          setUpAll(() async {
            queue = await _Queue.start(
              sessionBuilder,
              part: 'notes/',
              passingWord: 'long',
              passed: {
                'S80': 'notes/s80.txt',
                'S81': 'notes/s81.txt',
                'S82': 'notes/s82.txt',
                'S83': 'notes/s83.txt',
              },
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(queue.scripts);
            for (final name in ['S81', 'S82', 'S83']) {
              await queue.world.units.land(queue.coordinator.token, [
                name,
              ], message: 'feat: Add $name');
            }
            await queue.world.units.move(
              queue.coordinator.token,
              'S83',
              first: true,
            );
            await queue.world.units.move(
              queue.coordinator.token,
              'S82',
              after: 'S83',
            );
            await File('${queue.repository}/docs.txt').writeAsString(
              'The queue\n',
            );
            await queue.world.git(queue.repository, ['add', 'docs.txt']);
          });

          group(
            'when you commit it with the message "docs: Note the queue" while S80\'s check waits, and the gate then says long to each check,',
            () {
              late String printed;
              late List<String> landed;

              setUpAll(() async {
                printed = await queue.world.units.commit(
                  queue.coordinator.token,
                  message: 'docs: Note the queue',
                );
                await sayToEach(queue.scripts, 'long', checks: 4);
                await queue.world.units.lands;
                landed = await queue.landed();
              });

              test(
                'then it prints that your commit lands on main behind S80 alone.',
                () {
                  expect(
                    printed,
                    'your commit · queued to land on main, behind S80',
                  );
                },
              );

              test(
                'then main holds S80, then your commit, which touches no part, then S83, S82 and S81, in the order the moves left them.',
                () {
                  expect(landed, [
                    'feat: Add S80',
                    'docs: Note the queue',
                    'feat: Add S83',
                    'feat: Add S82',
                    'feat: Add S81',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, writing notes/s80.txt, landing, its check waiting at the gate, S81, writing notes/s81.txt, landing behind it, D90 passed, writing docs/d90.md, and docs.txt staged in your tree,',
        () {
          late _Queue queue;

          setUpAll(() async {
            queue = await _Queue.start(
              sessionBuilder,
              part: 'notes/',
              passingWord: 'long',
              passed: {
                'S80': 'notes/s80.txt',
                'S81': 'notes/s81.txt',
                'D90': 'docs/d90.md',
              },
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(queue.scripts);
            await queue.world.units.land(queue.coordinator.token, [
              'S81',
            ], message: 'feat: Add S81');
            await File('${queue.repository}/docs.txt').writeAsString(
              'The queue\n',
            );
            await queue.world.git(queue.repository, ['add', 'docs.txt']);
          });

          group(
            'when you land D90, then commit docs.txt with the message "docs: Note the queue", while S80\'s check waits, and the gate then says long to each check,',
            () {
              late List<String> landed;

              setUpAll(() async {
                await queue.world.units.land(queue.coordinator.token, [
                  'D90',
                ], message: 'docs: Add D90');
                await queue.world.units.commit(
                  queue.coordinator.token,
                  message: 'docs: Note the queue',
                );
                await sayToEach(queue.scripts, 'long', checks: 2);
                await queue.world.units.lands;
                landed = await queue.landed();
              });

              test(
                'then main holds S80, then D90 and your commit, which touch no part, in the order they were queued, then S81.',
                () {
                  expect(landed, [
                    'feat: Add S80',
                    'docs: Add D90',
                    'docs: Note the queue',
                    'feat: Add S81',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, writing notes/s80.txt, landing, its check waiting at the gate, D90, writing docs/d90.md, and S81, writing notes/s81.txt, landing behind it, called in that order, then S82, writing notes/s82.txt, landing first,',
        () {
          late _Queue queue;

          setUpAll(() async {
            queue = await _Queue.start(
              sessionBuilder,
              part: 'notes/',
              passingWord: 'long',
              passed: {
                'S80': 'notes/s80.txt',
                'D90': 'docs/d90.md',
                'S81': 'notes/s81.txt',
                'S82': 'notes/s82.txt',
              },
            );
            await queue.world.units.land(queue.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(queue.scripts);
            await queue.world.units.land(queue.coordinator.token, [
              'D90',
            ], message: 'docs: Add D90');
            await queue.world.units.land(queue.coordinator.token, [
              'S81',
            ], message: 'feat: Add S81');
            await queue.world.units.land(
              queue.coordinator.token,
              ['S82'],
              message: 'fix: Add S82',
              first: true,
            );
          });

          group(
            'when you move S81 first, and the gate then says long to each check,',
            () {
              late String line;
              late List<String> landed;

              setUpAll(() async {
                line = await queue.world.units.move(
                  queue.coordinator.token,
                  'S81',
                  first: true,
                );
                await sayToEach(queue.scripts, 'long', checks: 3);
                await queue.world.units.lands;
                landed = await queue.landed();
              });

              test(
                'then the move printed that S81 lands behind S80 and D90 alone.',
                () {
                  expect(
                    line,
                    'S81 · queued to land on main, behind S80 and D90',
                  );
                },
              );

              test(
                'then main holds S80, then D90, then S81, ahead of S82, which was called first.',
                () {
                  expect(landed, [
                    'feat: Add S80',
                    'docs: Add D90',
                    'feat: Add S81',
                    'fix: Add S82',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of server/, whose check passes and whose after-step, the server\'s install, notes the unit it\'s handed in installed, then, for S80, waits at a gate, '
        'and S80, writing server/s80.txt, landed, its install waiting at the gate, and S81 and S82 passed, writing server/s81.txt and server/s82.txt,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String gate;
          late String repository;
          late String before;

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
            gate = await gatedFolder();
            await File('$gate/install.sh').writeAsString(
              'echo "\$2" >> $gate/installed\n'
              'if [ "\$2" = S80 ]; then read go < $gate/gate; fi\n',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    parts:
      server:
        paths: [server/]
        check: 'true'
        after: sh $gate/install.sh
''');
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            for (final name in ['S80', 'S81', 'S82']) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {
                  'server/${name.toLowerCase()}.txt': '$name\n',
                }),
              );
            }
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await until(() => noted('$gate/installed'));
          });

          group(
            'when S81 lands, then S82 lands first, and the gate then lets S80\'s install end,',
            () {
              late List<String> landed;
              late List<String> installed;

              setUpAll(() async {
                await world.units.land(coordinator.token, [
                  'S81',
                ], message: 'feat: Add S81');
                await world.units.lands;
                await world.units.land(
                  coordinator.token,
                  ['S82'],
                  message: 'fix: Add S82',
                  first: true,
                );
                await world.units.lands;
                await say(gate, 'go');
                await world.units.steps;
                landed = (await world.git(repository, [
                  'log',
                  '--reverse',
                  '--format=%s',
                  '$before..main',
                ])).split('\n');
                installed = await File('$gate/installed').readAsLines();
              });

              test(
                'then main holds S80, S81 and S82, in the order they landed.',
                () {
                  expect(landed, [
                    'feat: Add S80',
                    'feat: Add S81',
                    'fix: Add S82',
                  ]);
                },
              );

              test(
                'then the server was installed for each in the order they landed: S80, S81, then S82.',
                () {
                  expect(installed, ['S80', 'S81', 'S82']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part app, of app/, whose check passes, and a land\'s git that holds its read of what a land\'s worktree stages at a gate, once, '
        'and S80 and S81 passed, writing app/s80.txt and app/s81.txt, S80 landing, held there as its check is prepared, and S81 landing behind it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String gate;
          late String repository;
          late String before;

          setUpAll(() async {
            gate = await gatedFolder();
            final git = File('$gate/git');
            await git.writeAsString(
              '#!/bin/sh\n'
              'case " \$* " in *"/.ruddr/land-"*" diff --cached --name-only --no-renames "*)\n'
              '  if [ ! -e $gate/held ]; then\n'
              '    touch $gate/held; read go < $gate/gate\n'
              '  fi;;\n'
              'esac\n'
              'exec git "\$@"\n',
            );
            final made = await Process.run('chmod', ['+x', git.path]);
            if (made.exitCode != 0) throw StateError('${made.stderr}');
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              landGit: git.path,
            );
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    parts:
      app:
        paths: [app/]
        check: 'true'
''');
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            for (final name in ['S80', 'S81']) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {
                  'app/${name.toLowerCase()}.txt': '$name\n',
                }),
              );
            }
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await until(() => File('$gate/held').existsSync());
            addTearDown(() async {
              if (!File('$gate/released').existsSync()) await say(gate, 'go');
            });
            await world.units.land(coordinator.token, [
              'S81',
            ], message: 'feat: Add S81');
          });

          group('when you move S80 after S81, and the gate then opens,', () {
            late String? refused;
            late List<String> landed;

            setUpAll(() async {
              refused = await _refusal(
                world.units.move(coordinator.token, 'S80', after: 'S81'),
              );
              await say(gate, 'go');
              await File('$gate/released').create();
              await world.units.lands;
              landed = (await world.git(repository, [
                'log',
                '--reverse',
                '--format=%s',
                '$before..main',
              ])).split('\n');
            });

            test(
              'then the move is refused, as S80\'s land is under way.',
              () {
                expect(
                  refused,
                  'S80 lands now: only a land that waits its turn moves',
                );
              },
            );

            test('then main holds S80, then S81.', () {
              expect(landed, ['feat: Add S80', 'feat: Add S81']);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// What [call] was refused with, as its [AgentException]'s message; null
/// when it wasn't refused (mechanics only).
Future<String?> _refusal(Future<String> call) async {
  try {
    await call;
    return null;
  } on AgentException catch (error) {
    return error.message;
  }
}

/// A team of [quietTeam], with its implementer and its reviewer, whose
/// project app lands on main, its settings giving it one part, `notes`,
/// checked by a check that waits at a gate (mechanics only).
final class _Queue {
  _Queue._(
    this.world,
    this.coordinator,
    this.scripts,
    this.repository,
    this.before,
  );

  final UnitWorld world;
  final Teammate coordinator;

  /// The folder of the gate its part's check waits at.
  final String scripts;
  final String repository;

  /// main's commit before any land.
  final String before;

  /// The team, its part `notes` of [part], whose check passes once its
  /// gate says [passingWord], and each of [passed], by its name, passed,
  /// writing the file it names.
  static Future<_Queue> start(
    TestSessionBuilder sessionBuilder, {
    required String part,
    required String passingWord,
    required Map<String, String> passed,
  }) async {
    final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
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
    final scripts = await gatedFolder();
    await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    parts:
      notes:
        paths: [$part]
        check: '${gatedCheck(scripts, passingWord: passingWord, failureExit: 3)}'
''');
    final repository = world.repositoryOf(coordinator);
    final before = await world.git(repository, ['rev-parse', 'main']);
    for (final MapEntry(key: name, value: file) in passed.entries) {
      await world.passedWith(
        coordinator,
        implementer,
        reviewer,
        name,
        await world.patchWriting(coordinator, {file: '$name\n'}),
      );
    }
    return _Queue._(world, coordinator, scripts, repository, before);
  }

  /// The subjects of main's commits since [before], the first first.
  Future<List<String>> landed() async => (await world.git(repository, [
    'log',
    '--reverse',
    '--format=%s',
    '$before..main',
  ])).split('\n');
}
