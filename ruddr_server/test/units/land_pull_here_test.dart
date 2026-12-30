import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/laid_lines.dart';
import 'support/land_gates.dart';
import 'support/land_pulls.dart';

/// A land by pull request checked on this PC (S885; lands.md): with
/// `checks: here`, its project's checks run on this PC's checkers over the
/// very commit that stands on GitHub, which is told what they came to as that
/// commit's status `checks`, and it merges as any that passed there does.
void main() {
  withServerpod(
    'A land by pull request checked on this PC',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands by pull request on main, which takes one once its checks passed, told by any source, '
        'and its checks here, those of its part server passing, '
        'and S80, writing server/s80.txt, passed,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    prs: true
    checks: here
    parts:
      server: { paths: [server/], check: 'sh $scripts/check.sh server' }
      docs: { paths: [docs/], check: 'sh $scripts/check.sh docs' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await _noting(lands);
            await lands.gh.protects();
          });

          group('when you land S80,', () {
            late String head;
            late List<String> checked;
            late List<String> told;
            late String text;
            late (UnitStatus, List<String>) landed;

            setUpAll(() async {
              await lands.land('S80');
              head = await lands.headOf('unit/S80');
              checked = lands.notedAs('checked');
              told = lands.gh.statuses;
              text = lands.gh.pull(1).body;
              landed = (
                (await lands.statusesOf(['S80'])).single,
                await lands.pool.landed(),
              );
            });

            test(
              'then the server\'s check alone ran, once, over the commit on GitHub, its change staged on main\'s.',
              () async {
                expect(checked, [
                  'server over ${lands.pool.before}, holding '
                      '${await _treeOf(lands, head)}',
                ]);
              },
            );

            test(
              'then GitHub was told, of that commit alone, that its checks passed on your machine.',
              () {
                expect(told, [
                  '$head success checks Passed on the owner\'s machine',
                ]);
              },
            );

            test(
              'then its pull request says where its checks run.',
              () {
                expect(
                  text,
                  'Its checks run on the owner\'s machine, whose result is the '
                  'status `checks`.',
                );
              },
            );

            test(
              'then it merged, and S80 landed.',
              () {
                expect(landed.$1, UnitStatus.landed);
                expect(landed.$2, ['feat: Add S80']);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands by pull request on main, its checks here, those of its part server failing while server/broken.txt is there, '
        'and S80, writing server/s80.txt and server/broken.txt, passed,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) => '''
projects:
  app:
    branch: main
    prs: true
    checks: here
    parts:
      server: { paths: [server/], check: 'test ! -e server/broken.txt' }
''',
              passed: {
                'S80': {
                  'server/s80.txt': 'S80\n',
                  'server/broken.txt': 'Broken\n',
                },
              },
            );
            await lands.gh.protects();
          });

          group(
            'when you land S80, and land it again once handed in without server/broken.txt,',
            () {
              late String red;
              late String green;
              late (UnitStatus, String, List<String>) back;
              late (UnitStatus, List<String>) landed;
              late List<String> told;

              setUpAll(() async {
                await lands.land('S80');
                red = await lands.headOf('unit/S80');
                final world = lands.pool.world;
                final unit = await world.unitOf(lands.pool.coordinator, 'S80');
                back = (
                  unit.status,
                  (await world.units.findingsOf(unit)).last.text!,
                  await lands.pool.landed(),
                );
                await lands.pool.passedAgain('S80', {
                  'server/s80.txt': 'S80\n',
                });
                await lands.land('S80');
                green = await lands.headOf('unit/S80');
                told = lands.gh.statuses;
                landed = (
                  (await lands.statusesOf(['S80'])).single,
                  await lands.pool.landed(),
                );
              });

              test(
                'then its red check sent it back with why, and merged nothing.',
                () {
                  expect(back.$1, UnitStatus.fixing);
                  expect(
                    back.$2,
                    contains('the server part\'s check failed with exit 1'),
                  );
                  expect(back.$3, isEmpty);
                },
              );

              test(
                'then GitHub was told each commit\'s own result, the first\'s failed, the mended one\'s passed.',
                () {
                  expect(told, [
                    '$red failure checks The server part\'s check failed with exit 1',
                    '$green success checks Passed on the owner\'s machine',
                  ]);
                },
              );

              test(
                'then the mended one landed, on the same pull request.',
                () {
                  expect(landed.$1, UnitStatus.landed);
                  expect(landed.$2, ['feat: Add S80']);
                  expect(lands.gh.callsOf('pr create'), hasLength(1));
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands by pull request on main, its checks here, '
        'and its part server\'s tests listing server/a_test.dart, server/b_test.dart, for the Dart VM by its @TestOn, and server/c_test.dart, for Windows alone, passing the first whole in their report, running nothing of the others and ending with exit 0, '
        'and S80, writing the three, passed,',
        () {
          late PullLands lands;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) => _listing(scripts, ['a', 'b', 'c']),
              passed: {'S80': _threeTests},
            );
            await _passingAlone(lands, 'server/a_test.dart');
            await lands.gh.protects();
          });

          test(
            'when you land S80, '
            'then GitHub is told it failed, of the Dart VM\'s file that never ran, nothing merges, and S80 goes back with why.',
            () async {
              await lands.land('S80');

              const words =
                  ' file the server part lists never ran whole, though its '
                  'tests passed: server/b_test.dart';
              expect(lands.gh.statuses, [
                '${await lands.headOf('unit/S80')} failure checks A$words',
              ]);
              expect(lands.gh.callsOf('pr merge'), isEmpty);
              final world = lands.pool.world;
              final unit = await world.unitOf(lands.pool.coordinator, 'S80');
              expect(unit.status, UnitStatus.fixing);
              expect(
                (await world.units.findingsOf(unit)).last.text,
                contains('a$words'),
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands by pull request on main, its checks here, '
        'and its part server\'s tests listing server/a_test.dart, and server/c_test.dart, for Windows alone by its @TestOn, passing the first whole in their report, leaving the other out and ending with exit 0, '
        'and S80, writing them, passed,',
        () {
          late PullLands lands;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) => _listing(scripts, ['a', 'c']),
              passed: {'S80': _threeTests},
            );
            await _passingAlone(lands, 'server/a_test.dart');
            await lands.gh.protects();
          });

          test(
            'when you land S80, '
            'then GitHub is told that its one test passed, and it lands.',
            () async {
              await lands.land('S80');

              expect(lands.gh.statuses, [
                '${await lands.headOf('unit/S80')} success checks 1 test on '
                    'the owner\'s machine',
              ]);
              expect(await lands.pool.landed(), ['feat: Add S80']);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands by pull request on main, its checks here, its project\'s own passing, '
        'and notes.txt changed and staged in its checkout,',
        () {
          late PullLands lands;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    prs: true
    checks: here
    check: sh $scripts/check.sh project
''',
              passed: {},
            );
            await _noting(lands);
            await lands.gh.protects();
            final repository = lands.pool.repository;
            await File('$repository/notes.txt').writeAsString('first\nmine\n');
            await lands.pool.world.git(repository, ['add', 'notes.txt']);
          });

          test(
            'when you commit it as "docs: Mine", '
            'then its pull request\'s commit is checked here, GitHub is told it passed, and main holds it.',
            () async {
              await lands.pool.world.units.commit(
                lands.pool.coordinator.token,
                message: 'docs: Mine',
              );
              await lands.pool.world.units.lands;

              final head = await lands.headOf(lands.gh.pull(1).branch);
              expect(lands.notedAs('checked'), [
                'project over ${lands.pool.before}, holding '
                    '${await _treeOf(lands, head)}',
              ]);
              expect(lands.gh.statuses, [
                '$head success checks Passed on the owner\'s machine',
              ]);
              expect(await lands.pool.landed(), ['docs: Mine']);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands by pull request on main, its checks here, '
        'and its part server\'s tests failing test/a_test.dart while server/broken.txt is there, and its part docs\' check passing, '
        'and S80, writing server/s80.txt, and S81, writing server/test/a_test.dart, passed and laid as a line on main, S81\'s commit writing server/broken.txt too,',
        () {
          late PullLands lands;
          late LaidLine line;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    prs: true
    checks: here
    parts:
      server: { paths: [server/], tests: 'sh $scripts/tests.sh', rerun: 'sh $scripts/tests.sh' }
      docs: { paths: [docs/], check: 'sh $scripts/check.sh docs' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {
                  'server/test/a_test.dart': 'void main() {}\n',
                  'server/broken.txt': 'Broken\n',
                },
              },
            );
            await _noting(lands);
            await File('${lands.pool.scripts}/tests.sh').writeAsString(
              'if [ -e server/broken.txt ]; then\n'
              '  echo "00:01 +0 -1: test/a_test.dart: a note [E]"\n'
              '  exit 1\n'
              'fi\n',
            );
            await lands.gh.protects();
            line = await LaidLine.on(lands.pool.world, lands.pool.repository);
            await line.commit('S80: Adds it', {'server/s80.txt': 'S80\n'});
            await line.commit('S81: Adds it', {
              'server/test/a_test.dart': 'void main() {}\n',
              'server/broken.txt': 'Broken\n',
            });
          });

          group(
            'when you land it, and land it again with S81\'s commit mended, without server/broken.txt, as server-reviewer read it,',
            () {
              const messages = {'S80': 'feat: Add S80', 'S81': 'fix: Add S81'};
              late String red;
              late String green;
              late List<String> wakes;
              late (List<UnitStatus>, List<String>) after;
              late List<String> checked;
              late List<String> told;
              late (List<UnitStatus>, List<String>, int) ended;

              setUpAll(() async {
                await lands.landLine(line, messages: messages);
                final branch = lands.gh.pull(1).branch;
                red = await lands.headOf(branch);
                wakes = await _wakesOf(lands);
                after = (
                  await lands.statusesOf(['S80', 'S81']),
                  await lands.pool.landed(),
                );
                await line.backTo('HEAD^');
                await line.commit('S81: Adds it', {
                  'server/test/a_test.dart': 'void main() {}\n',
                });
                await lands.landLine(
                  line,
                  messages: messages,
                  reads:
                      'S81 ${await line.patchIdOf('HEAD')} server-reviewer\n',
                );
                green = await lands.headOf(branch);
                checked = lands.notedAs('checked');
                told = lands.gh.statuses;
                ended = (
                  await lands.statusesOf(['S80', 'S81']),
                  await lands.pool.landed(),
                  lands.gh.callsOf('pr create').length,
                );
              });

              test(
                'then its red check merged nothing, and each unit stayed passed.',
                () {
                  expect(after.$1, [UnitStatus.passed, UnitStatus.passed]);
                  expect(after.$2, isEmpty);
                },
              );

              test(
                'then you hear the test that failed with S81, whose commit changes it.',
                () {
                  expect(
                    wakes.single,
                    endsWith(
                      'server/test/a_test.dart · S81 changes it\n  a note',
                    ),
                  );
                },
              );

              test(
                'then GitHub was told how many tests failed of the first, and that the mended one passed.',
                () {
                  expect(told, [
                    '$red failure checks 1 failed',
                    '$green success checks Passed on the owner\'s machine',
                  ]);
                },
              );

              test(
                'then the docs\' check ran too, though no unit touches them.',
                () async {
                  expect(checked, [
                    'docs over ${lands.pool.before}, holding '
                        '${await _treeOf(lands, green)}',
                  ]);
                },
              );

              test(
                'then the mended one landed on the same pull request, each unit a commit of its own.',
                () {
                  expect(ended.$1, [UnitStatus.landed, UnitStatus.landed]);
                  expect(ended.$2, ['feat: Add S80', 'fix: Add S81']);
                  expect(ended.$3, 1);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands by pull request on main, which takes checks from GitHub Actions alone, '
        'and its checks here, its own passing, '
        'and S80, writing server/s80.txt, passed and landed, its checks passed and its merge refused once,',
        () {
          late PullLands lands;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    prs: true
    checks: here
    check: sh $scripts/check.sh project
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await _noting(lands);
            await lands.gh.protects(actionsAlone: true);
            await lands.land('S80');
          });

          test(
            'when two minutes pass, '
            'then you\'re woken once, told which of main\'s settings on GitHub keeps it out, and S80 stays passed.',
            () async {
              await lands.aMinutePasses();
              await lands.aMinutePasses();

              expect(
                await _wakesOf(lands),
                [
                  allOf(
                    startsWith('unit S80 waits to merge: '),
                    contains('main\'s protection'),
                    contains('Require status checks to pass'),
                    contains('any source'),
                    endsWith('https://github.com/owner/app/pull/1'),
                  ),
                ],
              );
              expect(await lands.statusesOf(['S80']), [UnitStatus.passed]);
            },
          );

          test(
            'when main takes them from any source from then on, and a minute passes, '
            'then it merges, its checks run once.',
            () async {
              await lands.gh.protects();
              await lands.aMinutePasses();

              expect(await lands.pool.landed(), ['feat: Add S80']);
              expect(lands.notedAs('checked'), hasLength(1));
            },
          );

          test(
            'when someone moves unit/S80 on GitHub, and a minute passes, '
            'then nothing merges, you\'re told what moved, and S80 stays passed.',
            () async {
              final checked = await lands.headOf('unit/S80');
              final theirs = await lands.theirCommit(
                'docs: Theirs',
                path: 'docs/theirs.md',
                text: 'Theirs\n',
              );
              await lands.pool.world.git(lands.remote, [
                'update-ref',
                'refs/heads/unit/S80',
                theirs,
              ]);
              await lands.aMinutePasses();

              expect(await _wakesOf(lands), [
                contains(
                  'not landed: unit/S80 moved on GitHub, from '
                  '${checked.substring(0, 7)}, which was checked here, to '
                  '${theirs.substring(0, 7)}, which wasn\'t',
                ),
              ]);
              expect(await lands.pool.landed(), isEmpty);
              expect(await lands.statusesOf(['S80']), [UnitStatus.passed]);
            },
          );

          test(
            'when the server restarts, main takes them from any source from then on, and a minute passes, '
            'then it merges, its checks run once.',
            () async {
              await lands.pool.world.restart();
              await lands.pool.world.units.lands;
              await lands.gh.protects();
              await lands.aMinutePasses();

              expect(await lands.pool.landed(), ['feat: Add S80']);
              expect(lands.notedAs('checked'), hasLength(1));
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, which takes checks from GitHub Actions alone, by pull request where it\'s asked, its checks here, '
        'and another team, whose project web lands on its own main with none, '
        'and app\'s S80, landed by pull request, its merge refused, and its S81, and web\'s S82, each passed,',
        () {
          late PullLands lands;
          late Teammate web;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    checks: here
    check: sh $scripts/check.sh project
  web:
    branch: main
    check: sh $scripts/check.sh web
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await _noting(lands);
            await lands.gh.protects(actionsAlone: true);
            web = await lands.pool.team(await gitRepository(name: 'web'), {
              'S82': {'server/s82.txt': 'S82\n'},
            });
            await lands.land('S80');
          });

          test(
            'when you land S81 with no pull request, and web\'s coordinator S82, '
            'then S82 lands, and S81, checked, waits for S80 on app\'s main.',
            () async {
              await lands.pool.land('S81');
              await lands.pool.world.units.land(web.token, [
                'S82',
              ], message: 'feat: Add S82');
              await lands.pool.world.units.lands;

              expect(lands.pool.hasLanded('S82', of: web), isTrue);
              expect(lands.notedAs('checked'), hasLength(3));
              expect(await lands.pool.landed(), isEmpty);
            },
          );

          test(
            'when you land S81 with no pull request, main takes checks from any source from then on, and a minute passes, '
            'then S80 lands first, S81 after it.',
            () async {
              await lands.pool.land('S81');
              await lands.pool.world.units.lands;
              await lands.gh.protects();
              await lands.aMinutePasses();

              expect(await lands.pool.landed(), [
                'feat: Add S80',
                'feat: Add S81',
              ]);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands by pull request on main, its checks here on one checker, waiting at a gate, '
        'and S80 and S81, each writing a file of server/, passed and landed, S80 checked at its gate, '
        'and GitHub slow to take a status,',
        () {
          late PullLands lands;
          late GatedCheck first;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    prs: true
    checks: here
    check: '${ownGateCheck(scripts, 'server')}'
    checkers:
      here: { cores: 1 }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await lands.gh.protects();
            await lands.gh.holdsStatuses();
            await _asked(lands, 'S80');
            first = (await untilGated(lands.pool.scripts, 1)).single;
            await _asked(lands, 'S81');
          });

          test(
            'when S80\'s check passes, S81\'s after it, and GitHub answers then, '
            'then S81\'s started with GitHub told nothing yet, and both landed.',
            () async {
              await sayAt(first, 'pass');
              final second = (await untilGated(lands.pool.scripts, 2)).last;
              final told = lands.gh.statuses;
              await lands.gh.takesStatuses();
              await sayAt(second, 'pass');
              await lands.pool.world.units.lands;

              expect(second.files, containsAll(['s81.txt']));
              expect(told, isEmpty);
              expect(await lands.pool.landed(), [
                'feat: Add S80',
                'feat: Add S81',
              ]);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands by pull request on main, its checks here on two checkers, its part server\'s waiting at a gate, '
        'and S80 and S81, each writing a file of server/, passed and landed, each checked at its gate,',
        () {
          late PullLands lands;
          late List<GatedCheck> checks;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    prs: true
    checks: here
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      here: { cores: 1 }
      here-2: { cores: 2 }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await lands.gh.protects();
            await _asked(lands, 'S80');
            await untilGated(lands.pool.scripts, 1);
            await _asked(lands, 'S81');
            checks = await untilGated(lands.pool.scripts, 2);
          });

          test(
            'when both pass, '
            'then each was checked on a checker of its own, S81 over S80, and both landed.',
            () async {
              final files = [
                for (final check in checks) (check.cores, check.files),
              ];
              for (final check in checks) {
                await sayAt(check, 'pass');
              }
              await lands.pool.world.units.lands;

              expect(files[0].$1, '1');
              expect(files[0].$2, containsAll(['s80.txt']));
              expect(files[1].$1, '2');
              expect(files[1].$2, containsAll(['s80.txt', 's81.txt']));
              expect(await lands.pool.landed(), [
                'feat: Add S80',
                'feat: Add S81',
              ]);
            },
          );

          test(
            'when S80 fails with S81\'s still at its gate, and S81\'s next passes, '
            'then S81 is checked again on its new commit, the one GitHub is told passed, and lands alone.',
            () async {
              final first = await lands.headOf('unit/S81');
              await sayAt(checks[0], 'fail');
              final again = (await untilGated(lands.pool.scripts, 3)).last;
              await sayAt(again, 'pass');
              await lands.pool.world.units.lands;

              final second = await lands.headOf('unit/S81');
              expect(second, isNot(first));
              expect(again.files, isNot(contains('s80.txt')));
              expect(
                [
                  for (final told in lands.gh.statuses)
                    if (told.contains(' success ')) told,
                ],
                ['$second success checks Passed on the owner\'s machine'],
              );
              expect(
                [for (final told in lands.gh.statuses) told.split(' ').first],
                isNot(contains(first)),
              );
              expect(await lands.pool.landed(), ['feat: Add S81']);
            },
          );

          test(
            'when you take S81 out of the queue, '
            'then its check is stopped, S80 lands, and GitHub is told nothing of S81.',
            () async {
              final head = await lands.headOf('unit/S81');
              await lands.pool.world.units.move(
                lands.pool.coordinator.token,
                'S81',
                out: true,
              );
              final group = File(
                '${checks[1].gate}.pgid',
              ).readAsStringSync().trim();
              final stopped = !runs(group);
              await sayAt(checks[0], 'pass');
              await lands.pool.world.units.lands;

              expect(stopped, isTrue);
              expect(await lands.pool.landed(), ['feat: Add S80']);
              expect(
                [for (final told in lands.gh.statuses) told.split(' ').first],
                isNot(contains(head)),
              );
              expect(await lands.statusesOf(['S81']), [UnitStatus.passed]);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands by pull request on main, its checks here, waiting at a gate, '
        'and S80, writing server/s80.txt, and S81, writing server/s81.txt, passed, S80 landed and checked at its gate,',
        () {
          late PullLands lands;
          late GatedCheck check;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: _gated,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await lands.gh.protects();
            await _asked(lands, 'S80');
            check = (await untilGated(lands.pool.scripts, 1)).single;
          });

          test(
            'when someone moves unit/S80 on GitHub, and its check passes, '
            'then GitHub is told nothing, nothing merges, and you\'re told what moved.',
            () async {
              final checked = await lands.headOf('unit/S80');
              final theirs = await lands.theirCommit(
                'docs: Theirs',
                path: 'docs/theirs.md',
                text: 'Theirs\n',
              );
              await lands.pool.world.git(lands.remote, [
                'update-ref',
                'refs/heads/unit/S80',
                theirs,
              ]);
              await sayAt(check, 'pass');
              await lands.pool.world.units.lands;

              expect(lands.gh.statuses, isEmpty);
              expect(lands.gh.callsOf('pr merge'), isEmpty);
              expect(
                await _wakesOf(lands),
                [
                  contains(
                    'not landed: unit/S80 moved on GitHub, from '
                    '${checked.substring(0, 7)}, which was checked here, to '
                    '${theirs.substring(0, 7)}, which wasn\'t',
                  ),
                ],
              );
            },
          );

          test(
            'when you stop its check, '
            'then GitHub is told nothing, nothing merges, and you\'re told it was stopped (S905).',
            () async {
              final line = await lands.pool.world.units.stopLand(
                lands.pool.coordinator.token,
                'S80',
              );
              await lands.pool.world.units.lands;

              expect(line, 'S80 · its check stopped');
              expect(lands.gh.statuses, isEmpty);
              expect(lands.gh.callsOf('pr merge'), isEmpty);
              expect(await _wakesOf(lands), [
                contains(
                  'not landed: its check was stopped, so nothing was merged',
                ),
              ]);
            },
          );

          test(
            'when the server restarts, and its check passes, '
            'then GitHub is told so and it lands, checked once.',
            () async {
              await lands.pool.world.restart();
              await sayAt(check, 'pass');
              await lands.pool.world.units.lands;

              expect(
                lands.gh.statuses,
                [
                  '${await lands.headOf('unit/S80')} success checks Passed on '
                      'the owner\'s machine',
                ],
              );
              expect(await lands.pool.landed(), ['feat: Add S80']);
              expect(gatedChecks(lands.pool.scripts), hasLength(1));
            },
          );

          test(
            'when GitHub can\'t be reached as its check passes, and a minute after it can, '
            'then it\'s told so and it lands, checked once.',
            () async {
              await lands.gh.offline();
              await sayAt(check, 'pass');
              await lands.pool.world.units.lands;
              final offline = lands.gh.statuses;
              await lands.gh.online();
              await lands.aMinutePasses();

              expect(offline, isEmpty);
              expect(lands.gh.statuses, hasLength(1));
              expect(await lands.pool.landed(), ['feat: Add S80']);
              expect(gatedChecks(lands.pool.scripts), hasLength(1));
            },
          );

          test(
            'when GitHub can\'t be reached as its check passes, and a minute after it can, the check\'s log gone meanwhile, '
            'then it\'s told so and it lands all the same.',
            () async {
              await lands.gh.offline();
              await sayAt(check, 'pass');
              await lands.pool.world.units.lands;
              await File('${await _worktreeOf(sessionBuilder)}.log').delete();
              await lands.gh.online();
              await lands.aMinutePasses();

              expect(lands.gh.statuses, [
                '${await lands.headOf('unit/S80')} success checks Passed on '
                    'the owner\'s machine',
              ]);
              expect(await lands.pool.landed(), ['feat: Add S80']);
            },
          );

          test(
            'when GitHub can\'t be reached as its check passes, and a minute after it can, the record of what ran gone meanwhile, '
            'then it\'s told that it failed, nothing merges, and S80 goes back with why.',
            () async {
              await lands.gh.offline();
              await sayAt(check, 'pass');
              await lands.pool.world.units.lands;
              await File('${await _worktreeOf(sessionBuilder)}.ran').delete();
              await lands.gh.online();
              await lands.aMinutePasses();

              expect(lands.gh.statuses, [
                '${await lands.headOf('unit/S80')} failure checks Its check '
                    'left no record of what ran',
              ]);
              expect(lands.gh.callsOf('pr merge'), isEmpty);
              final world = lands.pool.world;
              final unit = await world.unitOf(lands.pool.coordinator, 'S80');
              expect(unit.status, UnitStatus.fixing);
              expect(
                (await world.units.findingsOf(unit)).last.text,
                contains('its check left no record of what ran'),
              );
            },
          );

          test(
            'when the team\'s settings leave the checks to GitHub from then on, S80\'s check passes, and you land S81, '
            'then S80 lands by its check here, and S81 waits for GitHub\'s.',
            () async {
              await lands.pool.relist(
                (scripts) => _gated(scripts).replaceFirst('here', 'github'),
              );
              await sayAt(check, 'pass');
              await lands.pool.world.units.lands;
              await lands.land('S81');

              expect(await lands.pool.landed(), ['feat: Add S80']);
              expect(gatedChecks(lands.pool.scripts), hasLength(1));
              expect(lands.gh.pull(2).state, 'OPEN');
              expect(lands.gh.pull(2).body, isEmpty);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands by pull request on main, its checks here, its own passing, '
        'and S80, writing server/s80.txt, passed, '
        'and the server set to stop once S80\'s check ended, before GitHub is told,',
        () {
          late PullLands lands;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    prs: true
    checks: here
    check: sh $scripts/check.sh project
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await _noting(lands);
            await lands.gh.protects();
            await lands.pool.world.restartStoppingWhen(
              () async => (await lands.pool.world.landsOf(
                lands.pool.coordinator,
              )).any((land) => land.pullRequest?.endedAt != null),
            );
          });

          test(
            'when you land S80, the server starts again, and a minute passes, '
            'then GitHub is told once that it passed, and it lands, its checks run once.',
            () async {
              await lands.land('S80');
              final before = lands.gh.statuses;
              await lands.pool.world.restart();
              await lands.aMinutePasses();

              expect(before, isEmpty);
              expect(
                lands.gh.statuses,
                [
                  '${await lands.headOf('unit/S80')} success checks Passed on '
                      'the owner\'s machine',
                ],
              );
              expect(await lands.pool.landed(), ['feat: Add S80']);
              expect(lands.notedAs('checked'), hasLength(1));
            },
          );
        },
      );

      group(
        'Given a team whose project app lands by pull request on main, its checks here, its own passing, '
        'and S80, writing server/s80.txt, passed, '
        'and the server set to stop once S80\'s check is written as started, before it runs,',
        () {
          late PullLands lands;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    prs: true
    checks: here
    check: sh $scripts/check.sh project
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await _noting(lands);
            await lands.gh.protects();
            await lands.pool.world.restartStoppingWhen(
              () async => (await lands.pool.world.landsOf(
                lands.pool.coordinator,
              )).any((land) => land.pullRequest?.startedAt != null),
            );
          });

          test(
            'when you land S80, and the server starts again, '
            'then its check runs, once, GitHub is told so, and it lands.',
            () async {
              await lands.land('S80');
              final before = lands.notedAs('checked');
              await lands.pool.world.restart();
              await lands.pool.world.units.lands;

              expect(before, isEmpty);
              expect(lands.notedAs('checked'), hasLength(1));
              expect(
                lands.gh.statuses,
                [
                  '${await lands.headOf('unit/S80')} success checks Passed on '
                      'the owner\'s machine',
                ],
              );
              expect(await lands.pool.landed(), ['feat: Add S80']);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The project app, its lands by pull request checked here, by a check of its
/// own that waits at a gate of [scripts]'.
String _gated(String scripts) =>
    '''
projects:
  app:
    branch: main
    prs: true
    checks: here
    check: '${ownGateCheck(scripts, 'server')}'
''';

/// The project app, its lands by pull request checked here, by its part
/// server's tests, `tests.sh` of [scripts], which list `server/<letter>_test.dart`
/// for each of [letters] (mechanics only).
String _listing(String scripts, List<String> letters) =>
    '''
projects:
  app:
    branch: main
    prs: true
    checks: here
    parts:
      server: { paths: [server/], tests: 'sh $scripts/tests.sh', rerun: 'sh $scripts/tests.sh', files: 'printf "server/%s_test.dart\\n" ${letters.join(' ')}' }
''';

/// Where the one land there is was checked (mechanics only).
Future<String> _worktreeOf(TestSessionBuilder sessionBuilder) async =>
    (await UnitLand.db.find(sessionBuilder.build())).single.worktree!;

/// Three test files of server/: a's for any platform, b's for the Dart VM and
/// c's for Windows alone.
const _threeTests = {
  'server/a_test.dart': 'void main() {}\n',
  'server/b_test.dart': "@TestOn('dart-vm')\nlibrary;\n\nvoid main() {}\n",
  'server/c_test.dart': "@TestOn('windows')\nlibrary;\n\nvoid main() {}\n",
};

/// Writes [lands]' `tests.sh`, which reports the one test of [file] passed, and
/// ends with exit 0, whatever else it's to run (mechanics only).
Future<void> _passingAlone(PullLands lands, String file) =>
    File('${lands.pool.scripts}/tests.sh').writeAsString('''
cat > "\$RUDDR_TESTS_REPORT" << 'JSON'
{"type":"start"}
{"suite":{"id":0,"path":"$file"},"type":"suite"}
{"group":{"id":1,"suiteID":0,"parentID":null,"name":"","testCount":1},"type":"group"}
{"test":{"id":2,"name":"a note","suiteID":0,"groupIDs":[1]},"type":"testStart"}
{"testID":2,"result":"success","hidden":false,"skipped":false,"type":"testDone"}
JSON
''');

/// Writes [lands]' `check.sh`, which passes, noting in `checked.txt` its
/// first argument, the commit its worktree is on and the tree its index holds
/// (mechanics only).
Future<void> _noting(PullLands lands) =>
    File('${lands.pool.scripts}/check.sh').writeAsString(
      'echo "\$1 over \$(git rev-parse HEAD), holding \$(git write-tree)" '
      '>> "\$(dirname "\$0")/checked.txt"\n',
    );

/// The tree of [commit] on [lands]' remote.
Future<String> _treeOf(PullLands lands, String commit) =>
    lands.pool.world.git(lands.remote, ['rev-parse', '$commit^{tree}']);

/// What woke [lands]' coordinator but that a unit passed, or a member rests,
/// as each does before a land here (mechanics only).
Future<List<String>> _wakesOf(PullLands lands) async => [
  for (final wake in await lands.pool.world.wakesButRestsOf(
    lands.pool.coordinator,
  ))
    if (!wake.contains(' passed, round ')) wake,
];

/// Lands unit [name], as `feat: Add <name>`, without waiting for what its
/// call starts (mechanics only).
Future<void> _asked(PullLands lands, String name) => lands.pool.land(name);
