import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/land_gates.dart';
import 'support/land_pulls.dart';

/// Lands by pull request in a row (S670; land_pull_over_test.dart), one of
/// which leaves the queue without landing, as its CI fails or you take it
/// out: each made over it is made again without it, in its place, its run
/// under way cancelled, and each that wasn't goes on as it stands. One
/// whose CI fails over lands whose own hasn't passed yet waits for them, as
/// its failure may be theirs. A failure GitHub runs again leaves nothing.
/// Each step goes on from where it stood when Ruddr starts again.
void main() {
  withServerpod(
    'A pull request that leaves the row',
    (sessionBuilder, _) {
      /// The lands of [passed], each landed by pull request in its order.
      Future<PullLands> inARow(Map<String, Map<String, String>> passed) async {
        final lands = await PullLands.start(
          sessionBuilder,
          projects: (_) => _threeAtOnce,
          passed: passed,
        );
        for (final name in passed.keys) {
          await lands.land(name);
        }
        return lands;
      }

      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts server, of server/, and app, of app/, each with a check, '
        'and S80, S81 and S82, writing server/s80.txt, server/s81.txt and server/s82.txt, passed, each landed by pull request in that order, their CI running,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await inARow({
              'S80': {'server/s80.txt': 'S80\n'},
              'S81': {'server/s81.txt': 'S81\n'},
              'S82': {'server/s82.txt': 'S82\n'},
            });
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'server': 'running',
            }, run: '80');
            await lands.gh.checksOn(await lands.headOf('unit/S81'), {
              'server': 'running',
            }, run: '81');
            await lands.gh.checksOn(await lands.headOf('unit/S82'), {
              'server': 'running',
            }, run: '82');
          });

          group('when S80\'s CI fails and a minute passes,', () {
            late UnitStatus status;
            late List<List<String>> cancels;
            late List<String> files81;
            late List<String> files82;

            setUpAll(() async {
              await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                'server': 'fail',
              }, run: '80');
              await lands.gh.failedLogOf('80', 'server\tIts tests\tfailed');
              await lands.aMinutePasses();
              status = await _statusOf(lands, 'S80');
              cancels = lands.gh.callsOf('run cancel');
              files81 = await _filesAt(lands, 'unit/S81');
              files82 = await _filesAt(lands, 'unit/S82');
            });

            test('then S80 goes back to its member.', () {
              expect(status, UnitStatus.fixing);
            });

            test('then the runs of the two over it are cancelled.', () {
              expect(
                cancels,
                unorderedEquals([
                  ['run', 'cancel', '81'],
                  ['run', 'cancel', '82'],
                ]),
              );
            });

            test(
              'then the two are made again without it, S82 over S81 still.',
              () {
                expect(files81, contains('server/s81.txt'));
                expect(files81, isNot(contains('server/s80.txt')));
                expect(
                  files82,
                  containsAll(['server/s81.txt', 'server/s82.txt']),
                );
                expect(files82, isNot(contains('server/s80.txt')));
              },
            );

            group('and the new runs of both pass,', () {
              late List<String> heads;
              late List<String> merges;
              late List<String> landed;

              setUpAll(() async {
                heads = [
                  await lands.headOf('unit/S81'),
                  await lands.headOf('unit/S82'),
                ];
                await lands.gh.checksOn(heads[0], {'server': 'pass'});
                await lands.gh.checksOn(heads[1], {'server': 'pass'});
                await lands.aMinutePasses();
                merges = _mergedHeads(lands);
                landed = await lands.pool.landed();
              });

              test('then S81 and S82 land, each after one more run.', () {
                expect(landed, ['feat: Add S81', 'feat: Add S82']);
                expect(merges, heads);
              });
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts server, of server/, and app, of app/, each with a check, '
        'and S80, S81 and S82, writing server/s80.txt, server/s81.txt and server/s82.txt, passed, each landed by pull request in that order, '
        'and S81\'s CI and S82\'s failed as S80\'s runs,',
        () {
          late PullLands lands;
          late List<UnitStatus> waiting;

          setUpAll(() async {
            lands = await inARow({
              'S80': {'server/s80.txt': 'S80\n'},
              'S81': {'server/s81.txt': 'S81\n'},
              'S82': {'server/s82.txt': 'S82\n'},
            });
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'server': 'running',
            }, run: '80');
            await lands.gh.checksOn(await lands.headOf('unit/S81'), {
              'server': 'fail',
            }, run: '81');
            await lands.gh.checksOn(await lands.headOf('unit/S82'), {
              'server': 'fail',
            }, run: '82');
            await lands.gh.failedLogOf('81', 'server\tIts tests\tS81 failed');
            await lands.gh.failedLogOf('82', 'server\tIts tests\tS82 failed');
            await lands.aMinutePasses();
            waiting = [
              await _statusOf(lands, 'S81'),
              await _statusOf(lands, 'S82'),
            ];
          });

          group('when S80\'s CI passes and two minutes pass,', () {
            late List<UnitStatus> after;
            late List<String> files82;
            late List<String> landed;

            setUpAll(() async {
              await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                'server': 'pass',
              }, run: '80');
              await lands.aMinutePasses();
              await lands.aMinutePasses();
              after = [
                await _statusOf(lands, 'S81'),
                await _statusOf(lands, 'S82'),
              ];
              files82 = await _filesAt(lands, 'unit/S82');
              landed = await lands.pool.landed();
            });

            test('then both failures waited for S80\'s CI.', () {
              expect(waiting, [UnitStatus.passed, UnitStatus.passed]);
            });

            test(
              'then S81\'s failure is its own, and it goes back to its member.',
              () {
                expect(landed, ['feat: Add S80']);
                expect(after.first, UnitStatus.fixing);
              },
            );

            test(
              'then S82, whose failure may be S81\'s, is made again without S81, on S80\'s merge.',
              () {
                expect(after.last, UnitStatus.passed);
                expect(
                  files82,
                  containsAll(['server/s80.txt', 'server/s82.txt']),
                );
                expect(files82, isNot(contains('server/s81.txt')));
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts server, of server/, and app, of app/, each with a check, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed, each landed by pull request in that order, '
        'and S80\'s run lost by GitHub, no step of it failing, as S81\'s runs,',
        () {
          late PullLands lands;
          late List<String> heads;

          setUpAll(() async {
            lands = await inARow({
              'S80': {'server/s80.txt': 'S80\n'},
              'S81': {'server/s81.txt': 'S81\n'},
            });
            heads = [
              await lands.headOf('unit/S80'),
              await lands.headOf('unit/S81'),
            ];
            await lands.gh.checksOn(
              heads[0],
              {'server': 'fail'},
              run: '80',
              failedSteps: {'server': null},
            );
            await lands.gh.checksOn(heads[1], {'server': 'running'}, run: '81');
          });

          group(
            'when a minute passes, S80\'s second attempt passes, and then S81\'s run,',
            () {
              late List<List<String>> reruns;
              late List<List<String>> cancels;
              late List<String> merges;

              setUpAll(() async {
                await lands.aMinutePasses();
                await lands.gh.checksOn(
                  heads[0],
                  {'server': 'pass'},
                  run: '80',
                  attempt: 2,
                );
                await lands.gh.checksOn(heads[1], {
                  'server': 'pass',
                }, run: '81');
                await lands.aMinutePasses();
                reruns = lands.gh.callsOf('run rerun');
                cancels = lands.gh.callsOf('run cancel');
                merges = _mergedHeads(lands);
              });

              test('then S80\'s run alone ran again.', () {
                expect(reruns.single.take(3), ['run', 'rerun', '80']);
                expect(cancels, isEmpty);
              });

              test('then both merge at their first heads.', () {
                expect(merges, heads);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts server, of server/, and app, of app/, each with a check, '
        'and S80, writing server/s80.txt, S81, writing server/s81.txt and app/s81.txt, and S82, writing app/s82.txt, passed, each landed by pull request in that order, S82\'s CI passed,',
        () {
          late PullLands lands;
          late String head82;

          setUpAll(() async {
            lands = await inARow({
              'S80': {'server/s80.txt': 'S80\n'},
              'S81': {'server/s81.txt': 'S81\n', 'app/s81.txt': 'S81\n'},
              'S82': {'app/s82.txt': 'S82\n'},
            });
            head82 = await lands.headOf('unit/S82');
            await lands.gh.checksOn(head82, {'app': 'pass'});
            await lands.aMinutePasses();
          });

          group(
            'when you take S80 out of the queue, and then S81\'s new run passes,',
            () {
              late List<String> files81;
              late List<String> merges;
              late List<String> landed;
              late List<String> files;

              setUpAll(() async {
                final world = lands.pool.world;
                await world.units.move(
                  lands.pool.coordinator.token,
                  'S80',
                  out: true,
                );
                await world.units.lands;
                files81 = await _filesAt(lands, 'unit/S81');
                await lands.gh.checksOn(await lands.headOf('unit/S81'), {
                  'server': 'pass',
                });
                await lands.aMinutePasses();
                merges = _mergedHeads(lands);
                landed = await lands.pool.landed();
                files = await _filesAt(lands, 'main');
              });

              test('then S81 was made again without S80.', () {
                expect(files81, isNot(contains('server/s80.txt')));
              });

              test(
                'then S82, which shares no part with S80, merges at the head its one run passed on.',
                () {
                  expect(landed, ['feat: Add S81', 'feat: Add S82']);
                  expect(merges.last, head82);
                },
              );

              test('then main holds nothing of S80.', () {
                expect(files, isNot(contains('server/s80.txt')));
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts server, of server/, and app, of app/, each with a check, '
        'and S80, writing app/s80.txt, S81, writing app/s81.txt and server/s81.txt, and S82, writing server/s82.txt, passed, each landed by pull request in that order, '
        'and S82, made over S81, moved first since,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await inARow({
              'S80': {'app/s80.txt': 'S80\n'},
              'S81': {'app/s81.txt': 'S81\n', 'server/s81.txt': 'S81\n'},
              'S82': {'server/s82.txt': 'S82\n'},
            });
            await lands.pool.world.units.move(
              lands.pool.coordinator.token,
              'S82',
              first: true,
            );
          });

          group(
            'when you take S80 out of the queue, so S81 is made again, and S81\'s and S82\'s CI pass,',
            () {
              late List<String> files81;
              late List<String> landed;

              setUpAll(() async {
                final world = lands.pool.world;
                await world.units.move(
                  lands.pool.coordinator.token,
                  'S80',
                  out: true,
                );
                await world.units.lands;
                files81 = await _filesAt(lands, 'unit/S81');
                await lands.gh.checksOn(await lands.headOf('unit/S81'), {
                  'server': 'pass',
                });
                await lands.gh.checksOn(await lands.headOf('unit/S82'), {
                  'server': 'pass',
                });
                await lands.aMinutePasses();
                landed = await lands.pool.landed();
              });

              test(
                'then S81 isn\'t made over S82, which waits for it, though S82 is ahead of it now.',
                () {
                  expect(files81, isNot(contains('server/s82.txt')));
                },
              );

              test('then S81 lands, and S82 after it.', () {
                expect(landed, ['feat: Add S81', 'feat: Add S82']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts server, of server/, and app, of app/, each with a check, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed, each landed by pull request in that order, '
        'and the server set to stop as S80\'s failed CI sent it back, before S81 is made again,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await inARow({
              'S80': {'server/s80.txt': 'S80\n'},
              'S81': {'server/s81.txt': 'S81\n'},
            });
            final head81 = await lands.headOf('unit/S81');
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'server': 'fail',
            }, run: '80');
            await lands.gh.failedLogOf('80', 'server\tIts tests\tfailed');
            await lands.gh.checksOn(head81, {'server': 'running'}, run: '81');
            await lands.pool.world.restartStoppingBefore(
              () async => lands.gh.callsOf('run cancel').isNotEmpty,
            );
          });

          group(
            'when a minute passes, the server stops there and starts again, and S81\'s new run passes,',
            () {
              late List<List<String>> cancels;
              late List<String> files81;
              late List<String> landed;

              setUpAll(() async {
                await lands.aMinutePasses();
                cancels = lands.gh.callsOf('run cancel');
                await lands.pool.world.restart();
                await lands.pool.world.units.lands;
                files81 = await _filesAt(lands, 'unit/S81');
                await lands.gh.checksOn(await lands.headOf('unit/S81'), {
                  'server': 'pass',
                });
                await lands.aMinutePasses();
                landed = await lands.pool.landed();
              });

              test('then S81 was made again without S80.', () {
                expect(files81, isNot(contains('server/s80.txt')));
              });

              test(
                'then S81\'s run was cancelled once before the stop, never tried over and over.',
                () {
                  expect(cancels, [
                    ['run', 'cancel', '81'],
                  ]);
                },
              );

              test('then main holds S81 alone.', () {
                expect(landed, ['feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts server, of server/, and app, of app/, each with a check, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed, each landed by pull request in that order, S81\'s CI running, '
        'and the server set to stop once S80\'s land is deleted,',
        () {
          late PullLands lands;
          late String held;

          setUpAll(() async {
            lands = await inARow({
              'S80': {'server/s80.txt': 'S80\n'},
              'S81': {'server/s81.txt': 'S81\n'},
            });
            await lands.gh.checksOn(await lands.headOf('unit/S81'), {
              'server': 'running',
            }, run: '81');
            // S81's run is read, to cancel it, once S80's land is deleted.
            held = (await Directory(
              '${lands.pool.scripts}/checks',
            ).create()).path;
            await lands.gh.checksWaitFor(2, ownGateCheck(held, 'checks'));
            final world = lands.pool.world;
            await world.restartStoppingBefore(
              () async =>
                  (await world.landsOf(lands.pool.coordinator)).length == 1,
            );
          });

          group(
            'when you take S80 out of the queue, the server stops there, before S81 is made again, and starts again, and S81\'s new run passes,',
            () {
              late List<String> files81;
              late List<String> landed;
              late List<String> files;

              setUpAll(() async {
                final world = lands.pool.world;
                await world.units.move(
                  lands.pool.coordinator.token,
                  'S80',
                  out: true,
                );
                await sayAt((await untilGated(held, 1)).single, 'pass');
                await world.units.lands;
                await world.restart();
                await world.units.lands;
                files81 = await _filesAt(lands, 'unit/S81');
                await lands.gh.checksOn(await lands.headOf('unit/S81'), {
                  'server': 'pass',
                });
                await lands.aMinutePasses();
                landed = await lands.pool.landed();
                files = await _filesAt(lands, 'main');
              });

              test(
                'then S81 was made again without S80 as the server started.',
                () {
                  expect(files81, contains('server/s81.txt'));
                  expect(files81, isNot(contains('server/s80.txt')));
                },
              );

              test('then main holds S81 alone, and nothing of S80.', () {
                expect(landed, ['feat: Add S81']);
                expect(files, isNot(contains('server/s80.txt')));
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts server, of server/, and app, of app/, each with a check, '
        'and S80, writing server/s80.txt, passed and landed by pull request, '
        'and S81, writing server/s81.txt, passed, and the server set to stop once S81\'s commit is on its branch,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _threeAtOnce,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await lands.land('S80');
            await lands.pool.world.restartStoppingBefore(
              () => _isOnRemote(lands, 'unit/S81'),
            );
          });

          group(
            'when you land S81, the server stops there and starts again, and both their runs pass,',
            () {
              late String pushed;
              late String after;
              late int opened;
              late List<String> landed;

              setUpAll(() async {
                await lands.land('S81');
                pushed = await lands.headOf('unit/S81');
                await lands.pastTheSecondOf('unit/S81');
                await lands.pool.world.restart();
                await lands.pool.world.units.lands;
                after = await lands.headOf('unit/S81');
                opened = lands.gh.callsOf('pr create').length;
                await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                  'server': 'pass',
                });
                await lands.gh.checksOn(after, {'server': 'pass'});
                await lands.aMinutePasses();
                landed = await lands.pool.landed();
              });

              test(
                'then S81\'s pull request opens on the commit pushed before the stop.',
                () {
                  expect(after, pushed);
                  expect(opened, 2);
                },
              );

              test('then main holds S80 and S81, in that order.', () {
                expect(landed, ['feat: Add S80', 'feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts server, of server/, and app, of app/, each with a check, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its CI passed, '
        'and the server set to stop as its merge starts, before GitHub is asked for it,',
        () {
          late PullLands lands;
          late String head;

          setUpAll(() async {
            lands = await inARow({
              'S80': {'server/s80.txt': 'S80\n'},
            });
            head = await lands.headOf('unit/S80');
            await lands.gh.checksOn(head, {'server': 'pass'});
            await lands.pool.world.restartStoppingWhen(
              () async =>
                  (await lands.pool.landOf(
                    'S80',
                  )).pullRequest?.mergeStartedAt !=
                  null,
            );
          });

          group(
            'when a minute passes, the server stops there, main takes server/s79.txt meanwhile, and the server starts again,',
            () {
              late List<List<String>> merges;
              late String again;
              late List<String> files;

              setUpAll(() async {
                await lands.aMinutePasses();
                await lands.pool.world.restart(
                  whileDown: () async {
                    await lands.pool.world.commitWriting(
                      lands.pool.coordinator,
                      {'server/s79.txt': 'S79\n'},
                    );
                    await lands.pool.world.git(lands.pool.repository, [
                      'push',
                      '-q',
                      'origin',
                      'main',
                    ]);
                  },
                );
                await lands.pool.world.units.lands;
                merges = lands.gh.callsOf('pr merge');
                again = await lands.headOf('unit/S80');
                files = await _filesAt(lands, 'unit/S80');
              });

              test('then S80 isn\'t merged as it was checked.', () {
                expect(merges, isEmpty);
              });

              test(
                'then S80 is made again on main as it is now, to run its CI again.',
                () {
                  expect(again, isNot(head));
                  expect(
                    files,
                    containsAll(['server/s79.txt', 'server/s80.txt']),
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

/// The project app's settings, landing on main, pushed to its remote as
/// main, three pull requests at once, with two parts that share nothing,
/// each with a check of its own, which a land by pull request leaves to its
/// CI.
const _threeAtOnce = '''
projects:
  app:
    branch: main
    push: [main]
    prs_at_once: 3
    parts:
      server: { paths: [server/], check: 'true' }
      app: { paths: [app/], check: 'true' }
''';

/// Where unit [name] stands (mechanics only).
Future<UnitStatus> _statusOf(PullLands lands, String name) async =>
    (await lands.pool.world.unitOf(lands.pool.coordinator, name)).status;

/// Whether [lands]' remote has [branch] (mechanics only).
Future<bool> _isOnRemote(PullLands lands, String branch) async =>
    (await lands.pool.world.git(lands.remote, [
      'for-each-ref',
      'refs/heads/$branch',
    ])).isNotEmpty;

/// The head each merge asked of GitHub was to match, in their order
/// (mechanics only).
List<String> _mergedHeads(PullLands lands) => [
  for (final merge in lands.gh.callsOf('pr merge')) merge.last,
];

/// The files [branch] of [lands]' remote holds (mechanics only).
Future<List<String>> _filesAt(PullLands lands, String branch) async =>
    (await lands.pool.world.git(lands.remote, [
      'ls-tree',
      '-r',
      '--name-only',
      'refs/heads/$branch',
    ])).split('\n');
