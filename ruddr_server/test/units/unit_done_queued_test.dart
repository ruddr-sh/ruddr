import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../roles/support/held_role_read.dart';
import '../team/support/team_support.dart';
import 'support/team_reviews.dart';
import 'support/unit_world.dart';

/// A member hands in whichever of its units is finished, not only the one in
/// its hand (S688): one still queued is started and handed in, in one step,
/// and the one in hand stays there. What keeps a unit from starting keeps it
/// from going in: a hold, or the land it starts after. One built over a unit
/// still in review goes in, over that one's last patch.
void main() {
  withServerpod(
    'A done on a queued unit',
    (sessionBuilder, _) {
      group(
        'Given S79 worked on by the server-implementer, and S80 queued after it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'The second'),
            );
          });

          group('when the implementer hands S80 in,', () {
            late String patch;
            late String printed;
            late List<String> queue;
            late List<String> line;
            late TeamUnit unit;
            late List<String> steps;

            setUpAll(() async {
              patch = await world.patchAdding(coordinator, 'from S80');
              printed = await world.units.done(
                implementer.token,
                'S80',
                patch,
                '',
              );
              queue = await world.queueOf(coordinator, 'server-implementer');
              line = await world.watchWith(reviewer, 'unit S80');
              unit = await world.unitOf(coordinator, 'S80');
              steps = stepsIn(await world.units.show(coordinator.token, 'S80'));
            });

            test(
              'then it goes to its reviewer in round 1, and prints to go on with S79 (S688).',
              () {
                expect(
                  printed,
                  'S80 · to server-reviewer, round 1 · sha256 '
                  '${shortShaOf(patch)} · go on with S79 · ruddr unit next',
                );
              },
            );

            test('then S79 stays in the implementer\'s hand (S688).', () {
              expect(queue, ['S79']);
            });

            test('then its reviewer is handed S80 to review (S688).', () {
              expect(line, [
                'unit S80 to review, round 1, from server-implementer · ruddr '
                    'unit next',
              ]);
            });

            test('then S80 started as it was handed in (S688).', () {
              expect(unit.startedAt, isNotNull);
              expect(unit.startedAt, unit.doneAt);
            });

            test(
              'then its steps are its add, its start by the implementer and its done, of round 1 (S688).',
              () {
                expect(steps, [
                  'added by coordinator',
                  'started by server-implementer',
                  'done by server-implementer, round 1',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given S79 worked on by the server-implementer, and S80, queued after it, handed in first,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUp(() async {
            (:world, :coordinator, :implementer, reviewer: _) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'The second'),
            );
            await world.units.done(
              implementer.token,
              'S80',
              await world.patchAdding(coordinator, 'from S80'),
              '',
            );
          });

          test(
            'when the implementer hands S79 in, then it goes to its reviewer in round 1, and prints that nothing waits (S688).',
            () async {
              final patch = await world.patchAdding(coordinator, 'from S79');

              final printed = await world.units.done(
                implementer.token,
                'S79',
                patch,
                '',
              );

              expect(
                printed,
                'S79 · to server-reviewer, round 1 · sha256 '
                '${shortShaOf(patch)} · nothing for you: your queue is empty',
              );
            },
          );
        },
      );

      group(
        'Given S79 worked on by the server-implementer, S80 queued after it, and then a restart,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUp(() async {
            (:world, :coordinator, :implementer, reviewer: _) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'The second'),
            );
            await world.restart();
          });

          test(
            'when the implementer hands S80 in and then S79, then each goes to its reviewer in round 1, S79 the one to go on with in between (S688).',
            () async {
              final second = await world.patchAdding(coordinator, 'from S80');
              final first = await world.patchAdding(coordinator, 'from S79');

              final printed = [
                await world.units.done(implementer.token, 'S80', second, ''),
                await world.units.done(implementer.token, 'S79', first, ''),
              ];

              expect(printed, [
                'S80 · to server-reviewer, round 1 · sha256 '
                    '${shortShaOf(second)} · go on with S79 · ruddr unit next',
                'S79 · to server-reviewer, round 1 · sha256 '
                    '${shortShaOf(first)} · nothing for you: your queue is '
                    'empty',
              ]);
            },
          );
        },
      );

      group(
        'Given S79 worked on by the server-implementer, and S80, queued after it, held,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            (:world, :coordinator, :implementer, reviewer: _) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'The second'),
            );
            await world.units.hold(coordinator.token, ['S80']);
          });

          group('when the implementer hands S80 in,', () {
            late Object? failure;
            late TeamUnit unit;

            setUpAll(() async {
              failure = await failureOf(
                () async => world.units.done(
                  implementer.token,
                  'S80',
                  await world.patchAdding(coordinator, 'from S80'),
                  '',
                ),
              );
              unit = await world.unitOf(coordinator, 'S80');
            });

            test('then it is refused until its release (S688).', () {
              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'S80 is held: hand it in once it\'s released',
                ),
              );
            });

            test('then S80 stays held, not started (S688).', () {
              expect(
                [unit.status, unit.startedAt, unit.round],
                [UnitStatus.held, null, 0],
              );
            });
          });
        },
      );

      group(
        'Given S79 worked on by the server-implementer, and S80, queued after it, held until S79 lands,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUp(() async {
            (:world, :coordinator, :implementer, reviewer: _) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'The second'),
            );
            await world.units.hold(
              coordinator.token,
              ['S80'],
              untilLand: 'S79',
            );
          });

          test(
            'when the implementer hands S80 in, then it is refused until S79 lands (S688).',
            () async {
              final failure = await failureOf(
                () async => world.units.done(
                  implementer.token,
                  'S80',
                  await world.patchAdding(coordinator, 'from S80'),
                  '',
                ),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'S80 is held until S79 lands: hand it in then',
                ),
              );
            },
          );
        },
      );

      group(
        'Given S79 worked on by the server-implementer, and S80 queued to start after S79\'s land,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUp(() async {
            (:world, :coordinator, :implementer, reviewer: _) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'The second'),
              afterLand: 'S79',
            );
          });

          test(
            'when the implementer hands S80 in, then it is refused until after that land (S688).',
            () async {
              final failure = await failureOf(
                () async => world.units.done(
                  implementer.token,
                  'S80',
                  await world.patchAdding(coordinator, 'from S80'),
                  '',
                ),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'S80 is queued, after S79\'s land: hand it in after it',
                ),
              );
            },
          );
        },
      );

      group(
        'Given S79, whose patch adds "S79 round 1", back in the server-implementer\'s hand with its findings, and S80, built over it, queued,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S79',
              round: 1,
            );
            await world.units.findings(
              reviewer.token,
              'S79',
              'fix: notes.txt:2 — name its round.',
            );
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S79 findings');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Over S79'),
              over: 'S79',
            );
          });

          group(
            'when the implementer hands S80 in with a patch made over S79\'s,',
            () {
              late String patch;
              late String printed;
              late String? reviewed;

              setUpAll(() async {
                patch = await world.patchAdding(
                  coordinator,
                  'from S80',
                  over: ['S79 round 1'],
                );
                printed = await world.units.done(
                  implementer.token,
                  'S80',
                  patch,
                  '',
                );
                await world.watchWith(reviewer, 'unit S80 to review, round 1');
                reviewed = world.fileIn(
                  coordinator,
                  '.ruddr/review-s80/notes.txt',
                );
              });

              test(
                'then it goes to its reviewer in round 1, and prints to go on with S79 (S688).',
                () {
                  expect(
                    printed,
                    'S80 · to server-reviewer, round 1 · sha256 '
                    '${shortShaOf(patch)} · go on with S79 · ruddr unit next',
                  );
                },
              );

              test('then its review holds both patches (S688).', () {
                expect(reviewed, 'first\nS79 round 1\nfrom S80\n');
              });
            },
          );
        },
      );

      group(
        'Given S80 queued for the server-implementer, which works on S79, and a light-implementer beside it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate other;

          setUp(() async {
            (:world, :coordinator, :implementer, reviewer: _) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            other = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'The second'),
            );
          });

          test(
            'when the light-implementer hands S80 in, then it is refused, as S80 is the server-implementer\'s (S688).',
            () async {
              final failure = await failureOf(
                () async => world.units.done(
                  other.token,
                  'S80',
                  await world.patchAdding(coordinator, 'from S80'),
                  '',
                ),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'S80 is server-implementer\'s',
                ),
              );
            },
          );

          test(
            'when the server-implementer hands S80 in, and S80 is moved to the light-implementer while its patch is read, '
            'then it is refused, as S80 is the light-implementer\'s by then (S688).',
            () async {
              final patch = await world.patchAdding(coordinator, 'from S80');
              // Past the read its check makes of it (S769).
              final read = HeldRoleRead()..arm(patch, passing: 1);
              final handedIn = failureOf(
                () => read.run(
                  () => world.units.done(implementer.token, 'S80', patch, ''),
                ),
              );
              try {
                await until(
                  () => read.reached,
                  what: 'the hand-in reading its patch',
                );
                await world.units.move(
                  coordinator.token,
                  'S80',
                  to: 'light-implementer',
                );
              } finally {
                read.release();
              }
              final failure = await handedIn.timeout(hangAfter);

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'S80 is light-implementer\'s',
                ),
              );
            },
          );
        },
      );

      group(
        'Given S80 queued for the server-implementer, its turn under way with no unit in hand,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            (:world, :coordinator, :implementer, reviewer: _) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            await world.status(implementer, 'working');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'The second'),
            );
          });

          group(
            'when the implementer hands S80 in, and `ruddr unit next` hands it S80 while its patch is read,',
            () {
              late String patch;
              late String printed;
              late List<String> steps;

              setUpAll(() async {
                patch = await world.patchAdding(coordinator, 'from S80');
                // Past the read its check makes of it (S769).
                final read = HeldRoleRead()..arm(patch, passing: 1);
                final handedIn = read.run(
                  () => world.units.done(implementer.token, 'S80', patch, ''),
                );
                try {
                  await until(
                    () => read.reached,
                    what: 'the hand-in reading its patch',
                  );
                  await world.units.next(implementer.token);
                } finally {
                  read.release();
                }
                printed = await handedIn.timeout(hangAfter);
                steps = stepsIn(
                  await world.units.show(coordinator.token, 'S80'),
                );
              });

              test('then it goes to its reviewer in round 1 (S688).', () {
                expect(
                  printed,
                  'S80 · to server-reviewer, round 1 · sha256 '
                  '${shortShaOf(patch)} · nothing for you: your queue is '
                  'empty',
                );
              });

              test('then S80 started once, before its done (S688).', () {
                expect(steps, [
                  'added by coordinator',
                  'started by server-implementer',
                  'done by server-implementer, round 1',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given S79 worked on by the server-implementer, at rest, and S80 queued after it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            (:world, :coordinator, :implementer, reviewer: _) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.endTurn(implementer);
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'The second'),
            );
          });

          group(
            'when the implementer asks "Which file?" on S80, and the coordinator answers "The first.",',
            () {
              late List<String> asked;
              late List<String> answered;

              setUpAll(() async {
                await world.units.ask(
                  implementer.token,
                  'S80',
                  'Which file?',
                );
                asked = await world.lineIn(coordinator, 'unit S80 question');
                await world.units.answer(
                  coordinator.token,
                  'S80',
                  'The first.',
                );
                answered = await world.lineIn(implementer, 'unit S80 answer');
              });

              test('then the coordinator is typed the question (S688).', () {
                expect(asked, [
                  'unit S80 question from server-implementer · ruddr unit '
                      'answer S80',
                  'Which file?',
                ]);
              });

              test('then the implementer is typed the answer (S688).', () {
                expect(answered, [
                  'unit S80 answer from the coordinator:',
                  'The first.',
                ]);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The steps `ruddr unit show` lists in [shown], each without its time
/// (mechanics only).
List<String> stepsIn(String shown) => [
  for (final line
      in shown
          .split('\n')
          .skipWhile((line) => line != 'steps:')
          .skip(1)
          .takeWhile((line) => line.isNotEmpty))
    line.substring('  2026-12-24 06:39 '.length),
];
