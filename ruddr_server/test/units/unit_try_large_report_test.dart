@Timeout(Duration(minutes: 3))
library;

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/try_team.dart';

/// A try whose report is slow to come, or never does (L590): it has the time
/// its size asks for, the try ends once its run did whether or not it came,
/// its machines go to the next meanwhile, and what came of a download that
/// ended goes with it.
void main() {
  withServerpod(
    'A try whose report is large',
    (sessionBuilder, _) {
      group(
        'Given a try of server-implementer\'s whose run ended with its 3 tests passed, '
        'and its report of 187 MB on its way,',
        () {
          late TryTeam team;

          setUpAll(() async {
            team = await _team(sessionBuilder);
            await _passed(team, run: '91', megabytes: 187);
            await team.gh.downloadsWait();
            await team.aReportStarts();
          });

          group('when it comes after more than two minutes,', () {
            late int toldBefore;
            late List<String> told;

            setUpAll(() async {
              team.timers.fireFor(const Duration(minutes: 2));
              toldBefore = team.world.watchesOf(team.implementer).length;
              await team.gh.downloadsCome();
              await team.world.tries.idle;
              told = await team.told(team.implementer);
            });

            test(
              'then its member is told once, as it came, that they passed and how large it is.',
              () {
                expect(
                  [toldBefore, told],
                  [
                    0,
                    [
                      allOf(
                        contains(' passed · 3 tests · its report is in '),
                        contains(' · it\'s 187 MB to fetch, and holds '),
                      ),
                    ],
                  ],
                );
              },
            );

            test('then it was asked for once.', () {
              expect(team.gh.callsOf('run download'), hasLength(1));
            });
          });
        },
      );

      group(
        'Given a try of server-implementer\'s whose run 92 ended with its 3 tests passed, '
        'and its report of 187 MB on its way,',
        () {
          late TryTeam team;

          setUpAll(() async {
            team = await _team(sessionBuilder);
            await _passed(team, run: '92', megabytes: 187);
            await team.gh.downloadsWait();
            await team.aReportStarts();
          });

          group('when it hasn\'t come in nine minutes, and another passes,', () {
            late List<String> told;

            setUpAll(() async {
              team.timers.fireWithin(const Duration(minutes: 9));
              await team.world.tries.idle;
              await team.aMinutePasses();
              told = await team.told(team.implementer);
            });

            test(
              'then its member is told once how its run ended, how large its report is, where, and how to have it.',
              () {
                expect(told, [
                  endsWith(
                    ' ended, its run green all the same · its report, 187 MB, '
                    'didn\'t come in 8 minutes · '
                    'https://github.com/owner/app/actions/runs/92\n'
                    'to have it by hand: gh run download 92 -n try-result',
                  ),
                ]);
              },
            );

            test('then it was asked for once.', () {
              expect(team.gh.callsOf('run download'), hasLength(1));
            });

            test('then its branch is gone.', () async {
              expect(await team.branches(), isEmpty);
            });

            test('then nothing of what came is left on the disk.', () {
              expect(team.gh.unfinishedZips, isEmpty);
            });
          });
        },
      );

      group(
        'Given a project whose tries have one machine, '
        'and a try whose run holds it, and another that waits for it,',
        () {
          late TryTeam team;
          late String waiting;

          setUpAll(() async {
            team = await _team(sessionBuilder, machines: 1);
            final first = await _asked(team, folder: 'first');
            waiting = await _asked(team, folder: 'second');
            await team.runs(first, run: '93', jobs: {'deal': 'pass'});
            await team.ends(
              '93',
              report: {'result.json': passedWith(tests: 3)},
            );
            await team.gh.sizeOf('93', 'try-result', 187 * 1024 * 1024);
            await team.gh.downloadsWait();
          });

          group(
            'when the first\'s run ended and its report is on its way,',
            () {
              late List<String> pushedBefore;
              late List<UnitTry> rows;

              setUpAll(() async {
                pushedBefore = team.pushesOf(waiting);
                await team.aReportStarts();
                await team.pushed(waiting);
                rows = await team.rows();
              });

              test('then the other has gone to GitHub already.', () {
                expect(
                  [pushedBefore, team.pushesOf(waiting)],
                  [
                    isEmpty,
                    ['made'],
                  ],
                );
              });

              test('then the first hasn\'t ended, and holds no machine.', () {
                expect(
                  (rows.first.endedAt, rows.first.machines),
                  (null, 0),
                );
              });
            },
          );
        },
      );

      group(
        'Given a try of server-implementer\'s whose run ended with its 3 tests passed, '
        'and its report of 187 MB on its way,',
        () {
          late TryTeam team;

          setUpAll(() async {
            team = await _team(sessionBuilder);
            await _passed(team, run: '94', megabytes: 187);
            await team.gh.downloadsWait();
            await team.aReportStarts();
          });

          group(
            'when the server stops, starts again, and a minute passes,',
            () {
              late List<String> leftWhileDown;
              late List<String> told;

              setUpAll(() async {
                await team.world.restart(
                  whileDown: () async {
                    leftWhileDown = team.gh.unfinishedZips;
                    await team.gh.downloadsCome();
                  },
                );
                await team.aMinutePasses();
                told = await team.told(team.implementer);
              });

              test('then its member is told once that they passed.', () {
                expect(told, [contains(' passed · 3 tests · ')]);
              });

              test(
                'then nothing of what came before it stopped was left on the disk.',
                () {
                  expect(leftWhileDown, isEmpty);
                },
              );

              test('then its branch is gone.', () async {
                expect(await team.branches(), isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given a try of server-implementer\'s whose run 95 ended with its 3 tests passed, '
        'and each download of its report failing,',
        () {
          late TryTeam team;
          late DateTime clock;

          setUp(() async {
            clock = DateTime.now();
            team = await _team(sessionBuilder, now: () => clock);
            await _passed(team, run: '95', megabytes: 2);
            await team.gh.downloadsFail();
          });

          test(
            'when one fails, and the next a minute later passes, '
            'then its member is told once, as it did, that they passed.',
            () async {
              await team.aMinutePasses();
              final toldBefore = team.world.watchesOf(team.implementer).length;
              await team.gh.downloadsPass();
              await team.aMinutePasses();
              final told = await team.told(team.implementer);

              expect(
                [toldBefore, told],
                [
                  0,
                  [contains(' passed · 3 tests · ')],
                ],
              );
            },
          );

          test(
            'when they fail still eleven minutes after GitHub had it, '
            'then its member is told where it is, and why it didn\'t come.',
            () async {
              await team.aMinutePasses();
              clock = clock.add(const Duration(minutes: 11));
              await team.aMinutePasses();
              final told = await team.told(team.implementer);

              expect(told, [
                endsWith(
                  ' ended, its run green all the same · its report, 2 MB, '
                  'couldn\'t be fetched: error downloading try-result: '
                  'unexpected EOF · '
                  'https://github.com/owner/app/actions/runs/95\n'
                  'to have it by hand: gh run download 95 -n try-result',
                ),
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A team whose tries run by `try.yml`, which main holds, with a test, on
/// [machines] of GitHub's.
Future<TryTeam> _team(
  TestSessionBuilder sessionBuilder, {
  int machines = 20,
  DateTime Function()? now,
}) => TryTeam.start(
  sessionBuilder,
  tries: 'tries: { workflow: try.yml, machines: $machines }',
  committed: const {
    '.github/workflows/try.yml': 'name: Try\n',
    'test/a_test.dart': 'a\n',
  },
  now: now,
);

/// server-implementer's try of `test/a_test.dart` from [folder], a new one
/// at main; returns its branch.
Future<String> _asked(TryTeam team, {required String folder}) async {
  final printed = await team.world.tries.ask(
    team.implementer.token,
    await team.folder(folder, files: {'notes.txt': folder}),
    ['test/a_test.dart'],
  );
  return 'try/server-implementer-${numberIn(printed)}';
}

/// [_asked]'s try, whose run [run] ended with its 3 tests passed, its report
/// [megabytes] to fetch.
Future<void> _passed(
  TryTeam team, {
  required String run,
  required int megabytes,
}) async {
  final branch = await _asked(team, folder: 'lands');
  await team.runs(branch, run: run, jobs: {'deal': 'pass'});
  await team.ends(run, report: {'result.json': passedWith(tests: 3)});
  await team.gh.sizeOf(run, 'try-result', megabytes * 1024 * 1024);
}
