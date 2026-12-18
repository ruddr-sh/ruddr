import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/team_reviews.dart' show following, viewOf;
import 'support/unit_world.dart';

/// A unit lands with the tests its reviewer rewrote (S513; the reviewer's
/// role, on a shared-state unit): `ruddr unit pass --tests <file>` passes
/// it with the patch it lands as, each test file as its reviewer's tests
/// patch has it and its own changes besides, over the units it's built
/// over, kept beside its round's patch and printed by its sha256; a tests
/// patch's changes are read against its review worktree as it was made,
/// and merged with what changed under the unit since; one that changes a
/// file that isn't a test, lacks a test file of the unit's patch, doesn't
/// apply on HEAD, changes a file only the units under it change, or
/// doesn't merge is refused, naming the file. The tests it changes pinned
/// to a decision are read as it lands, over those units. A land, split or
/// not, takes that patch, as do the units built over it and their review,
/// whatever round it's at since, and its own review; its member's next
/// round builds on it, and that round's pass makes its own; a pass
/// without one lands the unit's patch as it was handed in.
void main() {
  withServerpod(
    'A pass with its reviewer\'s tests',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, its check passing, and S80 in review, round 1, its patch writing lib/s80.dart and test/s80_test.dart as its member wrote it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUp(() async {
            final team = await _inReview(
              sessionBuilder,
              'S80',
              {
                'lib/s80.dart': 'S80\n',
                'test/s80_test.dart': "S80's test, as its member wrote it\n",
              },
              projects: _landsOnMain,
            );
            (world, coordinator, reviewer) = (
              team.world,
              team.coordinator,
              team.reviewer,
            );
          });

          test(
            'when its reviewer passes it with a tests patch that writes lib/s80.dart too, '
            'then the pass is refused, naming lib/s80.dart, and S80 stays in review.',
            () async {
              final tests = await world.patchWriting(coordinator, {
                'lib/s80.dart': 'S80, as its reviewer wrote it\n',
                'test/s80_test.dart':
                    "S80's test, as its reviewer rewrote it\n",
              });

              final failure = await failureOf(
                () => world.units.pass(reviewer.token, 'S80', tests: tests),
              );
              final unit = await world.unitOf(coordinator, 'S80');

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  '$tests changes lib/s80.dart, which isn\'t a test or a '
                  'test\'s support: a tests patch holds only files under a '
                  'test/ or integration_test/ folder',
                ),
              );
              expect(unit.status, UnitStatus.review);
            },
          );

          test(
            'when its reviewer passes it with a tests patch that writes test/support/s80_world.dart alone, '
            'then the pass is refused, naming test/s80_test.dart, which it lacks, and S80 stays in review.',
            () async {
              final tests = await world.patchWriting(coordinator, {
                'test/support/s80_world.dart': "S80's world\n",
              });

              final failure = await failureOf(
                () => world.units.pass(reviewer.token, 'S80', tests: tests),
              );
              final unit = await world.unitOf(coordinator, 'S80');

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  '$tests lacks test/s80_test.dart, which S80\'s patch '
                  'changes: a tests patch holds every test file\'s changes '
                  'from HEAD, rewritten or not',
                ),
              );
              expect(unit.status, UnitStatus.review);
            },
          );

          test(
            'when its reviewer passes it with a tests patch made over test/s80_test.dart as its member wrote it, not from HEAD, '
            'then the pass is refused as it doesn\'t apply, naming test/s80_test.dart, and S80 stays in review.',
            () async {
              final tests = await world.patchWriting(
                coordinator,
                {
                  'test/s80_test.dart':
                      "S80's test, as its reviewer rewrote it\n",
                },
                over: {
                  'test/s80_test.dart': "S80's test, as its member wrote it\n",
                },
              );

              final failure = await failureOf(
                () => world.units.pass(reviewer.token, 'S80', tests: tests),
              );
              final unit = await world.unitOf(coordinator, 'S80');

              expect(
                failure,
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  allOf(
                    startsWith(
                      '$tests doesn\'t apply as S80\'s review worktree was '
                      'made: ',
                    ),
                    contains('test/s80_test.dart'),
                  ),
                ),
              );
              expect(unit.status, UnitStatus.review);
            },
          );

          test(
            'when the tree its review worktree was laid out as is one git no longer holds, and its reviewer passes it with a tests patch that writes test/s80_test.dart as the reviewer rewrote it, '
            'then it passes, with the patch S80 lands as, S80.r1-passed.patch.',
            () async {
              final folder = '${world.directory}/units/${coordinator.chatId}';
              await File(
                '$folder/S80.r1-review.tree',
              ).writeAsString('${'0' * 40} ${'1' * 40}\n');
              final tests = await world.patchWriting(coordinator, {
                'test/s80_test.dart':
                    "S80's test, as its reviewer rewrote it\n",
              });

              final passed = await world.units.pass(
                reviewer.token,
                'S80',
                tests: tests,
              );

              expect(
                passed,
                'S80 · passed, round 1 · sha256 '
                '${sha256.convert(File('$folder/S80.r1-passed.patch').readAsBytesSync()).toString().substring(0, 12)}',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its check passing, and S80 in review, round 1, its patch writing lib/s80.dart and test/s80_test.dart as its member wrote it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;
          late String repository;

          setUpAll(() async {
            final team = await _inReview(
              sessionBuilder,
              'S80',
              {
                'lib/s80.dart': 'S80\n',
                'test/s80_test.dart': "S80's test, as its member wrote it\n",
              },
              projects: _landsOnMain,
            );
            (world, coordinator, reviewer, repository) = (
              team.world,
              team.coordinator,
              team.reviewer,
              team.repository,
            );
          });

          group(
            'when its reviewer passes it with a tests patch that writes test/s80_test.dart as the reviewer rewrote it, and you land it,',
            () {
              late String tests;
              late String passed;
              late String folder;
              late List<int> composed;
              late List<String> shown;
              late String lib;
              late String rewritten;

              setUpAll(() async {
                tests = await world.patchWriting(coordinator, {
                  'test/s80_test.dart':
                      "S80's test, as its reviewer rewrote it\n",
                });
                passed = await world.units.pass(
                  reviewer.token,
                  'S80',
                  tests: tests,
                );
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80');
                await world.units.lands;
                folder = '${world.directory}/units/${coordinator.chatId}';
                composed = await File(
                  '$folder/S80.r1-passed.patch',
                ).readAsBytes();
                shown = (await world.units.show(
                  coordinator.token,
                  'S80',
                )).split('\n');
                lib = await world.git(repository, [
                  'show',
                  'main:lib/s80.dart',
                ]);
                rewritten = await world.git(repository, [
                  'show',
                  'main:test/s80_test.dart',
                ]);
              });

              test(
                'then the pass prints the sha256 of the patch S80 lands as, S80.r1-passed.patch.',
                () {
                  expect(
                    passed,
                    'S80 · passed, round 1 · sha256 '
                    '${sha256.convert(composed).toString().substring(0, 12)}',
                  );
                },
              );

              test(
                'then unit show names the patch S80 lands as and its sha256.',
                () {
                  expect(
                    shown[1],
                    'patch $folder/S80.r1-passed.patch · sha256 '
                    '${sha256.convert(composed)}',
                  );
                },
              );

              test(
                'then its reviewer\'s tests patch is kept beside its round\'s, as S80.r1-tests.patch.',
                () {
                  expect(
                    world.fileOf(coordinator, 'S80.r1-tests.patch'),
                    File(tests).readAsStringSync(),
                  );
                },
              );

              test(
                'then main holds lib/s80.dart as its member wrote it, and test/s80_test.dart as its reviewer rewrote it.',
                () {
                  expect(
                    (lib, rewritten),
                    (
                      'S80',
                      "S80's test, as its reviewer rewrote it",
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its check passing, and S80 in review, round 1, its patch writing lib/s80.dart and test/s80_test.dart as its member wrote it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;
          late List<int> handedIn;

          setUpAll(() async {
            final team = await _inReview(
              sessionBuilder,
              'S80',
              {
                'lib/s80.dart': 'S80\n',
                'test/s80_test.dart': "S80's test, as its member wrote it\n",
              },
              projects: _landsOnMain,
            );
            (world, coordinator, reviewer) = (
              team.world,
              team.coordinator,
              team.reviewer,
            );
            handedIn = await File(team.patch).readAsBytes();
          });

          group(
            'when its reviewer passes it with no tests patch, and you land it,',
            () {
              late String passed;
              late UnitLand land;
              late List<int> kept;

              setUpAll(() async {
                passed = await world.units.pass(reviewer.token, 'S80');
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80');
                await world.units.lands;
                land = (await world.landsOf(coordinator)).single;
                kept = await File(land.patches.single).readAsBytes();
              });

              test('then the pass prints its round alone, as before.', () {
                expect(passed, 'S80 · passed, round 1');
              });

              test(
                'then its land took S80.r1.patch, as its member handed it in, to the byte.',
                () {
                  expect(
                    [land.phase, land.patches, land.shas, kept],
                    [
                      LandPhase.landed,
                      [
                        '${world.directory}/units/${coordinator.chatId}/'
                            'S80.r1.patch',
                      ],
                      [sha256.convert(handedIn).toString()],
                      handedIn,
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part s83, of test/s83_test.dart, whose check prints that file and passes once it says round 2, '
        'and S82 passed, writing s82.txt, and S83 passed with its reviewer\'s tests patch, its patch writing lib/s83.dart, round 1, and test/s83_test.dart as its member wrote it, the tests patch writing test/s83_test.dart as its reviewer rewrote it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;
          late String repository;
          late String folder;

          setUpAll(() async {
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    parts:
      s83:
        paths: [test/s83_test.dart]
        check: 'cat test/s83_test.dart; grep -q "round 2" test/s83_test.dart'
''');
            repository = world.repositoryOf(coordinator);
            folder = '${world.directory}/units/${coordinator.chatId}';
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S82',
              await world.patchWriting(coordinator, {'s82.txt': 'S82\n'}),
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S83',
              await world.patchWriting(coordinator, {
                'lib/s83.dart': 'S83, round 1\n',
                'test/s83_test.dart':
                    "S83's test, as its member wrote it in round 1\n",
              }),
              tests: await world.patchWriting(coordinator, {
                'test/s83_test.dart':
                    "S83's test, as its reviewer rewrote it in round 1\n",
              }),
            );
          });

          group('when you land the two together,', () {
            late List<String> findings;
            late List<String> next;
            late List<int> composed;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S82',
                'S83',
              ], message: 'feat: Add S82\nfeat: Add S83');
              await world.units.lands;
              findings = await world.lineIn(implementer, 'unit S83 findings');
              next = (await world.units.next(implementer.token)).split('\n');
              composed = await File(
                '$folder/S83.r1-passed.patch',
              ).readAsBytes();
            });

            test(
              'then S83 went back to server-implementer after the split found it, its failing line its test as its reviewer rewrote it.',
              () {
                expect(
                  findings.last,
                  "S83's test, as its reviewer rewrote it in round 1",
                );
              },
            );

            test(
              'then server-implementer\'s next names the patch S83 passed with, to build its next round on.',
              () {
                expect(
                  next.where(
                    (line) => line.startsWith('its patch that passed'),
                  ),
                  [
                    'its patch that passed, with its reviewer\'s tests: '
                        '$folder/S83.r1-passed.patch · sha256 '
                        '${sha256.convert(composed).toString().substring(0, 12)}'
                        ': build your next round on it',
                  ],
                );
              },
            );

            group(
              'and server-implementer hands round 2 in, writing lib/s83.dart, round 2, its reviewer passes it with a tests patch writing test/s83_test.dart as it rewrote it in round 2, and you land it,',
              () {
                late String passed;
                late List<int> composedAgain;
                late String lib;
                late String rewritten;

                setUpAll(() async {
                  // Its land asked its reviewer to remove what it made for
                  // S82: that turn ends before S83's review comes
                  // (mechanics only).
                  await world.watchWith(reviewer, 'S82 landed');
                  await world.endTurn(reviewer);
                  await world.units.done(
                    implementer.token,
                    'S83',
                    await world.patchWriting(coordinator, {
                      'lib/s83.dart': 'S83, round 2\n',
                      'test/s83_test.dart':
                          "S83's test, as its reviewer rewrote it in round 1\n",
                    }),
                    '',
                  );
                  await world.watchWith(
                    reviewer,
                    'unit S83 to review, round 2',
                  );
                  passed = await world.units.pass(
                    reviewer.token,
                    'S83',
                    tests: await world.patchWriting(coordinator, {
                      'test/s83_test.dart':
                          "S83's test, as its reviewer rewrote it in round 2\n",
                    }),
                  );
                  await world.units.land(coordinator.token, [
                    'S83',
                  ], message: 'feat: Add S83');
                  await world.units.lands;
                  composedAgain = await File(
                    '$folder/S83.r2-passed.patch',
                  ).readAsBytes();
                  lib = await world.git(repository, [
                    'show',
                    'main:lib/s83.dart',
                  ]);
                  rewritten = await world.git(repository, [
                    'show',
                    'main:test/s83_test.dart',
                  ]);
                });

                test(
                  'then the pass prints the sha256 of the patch round 2 lands as, S83.r2-passed.patch.',
                  () {
                    expect(
                      passed,
                      'S83 · passed, round 2 · sha256 '
                      '${sha256.convert(composedAgain).toString().substring(0, 12)}',
                    );
                  },
                );

                test(
                  'then main holds lib/s83.dart as round 2 wrote it, and test/s83_test.dart as its reviewer rewrote it in round 2.',
                  () {
                    expect(
                      (lib, rewritten),
                      (
                        'S83, round 2',
                        "S83's test, as its reviewer rewrote it in round 2",
                      ),
                    );
                  },
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, its check passing, its main holding test/notes_test.dart with a test pinned to notes/p1 A, '
        'and S80 in review, round 1, its patch writing lib/s80.dart and adding a second test to test/notes_test.dart, its done with no Changes: line,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUp(() async {
            final team = await _inReview(
              sessionBuilder,
              'S80',
              {
                'lib/s80.dart': 'S80\n',
                'test/notes_test.dart': _withSecond(_pinned),
              },
              projects: _landsOnMain,
              onMain: {'test/notes_test.dart': _pinned},
            );
            (world, coordinator, reviewer) = (
              team.world,
              team.coordinator,
              team.reviewer,
            );
          });

          test(
            'when its reviewer passes it with a tests patch that writes test/notes_test.dart with the second test and what the pinned test expects changed, '
            'then the pass is refused, naming the pinned test, and S80 stays in review.',
            () async {
              final tests = await world.patchWriting(coordinator, {
                'test/notes_test.dart': _expectingMore(_withSecond(_pinned)),
              });

              final failure = await failureOf(
                () => world.units.pass(reviewer.token, 'S80', tests: tests),
              );
              final unit = await world.unitOf(coordinator, 'S80');

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  "S80 changes tests pinned to decisions, and its done's "
                  'Changes: names no decision that changed their rule:\n'
                  'test/notes_test.dart changes "when one is read, then one '
                  'stays unread (notes/p1 A).", pinned to notes/p1\n'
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
        'Given a team whose project app lands on main, its check passing, its main holding test/notes_test.dart with a test pinned to none, '
        'and S80 passed, pinning that test to notes/p1 A, and S81, built over S80, in review, round 1, its patch adding a second test to test/notes_test.dart, its done with no Changes: line,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUp(() async {
            final team = await _team(
              sessionBuilder,
              projects: _landsOnMain,
              onMain: {'test/notes_test.dart': _unpinned},
            );
            (world, coordinator, reviewer) = (
              team.world,
              team.coordinator,
              team.reviewer,
            );
            await world.passedWith(
              coordinator,
              team.implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'test/notes_test.dart': _pinned,
              }),
            );
            await _toReview(
              team,
              'S81',
              await world.patchWriting(
                coordinator,
                {'test/notes_test.dart': _withSecond(_pinned)},
                over: {'test/notes_test.dart': _pinned},
              ),
              over: 'S80',
            );
          });

          test(
            'when its reviewer passes S81 with a tests patch from HEAD that writes test/notes_test.dart as S81\'s review worktree holds it, with what the pinned test expects changed, '
            'then the pass is refused, naming the pinned test as S80 left it, and S81 stays in review.',
            () async {
              final tests = await world.patchWriting(coordinator, {
                'test/notes_test.dart': _expectingMore(_withSecond(_pinned)),
              });

              final failure = await failureOf(
                () => world.units.pass(reviewer.token, 'S81', tests: tests),
              );
              final unit = await world.unitOf(coordinator, 'S81');

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  "S81 changes tests pinned to decisions, and its done's "
                  'Changes: names no decision that changed their rule:\n'
                  'test/notes_test.dart changes "when one is read, then one '
                  'stays unread (notes/p1 A).", pinned to notes/p1\n'
                  'give it back for a done that names it: ruddr unit '
                  "findings S81 <<'MD'",
                ),
              );
              expect(unit.status, UnitStatus.review);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its check passing, its main holding test/legacy_test.dart, '
        'and S80 passed, writing lib/s80.dart and removing test/legacy_test.dart, and S81, built over S80, in review, round 1, its patch writing lib/s81.dart and test/s81_test.dart as its member wrote it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;
          late String repository;

          setUpAll(() async {
            final team = await _team(
              sessionBuilder,
              projects: _landsOnMain,
              onMain: {'test/legacy_test.dart': "The legacy test\n"},
            );
            (world, coordinator, reviewer, repository) = (
              team.world,
              team.coordinator,
              team.reviewer,
              team.repository,
            );
            await world.passedWith(
              coordinator,
              team.implementer,
              reviewer,
              'S80',
              await world.patchWriting(
                coordinator,
                {'lib/s80.dart': 'S80\n'},
                removing: {'test/legacy_test.dart'},
              ),
            );
            await _toReview(
              team,
              'S81',
              await world.patchWriting(coordinator, {
                'lib/s81.dart': 'S81\n',
                'test/s81_test.dart': "S81's test, as its member wrote it\n",
              }),
              over: 'S80',
            );
          });

          group(
            'when its reviewer passes S81 with a tests patch from HEAD as S81\'s review worktree holds its tests, removing test/legacy_test.dart and writing test/s81_test.dart as the reviewer rewrote it, and you land the two together,',
            () {
              late String passed;
              late List<int> composed;
              late String tests;
              late String rewritten;

              setUpAll(() async {
                passed = await world.units.pass(
                  reviewer.token,
                  'S81',
                  tests: await world.patchWriting(
                    coordinator,
                    {
                      'test/s81_test.dart':
                          "S81's test, as its reviewer rewrote it\n",
                    },
                    removing: {'test/legacy_test.dart'},
                  ),
                );
                await world.units.land(coordinator.token, [
                  'S80',
                  'S81',
                ], message: 'feat: Add S80\nfeat: Add S81');
                await world.units.lands;
                composed = await File(
                  '${world.directory}/units/${coordinator.chatId}/'
                  'S81.r1-passed.patch',
                ).readAsBytes();
                tests = await world.git(repository, [
                  'ls-tree',
                  '-r',
                  '--name-only',
                  'main',
                  'test',
                ]);
                rewritten = await world.git(repository, [
                  'show',
                  'main:test/s81_test.dart',
                ]);
              });

              test(
                'then the pass prints the sha256 of the patch S81 lands as, S81.r1-passed.patch.',
                () {
                  expect(
                    passed,
                    'S81 · passed, round 1 · sha256 '
                    '${sha256.convert(composed).toString().substring(0, 12)}',
                  );
                },
              );

              test(
                'then main holds test/s81_test.dart alone of the tests, as its reviewer rewrote it.',
                () {
                  expect(
                    (tests, rewritten),
                    (
                      'test/s81_test.dart',
                      "S81's test, as its reviewer rewrote it",
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its check passing, S80 passed, writing test/s80_test.dart as its member wrote it, '
        'and S81, built over S80, in review, round 1, its patch writing test/s81_test.dart as its member wrote it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUp(() async {
            final team = await _team(sessionBuilder, projects: _landsOnMain);
            (world, coordinator, reviewer) = (
              team.world,
              team.coordinator,
              team.reviewer,
            );
            await world.passedWith(
              coordinator,
              team.implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'test/s80_test.dart': "S80's test, as its member wrote it\n",
              }),
            );
            await _toReview(
              team,
              'S81',
              await world.patchWriting(coordinator, {
                'test/s81_test.dart': "S81's test, as its member wrote it\n",
              }),
              over: 'S80',
            );
          });

          test(
            'when its reviewer passes S81 with a tests patch from HEAD that writes test/s80_test.dart otherwise than S80 does, and test/s81_test.dart, '
            'then the pass is refused, naming test/s80_test.dart and S80, and S81 stays in review.',
            () async {
              final tests = await world.patchWriting(coordinator, {
                'test/s80_test.dart':
                    "S80's test, as S81's reviewer wrote it\n",
                'test/s81_test.dart': "S81's test, as its member wrote it\n",
              });

              final failure = await failureOf(
                () => world.units.pass(reviewer.token, 'S81', tests: tests),
              );
              final unit = await world.unitOf(coordinator, 'S81');

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  '$tests changes test/s80_test.dart, which S81\'s patch '
                  'doesn\'t change and S80 changes: a tests patch rewrites '
                  'its own unit\'s tests, and leaves the files of the units '
                  'under it as its review worktree has them',
                ),
              );
              expect(unit.status, UnitStatus.review);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its check passing, its main holding test/shared_test.dart, its first line twenty lines above its last, and test/s81_test.dart, '
        'and S80 passed, changing that first line, and S82 passed, changing the last, and S81, built over S80, in review, changing test/s81_test.dart, '
        'and S82 landed since S81\'s review worktree was made,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;
          late String repository;

          setUpAll(() async {
            final team = await _team(
              sessionBuilder,
              projects: _landsOnMain,
              onMain: {
                _shared: _sharedWith(),
                'test/s81_test.dart': "S81's test\n",
              },
            );
            final Teammate implementer;
            (world, coordinator, implementer, reviewer, repository) = (
              team.world,
              team.coordinator,
              team.implementer,
              team.reviewer,
              team.repository,
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                _shared: _sharedWith(first: 'S80, as its member wrote it'),
              }),
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S82',
              await world.patchWriting(coordinator, {
                _shared: _sharedWith(last: 'S82, as its member wrote it'),
              }),
            );
            await _toReview(
              team,
              'S81',
              await world.patchWriting(coordinator, {
                'test/s81_test.dart': "S81's test, as its member wrote it\n",
              }),
              over: 'S80',
            );
            await world.units.land(coordinator.token, [
              'S82',
            ], message: 'feat: Add S82');
            await world.units.lands;
          });

          group(
            'when S81\'s reviewer changes test/s81_test.dart alone in its review worktree and passes S81 with that worktree\'s diff from HEAD, '
            'and you land S80 and S81 together,',
            () {
              late String shared;
              late String rewritten;

              setUpAll(() async {
                await world.units.pass(
                  reviewer.token,
                  'S81',
                  tests: await _worktreeTests(
                    world,
                    '$repository/.ruddr/review-s81',
                    'test/s81_test.dart',
                    from: "S81's test, as its member wrote it",
                    to: "S81's test, as its reviewer rewrote it",
                  ),
                );
                await world.units.land(coordinator.token, [
                  'S80',
                  'S81',
                ], message: 'feat: Add S80\nfeat: Add S81');
                await world.units.lands;
                shared = await world.git(repository, [
                  'show',
                  'main:$_shared',
                ]);
                rewritten = await world.git(repository, [
                  'show',
                  'main:test/s81_test.dart',
                ]);
              });

              test(
                'then main holds test/shared_test.dart with S80\'s first line and S82\'s last.',
                () {
                  expect(
                    shared,
                    _sharedWith(
                      first: 'S80, as its member wrote it',
                      last: 'S82, as its member wrote it',
                    ).trimRight(),
                  );
                },
              );

              test(
                'then main holds test/s81_test.dart as S81\'s reviewer rewrote it.',
                () {
                  expect(rewritten, "S81's test, as its reviewer rewrote it");
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its check passing, its main holding test/shared_test.dart, its first line twenty lines above its last, '
        'and S80, changing its first line, and S81, built over S80, changing its last, in review by server-reviewer and server-reviewer-2, '
        'and S80\'s reviewer\'s tests patch changing its first line otherwise,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate baseReviewer;
          late Teammate dependentReviewer;
          late String repository;
          late String baseTests;

          setUp(() async {
            final team = await _team(
              sessionBuilder,
              projects: _landsOnMain,
              onMain: {_shared: _sharedWith()},
            );
            final Teammate implementer;
            (world, coordinator, implementer, baseReviewer, repository) = (
              team.world,
              team.coordinator,
              team.implementer,
              team.reviewer,
              team.repository,
            );
            dependentReviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer-2',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Reviewed'),
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              review: 'server-reviewer-2',
              brief: briefOf('S81', 'Built over'),
              over: 'S80',
            );
            await world.watchWith(implementer, 'unit S80 is yours');
            await world.units.done(
              implementer.token,
              'S80',
              await world.patchWriting(coordinator, {
                _shared: _sharedWith(first: 'S80, as its member wrote it'),
              }),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(implementer, 'unit S81 is yours');
            await world.units.done(
              implementer.token,
              'S81',
              await world.patchWriting(
                coordinator,
                {
                  _shared: _sharedWith(
                    first: 'S80, as its member wrote it',
                    last: 'S81, as its member wrote it',
                  ),
                },
                over: {
                  _shared: _sharedWith(first: 'S80, as its member wrote it'),
                },
              ),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(baseReviewer, 'unit S80 to review, round 1');
            await world.watchWith(
              dependentReviewer,
              'unit S81 to review, round 1',
            );
            baseTests = await world.patchWriting(coordinator, {
              _shared: _sharedWith(first: 'S80, as its reviewer rewrote it'),
            });
          });

          test(
            'when S80 passes with it, and S81\'s reviewer changes the last line in its review worktree and passes S81 with that worktree\'s diff from HEAD, and you land the two together, '
            'then main holds the first line as S80\'s reviewer rewrote it, and the last as S81\'s did.',
            () async {
              await world.units.pass(
                baseReviewer.token,
                'S80',
                tests: baseTests,
              );
              await world.units.pass(
                dependentReviewer.token,
                'S81',
                tests: await _worktreeTests(
                  world,
                  '$repository/.ruddr/review-s81',
                  _shared,
                  from: 'S81, as its member wrote it',
                  to: 'S81, as its reviewer rewrote it',
                ),
              );
              await world.units.land(coordinator.token, [
                'S80',
                'S81',
              ], message: 'feat: Add S80\nfeat: Add S81');
              await world.units.lands;
              final landed = await world.git(repository, [
                'show',
                'main:$_shared',
              ]);

              expect(
                landed,
                _sharedWith(
                  first: 'S80, as its reviewer rewrote it',
                  last: 'S81, as its reviewer rewrote it',
                ).trimRight(),
              );
            },
          );

          test(
            'when S80 passes with it, and S81\'s reviewer changes the first line in its review worktree too and passes S81 with that worktree\'s diff from HEAD, '
            'then the pass is refused, naming test/shared_test.dart, and S81 stays in review.',
            () async {
              await world.units.pass(
                baseReviewer.token,
                'S80',
                tests: baseTests,
              );
              final tests = await _worktreeTests(
                world,
                '$repository/.ruddr/review-s81',
                _shared,
                from: 'S80, as its member wrote it',
                to: 'S80, as S81\'s reviewer rewrote it',
              );

              final failure = await failureOf(
                () => world.units.pass(
                  dependentReviewer.token,
                  'S81',
                  tests: tests,
                ),
              );
              final unit = await world.unitOf(coordinator, 'S81');

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  '$tests changes $_shared, which changed under S81 since '
                  'its review worktree was made over S80, and the two '
                  'don\'t merge: make your changes again over S81 as it '
                  'stands now',
                ),
              );
              expect(unit.status, UnitStatus.review);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its check passing, S80 passed, writing lib/s80.dart, with its reviewer\'s tests patch, which adds test/fixtures/s80.txt, '
        'and S81, built over S80, handed in, its patch changing test/fixtures/s80.txt,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUp(() async {
            final team = await _team(sessionBuilder, projects: _landsOnMain);
            (world, coordinator, implementer) = (
              team.world,
              team.coordinator,
              team.implementer,
            );
            await world.passedWith(
              coordinator,
              implementer,
              team.reviewer,
              'S80',
              await world.patchWriting(coordinator, {'lib/s80.dart': 'S80\n'}),
              tests: await world.patchWriting(coordinator, {
                'test/fixtures/s80.txt': "S80's fixture\n",
              }),
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', 'Built over'),
              over: 'S80',
            );
            await world.watchWith(implementer, 'unit S81 is yours');
            await world.units.done(
              implementer.token,
              'S81',
              await world.patchWriting(
                coordinator,
                {'test/fixtures/s80.txt': "S80's fixture, as S81 needs it\n"},
                over: {'test/fixtures/s80.txt': "S80's fixture\n"},
              ),
              '',
            );
            await world.endTurn(implementer);
          });

          test(
            'when you open their review from its coordinator\'s chat, '
            'then its units are S80 and S81, at their rounds 1, S81 read over the patch S80 lands as.',
            () async {
              final pageId = (await world.decisions.reviews.openForChat(
                coordinator.chatId,
              )).id!;
              final view = viewOf(await following(world, pageId));

              expect(
                [for (final unit in view.units!) (unit.name, unit.round)],
                [('S80', 1), ('S81', 1)],
              );
            },
          );

          test(
            'when you open their review from its coordinator\'s chat, '
            'then S80\'s files are lib/s80.dart and test/fixtures/s80.txt, as it lands.',
            () async {
              final pageId = (await world.decisions.reviews.openForChat(
                coordinator.chatId,
              )).id!;
              final view = viewOf(await following(world, pageId));

              expect(
                [
                  for (final file in view.files)
                    if (file.folder == 'S80') file.path,
                ],
                unorderedEquals([
                  'S80/lib/s80.dart',
                  'S80/test/fixtures/s80.txt',
                ]),
              );
            },
          );

          test(
            'when you give S80 back, its round 2, writing lib/s80.dart alone, is handed in, and you open their review from its coordinator\'s chat, '
            'then its units are S80, at its round 2, and S81, at its round 1, read over the patch S80 passed with.',
            () async {
              await world.units.findings(
                coordinator.token,
                'S80',
                'blocker: lib/s80.dart:1 — Name it.',
              );
              await world.watchWith(implementer, 'unit S80 findings, round 1');
              await world.units.done(
                implementer.token,
                'S80',
                await world.patchWriting(coordinator, {
                  'lib/s80.dart': 'S80, round 2\n',
                }),
                '',
              );
              await world.endTurn(implementer);
              final pageId = (await world.decisions.reviews.openForChat(
                coordinator.chatId,
              )).id!;
              final view = viewOf(await following(world, pageId));

              expect(
                [for (final unit in view.units!) (unit.name, unit.round)],
                [('S80', 2), ('S81', 1)],
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its check passing, S80 in review, round 1, its patch writing lib/s80.dart, '
        'and its team review opened from its coordinator\'s chat and followed by a device,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;
          late List<ReviewEvent> events;

          setUp(() async {
            final team = await _inReview(sessionBuilder, 'S80', {
              'lib/s80.dart': 'S80\n',
            }, projects: _landsOnMain);
            (world, coordinator, reviewer) = (
              team.world,
              team.coordinator,
              team.reviewer,
            );
            final pageId = (await world.decisions.reviews.openForChat(
              coordinator.chatId,
            )).id!;
            events = await following(world, pageId);
          });

          test(
            'when its reviewer passes it with a tests patch that adds test/fixtures/s80.txt, '
            'then the device is told S80\'s files, lib/s80.dart and test/fixtures/s80.txt, as it lands.',
            () async {
              await world.units.pass(
                reviewer.token,
                'S80',
                tests: await world.patchWriting(coordinator, {
                  'test/fixtures/s80.txt': "S80's fixture\n",
                }),
              );
              await until(
                () => viewOf(
                  events,
                ).files.any((file) => file.path == 'S80/test/fixtures/s80.txt'),
                what: 'S80 read again as it lands',
              );

              expect(
                [
                  for (final file in viewOf(events).files)
                    if (file.folder == 'S80') file.path,
                ],
                unorderedEquals([
                  'S80/lib/s80.dart',
                  'S80/test/fixtures/s80.txt',
                ]),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The team's projects when its project app lands on main, its check
/// passing.
const _landsOnMain = """
projects:
  app:
    branch: main
    check: 'true'
""";

/// A test file that two units change, apart.
const _shared = 'test/shared_test.dart';

/// [_shared]'s text: its [first] line, twenty lines of its own, then its
/// [last].
String _sharedWith({String first = 'first line', String last = 'last line'}) =>
    [
      first,
      for (var line = 1; line <= 20; line++) 'line $line',
      last,
      '',
    ].join('\n');

/// The tests patch a reviewer records in its review worktree [tree] (the
/// reviewer's role): [path] with its line [from] changed [to], then the
/// worktree's diff from HEAD of its tests, every file under `test/`,
/// written to a file of its own; returns its path (mechanics only).
Future<String> _worktreeTests(
  UnitWorld world,
  String tree,
  String path, {
  required String from,
  required String to,
}) async {
  final file = File('$tree/$path');
  await file.writeAsString(
    (await file.readAsString()).replaceFirst(from, to),
  );
  final diff = await world.git(tree, ['diff', 'HEAD', '--', 'test']);
  final folder = await Directory.systemTemp.createTemp('s513-tests.');
  addTearDown(() => folder.delete(recursive: true));
  final tests = '${folder.path}/tests.patch';
  await File(tests).writeAsString('$diff\n');
  return tests;
}

/// test/notes_test.dart's test pinned to none, what it expects six lines
/// under its description, so a change of either merges with one of the
/// other.
const _unpinned = '''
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

/// [_unpinned] with its test pinned to notes/p1 A.
final _pinned = _unpinned.replaceFirst(
  'then one stays unread.',
  'then one stays unread (notes/p1 A).',
);

/// [tests], test/notes_test.dart, with a second test after its first,
/// pinned to none.
String _withSecond(String tests) => tests.replaceFirst(
  '  });\n}\n',
  "  });\n\n  test('when two are read, then none stays unread.', () {\n"
      '    expect(2 - 2, 0);\n'
      '  });\n}\n',
);

/// [tests], test/notes_test.dart, its first test expecting more than one.
String _expectingMore(String tests) => tests.replaceFirst(
  'expect(sixth - 5, 1);',
  'expect(sixth - 5, greaterThan(0));',
);

/// A team of [quietTeam] with [projects], its main holding [onMain]
/// committed, with its server-implementer and its server-reviewer
/// (mechanics only).
Future<
  ({
    UnitWorld world,
    Teammate coordinator,
    Teammate implementer,
    Teammate reviewer,
    String repository,
  })
>
_team(
  TestSessionBuilder sessionBuilder, {
  required String projects,
  Map<String, String> onMain = const {},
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
  await File(world.teamYaml).writeAsString('$quietTeam\n$projects');
  if (onMain.isNotEmpty) await world.commitWriting(coordinator, onMain);
  return (
    world: world,
    coordinator: coordinator,
    implementer: implementer,
    reviewer: reviewer,
    repository: world.repositoryOf(coordinator),
  );
}

/// Adds unit [name] to [team], built over [over] when given, and hands its
/// round 1 in with [patch], until its reviewer has it to review
/// (mechanics only).
Future<void> _toReview(
  ({
    UnitWorld world,
    Teammate coordinator,
    Teammate implementer,
    Teammate reviewer,
    String repository,
  })
  team,
  String name,
  String patch, {
  String? over,
}) async {
  final (:world, :coordinator, :implementer, :reviewer, repository: _) = team;
  await world.units.add(
    coordinator.token,
    member: 'server-implementer',
    brief: briefOf(name, 'Reviewed'),
    over: over,
  );
  await world.watchWith(implementer, 'unit $name is yours');
  await world.units.done(implementer.token, name, patch, '');
  await world.endTurn(implementer);
  await world.watchWith(reviewer, 'unit $name to review, round 1');
}

/// A team of [quietTeam] with [projects], its main holding [onMain]
/// committed, its server-implementer and its server-reviewer, and unit
/// [name] in review, round 1, its patch, handed in, writing [files] from
/// HEAD (mechanics only).
Future<
  ({
    UnitWorld world,
    Teammate coordinator,
    Teammate reviewer,
    String repository,
    String patch,
  })
>
_inReview(
  TestSessionBuilder sessionBuilder,
  String name,
  Map<String, String> files, {
  required String projects,
  Map<String, String> onMain = const {},
}) async {
  final team = await _team(
    sessionBuilder,
    projects: projects,
    onMain: onMain,
  );
  final patch = await team.world.patchWriting(team.coordinator, files);
  await _toReview(team, name, patch);
  return (
    world: team.world,
    coordinator: team.coordinator,
    reviewer: team.reviewer,
    repository: team.repository,
    patch: patch,
  );
}
