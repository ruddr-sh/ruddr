import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/folder_work.dart';
import 'package:ruddr_server/src/units/units.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/half_made_git.dart';
import 'support/team_places.dart';
import 'support/team_reviews.dart' show following, handIn, viewOf;
import 'support/unit_world.dart';

/// A failure of git's own is never a unit's (S703): a review whose worktree
/// git can't make, or whose team's worktree isn't on its branch, stays in
/// review, its coordinator woken once while it's for the same reason, and
/// is made as soon as it can be; a hand-in, a pass and a land say git's
/// words and leave the unit as it was. And no unit goes back because its
/// review's worktree met another half made.
void main() {
  withServerpod(
    'Git failing for a reason of its own',
    (sessionBuilder, _) {
      group(
        'Given S79 handed in, its server-reviewer at work, and a git that then says "fatal: no space left" to each worktree it\'s asked to make,',
        () {
          late HeldTimers timers;
          late HalfMadeGit git;
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUp(() async {
            timers = HeldTimers();
            git = await HalfMadeGit.make();
            (:world, :coordinator, :implementer, :reviewer) = await _teamOf(
              sessionBuilder,
              git: git,
              timers: timers,
            );
            await world.status(reviewer, 'working');
            await _handedIn(world, coordinator, implementer, 'S79');
            git.fail(
              'worktree add',
              words: 'fatal: no space left',
              always: true,
            );
          });

          group('when the reviewer comes to rest,', () {
            late List<String> wakes;

            setUp(() async {
              await world.status(reviewer, 'idle');
              await until(
                () async =>
                    (await world.wakesButRestsOf(coordinator)).isNotEmpty,
                what: 'the coordinator\'s wake',
              );
              wakes = await world.wakesButRestsOf(coordinator);
            });

            test('then the coordinator is woken with git\'s words.', () {
              expect(wakes, [
                'unit S79\'s review can\'t be made: fatal: no space left · '
                    'it stays in review, tried again each minute',
              ]);
            });

            test('then S79 is in review still, back with no one.', () async {
              final unit = await world.unitOf(coordinator, 'S79');

              expect((unit.status, unit.handedAt), (UnitStatus.review, null));
              expect(
                [
                  for (final (kind, _) in await world.stepsOf(
                    coordinator,
                    'S79',
                  ))
                    kind,
                ],
                [UnitStepKind.added, UnitStepKind.started, UnitStepKind.done],
              );
            });
          });

          group(
            'when the reviewer rests, a minute passes with git as it was, then another with git mended,',
            () {
              late List<String> line;

              setUp(() async {
                await world.status(reviewer, 'idle');
                await _triedAgainBy(timers);
                timers.fireFor(Units.reviewAgainEvery);
                await _triedAgainBy(timers);
                git.mend();
                timers.fireFor(Units.reviewAgainEvery);
                line = await world.watchWith(reviewer, 'unit S79 to review');
              });

              test('then the reviewer is handed S79.', () {
                expect(
                  line.first,
                  startsWith('unit S79 to review, round 1, from '),
                );
              });

              test('then the coordinator was woken once.', () async {
                expect(await world.wakesButRestsOf(coordinator), hasLength(1));
              });
            },
          );

          test(
            'when the reviewer rests, S79 is held while its review is tried again a minute later, and released once that failed, git mended, '
            'then the reviewer is handed S79.',
            () async {
              final repository = world.repositoryOf(coordinator);
              await world.status(reviewer, 'idle');
              await _triedAgainBy(timers);
              git.holdFailing();
              timers.fireFor(Units.reviewAgainEvery);
              await until(() => git.holdsOne, what: 'git asked again');
              await world.units.hold(coordinator.token, ['S79']);
              git.letFail();
              await until(
                () => !FolderWork.server.busyIn(repository),
                what: 'that try ended',
              );
              git.mend();
              await world.units.release(coordinator.token, ['S79']);

              final line = await _toReview(world, reviewer, nth: 1);
              expect(line, startsWith('unit S79 to review, round 1'));
            },
          );

          group(
            'when the reviewer rests, and a minute later git says "fatal: read-only file system" instead,',
            () {
              late List<String> wakes;

              setUp(() async {
                await world.status(reviewer, 'idle');
                await _triedAgainBy(timers);
                git.fail(
                  'worktree add',
                  words: 'fatal: read-only file system',
                  always: true,
                );
                timers.fireFor(Units.reviewAgainEvery);
                await _triedAgainBy(timers);
                await until(
                  () async =>
                      (await world.wakesButRestsOf(coordinator)).length == 2,
                  what: 'the coordinator\'s second wake',
                );
                wakes = await world.wakesButRestsOf(coordinator);
              });

              test('then the coordinator is woken with that too.', () {
                expect(
                  wakes.last,
                  'unit S79\'s review can\'t be made: fatal: read-only file '
                  'system · it stays in review, tried again each minute',
                );
              });
            },
          );
        },
      );

      group(
        'Given S79, S80 and S81 handed in, their server-reviewer at work, and a git that can\'t make S79\'s review worktree alone,',
        () {
          late HeldTimers timers;
          late HalfMadeGit git;
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUp(() async {
            timers = HeldTimers();
            git = await HalfMadeGit.make();
            final team = await _teamOf(
              sessionBuilder,
              git: git,
              timers: timers,
            );
            (:world, :coordinator, implementer: _, :reviewer) = team;
            await world.status(reviewer, 'working');
            for (final unit in ['S79', 'S80', 'S81']) {
              await _handedIn(world, coordinator, team.implementer, unit);
            }
            git.fail('review-s79', words: 'fatal: no space left', always: true);
          });

          group(
            'when the reviewer comes to rest, git makes S79\'s a minute later as S80 is read, and S80 is passed,',
            () {
              late String first;
              late String next;

              setUp(() async {
                await world.status(reviewer, 'idle');
                first = await _toReview(world, reviewer, nth: 1);
                await _triedAgainBy(timers);
                git.mend();
                timers.fireFor(Units.reviewAgainEvery);
                await until(
                  () => File(
                    world.units.files.reviewTreeOf(
                      coordinator.chatId,
                      'S79',
                      1,
                    ),
                  ).existsSync(),
                  what: 'S79\'s review made',
                );
                await world.units.pass(reviewer.token, 'S80');
                await world.endTurn(reviewer);
                next = await _toReview(world, reviewer, nth: 2);
              });

              test('then S80 was handed first.', () {
                expect(first, startsWith('unit S80 to review, round 1'));
              });

              test('then S79 is handed next, before S81.', () async {
                expect(next, startsWith('unit S79 to review, round 1'));
                expect(
                  (await world.unitOf(coordinator, 'S81')).handedAt,
                  isNull,
                );
              });

              test('then the coordinator was woken once of it.', () async {
                expect(
                  [
                    for (final line in await world.wakesButRestsOf(coordinator))
                      if (line.contains('can\'t be made')) line,
                  ],
                  [
                    'unit S79\'s review can\'t be made: fatal: no space left · '
                        'it stays in review, tried again each minute',
                  ],
                );
              });
            },
          );

          test(
            'when the reviewer asks for its next, '
            'then it\'s S80.',
            () async {
              expect(
                await world.units.next(reviewer.token),
                startsWith('unit S80 '),
              );
            },
          );

          test(
            'when git can make none of them as the reviewer comes to rest, '
            'then the coordinator is woken once for the three.',
            () async {
              git.fail(
                'worktree add',
                words: 'fatal: no space left',
                always: true,
              );
              await world.status(reviewer, 'idle');
              await until(
                () =>
                    timers.running
                        .where((wait) => wait == Units.reviewAgainEvery)
                        .length ==
                    3,
                what: 'each of the three waiting its minute',
              );
              final wakes = await world.wakesButRestsOf(coordinator);

              expect(
                [
                  for (final line in wakes)
                    if (line.contains('can\'t be made')) line,
                ],
                hasLength(1),
              );
            },
          );
        },
      );

      group(
        'Given S79 handed in, its server-reviewer at work, its patch adding the file guide, and a commit on HEAD since then with a folder guide,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUp(() async {
            (:world, :coordinator, :implementer, :reviewer) = await _teamOf(
              sessionBuilder,
            );
            await world.status(reviewer, 'working');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Write a guide'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await handIn(
              world,
              implementer,
              'S79',
              await world.patchWriting(coordinator, {'guide': 'Read me.\n'}),
            );
            final repository = world.repositoryOf(coordinator);
            await Directory('$repository/guide').create();
            await File('$repository/guide/one.txt').writeAsString('One.\n');
            await world.git(repository, ['add', 'guide']);
            await world.git(repository, ['commit', '-q', '-m', 'A folder']);
          });

          test(
            'when the reviewer comes to rest, '
            'then S79 goes back to its member, as its patch doesn\'t apply.',
            () async {
              await world.status(reviewer, 'idle');
              final line = await world.watchWith(
                implementer,
                'unit S79: its patch doesn\'t apply on',
              );
              final unit = await world.unitOf(coordinator, 'S79');

              expect(line.join('\n'), contains('\'guide\''));
              expect(unit.status, UnitStatus.fixing);
            },
          );
        },
      );

      group(
        'Given Payments\'s team landing on cloud in the worktree app-cloud, S134 handed in there, its server-reviewer at work, and app-cloud then checked out on sled,',
        () {
          late HeldTimers timers;
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;
          late String cloud;

          setUp(() async {
            timers = HeldTimers();
            final team = await _teamOf(sessionBuilder, timers: timers);
            (:world, :coordinator, implementer: _, :reviewer) = team;
            await world.chats.agents.rename(coordinator.chatId, 'Payments');
            cloud = await worktreeWith(
              world,
              world.repositoryOf(coordinator),
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    teams:
      Payments: { branch: cloud, worktree: app-cloud }
''');
            await world.status(reviewer, 'working');
            await _handedIn(
              world,
              coordinator,
              team.implementer,
              'S134',
              worktree: cloud,
            );
            await world.git(cloud, ['checkout', '-q', '-b', 'sled']);
          });

          group(
            'when the reviewer comes to rest, then app-cloud is back on cloud as a minute passes,',
            () {
              late List<String> wakes;
              late List<String> line;

              setUp(() async {
                await world.status(reviewer, 'idle');
                await _triedAgainBy(timers);
                await world.git(cloud, ['checkout', '-q', 'cloud']);
                timers.fireFor(Units.reviewAgainEvery);
                line = await world.watchWith(reviewer, 'unit S134 to review');
                wakes = await world.wakesButRestsOf(coordinator);
              });

              test(
                'then the coordinator was woken once, with where cloud isn\'t.',
                () {
                  expect(wakes, [
                    'unit S134\'s review can\'t be made: team Payments\'s '
                        'worktree app-cloud isn\'t on its branch cloud, '
                        'which no worktree has checked out · it stays in '
                        'review, tried again each minute',
                  ]);
                },
              );

              test('then the reviewer is handed S134.', () {
                expect(
                  line.first,
                  startsWith('unit S134 to review, round 1, from '),
                );
              });
            },
          );
        },
      );

      group(
        'Given S79 in its server-implementer\'s hand, and a git that says "fatal: no space left" to each patch it\'s asked to try,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUp(() async {
            final git = await HalfMadeGit.make();
            (:world, :coordinator, :implementer, reviewer: _) = await _teamOf(
              sessionBuilder,
              git: git,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            git.fail(
              'apply --cached',
              words: 'fatal: no space left',
              always: true,
            );
          });

          test(
            'when S79 is handed in, '
            'then it isn\'t, for git\'s words, never for its patch, and it\'s in hand still.',
            () async {
              final patch = await world.patchAdding(coordinator, 'from S79');

              final failure = await failureOf(
                () => world.units.done(implementer.token, 'S79', patch, ''),
              );
              final unit = await world.unitOf(coordinator, 'S79');

              expect(
                failure,
                agentError(
                  AgentErrorKind.failed,
                  'S79 wasn\'t handed in, as git failed for a reason of its '
                  'own: fatal: no space left\ntry again once it\'s mended',
                ),
              );
              expect(unit.status, UnitStatus.working);
            },
          );
        },
      );

      group(
        'Given S79 in review, its patch writing test/s79_test.dart, and a git that says "fatal: no space left" to each patch it\'s asked to try,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUp(() async {
            final git = await HalfMadeGit.make();
            final team = await _teamOf(sessionBuilder, git: git);
            (:world, :coordinator, implementer: _, :reviewer) = team;
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(team.implementer, 'unit S79 is yours');
            await handIn(
              world,
              team.implementer,
              'S79',
              await world.patchWriting(coordinator, {
                'test/s79_test.dart': 'its member\'s\n',
              }),
            );
            await world.watchWith(reviewer, 'unit S79 to review');
            git.fail(
              'apply --cached',
              words: 'fatal: no space left',
              always: true,
            );
          });

          test(
            'when its reviewer passes it with a tests patch, '
            'then it isn\'t passed, for git\'s words, and stays in review.',
            () async {
              final tests = await world.patchWriting(coordinator, {
                'test/s79_test.dart': 'its reviewer\'s\n',
              });

              final failure = await failureOf(
                () => world.units.pass(reviewer.token, 'S79', tests: tests),
              );
              final unit = await world.unitOf(coordinator, 'S79');

              expect(
                failure,
                agentError(
                  AgentErrorKind.failed,
                  'S79 wasn\'t passed, as git failed for a reason of its '
                  'own: fatal: no space left\ntry again once it\'s mended',
                ),
              );
              expect(unit.status, UnitStatus.review);
            },
          );
        },
      );

      group(
        'Given S79 passed, its project landing on main, and a git that says "fatal: no space left" to each worktree it\'s asked to make,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            final git = await HalfMadeGit.make();
            final team = await _teamOf(sessionBuilder, git: git);
            (:world, :coordinator, implementer: _, reviewer: _) = team;
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: 'true'
''');
            await world.inReview(
              coordinator,
              team.implementer,
              team.reviewer,
              'S79',
              round: 1,
            );
            await world.units.pass(team.reviewer.token, 'S79');
            git.fail(
              'worktree add',
              words: 'fatal: no space left',
              always: true,
            );
          });

          group('when it\'s landed,', () {
            late UnitLand land;
            late TeamUnit unit;
            late List<String> wakes;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S79',
              ], message: 'feat: Add S79\'s line');
              await world.units.lands;
              land = (await world.landsOf(coordinator)).single;
              unit = await world.unitOf(coordinator, 'S79');
              wakes = await world.wakesButRestsOf(coordinator);
            });

            test('then the land ends with git\'s words.', () {
              expect(
                land.words,
                'not landed: its worktree can\'t be made: fatal: no space '
                'left',
              );
            });

            test('then the coordinator is woken with them.', () {
              expect(
                wakes.last,
                contains(
                  'not landed: its worktree can\'t be made: fatal: no space '
                  'left',
                ),
              );
            });

            test('then S79 is passed still.', () {
              expect(unit.status, UnitStatus.passed);
            });
          });
        },
      );

      group(
        'Given a team\'s review followed on a device, and a git that keeps each worktree it adds half made for a moment, for the reviews, the lands and the decisions alike,',
        () {
          late HalfMadeGit git;
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;
          late List<ReviewEvent> events;

          setUpAll(() async {
            git = await HalfMadeGit.make();
            (:world, :coordinator, :implementer, :reviewer) = await _teamOf(
              sessionBuilder,
              git: git,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Write a'),
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Write b'),
            );
            events = await following(
              world,
              (await world.decisions.reviews.openForChat(
                coordinator.chatId,
              )).id!,
            );
          });

          group('when S79 and S80 are handed in, and S79 given findings,', () {
            late List<List<String>> toImplementer;

            setUpAll(() async {
              await world.watchWith(implementer, 'unit S79 is yours');
              await handIn(
                world,
                implementer,
                'S79',
                await world.patchWriting(coordinator, {'a.txt': 'a\n'}),
              );
              await world.watchWith(implementer, 'unit S80 is yours');
              await handIn(
                world,
                implementer,
                'S80',
                await world.patchWriting(coordinator, {'b.txt': 'b\n'}),
              );
              await world.watchWith(reviewer, 'unit S79 to review, round 1');
              await until(
                () => viewOf(events).files.length == 2,
                what: 'both units\' files shown',
              );
              await world.units.findings(
                reviewer.token,
                'S79',
                'fix: a.txt:1 — name it.',
              );
              await world.endTurn(reviewer);
              toImplementer = [
                await world.watchWith(implementer, 'unit S79 findings'),
              ];
              await world.watchWith(reviewer, 'unit S80 to review, round 1');
            });

            test('then the device shows both units\' files.', () {
              expect(
                [for (final file in viewOf(events).files) file.path],
                ['S79/a.txt', 'S80/b.txt'],
              );
            });

            test('then no patch went back as not applying.', () {
              expect(
                toImplementer.single.first,
                startsWith('unit S79 findings, round 1, from server-reviewer'),
              );
            });

            test('then git never died on a worktree half made.', () {
              expect(git.died, isEmpty);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A team of its own, its coordinator, its server-implementer and its
/// server-reviewer resting, whose reviews', lands' and decisions' git is
/// [git], and whose units' timers are [timers], held, when given.
Future<
  ({
    UnitWorld world,
    Teammate coordinator,
    Teammate implementer,
    Teammate reviewer,
  })
>
_teamOf(
  TestSessionBuilder sessionBuilder, {
  HalfMadeGit? git,
  HeldTimers? timers,
}) async {
  final path = git?.path ?? 'git';
  final world = await UnitWorld.start(
    sessionBuilder,
    team: quietTeam,
    git: path,
    landGit: path,
    reviewGit: path,
    timers: timers,
  );
  final coordinator = await world.coordinator();
  return (
    world: world,
    coordinator: coordinator,
    implementer: await world.member(
      coordinator,
      'implementer',
      name: 'server-implementer',
    ),
    reviewer: await world.member(
      coordinator,
      'reviewer',
      name: 'server-reviewer',
    ),
  );
}

/// Adds [unit] for [implementer], which hands it in with a patch adding a
/// line to notes.txt, as [worktree] has it when given.
Future<void> _handedIn(
  UnitWorld world,
  Teammate coordinator,
  Teammate implementer,
  String unit, {
  String? worktree,
}) async {
  await world.units.add(
    coordinator.token,
    member: 'server-implementer',
    brief: briefOf(unit, 'The first'),
  );
  await world.watchWith(implementer, 'unit $unit is yours');
  await handIn(
    world,
    implementer,
    unit,
    await world.patchAdding(coordinator, 'from $unit', worktree: worktree),
  );
}

/// The line that hands [reviewer] the [nth] unit it's handed to review, once
/// it came.
Future<String> _toReview(
  UnitWorld world,
  Teammate reviewer, {
  required int nth,
}) async {
  List<String> lines() => [
    for (final watch in world.watchesOf(reviewer))
      for (final line in watch)
        if (line.contains(' to review, round ')) line,
  ];
  await until(
    () => lines().length >= nth,
    what: 'the reviewer\'s unit $nth to review',
  );
  return lines()[nth - 1];
}

/// Done once a review that couldn't be made waits its minute, on [timers].
Future<void> _triedAgainBy(HeldTimers timers) => until(
  () => timers.running.contains(Units.reviewAgainEvery),
  what: 'the review\'s next try, a minute on',
);
