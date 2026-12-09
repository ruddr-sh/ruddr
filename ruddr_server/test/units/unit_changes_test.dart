import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/land_pool.dart';
import 'support/unit_world.dart';

/// A settled rule's tests stay (S373; checks.md, check 5): a patch that
/// changes or drops a test whose description pins a decision, as
/// `(notes/p1 A)`, names the decision that changed its rule on a
/// `Changes:` line of its done, else the done, the pass and the land
/// refuse it, saying which test. A test it adds needs no line. The land
/// reads each test as the unit's patch applies on its branch, after the
/// units before it: a pin that landed since its pass counts.
void main() {
  /// test/notes_test.dart as main holds it: a test pinned to notes/p1 A.
  const tests = '''
import 'package:test/test.dart';

void main() {
  test('when one is read, then one stays unread (notes/p1 A).', () {
    expect(2 - 1, 1);
  });
}
''';

  /// test/notes_test.dart as main holds it before any pin: a test pinned
  /// to none, what it expects six lines under its description, so a patch
  /// of either merges with one of the other.
  const unpinned = '''
import 'package:test/test.dart';

void main() {
  test('when one is read, then one stays unread.', () {
    final first = 1;
    final second = first + 1;
    final third = second + 1;
    final fourth = third + 1;
    final fifth = fourth + 1;
    final sixth = fifth + 1;
    expect(sixth - 5, 1);
  });
}
''';

  withServerpod(
    'A settled rule\'s tests',
    (sessionBuilder, _) {
      group(
        "Given a team whose project app lands on main, with checkers one and two, and parts server, of server/, and app, of app/, each part's check waiting at a gate of its own, passing once it says pass, its main holding test/notes_test.dart with a test pinned to none, "
        "and S80 passed writing server/s80.txt and changing what that test expects, its done with no Changes: line, and S81 passed writing app/s81.txt and adding notes/p1 A to that test's description,",
        () {
          late LandPool pool;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''',
              committed: {'test/notes_test.dart': unpinned},
              passed: {
                'S80': {
                  'server/s80.txt': 'S80\n',
                  'test/notes_test.dart': unpinned.replaceFirst(
                    'expect(sixth - 5, 1);',
                    'expect(sixth - 5, greaterThan(0));',
                  ),
                },
                'S81': {
                  'app/s81.txt': 'S81\n',
                  'test/notes_test.dart': unpinned.replaceFirst(
                    'then one stays unread.',
                    'then one stays unread (notes/p1 A).',
                  ),
                },
              },
            );
          });

          group(
            "when you land S80, then S81, and S81's check passes while S80's waits, then S80's passes, so S80 goes on S81's commit unchecked again, as it touched none of S80's parts,",
            () {
              late List<String> landed;
              late TeamUnit unit;
              late List<String> findings;
              late String tests;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final waiting = await untilGated(pool.scripts, 2);
                await sayAt(await pool.checkOf('S81', waiting), 'pass');
                await pool.untilLanded('S81');
                await sayAt(await pool.checkOf('S80', waiting), 'pass');
                await pool.world.units.lands;
                landed = await pool.landed();
                unit = await pool.world.unitOf(pool.coordinator, 'S80');
                findings = await pool.world.lineIn(
                  pool.implementer,
                  'unit S80 findings',
                );
                tests = await pool.world.git(pool.repository, [
                  'show',
                  'main:test/notes_test.dart',
                ]);
              });

              test('then main holds S81 alone.', () {
                expect(landed, ['feat: Add S81']);
              });

              test(
                'then S80 went back to its member, its blocker naming the test S81 pinned.',
                () {
                  expect(unit.status, UnitStatus.fixing);
                  expect(
                    findings.skip(1),
                    containsAllInOrder([
                      startsWith(
                        "blocker: S80 changes tests pinned to decisions, and "
                        "its done's Changes: names no decision that changed "
                        'their rule on main at ',
                      ),
                      'test/notes_test.dart changes "when one is read, then '
                          'one stays unread (notes/p1 A).", pinned to notes/p1',
                    ]),
                  );
                },
              );

              test('then main keeps what the pinned test expects.', () {
                expect(tests, contains('expect(sixth - 5, 1);'));
              });
            },
          );
        },
      );

      group(
        "Given a team whose project app lands on main, its check passing, its main holding test/notes_test.dart with a test pinned to none, "
        "and S81 passed adding notes/p1 A to that test's description, then S80 passed changing what it expects, its done with no Changes: line,",
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String repository;

          setUp(() async {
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
            await File(world.teamYaml).writeAsString(
              "$quietTeam\nprojects:\n  app:\n    branch: main\n    check: 'true'\n",
            );
            repository = world.repositoryOf(coordinator);
            await Directory('$repository/test').create();
            await File(
              '$repository/test/notes_test.dart',
            ).writeAsString(unpinned);
            await world.git(repository, ['add', 'test/notes_test.dart']);
            await world.git(repository, [
              '-c',
              'user.name=Test',
              '-c',
              'user.email=test@example.com',
              'commit',
              '-q',
              '-m',
              'Notes tests',
            ]);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S81',
              await world.patchWriting(coordinator, {
                'test/notes_test.dart': unpinned.replaceFirst(
                  'then one stays unread.',
                  'then one stays unread (notes/p1 A).',
                ),
              }),
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'test/notes_test.dart': unpinned.replaceFirst(
                  'expect(sixth - 5, 1);',
                  'expect(sixth - 5, greaterThan(0));',
                ),
              }),
            );
          });

          test(
            'when you land S81, then S80, '
            'then S80\'s land is refused, naming the test S81 pinned, S80 stays passed, and main keeps what the test expects.',
            () async {
              await world.units.land(coordinator.token, [
                'S81',
              ], message: 'test: Pin notes/p1 A');
              await world.units.lands;

              final failure = await failureOf(
                () => world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Read notes'),
              );
              final unit = await world.unitOf(coordinator, 'S80');
              final tests = await world.git(repository, [
                'show',
                'main:test/notes_test.dart',
              ]);

              expect(
                failure,
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  startsWith(
                    "S80 changes tests pinned to decisions, and its done's "
                    'Changes: names no decision that changed their rule:\n'
                    'test/notes_test.dart changes "when one is read, then '
                    'one stays unread (notes/p1 A).", pinned to notes/p1',
                  ),
                ),
              );
              expect(unit.status, UnitStatus.passed);
              expect(tests, contains('expect(sixth - 5, 1);'));
            },
          );

          test(
            'when you land S81 and S80 together, S81 first as it passed first, '
            'then S81 lands, S80 goes back to its member, its blocker naming the test, and main keeps what the test expects.',
            () async {
              await world.units.land(
                coordinator.token,
                ['S81', 'S80'],
                message: 'test: Pin notes/p1 A\nfeat: Read notes',
              );
              await world.units.lands;

              final statuses = [
                for (final name in ['S81', 'S80'])
                  (await world.unitOf(coordinator, name)).status,
              ];
              final findings = await world.lineIn(
                implementer,
                'unit S80 findings',
              );
              final tests = await world.git(repository, [
                'show',
                'main:test/notes_test.dart',
              ]);

              expect(statuses, [UnitStatus.landed, UnitStatus.fixing]);
              expect(
                findings.skip(1),
                containsAllInOrder([
                  startsWith(
                    "blocker: S80 changes tests pinned to decisions, and its "
                    "done's Changes: names no decision that changed their "
                    'rule on main at ',
                  ),
                  'test/notes_test.dart changes "when one is read, then one '
                      'stays unread (notes/p1 A).", pinned to notes/p1',
                ]),
              );
              expect(
                tests,
                allOf(
                  contains('then one stays unread (notes/p1 A).'),
                  contains('expect(sixth - 5, 1);'),
                ),
              );
            },
          );
        },
      );

      group(
        "Given a team whose project app lands on main, its check passing, its main holding test/notes_test.dart with a test pinned to notes/p1 A, and S80 assigned to its server-implementer,",
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUp(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(world.teamYaml).writeAsString(
              "$quietTeam\nprojects:\n  app:\n    branch: main\n    check: 'true'\n",
            );
            final repository = world.repositoryOf(coordinator);
            await Directory('$repository/test').create();
            await File('$repository/test/notes_test.dart').writeAsString(tests);
            await world.git(repository, ['add', 'test/notes_test.dart']);
            await world.git(repository, [
              '-c',
              'user.name=Test',
              '-c',
              'user.email=test@example.com',
              'commit',
              '-q',
              '-m',
              'Notes tests',
            ]);
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Two stay unread'),
            );
            await world.watchWith(implementer, 'unit S80 is yours');
          });

          /// A patch that writes test/notes_test.dart as [text] (mechanics
          /// only).
          Future<String> patchTo(String text) =>
              world.patchWriting(coordinator, {'test/notes_test.dart': text});

          /// Hands S80's round 1 in with [patch] and [note], and has its
          /// reviewer pass it, each resting after (mechanics only).
          Future<void> passed(String patch, String note) async {
            await world.units.done(implementer.token, 'S80', patch, note);
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S80 to review, round 1');
            await world.units.pass(reviewer.token, 'S80');
            await world.endTurn(reviewer);
          }

          test(
            "when S80's done changes what the notes/p1 test expects, its note with no Changes: line, "
            'then the done is refused, naming the test and its decision, and S80 stays in hand.',
            () async {
              final patch = await patchTo(
                tests.replaceFirst('expect(2 - 1, 1);', 'expect(2 - 1, 2);'),
              );

              final failure = await failureOf(
                () => world.units.done(
                  implementer.token,
                  'S80',
                  patch,
                  'done: S80 ready',
                ),
              );
              final unit = await world.unitOf(coordinator, 'S80');

              expect(
                failure,
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  "S80 changes tests pinned to decisions, and its done's "
                      'Changes: names no decision that changed their rule:\n'
                      'test/notes_test.dart changes "when one is read, then '
                      'one stays unread (notes/p1 A).", pinned to notes/p1\n'
                      'name the decision that changed their rule on a line of '
                      'your note, as Changes: <topic>/p<n> <option>',
                ),
              );
              expect(unit.status, UnitStatus.working);
            },
          );

          test(
            "when S80's done drops the notes/p1 test, its note saying Changes: none, "
            'then the done is refused, naming the test it drops.',
            () async {
              final patch = await patchTo(
                tests.replaceFirst(
                  "  test('when one is read, then one stays unread (notes/p1 A).', () {\n"
                      '    expect(2 - 1, 1);\n'
                      '  });\n',
                  '',
                ),
              );

              final failure = await failureOf(
                () => world.units.done(
                  implementer.token,
                  'S80',
                  patch,
                  'Changes: none',
                ),
              );

              expect(
                failure,
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  contains(
                    'test/notes_test.dart drops "when one is read, then one '
                    'stays unread (notes/p1 A).", pinned to notes/p1',
                  ),
                ),
              );
            },
          );

          test(
            "when S80's done changes the notes/p1 test, its note saying Changes: notes/p1 A, by notes/p2 B, its reviewer passes it and you land it, "
            'then S80 lands.',
            () async {
              await passed(
                await patchTo(
                  tests.replaceFirst('expect(2 - 1, 1);', 'expect(2 - 1, 2);'),
                ),
                'done: S80 ready\n- Changes: notes/p1 A, by notes/p2 B',
              );
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Two stay unread');
              await world.units.lands;

              final unit = await world.unitOf(coordinator, 'S80');

              expect(unit.status, UnitStatus.landed);
            },
          );

          test(
            "when S80's done changes the notes/p1 test, its note saying Changes: notes/p2 B alone, the decision that changed its rule, "
            'then it goes to its reviewer.',
            () async {
              final printed = await world.units.done(
                implementer.token,
                'S80',
                await patchTo(
                  tests.replaceFirst('expect(2 - 1, 1);', 'expect(2 - 1, 2);'),
                ),
                'Changes: notes/p2 B',
              );

              expect(printed, startsWith('S80 · to server-reviewer, round 1'));
            },
          );

          test(
            "when S80's done adds a test beside the notes/p1 one, its note with no Changes: line, its reviewer passes it and you land it, "
            'then S80 lands.',
            () async {
              await passed(
                await patchTo(
                  tests.replaceFirst(
                    '  });\n}\n',
                    '  });\n\n'
                        "  test('when both are read, then none stays unread.', () {\n"
                        '    expect(2 - 2, 0);\n'
                        '  });\n'
                        '}\n',
                  ),
                ),
                'done: S80 ready',
              );
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Two stay unread');
              await world.units.lands;

              final unit = await world.unitOf(coordinator, 'S80');

              expect(unit.status, UnitStatus.landed);
            },
          );

          group(
            "and S80's reviewer has its changes to the notes/p1 test, with a done saved before Changes: was checked,",
            () {
              setUp(() async {
                await world.units.done(
                  implementer.token,
                  'S80',
                  await patchTo(
                    tests.replaceFirst(
                      'expect(2 - 1, 1);',
                      'expect(2 - 1, 2);',
                    ),
                  ),
                  'Changes: notes/p1 A, by notes/p2 B',
                );
                await world.endTurn(implementer);
                await world.watchWith(reviewer, 'unit S80 to review, round 1');
                await world.doneNoted(coordinator, 'S80', 'done: S80 ready');
              });

              test(
                'when the reviewer passes S80, '
                'then the pass is refused, naming the test, and S80 stays in review.',
                () async {
                  final failure = await failureOf(
                    () => world.units.pass(reviewer.token, 'S80'),
                  );
                  final unit = await world.unitOf(coordinator, 'S80');

                  expect(
                    failure,
                    isA<AgentException>().having(
                      (error) => error.message,
                      'message',
                      "S80 changes tests pinned to decisions, and its done's "
                          'Changes: names no decision that changed their rule:\n'
                          'test/notes_test.dart changes "when one is read, then '
                          'one stays unread (notes/p1 A).", pinned to notes/p1\n'
                          'give it back for a done that names it: ruddr unit '
                          "findings S80 <<'MD'",
                    ),
                  );
                  expect(unit.status, UnitStatus.review);
                },
              );
            },
          );

          group(
            "and S80 has passed with a change to the notes/p1 test and a done kept before Changes: was checked,",
            () {
              setUp(() async {
                await passed(
                  await patchTo(
                    tests.replaceFirst(
                      'expect(2 - 1, 1);',
                      'expect(2 - 1, 2);',
                    ),
                  ),
                  'Changes: notes/p1 A, by notes/p2 B',
                );
                await world.doneNoted(coordinator, 'S80', 'done: S80 ready');
              });

              test(
                'when you land S80, '
                'then the land is refused, naming the test, and S80 stays passed.',
                () async {
                  final failure = await failureOf(
                    () => world.units.land(coordinator.token, [
                      'S80',
                    ], message: 'feat: Two stay unread'),
                  );
                  final unit = await world.unitOf(coordinator, 'S80');

                  expect(
                    failure,
                    isA<AgentException>().having(
                      (error) => error.message,
                      'message',
                      startsWith(
                        "S80 changes tests pinned to decisions, and its done's "
                        'Changes: names no decision that changed their rule:\n'
                        'test/notes_test.dart changes "when one is read, then '
                        'one stays unread (notes/p1 A).", pinned to notes/p1',
                      ),
                    ),
                  );
                  expect(unit.status, UnitStatus.passed);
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
