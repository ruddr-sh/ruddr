import 'dart:io';

import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/land_pulls.dart';

/// Lands by pull request in a row (S670; lands.md, *A pull request is made
/// over those ahead of it*): one whose pull request opens while others
/// stand ahead of it that share a part with it is made over them, its own
/// change its head's last commit, so its CI checks it once, on the tree it
/// lands on, and at its turn it merges at that head, with no second run.
/// One that shares no part with another neither goes over it nor waits for
/// it. How many run their CI at once is their project's `prs_at_once`, and
/// the rest wait behind them. What comes of one that leaves is
/// land_pull_left_test.dart's.
void main() {
  withServerpod(
    'Pull requests in a row',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts client, of client/, server, of server/ and client/, and app, of app/, reading client, each with a check, '
        'and S80, S81 and S82, writing server/s80.txt, server/s81.txt and server/s82.txt, passed,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _threeAtOnce,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
          });

          group(
            'when you land the three by pull request in that order, one after another,',
            () {
              late List<String> heads;
              late int opened;
              late List<String> own;
              late List<String> files;

              setUpAll(() async {
                await lands.land('S80');
                await lands.land('S81');
                await lands.land('S82');
                opened = lands.gh.callsOf('pr create').length;
                heads = [
                  await lands.headOf('unit/S80'),
                  await lands.headOf('unit/S81'),
                  await lands.headOf('unit/S82'),
                ];
                own = await _changedBy(lands, heads.last);
                files = await _filesAt(lands, heads.last);
              });

              test('then each has its pull request open at once.', () {
                expect(opened, 3);
              });

              test(
                'then S82\'s head holds S80\'s and S81\'s files under it, its last commit its own alone.',
                () {
                  expect(
                    files,
                    containsAll([
                      'server/s80.txt',
                      'server/s81.txt',
                      'server/s82.txt',
                    ]),
                  );
                  expect(own, ['server/s82.txt']);
                },
              );

              group(
                'and the CI of each passes, the last first, a minute after another,',
                () {
                  late List<String> early;
                  late List<String> merges;
                  late List<String> landed;
                  late List<String> after;

                  setUpAll(() async {
                    await lands.gh.checksOn(heads[0], {'server': 'running'});
                    await lands.gh.checksOn(heads[1], {'server': 'running'});
                    await lands.gh.checksOn(heads[2], {'server': 'pass'});
                    await lands.aMinutePasses();
                    await lands.gh.checksOn(heads[1], {'server': 'pass'});
                    await lands.aMinutePasses();
                    early = await lands.pool.landed();

                    await lands.gh.checksOn(heads[0], {'server': 'pass'});
                    await lands.aMinutePasses();
                    merges = _mergedHeads(lands);
                    landed = await lands.pool.landed();
                    after = [
                      await lands.headOf('unit/S80'),
                      await lands.headOf('unit/S81'),
                      await lands.headOf('unit/S82'),
                    ];
                  });

                  test(
                    'then none merges before S80, which they\'re made over.',
                    () {
                      expect(early, isEmpty);
                    },
                  );

                  test('then main holds the three, in their order.', () {
                    expect(landed, [
                      'feat: Add S80',
                      'feat: Add S81',
                      'feat: Add S82',
                    ]);
                  });

                  test(
                    'then each merged at the head its one run passed on, none pushed again.',
                    () {
                      expect(merges, heads);
                      expect(after, heads);
                    },
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, naming no prs_at_once, with parts client, of client/, server, of server/ and client/, and app, of app/, reading client, each with a check, '
        'and S80, S81 and S82, writing server/s80.txt, server/s81.txt and server/s82.txt, passed, each landed by pull request in that order,',
        () {
          late PullLands lands;
          late List<String> opened;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _parted(''),
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
            await lands.land('S80');
            await lands.land('S81');
            await lands.land('S82');
            opened = _openedBranches(lands);
          });

          group('when S81\'s CI passes, as S80\'s runs,', () {
            late List<String> then;
            late List<String> files;

            setUpAll(() async {
              await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                'server': 'running',
              });
              await lands.gh.checksOn(await lands.headOf('unit/S81'), {
                'server': 'pass',
              });
              await lands.aMinutePasses();
              then = _openedBranches(lands);
              files = await _filesAt(lands, await lands.headOf('unit/S82'));
            });

            test('then S82\'s waited behind the two that ran.', () {
              expect(opened, ['unit/S80', 'unit/S81']);
            });

            test('then S82\'s opens, over S80 and S81.', () {
              expect(then, ['unit/S80', 'unit/S81', 'unit/S82']);
              expect(files, containsAll(['server/s80.txt', 'server/s81.txt']));
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts client, of client/, server, of server/ and client/, and app, of app/, reading client, each with a check, '
        'and S80, writing server/s80.txt, S81, writing app/s81.txt, and S82, writing server/s82.txt, passed, each landed by pull request in that order,',
        () {
          late PullLands lands;
          late List<String> heads;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _threeAtOnce,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
            await lands.land('S80');
            await lands.land('S81');
            await lands.land('S82');
            heads = [
              await lands.headOf('unit/S80'),
              await lands.headOf('unit/S81'),
              await lands.headOf('unit/S82'),
            ];
          });

          group(
            'when S81\'s CI passes first, and a minute later S80\'s and S82\'s,',
            () {
              late List<String> first;
              late List<String> merges;
              late List<String> under82;

              setUpAll(() async {
                under82 = await _filesAt(lands, heads[2]);
                await lands.gh.checksOn(heads[0], {
                  'server': 'running',
                }, run: '80');
                await lands.gh.checksOn(heads[1], {'app': 'pass'}, run: '81');
                await lands.gh.checksOn(heads[2], {
                  'server': 'running',
                }, run: '82');
                await lands.aMinutePasses();
                first = await lands.pool.landed();

                await lands.gh.checksOn(heads[0], {
                  'server': 'pass',
                }, run: '80');
                await lands.gh.checksOn(heads[2], {
                  'server': 'pass',
                }, run: '82');
                await lands.aMinutePasses();
                merges = _mergedHeads(lands);
              });

              test('then S81 merges while S80\'s and S82\'s run.', () {
                expect(first, ['feat: Add S81']);
              });

              test('then S82 is over S80 alone, never over S81.', () {
                expect(under82, contains('server/s80.txt'));
                expect(under82, isNot(contains('app/s81.txt')));
              });

              test(
                'then S80 and S82 merge at the heads their one run passed on.',
                () {
                  expect(merges, [heads[1], heads[0], heads[2]]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts client, of client/, server, of server/ and client/, and app, of app/, reading client, each with a check, '
        'and S80, writing server/s80.txt, tool/s80.txt, a file of no part, and its changelog\'s entry, changelog.d/s80.md, and S81, writing server/s81.txt, passed, each landed by pull request in that order, S80 merged,',
        () {
          late PullLands lands;
          late String head81;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _threeAtOnce,
              passed: {
                'S80': {
                  'server/s80.txt': 'S80\n',
                  'tool/s80.txt': 'S80\n',
                  'changelog.d/s80.md': 'fix: Add S80\n',
                },
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await lands.land('S80');
            await lands.land('S81');
            head81 = await lands.headOf('unit/S81');
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'server': 'pass',
            });
            await lands.aMinutePasses();
          });

          group(
            'when your version, taking that entry into CHANGELOG.md, merges by pull request, and then S81\'s CI passes,',
            () {
              late List<String> landed;
              late String merge;
              late List<String> checked;
              late List<String> files;

              setUpAll(() async {
                await _versions(lands, 'changelog.d/s80.md');
                await lands.gh.checksOn(
                  await lands.headOf(lands.gh.pull(3).branch),
                  {'project': 'pass'},
                );
                await lands.aMinutePasses();
                await lands.gh.checksOn(head81, {'server': 'pass'});
                await lands.aMinutePasses();
                landed = await lands.pool.landed();
                merge = _mergedHeads(lands).last;
                checked = await _filesAt(lands, head81);
                files = await _filesAt(lands, 'main');
              });

              test('then main holds S80, your version and S81.', () {
                expect(landed, [
                  'feat: Add S80',
                  'chore: Version 0.1.1',
                  'feat: Add S81',
                ]);
              });

              test(
                'then S81 merged at the head its one run passed on, your version touching no part of its own.',
                () {
                  expect(merge, head81);
                },
              );

              test(
                'then that run was over all of S80 but its entry, the file of no part too, as its checks may read it.',
                () {
                  expect(
                    checked,
                    containsAll(['server/s80.txt', 'tool/s80.txt']),
                  );
                  expect(checked, isNot(contains('changelog.d/s80.md')));
                },
              );

              test('then S80\'s entry stays gone.', () {
                expect(files, contains('CHANGELOG.md'));
                expect(files, isNot(contains('changelog.d/s80.md')));
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts client, of client/, server, of server/ and client/, and app, of app/, reading client, each with a check, '
        'and main holding server/list.txt of the lines dock, quay and a rule, and S80, adding buoy before the rule, and S81, adding a second rule at its end, which git reads beside S80\'s line once both are there, so GitHub refuses to squash S81 onto S80\'s merge, passed, each landed by pull request in that order,',
        () {
          late PullLands lands;
          late String head81;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _threeAtOnce,
              committed: {'server/list.txt': 'dock\nquay\n---\n'},
              passed: {
                'S80': {'server/list.txt': 'dock\nquay\nbuoy\n---\n'},
                'S81': {'server/list.txt': 'dock\nquay\n---\n---\n'},
              },
            );
            await lands.land('S80');
            await lands.land('S81');
            head81 = await lands.headOf('unit/S81');
          });

          group(
            'when both their CI runs pass, and later S81\'s new run,',
            () {
              late List<String> first;
              late String again;
              late String onto;
              late (String, String) trees;
              late List<String> landed;
              late String list;

              setUpAll(() async {
                await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                  'server': 'pass',
                });
                await lands.gh.checksOn(head81, {'server': 'pass'});
                await lands.aMinutePasses();
                first = await lands.pool.landed();
                again = await lands.headOf('unit/S81');
                onto = await lands.pool.world.git(lands.remote, [
                  'rev-parse',
                  '$again^',
                ]);
                trees = (
                  await _treeOf(lands, head81),
                  await _treeOf(lands, again),
                );

                await lands.gh.checksOn(again, {'server': 'skipping'});
                await lands.aMinutePasses();
                landed = await lands.pool.landed();
                list = await lands.pool.world.git(lands.remote, [
                  'show',
                  'main:server/list.txt',
                ]);
              });

              test('then S80 merges first, and S81 not with it.', () {
                expect(first, ['feat: Add S80']);
              });

              test(
                'then S81\'s head was made again on S80\'s merge, of the tree its first run was on.',
                () {
                  expect(again, isNot(head81));
                  expect(onto, lands.gh.mergeOf(1));
                  expect(trees.$1, trees.$2);
                },
              );

              test(
                'then S81 merges once its new run passed, each line there once.',
                () {
                  expect(landed, ['feat: Add S80', 'feat: Add S81']);
                  expect(list, 'dock\nquay\nbuoy\n---\n---');
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts client, of client/, server, of server/ and client/, and app, of app/, reading client, each with a check, '
        'and main holding server/list.txt of the lines berth, quay and quay, and S80, adding a second berth, and S81, adding a quay at its top, which GitHub would squash onto S80\'s merge with a third berth, neither\'s, passed, each landed by pull request in that order,',
        () {
          late PullLands lands;
          late String head81;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _threeAtOnce,
              committed: {'server/list.txt': 'berth\nquay\nquay\n'},
              passed: {
                'S80': {'server/list.txt': 'berth\nberth\nquay\nquay\n'},
                'S81': {'server/list.txt': 'quay\nberth\nquay\nquay\n'},
              },
            );
            await lands.land('S80');
            await lands.land('S81');
            head81 = await lands.headOf('unit/S81');
          });

          group(
            'when both their CI runs pass, and later S81\'s new run,',
            () {
              late List<String> first;
              late String again;
              late String onto;
              late (String, String) trees;
              late List<String> landed;
              late String list;

              setUpAll(() async {
                await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                  'server': 'pass',
                });
                await lands.gh.checksOn(head81, {'server': 'pass'});
                await lands.aMinutePasses();
                first = await lands.pool.landed();
                again = await lands.headOf('unit/S81');
                onto = await lands.pool.world.git(lands.remote, [
                  'rev-parse',
                  '$again^',
                ]);
                trees = (
                  await _treeOf(lands, head81),
                  await _treeOf(lands, again),
                );

                await lands.gh.checksOn(again, {'server': 'skipping'});
                await lands.aMinutePasses();
                landed = await lands.pool.landed();
                list = await lands.pool.world.git(lands.remote, [
                  'show',
                  'main:server/list.txt',
                ]);
              });

              test('then S80 merges first, and S81 not with it.', () {
                expect(first, ['feat: Add S80']);
              });

              test(
                'then S81\'s head was made again on S80\'s merge, of the tree its first run was on.',
                () {
                  expect(again, isNot(head81));
                  expect(onto, lands.gh.mergeOf(1));
                  expect(trees.$1, trees.$2);
                },
              );

              test(
                'then S81 merges once its new run passed, with S80\'s two berths and its own quay.',
                () {
                  expect(landed, ['feat: Add S80', 'feat: Add S81']);
                  expect(list, 'quay\nberth\nberth\nquay\nquay');
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, three pull requests at once, with parts client, of client/, server, of server/ and client/, and app, of app/, reading client, each with a check, '
        'and main holding server/list.txt of the lines dock, quay and a rule, '
        'and S80, adding buoy before the rule, and S81, adding a second rule at its end, passed, each landed by pull request in that order, '
        'and S80 merged before GitHub took S81\'s, which conflicts with it then, so GitHub starts no run of it,',
        () {
          late PullLands lands;
          late String head81;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _threeAtOnce,
              committed: {'server/list.txt': 'dock\nquay\n---\n'},
              passed: {
                'S80': {'server/list.txt': 'dock\nquay\nbuoy\n---\n'},
                'S81': {'server/list.txt': 'dock\nquay\n---\n---\n'},
              },
            );
            await lands.land('S80');
            await lands.land('S81');
            head81 = await lands.headOf('unit/S81');
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'server': 'pass',
            });
            await lands.aMinutePasses();
          });

          group('when a minute passes, and S81\'s new run passes,', () {
            late String again;
            late String onto;
            late List<String> landed;

            setUpAll(() async {
              await lands.aMinutePasses();
              again = await lands.headOf('unit/S81');
              onto = await lands.pool.world.git(lands.remote, [
                'rev-parse',
                '$again^',
              ]);
              await lands.gh.checksOn(again, {'server': 'pass'});
              await lands.aMinutePasses();
              landed = await lands.pool.landed();
            });

            test('then S81\'s head was made again on S80\'s merge.', () {
              expect(again, isNot(head81));
              expect(onto, lands.gh.mergeOf(1));
            });

            test('then main holds S80 and S81, in that order.', () {
              expect(landed, ['feat: Add S80', 'feat: Add S81']);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The project app's settings, landing on main, pushed to its remote as
/// main, with [line] of its own, and three parts, as Ruddr's own: client,
/// of client/; server, of server/ and client/; and app, of app/, reading
/// client; each with a check of its own, which a land by pull request
/// leaves to its CI.
String _parted(String line) =>
    '''
projects:
  app:
    branch: main
    push: [main]
$line    parts:
      client: { paths: [client/], check: 'true' }
      server: { paths: [server/, client/], check: 'true' }
      app: { paths: [app/], reads: [client], check: 'true' }
''';

final _threeAtOnce = _parted('    prs_at_once: 3\n');

/// The head each merge asked of GitHub was to match, in their order
/// (mechanics only).
List<String> _mergedHeads(PullLands lands) => [
  for (final merge in lands.gh.callsOf('pr merge')) merge.last,
];

/// The branches pull requests were opened from, in their order (mechanics
/// only).
List<String> _openedBranches(PullLands lands) => [
  for (final (at, _) in lands.gh.callsOf('pr create').indexed)
    lands.gh.pull(at + 1).branch,
];

/// The files commit [commit] of [lands]' remote changes on its parent
/// (mechanics only).
Future<List<String>> _changedBy(PullLands lands, String commit) async =>
    (await lands.pool.world.git(lands.remote, [
      'diff',
      '--name-only',
      '$commit^',
      commit,
    ])).split('\n');

/// The files commit [commit] of [lands]' remote holds (mechanics only).
Future<List<String>> _filesAt(PullLands lands, String commit) async =>
    (await lands.pool.world.git(lands.remote, [
      'ls-tree',
      '-r',
      '--name-only',
      commit,
    ])).split('\n');

/// The tree of commit [commit] of [lands]' remote (mechanics only).
Future<String> _treeOf(PullLands lands, String commit) =>
    lands.pool.world.git(lands.remote, ['rev-parse', '$commit^{tree}']);

/// Commits by pull request, as your own, a version that takes [entry] out
/// and writes CHANGELOG.md (mechanics only).
Future<void> _versions(PullLands lands, String entry) async {
  final world = lands.pool.world;
  final repository = lands.pool.repository;
  await File('$repository/CHANGELOG.md').writeAsString('0.1.1\n');
  await world.git(repository, ['add', 'CHANGELOG.md']);
  await world.git(repository, ['rm', '-q', entry]);
  await world.units.commit(
    lands.pool.coordinator.token,
    message: 'chore: Version 0.1.1',
    pr: true,
  );
  await world.units.lands;
}
