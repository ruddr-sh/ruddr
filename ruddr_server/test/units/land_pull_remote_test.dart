import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart' show scratchFolder;
import '../support/executables.dart' show writeExecutable;
import 'support/land_pool.dart';
import 'support/land_pulls.dart';

/// A land by pull request whose branch is ahead on its remote (S687;
/// lands.md, A unit's way to projects): GitHub merges there first, so main
/// here comes after it. A land made between another's merge and main moving
/// here waits for it, and is made on it; what someone else put there is
/// brought here first. Only a commit here that the remote hasn't refuses a
/// land.
void main() {
  withServerpod(
    'A land by pull request whose branch is ahead on its remote',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S79 and S80, writing server/s79.txt and server/s80.txt, passed, S79 landed by pull request, its CI passed, '
        'and its remote answering S80\'s land once GitHub merged S79, and GitHub answering that merge once it did,',
        () {
          late PullLands lands;
          late String reads;

          setUpAll(() async {
            lands = await _started(sessionBuilder, _onMain, {
              'S79': {'server/s79.txt': 'S79\n'},
              'S80': {'server/s80.txt': 'S80\n'},
            });
            await lands.land('S79');
            await lands.gh.checksOn(await lands.headOf('unit/S79'), {
              'project': 'pass',
            });
            reads = await scratchFolder('asked');
            await lands.remoteReadsBy('''
if mkdir "$reads/asked" 2> /dev/null; then
  until [ "\$(git -C "\$1" rev-parse main)" != ${lands.pool.before} ]; do sleep 0.02; done
  git upload-pack "\$1"
  touch "$reads/answered"
else
  exec git upload-pack "\$1"
fi''');
            await lands.gh.mergeRuns(
              1,
              after: 'until [ -e "$reads/answered" ]; do sleep 0.02; done',
            );
          });

          group(
            'when you land S80 by pull request, S79 merges as S80\'s is made, and S80\'s CI passes,',
            () {
              late LandPhase phase;
              late String onto;
              late List<String> wakes;
              late List<String> landed;

              setUpAll(() async {
                final before = await lands.pool.world.wakesOf(
                  lands.pool.coordinator,
                );
                final called = lands.land('S80');
                await until(
                  () => Directory('$reads/asked').existsSync(),
                  what: 'S80\'s land to ask the remote where main is',
                );
                lands.aMinuteTicks();
                await called;
                phase = (await lands.pool.landOf('S80')).phase;
                wakes = [
                  ...(await lands.pool.world.wakesOf(
                    lands.pool.coordinator,
                  )).skip(before.length),
                ];
                onto = await lands.headOf('unit/S80^');
                await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                  'project': 'pass',
                });
                await lands.aMinutePasses();
                landed = await lands.pool.landed();
              });

              test('then S80\'s land goes on, waking nobody.', () {
                expect(phase, LandPhase.queued);
                expect(wakes, isEmpty);
              });

              test('then S80\'s pull request is made on S79\'s merge.', () {
                expect(onto, lands.gh.mergeOf(1));
              });

              test('then main here holds S79 and S80, in that order.', () {
                expect(landed, ['feat: Add S79', 'feat: Add S80']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S79 and S80, writing server/s79.txt and server/s80.txt, passed, S79 landed by pull request and merged on GitHub, which can\'t be reached for its first read since, so main here hasn\'t moved,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await _started(sessionBuilder, _onMain, {
              'S79': {'server/s79.txt': 'S79\n'},
              'S80': {'server/s80.txt': 'S80\n'},
            });
            await lands.land('S79');
            await lands.gh.checksOn(await lands.headOf('unit/S79'), {
              'project': 'pass',
            });
            await lands.gh.readFailsOnceMerged();
            await lands.aMinutePasses();
          });

          group(
            'when you land S80 by pull request, and a minute later GitHub is reached,',
            () {
              late (LandPhase, int) first;
              late String onto;
              late List<String> landed;

              setUpAll(() async {
                await lands.land('S80');
                first = (
                  (await lands.pool.landOf('S80')).phase,
                  lands.gh.callsOf('pr create').length,
                );
                await lands.aMinutePasses();
                onto = await lands.headOf('unit/S80^');
                landed = await lands.pool.landed();
              });

              test(
                'then S80 waits in the queue first, S79\'s pull request alone open.',
                () {
                  expect(first, (LandPhase.queued, 1));
                },
              );

              test(
                'then S80\'s pull request is made on S79\'s merge, which main here holds.',
                () {
                  expect(onto, lands.gh.mergeOf(1));
                  expect(landed, ['feat: Add S79']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S79 and S80, writing server/s79.txt and server/s80.txt, passed, S79 landed by pull request and merged on GitHub, '
        'and the server stopped before main moved here, GitHub not reached for its first read once it starts again,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await _started(sessionBuilder, _onMain, {
              'S79': {'server/s79.txt': 'S79\n'},
              'S80': {'server/s80.txt': 'S80\n'},
            });
            await lands.land('S79');
            await lands.gh.checksOn(await lands.headOf('unit/S79'), {
              'project': 'pass',
            });
            await lands.pool.world.restartStoppingBefore(
              () async => lands.gh.callsOf('pr merge').isNotEmpty,
            );
            await lands.aMinutePasses();
            await lands.gh.readFailsOnceMerged();
          });

          group(
            'when it starts again, you land S80 by pull request, and a minute passes,',
            () {
              late LandPhase first;
              late String onto;
              late List<String> landed;

              setUpAll(() async {
                await lands.pool.world.restart();
                await lands.pool.world.units.lands;
                await lands.land('S80');
                first = (await lands.pool.landOf('S80')).phase;
                await lands.aMinutePasses();
                onto = await lands.headOf('unit/S80^');
                landed = await lands.pool.landed();
              });

              test('then S80 waits in the queue first.', () {
                expect(first, LandPhase.queued);
              });

              test(
                'then S80\'s pull request is made on S79\'s merge, which main here holds.',
                () {
                  expect(onto, lands.gh.mergeOf(1));
                  expect(landed, ['feat: Add S79']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, '
        'and notes.txt changed and staged in its checkout, '
        'and someone else\'s commit "Names the buoys", writing buoys.txt, on its remote\'s main,',
        () {
          late PullLands lands;
          late String theirs;

          setUpAll(() async {
            lands = await _started(sessionBuilder, _onMain, {
              'S80': {'server/s80.txt': 'S80\n'},
            });
            await _staged(lands, 'notes.txt', 'first\nmine\n');
            theirs = await lands.theirCommit(
              'Names the buoys',
              path: 'buoys.txt',
              text: 'north\n',
            );
            await lands.theyPush(theirs);
          });

          group('when you land S80 by pull request, and its CI passes,', () {
            late String here;
            late List<String> stagedFirst;
            late String onto;
            late List<String> landed;
            late List<String> stagedLast;
            late List<String> brought;

            setUpAll(() async {
              await lands.land('S80');
              here = await _mainHere(lands);
              stagedFirst = await _stagedIn(lands);
              onto = await lands.headOf('unit/S80^');
              await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                'project': 'pass',
              });
              await lands.aMinutePasses();
              landed = await lands.pool.landed();
              stagedLast = await _stagedIn(lands);
              brought = [
                for (final path in ['buoys.txt', 'server/s80.txt'])
                  await File(
                    '${lands.pool.repository}/$path',
                  ).readAsString(),
              ];
            });

            test(
              'then main here holds their commit first, and S80\'s pull request is made on it.',
              () {
                expect(here, theirs);
                expect(onto, theirs);
              },
            );

            test('then main here holds S80 after it.', () {
              expect(landed, ['Names the buoys', 'feat: Add S80']);
            });

            test(
              'then your notes.txt alone is staged in its checkout, before and after S80 merged.',
              () {
                expect(stagedFirst, ['notes.txt']);
                expect(stagedLast, ['notes.txt']);
              },
            );

            test(
              'then its checkout holds their buoys.txt, and S80\'s server/s80.txt (S883).',
              () {
                expect(brought, ['north\n', 'S80\n']);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, '
        'and notes.txt changed in its checkout without being staged, '
        'and someone else\'s commit "Names the buoys", which changes notes.txt too, on its remote\'s main,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await _started(sessionBuilder, _onMain, {
              'S80': {'server/s80.txt': 'S80\n'},
            });
            await File(
              '${lands.pool.repository}/notes.txt',
            ).writeAsString('first\nmine\n');
            await lands.theyPush(
              await lands.theirCommit(
                'Names the buoys',
                path: 'notes.txt',
                text: 'first\nnorth\n',
              ),
            );
          });

          group('when you land S80 by pull request, and its CI passes,', () {
            late String notes;
            late String wake;
            late String short;

            setUpAll(() async {
              await lands.land('S80');
              await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                'project': 'pass',
              });
              await lands.aMinutePasses();
              notes = await File(
                '${lands.pool.repository}/notes.txt',
              ).readAsString();
              wake = (await lands.pool.world.wakesButRestsOf(
                lands.pool.coordinator,
              )).last;
              short = (await _mainHere(lands)).substring(0, 7);
            });

            test('then notes.txt stays as you have it (S883).', () {
              expect(notes, 'first\nmine\n');
            });

            test(
              'then you\'re told as S80 landed that notes.txt stayed yours (S883).',
              () {
                expect(
                  wake,
                  'unit S80 landed as $short · your changes to notes.txt in '
                  '${lands.pool.repository} stay, without what landed there',
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, '
        'and buoys.txt of your own staged in its checkout, '
        'and someone else\'s commit "Names the buoys", writing buoys.txt too, on its remote\'s main,',
        () {
          late PullLands lands;
          late String theirs;

          setUpAll(() async {
            lands = await _started(sessionBuilder, _onMain, {
              'S80': {'server/s80.txt': 'S80\n'},
            });
            await _staged(lands, 'buoys.txt', 'mine\n');
            theirs = await lands.theirCommit(
              'Names the buoys',
              path: 'buoys.txt',
              text: 'north\n',
            );
            await lands.theyPush(theirs);
          });

          group('when you land S80 by pull request,', () {
            late List<String> wakes;
            late String here;
            late String yours;
            late List<List<String>> creates;

            setUpAll(() async {
              await lands.land('S80');
              wakes = await lands.pool.world.wakesOf(lands.pool.coordinator);
              here = await _mainHere(lands);
              // A lock left on its index would refuse this write of yours.
              await _staged(lands, 'tide.txt', 'mine\n');
              yours = await lands.pool.world.git(lands.pool.repository, [
                'show',
                ':buoys.txt',
              ]);
              creates = lands.gh.callsOf('pr create');
            });

            test(
              'then you\'re woken with the file you staged that their commit changes.',
              () {
                expect(
                  wakes.last,
                  'unit S80 not landed: ${lands.pool.repository}\'s index '
                  'holds staged changes to buoys.txt, so main wasn\'t brought '
                  'where its remote is, from '
                  '${lands.pool.before.substring(0, 7)} to '
                  '${theirs.substring(0, 7)}: commit or unstage them, then '
                  'land again · ruddr unit findings S80 gives it back',
                );
              },
            );

            test(
              'then no pull request opened, and main here is as it was.',
              () {
                expect(creates, isEmpty);
                expect(here, lands.pool.before);
              },
            );

            test('then what you staged stays.', () {
              expect(yours, 'mine');
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with a part server, of server/, and a part app, of app/, each with a check, '
        'and S80 and S81, writing server/s80.txt and app/s81.txt, passed, '
        'and someone else\'s commit "Names the buoys", writing buoys.txt, on its remote\'s main, which answers each read once two asked,',
        () {
          late PullLands lands;
          late String theirs;

          setUpAll(() async {
            lands = await _started(sessionBuilder, _parted, {
              'S80': {'server/s80.txt': 'S80\n'},
              'S81': {'app/s81.txt': 'S81\n'},
            });
            theirs = await lands.theirCommit(
              'Names the buoys',
              path: 'buoys.txt',
              text: 'north\n',
            );
            await lands.theyPush(theirs);
            final reads = await scratchFolder('asked');
            await lands.remoteReadsBy('''
mktemp "$reads/XXXXXX" > /dev/null
until [ "\$(find "$reads" -type f | wc -l)" -ge 2 ]; do sleep 0.02; done
exec git upload-pack "\$1"''');
          });

          group('when you land the two by pull request at once,', () {
            late String here;
            late List<String> onto;

            setUpAll(() async {
              await Future.wait([lands.land('S80'), lands.land('S81')]);
              here = await _mainHere(lands);
              onto = [
                await lands.headOf('unit/S80^'),
                await lands.headOf('unit/S81^'),
              ];
            });

            test('then main here holds their commit.', () {
              expect(here, theirs);
            });

            test('then each pull request is made on it.', () {
              expect(onto, [theirs, theirs]);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed, S80 landed by pull request, main moved to its merge here and your index not yet, '
        'and someone else\'s commit "Names the buoys", writing server/s80.txt its own way, over it on its remote\'s main,',
        () {
          late PullLands lands;
          late HeldLand s80;
          late String theirs;

          setUpAll(() async {
            lands = await _started(sessionBuilder, _onMain, {
              'S80': {'server/s80.txt': 'S80\n'},
              'S81': {'server/s81.txt': 'S81\n'},
            });
            s80 = await lands.pool.holdLand(
              'S80',
              (land) => land.syncStartedAt != null,
            );
            await lands.land('S80');
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'project': 'pass',
            });
            lands.aMinuteTicks();
            await s80.reached();
            theirs = await lands.theirCommit(
              'Names the buoys',
              path: 'server/s80.txt',
              text: 'north\n',
            );
            await lands.theyPush(theirs);
          });

          group(
            'when you land S81 by pull request, and S80\'s land goes on once S81\'s waits for its files,',
            () {
              late LandPhase phase;
              late String onto;
              late List<String> staged;

              setUpAll(() async {
                final called = lands.land('S81');
                // One that failed instead ends the wait too, for the thens
                // to say so.
                await until(
                  () async =>
                      lands.pool.world.logLines.any(
                        (line) => line.contains('waits for the files of S80'),
                      ) ||
                      (await lands.pool.world.landsOf(
                        lands.pool.coordinator,
                      )).any((land) => land.phase == LandPhase.failed),
                  what: 'S81\'s land to wait',
                );
                s80.goOn();
                await called;
                phase = (await lands.pool.landOf('S81')).phase;
                onto = await lands.headOf('unit/S81^');
                staged = await _stagedIn(lands);
              });

              test('then S81\'s pull request is made on their commit.', () {
                expect(phase, LandPhase.queued);
                expect(onto, theirs);
              });

              test('then nothing is left staged in its checkout.', () {
                expect(staged, isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with a part server, of server/, and a part app, of app/, each with a check, '
        'and S80, writing server/s80.txt, passed, landed by pull request, '
        'and someone else\'s commit "Names the buoys", writing buoys.txt, of no part, on its remote\'s main since,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await _started(sessionBuilder, _parted, {
              'S80': {'server/s80.txt': 'S80\n'},
            });
            await lands.land('S80');
            await lands.theyPush(
              await lands.theirCommit(
                'Names the buoys',
                path: 'buoys.txt',
                text: 'north\n',
              ),
            );
          });

          group('when S80\'s CI passes,', () {
            late List<String> landed;
            late UnitStatus status;
            late (String, String) mains;

            setUpAll(() async {
              await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                'server': 'pass',
              });
              await lands.aMinutePasses();
              landed = await lands.pool.landed();
              status = await _statusOf(lands, 'S80');
              mains = (await _mainHere(lands), await lands.headOf('main'));
            });

            test('then S80 landed, after their commit, here as there.', () {
              expect(status, UnitStatus.landed);
              expect(landed, ['Names the buoys', 'feat: Add S80']);
              expect(mains.$1, mains.$2);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its CI passed, '
        'and someone else\'s commit "Names the buoys", writing buoys.txt, which comes to its remote\'s main just before GitHub merges S80,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await _started(sessionBuilder, _onMain, {
              'S80': {'server/s80.txt': 'S80\n'},
            });
            await lands.land('S80');
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'project': 'pass',
            });
            final theirs = await lands.theirCommit(
              'Names the buoys',
              path: 'buoys.txt',
              text: 'north\n',
            );
            await lands.gh.mergeRuns(
              1,
              before:
                  'git -C "${lands.remote}" update-ref refs/heads/main $theirs',
            );
          });

          group('when a minute passes,', () {
            late UnitStatus status;
            late List<String> landed;
            late (String, String) mains;
            late List<String> staged;

            setUpAll(() async {
              await lands.aMinutePasses();
              status = await _statusOf(lands, 'S80');
              landed = await lands.pool.landed();
              mains = (await _mainHere(lands), await lands.headOf('main'));
              staged = await _stagedIn(lands);
            });

            test('then S80 landed, main here following the two.', () {
              expect(status, UnitStatus.landed);
              expect(landed, ['Names the buoys', 'feat: Add S80']);
              expect(mains.$1, mains.$2);
            });

            test('then nothing is left staged in its checkout.', () {
              expect(staged, isEmpty);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, '
        'and someone else\'s commit, writing server/s80.txt its own way, on its remote\'s main before GitHub took S80\'s, so GitHub starts no run of it,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await _started(sessionBuilder, _onMain, {
              'S80': {'server/s80.txt': 'S80\n'},
            });
            await lands.land('S80');
            await lands.theyPush(
              await lands.theirCommit(
                'Names the buoys',
                path: 'server/s80.txt',
                text: 'north\n',
              ),
            );
          });

          test(
            'when a minute passes, '
            'then S80 goes back to its member, as its patch doesn\'t apply there.',
            () async {
              await lands.aMinutePasses();

              expect(await _statusOf(lands, 'S80'), UnitStatus.fixing);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, '
        'and your own commit on main here, never pushed, '
        'and someone else\'s commit "Names the buoys" on its remote\'s main,',
        () {
          late PullLands lands;
          late String here;
          late String theirs;

          setUpAll(() async {
            lands = await _started(sessionBuilder, _onMain, {
              'S80': {'server/s80.txt': 'S80\n'},
            });
            theirs = await lands.theirCommit(
              'Names the buoys',
              path: 'buoys.txt',
              text: 'north\n',
            );
            await lands.theyPush(theirs);
            await lands.pool.commitOwn('tide.txt', 'Notes the tide');
            here = await _mainHere(lands);
          });

          group('when you land S80 by pull request,', () {
            late List<String> wakes;
            late String after;

            setUpAll(() async {
              await lands.land('S80');
              wakes = await lands.pool.world.wakesOf(lands.pool.coordinator);
              after = await _mainHere(lands);
            });

            test('then you\'re woken with where each main is.', () {
              expect(
                wakes.last,
                'unit S80 not landed: main is at ${here.substring(0, 7)} here, '
                'and at ${theirs.substring(0, 7)} on its remote, so a pull '
                'request on it would carry what main there hasn\'t: push main, '
                'or land without --pr · ruddr unit findings S80 gives it back',
              );
            });

            test('then main here is where it was.', () {
              expect(after, here);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, '
        'and GitHub refusing each push of a branch with "no new branches",',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await _started(sessionBuilder, _onMain, {
              'S80': {'server/s80.txt': 'S80\n'},
            });
            writeExecutable(
              '${lands.remote}/hooks/pre-receive',
              '#!/bin/sh\necho "no new branches" >&2\nexit 1\n',
            );
          });

          test(
            'when you land S80 by pull request, '
            'then you\'re woken with one line, which says that GitHub refused its branch, in GitHub\'s words (S807).',
            () async {
              await lands.land('S80');

              final wakes = await lands.pool.world.wakesOf(
                lands.pool.coordinator,
              );
              expect(
                wakes.last,
                matches(
                  RegExp(
                    r"^unit S80 not landed: its branch \S+ wasn't pushed: "
                    r'GitHub refused it \(no new branches\) · .*$',
                  ),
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

/// The project app's settings, landing on main, pushed to its remote.
const _onMain = '''
projects:
  app:
    branch: main
    push: [main]
''';

/// [_onMain], with two parts that share nothing, each with a check, which a
/// land by pull request leaves to its CI.
const _parted =
    '$_onMain'
    '    parts:\n'
    '      server: { paths: [server/], check: \'true\' }\n'
    '      app: { paths: [app/], check: \'true\' }\n';

/// Lands of a team with [settings], each unit of [passed] passed, writing
/// the files it names (mechanics only).
Future<PullLands> _started(
  TestSessionBuilder sessionBuilder,
  String settings,
  Map<String, Map<String, String>> passed,
) => PullLands.start(
  sessionBuilder,
  projects: (_) => settings,
  passed: passed,
);

/// The commit main is at in [lands]' checkout.
Future<String> _mainHere(PullLands lands) =>
    lands.pool.world.git(lands.pool.repository, ['rev-parse', 'main']);

/// Stages [path] as [text] in [lands]' checkout, as you do.
Future<void> _staged(PullLands lands, String path, String text) async {
  await File('${lands.pool.repository}/$path').writeAsString(text);
  await lands.pool.world.git(lands.pool.repository, ['add', path]);
}

/// The files [lands]' checkout stages on its HEAD.
Future<List<String>> _stagedIn(PullLands lands) async => [
  for (final path in (await lands.pool.world.git(
    lands.pool.repository,
    ['diff', '--cached', '--name-only'],
  )).split('\n'))
    if (path.isNotEmpty) path,
];

/// Unit [name]'s status now.
Future<UnitStatus> _statusOf(PullLands lands, String name) async =>
    (await lands.pool.world.unitOf(lands.pool.coordinator, name)).status;
