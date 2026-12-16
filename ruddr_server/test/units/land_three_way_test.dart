import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/work_events.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A unit's patch applies three-way (S298): a land, the call that queues
/// it, a review's worktree and the project's Work take a patch whose
/// lines only moved under it, a unit built over another as well, each
/// patch in turn, and the land checks the merged tree; only a real
/// conflict goes back, naming the files it conflicts in, never landed in
/// a look-alike of its lines, nothing of it left in the land's worktree;
/// a check that fails names the patches that applied three-way. lines.txt
/// is twelve numbered lines, `1` to `12`, one a line.
void main() {
  withServerpod(
    'A patch applied three-way',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, its check passing only on a tree whose lines.txt holds both six and yours, and S80 passed, changing line 6 of lines.txt to six, '
        'then main moved on to a commit of yours that adds the line yours between lines 3 and 4, inside S80\'s hunk,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: 'grep -qx six lines.txt && grep -qx yours lines.txt'
''');
            repository = world.repositoryOf(coordinator);
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['add', 'lines.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Lines']);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'lines.txt': '1\n2\n3\n4\n5\nsix\n7\n8\n9\n10\n11\n12\n',
              }),
            );
            before = await world.git(repository, ['rev-parse', 'main']);
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\nyours\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['commit', '-q', '-am', 'Yours']);
          });

          group('when you land S80,', () {
            late String answer;
            late String landed;
            late String lines;

            setUpAll(() async {
              answer = await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80');
              await world.units.lands;
              landed = await world.git(repository, [
                'log',
                '--reverse',
                '--format=%s',
                '$before..main',
              ]);
              lines = await world.git(repository, ['show', 'main:lines.txt']);
            });

            test('then the call queues it: it lands on main now.', () {
              expect(answer, 'S80 · landing on main now');
            });

            test('then main holds S80\'s commit after yours.', () {
              expect(landed, 'Yours\nfeat: Add S80');
            });

            test(
              'then lines.txt on main reads your line and S80\'s six both.',
              () {
                expect(lines, '1\n2\n3\nyours\n4\n5\nsix\n7\n8\n9\n10\n11\n12');
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, and S80 and S81 passed, in that order, S80 changing line 6 of lines.txt to six, S81 changing it to SIX, so S81\'s hunk overlaps S80\'s change once S80 landed,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String repository;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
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
''');
            repository = world.repositoryOf(coordinator);
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['add', 'lines.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Lines']);
            before = await world.git(repository, ['rev-parse', 'main']);
            for (final (name, line) in [('S80', 'six'), ('S81', 'SIX')]) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {
                  'lines.txt': '1\n2\n3\n4\n5\n$line\n7\n8\n9\n10\n11\n12\n',
                }),
              );
            }
          });

          group('when you land S80 and S81 in one call, a line each,', () {
            late String landed;
            late TeamUnit back;
            late List<String> findings;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
                'S81',
              ], message: 'feat: Add S80\nfeat: Add S81');
              await world.units.lands;
              landed = await world.git(repository, [
                'log',
                '--reverse',
                '--format=%s',
                '$before..main',
              ]);
              back = await world.unitOf(coordinator, 'S81');
              findings = await world.lineIn(implementer, 'unit S81 findings');
            });

            test('then main holds S80 alone.', () {
              expect(landed, 'feat: Add S80');
            });

            test(
              'then S81 went back to server-implementer, with its findings: a blocker that its patch doesn\'t apply, and the file it conflicts in, lines.txt.',
              () {
                expect(
                  [back.status, findings[1], findings.last],
                  [
                    UnitStatus.fixing,
                    startsWith('blocker: its patch doesn\'t apply on main at '),
                    'a conflict in lines.txt',
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given S79 handed to its server-reviewer, changing line 6 of lines.txt to six, while it works, '
        'and the coordinator\'s HEAD moved on to a commit that adds the line yours between lines 3 and 4, inside S79\'s hunk,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;
          late String repository;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            repository = world.repositoryOf(coordinator);
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['add', 'lines.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Lines']);
            await world.status(reviewer, 'working');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchWriting(coordinator, {
                'lines.txt': '1\n2\n3\n4\n5\nsix\n7\n8\n9\n10\n11\n12\n',
              }),
              '',
            );
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\nyours\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['commit', '-q', '-am', 'Yours']);
          });

          group('when the reviewer comes to rest,', () {
            late List<String> handed;
            late String lines;
            late List<String> changed;

            setUpAll(() async {
              await world.status(reviewer, 'idle');
              handed = await world.watchWith(reviewer, 'unit S79 to review');
              final review = '$repository/.ruddr/review-s79';
              lines = await File('$review/lines.txt').readAsString();
              changed = [
                await world.git(review, ['diff', '--name-only']),
                await world.git(review, ['diff', '--cached', '--name-only']),
              ];
            });

            test('then S79 is handed to its reviewer, round 1.', () {
              expect(handed.first, startsWith('unit S79 to review, round 1'));
            });

            test(
              'then its review worktree\'s lines.txt reads the commit\'s line and S79\'s six both.',
              () {
                expect(
                  lines,
                  '1\n2\n3\nyours\n4\n5\nsix\n7\n8\n9\n10\n11\n12\n',
                );
              },
            );

            test(
              'then S79\'s change reads unstaged there, its index at the coordinator\'s HEAD, as a review\'s worktree always had it.',
              () {
                expect(changed, ['lines.txt', '']);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, its check passing only on a tree whose lines.txt holds three, four and yours, and S80 passed, changing line 3 of lines.txt to three, and S81 passed, built over S80, changing line 4 to four, its hunk on S80\'s three, '
        'then main moved on to a commit of yours that adds the line yours between lines 1 and 2, inside both hunks,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: 'grep -qx three lines.txt && grep -qx four lines.txt && grep -qx yours lines.txt'
''');
            repository = world.repositoryOf(coordinator);
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['add', 'lines.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Lines']);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'lines.txt': '1\n2\nthree\n4\n5\n6\n7\n8\n9\n10\n11\n12\n',
              }),
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S81',
              await world.patchWriting(
                coordinator,
                {'lines.txt': '1\n2\nthree\nfour\n5\n6\n7\n8\n9\n10\n11\n12\n'},
                over: {
                  'lines.txt': '1\n2\nthree\n4\n5\n6\n7\n8\n9\n10\n11\n12\n',
                },
              ),
              over: 'S80',
            );
            before = await world.git(repository, ['rev-parse', 'main']);
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\nyours\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['commit', '-q', '-am', 'Yours']);
          });

          group('when you land S80 and S81 in one call, a line each,', () {
            late String landed;
            late String lines;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
                'S81',
              ], message: 'feat: Add S80\nfeat: Add S81');
              await world.units.lands;
              landed = await world.git(repository, [
                'log',
                '--reverse',
                '--format=%s',
                '$before..main',
              ]);
              lines = await world.git(repository, ['show', 'main:lines.txt']);
            });

            test(
              'then main holds your commit, then S80\'s and S81\'s, each a commit of its own, in that order.',
              () {
                expect(landed, 'Yours\nfeat: Add S80\nfeat: Add S81');
              },
            );

            test(
              'then lines.txt on main reads your line, S80\'s three and S81\'s four.',
              () {
                expect(
                  lines,
                  '1\nyours\n2\nthree\nfour\n5\n6\n7\n8\n9\n10\n11\n12',
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part lines, of lines.txt, whose check prints the lines 4 and 7 of lines.txt it checks, and fails with exit 3, '
        'and S80 passed, writing s80.txt, and S81 passed, changing line 6 of lines.txt to six, '
        'then main moved on to a commit of yours that adds the line yours between lines 3 and 4, inside S81\'s hunk,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    parts:
      lines:
        paths: [lines.txt]
        check: 'echo "lines.txt reads \$(sed -n 4p lines.txt) and \$(sed -n 7p lines.txt)"; exit 3'
''');
            repository = world.repositoryOf(coordinator);
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['add', 'lines.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Lines']);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {'s80.txt': 'S80\n'}),
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S81',
              await world.patchWriting(coordinator, {
                'lines.txt': '1\n2\n3\n4\n5\nsix\n7\n8\n9\n10\n11\n12\n',
              }),
            );
            before = await world.git(repository, ['rev-parse', 'main']);
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\nyours\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['commit', '-q', '-am', 'Yours']);
          });

          group('when you land S80 and S81 in one call, a line each,', () {
            late String landed;
            late List<String> wakes;
            late String split;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
                'S81',
              ], message: 'feat: Add S80\nfeat: Add S81');
              await world.units.lands;
              landed = await world.git(repository, [
                'log',
                '--reverse',
                '--format=%s',
                '$before..main',
              ]);
              wakes = await world.wakesButRestsOf(coordinator);
              split = (await world.landsOf(
                coordinator,
              )).singleWhere((land) => land.phase == LandPhase.split).worktree!;
            });

            test('then main holds S80\'s commit after yours, and not S81.', () {
              expect(landed, 'Yours\nfeat: Add S80');
            });

            test(
              'then you were woken as the two split, saying S81 applied three-way, and as S81 went back, saying its patch applied three-way, each with its failing line, read from the merged lines.txt: yours and six.',
              () {
                expect(
                  [
                    for (final wake in wakes)
                      if (!wake.contains(' passed, round ')) wake.split('\n'),
                  ],
                  [
                    [
                      'unit S80 and S81 split: the lines part\'s check failed '
                          'with exit 3, S81 applied three-way · its log '
                          '$split.log · its '
                          'worktree $split · its halves check in turn: S80, '
                          'then S81',
                      'lines.txt reads yours and six',
                    ],
                    [
                      startsWith(
                        'unit S81 went back to server-implementer, round 1: '
                        'the lines part\'s check failed with exit 3, its patch '
                        'applied three-way · its log ',
                      ),
                      'lines.txt reads yours and six',
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, its check printing the lines 5 and 13 of sections.txt it checks, and failing with exit 3, and sections.txt holding a section A and a section B of the same seven lines, near1, near2, near3, shared, near4, near5 and near6, '
        'and S80 passed, changing section A\'s shared to edited, '
        'then main moved on to a commit of yours that changes section A\'s near1 to yours, inside S80\'s hunk, so that S80 applied as it stands would change section B,',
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: 'echo "sections.txt reads \$(sed -n 5p sections.txt) and \$(sed -n 13p sections.txt)"; exit 3'
''');
            final repository = world.repositoryOf(coordinator);
            await File('$repository/sections.txt').writeAsString(
              'A\nnear1\nnear2\nnear3\nshared\nnear4\nnear5\nnear6\n'
              'B\nnear1\nnear2\nnear3\nshared\nnear4\nnear5\nnear6\n',
            );
            await world.git(repository, ['add', 'sections.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Sections']);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'sections.txt':
                    'A\nnear1\nnear2\nnear3\nedited\nnear4\nnear5\nnear6\n'
                    'B\nnear1\nnear2\nnear3\nshared\nnear4\nnear5\nnear6\n',
              }),
            );
            await File('$repository/sections.txt').writeAsString(
              'A\nyours\nnear2\nnear3\nshared\nnear4\nnear5\nnear6\n'
              'B\nnear1\nnear2\nnear3\nshared\nnear4\nnear5\nnear6\n',
            );
            await world.git(repository, ['commit', '-q', '-am', 'Yours']);
          });

          group('when you land S80,', () {
            late List<String> wakes;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80');
              await world.units.lands;
              wakes = await world.wakesButRestsOf(coordinator);
            });

            test(
              'then you were woken as S80 went back, saying its patch applied three-way, with its failing line, read from the merged sections.txt: edited in section A, and section B\'s shared.',
              () {
                expect(
                  [
                    for (final wake in wakes)
                      if (!wake.contains(' passed, round ')) wake.split('\n'),
                  ],
                  [
                    [
                      startsWith(
                        'unit S80 went back to server-implementer, round 1: '
                        'the project\'s check failed with exit 3, its patch '
                        'applied three-way · its log ',
                      ),
                      'sections.txt reads edited and shared',
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, and sections.txt holding a section A and a section B of the same seven lines, near1, near2, near3, shared, near4, near5 and near6, '
        'and S80 and S81 passed, in that order, S80 changing section A\'s shared to first, S81 changing it to second,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
''');
            repository = world.repositoryOf(coordinator);
            await File('$repository/sections.txt').writeAsString(
              'A\nnear1\nnear2\nnear3\nshared\nnear4\nnear5\nnear6\n'
              'B\nnear1\nnear2\nnear3\nshared\nnear4\nnear5\nnear6\n',
            );
            await world.git(repository, ['add', 'sections.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Sections']);
            before = await world.git(repository, ['rev-parse', 'main']);
            for (final (name, line) in [('S80', 'first'), ('S81', 'second')]) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {
                  'sections.txt':
                      'A\nnear1\nnear2\nnear3\n$line\nnear4\nnear5\nnear6\n'
                      'B\nnear1\nnear2\nnear3\nshared\nnear4\nnear5\nnear6\n',
                }),
              );
            }
          });

          group('when you land S80 and S81 in one call, a line each,', () {
            late String landed;
            late String sections;
            late TeamUnit back;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
                'S81',
              ], message: 'feat: Add S80\nfeat: Add S81');
              await world.units.lands;
              landed = await world.git(repository, [
                'log',
                '--reverse',
                '--format=%s',
                '$before..main',
              ]);
              sections = await world.git(repository, [
                'show',
                'main:sections.txt',
              ]);
              back = await world.unitOf(coordinator, 'S81');
            });

            test('then main holds S80 alone.', () {
              expect(landed, 'feat: Add S80');
            });

            test(
              'then sections.txt on main holds S80\'s first in section A, and section B as it was, S81\'s second in neither.',
              () {
                expect(
                  sections,
                  'A\nnear1\nnear2\nnear3\nfirst\nnear4\nnear5\nnear6\n'
                  'B\nnear1\nnear2\nnear3\nshared\nnear4\nnear5\nnear6',
                );
              },
            );

            test('then S81 went back to server-implementer.', () {
              expect(back.status, UnitStatus.fixing);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, and sections.txt holding a section A and a section B of the same seven lines, near1, near2, near3, shared, near4, near5 and near6, '
        'and S80 passed, adding the line yours between lines 3 and 4 of lines.txt and changing section A\'s shared to first, '
        'and S81 passed, changing line 6 of lines.txt to six, which merges, and section A\'s shared to second, which conflicts once S80 landed,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String repository;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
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
''');
            repository = world.repositoryOf(coordinator);
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await File('$repository/sections.txt').writeAsString(
              'A\nnear1\nnear2\nnear3\nshared\nnear4\nnear5\nnear6\n'
              'B\nnear1\nnear2\nnear3\nshared\nnear4\nnear5\nnear6\n',
            );
            await world.git(repository, ['add', 'lines.txt', 'sections.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Files']);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'lines.txt': '1\n2\n3\nyours\n4\n5\n6\n7\n8\n9\n10\n11\n12\n',
                'sections.txt':
                    'A\nnear1\nnear2\nnear3\nfirst\nnear4\nnear5\nnear6\n'
                    'B\nnear1\nnear2\nnear3\nshared\nnear4\nnear5\nnear6\n',
              }),
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S81',
              await world.patchWriting(coordinator, {
                'lines.txt': '1\n2\n3\n4\n5\nsix\n7\n8\n9\n10\n11\n12\n',
                'sections.txt':
                    'A\nnear1\nnear2\nnear3\nsecond\nnear4\nnear5\nnear6\n'
                    'B\nnear1\nnear2\nnear3\nshared\nnear4\nnear5\nnear6\n',
              }),
            );
          });

          group('when you land S80 and S81 in one call, a line each,', () {
            late List<String> findings;
            late String left;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
                'S81',
              ], message: 'feat: Add S80\nfeat: Add S81');
              await world.units.lands;
              findings = await world.lineIn(implementer, 'unit S81 findings');
              final failed = (await world.landsOf(
                coordinator,
              )).singleWhere((land) => land.phase == LandPhase.failed);
              left = await world.git(failed.worktree!, [
                'status',
                '--porcelain',
              ]);
            });

            test(
              'then S81\'s findings name the file it conflicts in alone, sections.txt.',
              () {
                expect(findings.last, 'a conflict in sections.txt');
              },
            );

            test(
              'then the worktree of S81\'s land holds nothing of it: no conflict and nothing staged.',
              () {
                expect(left, '');
              },
            );
          });
        },
      );

      group(
        'Given S80 worked on, its patch changing line 6 of lines.txt to six made before the coordinator\'s HEAD moved on to a commit that adds the line yours between lines 3 and 4, inside its hunk, and handed in after,',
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
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            final repository = world.repositoryOf(coordinator);
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['add', 'lines.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Lines']);
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Spell out six'),
            );
            await world.watchWith(implementer, 'unit S80 is yours');
            final patch = await world.patchWriting(coordinator, {
              'lines.txt': '1\n2\n3\n4\n5\nsix\n7\n8\n9\n10\n11\n12\n',
            });
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\nyours\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['commit', '-q', '-am', 'Yours']);
            await world.units.done(implementer.token, 'S80', patch, '');
            await world.endTurn(implementer);
          });

          test(
            'when the app follows its project\'s work, '
            'then its team\'s row holds S80 and its one file, lines.txt.',
            () async {
              final events = await followingWork(
                world.decisions.reviews.work(
                  world.chats.agents.chat(coordinator.chatId)!.projectId!,
                ),
              );
              final row = rowsHeld(events)['team:${coordinator.chatId}']!;

              expect(
                [row.units, row.files],
                [
                  ['S80'],
                  1,
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
