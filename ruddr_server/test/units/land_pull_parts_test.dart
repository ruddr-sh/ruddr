import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/land_pulls.dart';

/// A land by pull request at its turn runs its CI again only where what
/// merged on its branch since its run touches it (S620; lands.md, as
/// S280's rule for the lands this machine checks): a part its patch
/// touches, among those that moved, reading one of them or read by one
/// of them. Else it merges
/// as its run passed, with no push and no run, its patch squashed onto the
/// tip as GitHub squashes it, once it applies there; one that doesn't
/// apply goes back to its member before its merge. A land that runs its
/// CI again at its turn holds back only the lands whose merge would have
/// it run once more, so two that share no part are under way side by side,
/// each merging at its turn. The project here has three parts, as Ruddr's
/// own: client, of client/; server, of server/ and client/; and app, of
/// app/, reading client; each with a check of its own, which a land by
/// pull request leaves to its CI.
void main() {
  withServerpod(
    'A pull request\'s run again at its turn',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, pushed to its remote, with parts client, of client/, server, of server/ and client/, and app, of app/, reading client, each with a check, '
        'and main holding CHANGELOG.md and the changelog entry changelog.d/20261220120000-S70.md, "- feat: Adds S70.", '
        'and S80, writing app/s80.txt, passed, landed by pull request, its CI running,',
        () {
          late PullLands lands;
          late String head80;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _withParts,
              committed: {
                'CHANGELOG.md': '# Changelog\n',
                'changelog.d/20261220120000-S70.md': '- feat: Adds S70.\n',
              },
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
              },
            );
            await lands.land('S80');
            head80 = await lands.headOf('unit/S80');
            await lands.gh.checksOn(head80, {'project': 'running'});
          });

          group(
            'when you commit the version\'s fold by pull request, S70\'s entry folded into CHANGELOG.md, and it merges once its CI passes, '
            'and later S80\'s CI passes and a minute passes,',
            () {
              late List<String> merges;
              late String again;
              late List<String> landed;
              late (String, String, List<String>) main;

              setUpAll(() async {
                final world = lands.pool.world;
                final repository = lands.pool.repository;
                await File(
                  '$repository/CHANGELOG.md',
                ).writeAsString(
                  '# Changelog\n\n## 0.1.1\n\n- feat: Adds S70.\n',
                );
                await world.git(repository, ['add', 'CHANGELOG.md']);
                await world.git(repository, [
                  'rm',
                  '-q',
                  'changelog.d/20261220120000-S70.md',
                ]);
                await world.units.commit(
                  lands.pool.coordinator.token,
                  message: 'chore: Ruddr 0.1.1',
                  pr: true,
                );
                await world.units.lands;
                await lands.gh.checksOn(
                  await lands.headOf(lands.gh.pull(2).branch),
                  {'project': 'pass'},
                );
                await lands.aMinutePasses();

                await lands.gh.checksOn(head80, {
                  'project': 'pass',
                  'app': 'pass',
                });
                await lands.aMinutePasses();
                merges = [
                  for (final merge in lands.gh.callsOf('pr merge')) merge.last,
                ];
                again = await lands.headOf('unit/S80');
                landed = await lands.pool.landed();
                main = (
                  await world.git(repository, ['show', 'main:app/s80.txt']),
                  await world.git(repository, ['show', 'main:CHANGELOG.md']),
                  await _filesOnMain(lands),
                );
              });

              test(
                'then S80 merged at the head its first run passed on, its branch never pushed again (S620).',
                () {
                  expect(merges.last, head80);
                  expect(again, head80);
                },
              );

              test('then main holds the fold and S80, in that order.', () {
                expect(landed, ['chore: Ruddr 0.1.1', 'feat: Add S80']);
              });

              test(
                'then main keeps the fold\'s changelog beside S80\'s file, S70\'s entry gone.',
                () {
                  final (s80, changelog, files) = main;
                  expect(
                    (s80, changelog),
                    (
                      'S80',
                      '# Changelog\n\n## 0.1.1\n\n- feat: Adds S70.',
                    ),
                  );
                  expect(
                    files,
                    isNot(contains('changelog.d/20261220120000-S70.md')),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with parts wire, of client/protocol/ and CHANGELOG.md, whose check reads the newest version there, and app, of app/, each with a check, '
        'and main holding CHANGELOG.md, '
        'and S80, writing client/protocol/s80.txt, and S81, writing app/s81.txt, passed, each landed by pull request, their CI running,',
        () {
          late PullLands lands;
          late String head80;
          late String head81;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _withWire,
              committed: {'CHANGELOG.md': '# Changelog\n'},
              passed: {
                'S80': {'client/protocol/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
            await lands.land('S80');
            await lands.land('S81');
            head80 = await lands.headOf('unit/S80');
            head81 = await lands.headOf('unit/S81');
            await lands.gh.checksOn(head80, {'project': 'running'});
            await lands.gh.checksOn(head81, {'project': 'running'});
          });

          group(
            'when you commit version 0.1.1 to CHANGELOG.md, which lands first, and then S80\'s and S81\'s CI pass, and after them S80\'s new run,',
            () {
              late String version;
              late String again;
              late String onto;
              late LandPhase rerun;
              late List<String> first;
              late List<String> merges;

              setUpAll(() async {
                final world = lands.pool.world;
                final repository = lands.pool.repository;
                await File(
                  '$repository/CHANGELOG.md',
                ).writeAsString('# Changelog\n\n## 0.1.1\n');
                await world.git(repository, ['add', 'CHANGELOG.md']);
                await world.units.commit(
                  lands.pool.coordinator.token,
                  message: 'chore: Ruddr 0.1.1',
                );
                await world.units.lands;
                version = await world.git(repository, ['rev-parse', 'main']);

                await lands.gh.checksOn(head80, {
                  'project': 'pass',
                  'client': 'pass',
                });
                await lands.gh.checksOn(head81, {
                  'project': 'pass',
                  'app': 'pass',
                });
                await lands.aMinutePasses();
                again = await lands.headOf('unit/S80');
                onto = await world.git(lands.remote, ['rev-parse', '$again^']);
                rerun = (await lands.pool.landOf('S80')).phase;
                first = await lands.pool.landed();

                await lands.gh.checksOn(again, {
                  'project': 'pass',
                  'client': 'pass',
                });
                await lands.aMinutePasses();
                merges = [
                  for (final merge in lands.gh.callsOf('pr merge')) merge.last,
                ];
              });

              test(
                'then S80 was pushed again on the version, and ran its CI again unmerged, as its wire was checked against the version before (L549).',
                () {
                  expect(again, isNot(head80));
                  expect(onto, version);
                  expect(rerun, LandPhase.checking);
                },
              );

              test(
                'then S81, which touches no wire, merged meanwhile at the head its first run passed on.',
                () {
                  expect(first, ['chore: Ruddr 0.1.1', 'feat: Add S81']);
                  expect(merges.first, head81);
                },
              );

              test(
                'then S80 merged at the head its new run passed on.',
                () {
                  expect(merges, [head81, again]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with parts client, of client/, server, of server/ and client/, and app, of app/, reading client, each with a check, '
        'and S80, writing app/s80.txt, and S81, writing server/s81.txt, passed, each landed by pull request in that order, S80\'s CI running,',
        () {
          late PullLands lands;
          late String head80;
          late String head81;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _withParts,
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await lands.land('S80');
            await lands.land('S81');
            head80 = await lands.headOf('unit/S80');
            head81 = await lands.headOf('unit/S81');
            await lands.gh.checksOn(head80, {'project': 'running'});
          });

          group(
            'when S81\'s CI passes and a minute passes, and later S80\'s CI passes and a minute passes,',
            () {
              late List<String> first;
              late List<String> merges;
              late String again;
              late List<String> landed;
              late List<String> files;

              setUpAll(() async {
                await lands.gh.checksOn(head81, {
                  'project': 'pass',
                  'server': 'pass',
                });
                await lands.aMinutePasses();
                first = await lands.pool.landed();

                await lands.gh.checksOn(head80, {
                  'project': 'pass',
                  'app': 'pass',
                });
                await lands.aMinutePasses();
                merges = [
                  for (final merge in lands.gh.callsOf('pr merge')) merge.last,
                ];
                again = await lands.headOf('unit/S80');
                landed = await lands.pool.landed();
                files = await _filesOnMain(lands);
              });

              test('then S81 merged first, while S80\'s CI ran.', () {
                expect(first, ['feat: Add S81']);
              });

              test(
                'then S80 merged at the head its first run passed on, its branch never pushed again, as S81\'s server touches none of its parts (S620).',
                () {
                  expect(merges, [head81, head80]);
                  expect(again, head80);
                },
              );

              test(
                'then main holds S81 and S80, in that order, with both their files.',
                () {
                  expect(landed, ['feat: Add S81', 'feat: Add S80']);
                  expect(files, contains('app/s80.txt'));
                  expect(files, contains('server/s81.txt'));
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with parts client, of client/, server, of server/ and client/, and app, of app/, reading client, each with a check, '
        'and S80, writing server/s80.txt, and S81, writing app/s81.txt, passed, each landed by pull request in that order, S80\'s CI running,',
        () {
          late PullLands lands;
          late String head80;
          late String head81;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _withParts,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
            await lands.land('S80');
            await lands.land('S81');
            head80 = await lands.headOf('unit/S80');
            head81 = await lands.headOf('unit/S81');
            await lands.gh.checksOn(head80, {'project': 'running'});
          });

          group(
            'when S81\'s CI passes and a minute passes, and later S80\'s CI passes and a minute passes,',
            () {
              late List<String> merges;
              late String again;
              late List<String> landed;
              late List<String> files;

              setUpAll(() async {
                await lands.gh.checksOn(head81, {
                  'project': 'pass',
                  'app': 'pass',
                });
                await lands.aMinutePasses();
                await lands.gh.checksOn(head80, {
                  'project': 'pass',
                  'server': 'pass',
                });
                await lands.aMinutePasses();
                merges = [
                  for (final merge in lands.gh.callsOf('pr merge')) merge.last,
                ];
                again = await lands.headOf('unit/S80');
                landed = await lands.pool.landed();
                files = await _filesOnMain(lands);
              });

              test(
                'then S80 merged at the head its first run passed on, its branch never pushed again, as S81\'s app touches none of its parts (S620).',
                () {
                  expect(merges, [head81, head80]);
                  expect(again, head80);
                },
              );

              test(
                'then main holds S81 and S80, in that order, with both their files.',
                () {
                  expect(landed, ['feat: Add S81', 'feat: Add S80']);
                  expect(files, contains('server/s80.txt'));
                  expect(files, contains('app/s81.txt'));
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with parts client, of client/, server, of server/ and client/, and app, of app/, reading client, each with a check, '
        'and S80, writing client/s80.txt, passed, landed by pull request, its CI running, and S81, writing app/s81.txt, passed,',
        () {
          late PullLands lands;
          late String head80;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _withParts,
              passed: {
                'S80': {'client/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
            await lands.land('S80');
            head80 = await lands.headOf('unit/S80');
            await lands.gh.checksOn(head80, {'project': 'running'});
          });

          group(
            'when S81 lands as before, and later S80\'s CI passes and a minute passes,',
            () {
              late String commit81;
              late String again;
              late String onto;
              late LandPhase phase;
              late List<List<String>> merges;

              setUpAll(() async {
                await lands.pool.land('S81');
                await lands.pool.untilLanded('S81');
                await lands.pool.world.units.lands;
                final world = lands.pool.world;
                commit81 = await world.git(lands.pool.repository, [
                  'rev-parse',
                  'main',
                ]);
                await lands.gh.checksOn(head80, {
                  'project': 'pass',
                  'client': 'pass',
                  'server': 'pass',
                });
                await lands.aMinutePasses();
                again = await lands.headOf('unit/S80');
                onto = await world.git(lands.remote, ['rev-parse', '$again^']);
                phase = (await lands.pool.landOf('S80')).phase;
                merges = lands.gh.callsOf('pr merge');
              });

              test(
                'then S80 was pushed again on S81\'s commit, as S81 touches the app, which reads the client S80 touches (S620).',
                () {
                  expect(again, isNot(head80));
                  expect(onto, commit81);
                },
              );

              test(
                'then S80 runs its CI again, unmerged.',
                () {
                  expect(phase, LandPhase.checking);
                  expect(merges, isEmpty);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with parts client, of client/, server, of server/ and client/, and app, of app/, reading client, each with a check, '
        'and S80, writing app/s80.txt, and S81, writing server/s81.txt, passed, each landed by pull request in that order, their CI running, and S82, writing client/s82.txt, passed,',
        () {
          late PullLands lands;
          late String head80;
          late String head81;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _withParts,
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
                'S82': {'client/s82.txt': 'S82\n'},
              },
            );
            await lands.land('S80');
            await lands.land('S81');
            head80 = await lands.headOf('unit/S80');
            head81 = await lands.headOf('unit/S81');
            await lands.gh.checksOn(head80, {'project': 'running'});
            await lands.gh.checksOn(head81, {'project': 'running'});
          });

          group(
            'when S82 lands as before, after it S80\'s and S81\'s CI pass and a minute passes, and after them both their new runs,',
            () {
              late String commit82;
              late List<String> again;
              late List<String> holdS82;
              late List<LandPhase> phases;
              late int mergedBefore;
              late List<String> landed;
              late List<String> merges;

              setUpAll(() async {
                await lands.pool.land('S82');
                await lands.pool.untilLanded('S82');
                await lands.pool.world.units.lands;
                final world = lands.pool.world;
                commit82 = await world.git(lands.pool.repository, [
                  'rev-parse',
                  'main',
                ]);

                await lands.gh.checksOn(head80, {
                  'project': 'pass',
                  'app': 'pass',
                });
                await lands.gh.checksOn(head81, {
                  'project': 'pass',
                  'server': 'pass',
                });
                await lands.aMinutePasses();
                again = [
                  await lands.headOf('unit/S80'),
                  await lands.headOf('unit/S81'),
                ];
                holdS82 = [
                  for (final head in again)
                    await world.git(lands.remote, ['rev-parse', '$head^']),
                ];
                phases = [
                  (await lands.pool.landOf('S80')).phase,
                  (await lands.pool.landOf('S81')).phase,
                ];
                mergedBefore = lands.gh.callsOf('pr merge').length;

                for (final head in again) {
                  await lands.gh.checksOn(head, {'project': 'pass'});
                }
                await lands.aMinutePasses();
                landed = await lands.pool.landed();
                merges = [
                  for (final merge in lands.gh.callsOf('pr merge')) merge.last,
                ];
              });

              test(
                'then S80 and S81 were each pushed again on S82\'s commit, as S82 touches the client, which both read.',
                () {
                  expect(again, isNot(contains(head80)));
                  expect(again, isNot(contains(head81)));
                  expect(holdS82, [commit82, commit82]);
                },
              );

              test(
                'then S80 and S81 each ran their CI again side by side, unmerged, S81 not waiting for S80\'s run (S620).',
                () {
                  expect(phases, [LandPhase.checking, LandPhase.checking]);
                  expect(mergedBefore, 0);
                },
              );

              test(
                'then each merged at the head its new run passed on, and main holds S82, S80 and S81, in that order.',
                () {
                  expect(merges, again);
                  expect(landed, [
                    'feat: Add S82',
                    'feat: Add S80',
                    'feat: Add S81',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with parts client, of client/, server, of server/ and client/, and app, of app/, reading client, each with a check, '
        'and S80, writing app/s80.txt, and S81, writing server/s81.txt, passed, each landed by pull request in that order, S81\'s CI running, and S79, writing app/s79.txt, passed,',
        () {
          late PullLands lands;
          late String head80;
          late String head81;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _withParts,
              passed: {
                'S79': {'app/s79.txt': 'S79\n'},
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await lands.land('S80');
            await lands.land('S81');
            head80 = await lands.headOf('unit/S80');
            head81 = await lands.headOf('unit/S81');
            await lands.gh.checksOn(head81, {'project': 'running'});
          });

          group(
            'when S79 lands as before, S80\'s CI passes and a minute passes, after it S81\'s as S80 runs its CI again, and after them S80\'s new run,',
            () {
              late String again;
              late LandPhase rerun;
              late List<String> whileRerun;
              late LandPhase stillRerun;
              late List<String> merges;
              late String last;
              late List<String> landed;

              setUpAll(() async {
                await lands.pool.land('S79');
                await lands.pool.untilLanded('S79');
                await lands.pool.world.units.lands;
                await lands.gh.checksOn(head80, {
                  'project': 'pass',
                  'app': 'pass',
                });
                await lands.aMinutePasses();
                again = await lands.headOf('unit/S80');
                rerun = (await lands.pool.landOf('S80')).phase;

                await lands.gh.checksOn(again, {'project': 'running'});
                await lands.gh.checksOn(head81, {
                  'project': 'pass',
                  'server': 'pass',
                });
                await lands.aMinutePasses();
                whileRerun = await lands.pool.landed();
                stillRerun = (await lands.pool.landOf('S80')).phase;

                await lands.gh.checksOn(again, {
                  'project': 'pass',
                  'app': 'pass',
                });
                await lands.aMinutePasses();
                merges = [
                  for (final merge in lands.gh.callsOf('pr merge')) merge.last,
                ];
                last = await lands.headOf('unit/S80');
                landed = await lands.pool.landed();
              });

              test(
                'then S80 was pushed again on S79\'s commit, as both touch the app, and runs its CI again.',
                () {
                  expect(again, isNot(head80));
                  expect(rerun, LandPhase.checking);
                },
              );

              test(
                'then S81 merged while S80\'s CI ran again, as its merge touches none of S80\'s parts (S620).',
                () {
                  expect(whileRerun, ['feat: Add S79', 'feat: Add S81']);
                  expect(stillRerun, LandPhase.checking);
                },
              );

              test(
                'then S81 merged at the head its first run passed on, and S80 at the head its new run passed on, never pushed a third time.',
                () {
                  expect(merges, [head81, again]);
                  expect(last, again);
                },
              );

              test('then main holds S79, S81 and S80, in that order.', () {
                expect(landed, [
                  'feat: Add S79',
                  'feat: Add S81',
                  'feat: Add S80',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with parts client, of client/, server, of server/ and client/, and app, of app/, reading client, each with a check, '
        'and S80, writing app/s80.txt and notes.txt as "S80", and S81, writing notes.txt as "S81", a file of no part, passed, each landed by pull request in that order,',
        () {
          late PullLands lands;
          late String head80;
          late String head81;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _withParts,
              passed: {
                'S80': {'app/s80.txt': 'S80\n', 'notes.txt': 'S80\n'},
                'S81': {'notes.txt': 'S81\n'},
              },
            );
            await lands.land('S80');
            await lands.land('S81');
            head80 = await lands.headOf('unit/S80');
            head81 = await lands.headOf('unit/S81');
          });

          group(
            'when S81\'s CI passes and a minute passes, and later S80\'s CI passes and a minute passes,',
            () {
              late List<String> landed;
              late TeamUnit unit;
              late String findings;
              late String state;
              late List<String> merges;

              setUpAll(() async {
                await lands.gh.checksOn(head81, {'project': 'pass'});
                await lands.aMinutePasses();
                await lands.gh.checksOn(head80, {
                  'project': 'pass',
                  'app': 'pass',
                });
                await lands.aMinutePasses();
                final world = lands.pool.world;
                landed = await lands.pool.landed();
                unit = await world.unitOf(lands.pool.coordinator, 'S80');
                findings = (await world.units.findingsOf(unit)).last.text!;
                state = lands.gh.pull(1).state;
                merges = [
                  for (final merge in lands.gh.callsOf('pr merge')) merge.last,
                ];
              });

              test('then main holds S81 alone.', () {
                expect(landed, ['feat: Add S81']);
              });

              test(
                'then S80 went back to its member before its merge, as its patch doesn\'t apply on S81\'s, though S81 touches none of its parts.',
                () {
                  expect(unit.status, UnitStatus.fixing);
                  expect(
                    findings,
                    startsWith('blocker: its patch doesn\'t apply on main'),
                  );
                  expect(merges, [head81]);
                },
              );

              test('then S80\'s pull request stays open.', () {
                expect(state, 'OPEN');
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The project app's settings, landing on main, pushed to its remote as
/// main, with three parts, as Ruddr's own: client, of client/; server, of
/// server/ and client/; and app, of app/, reading client; each with a
/// check of its own, which a land by pull request leaves to its CI.
const _withParts = '''
projects:
  app:
    branch: main
    push: [main]
    parts:
      client: { paths: [client/], check: 'true' }
      server: { paths: [server/, client/], check: 'true' }
      app: { paths: [app/], reads: [client], check: 'true' }
''';

/// A project app whose part wire takes the changelog too, as Ruddr's own
/// does, and whose part app doesn't.
const _withWire = '''
projects:
  app:
    branch: main
    push: [main]
    parts:
      wire: { paths: [client/protocol/, CHANGELOG.md], check: 'true' }
      app: { paths: [app/], check: 'true' }
''';

/// The files main holds in [lands]' repository, by their paths.
Future<List<String>> _filesOnMain(PullLands lands) async =>
    (await lands.pool.world.git(lands.pool.repository, [
      'ls-tree',
      '-r',
      '--name-only',
      'main',
    ])).split('\n');
