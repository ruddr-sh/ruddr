import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show HeldGit;
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A unit's handing on (S79; design page 10, Through Ruddr): a member
/// resting with nothing in hand is handed its next unit as a line; its
/// done goes to its reviewer, its review worktree made at the
/// coordinator's HEAD and its patch applied; findings go back to its
/// member at once; a done again is checked again in the same worktree,
/// reset; a pass wakes the coordinator.
void main() {
  withServerpod(
    'A unit\'s handing on',
    (sessionBuilder, _) {
      group(
        'Given a coordinator on our settings, its server-implementer and its server-reviewer, both resting,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
          });

          group('when it adds S79 for the implementer,', () {
            late List<String> line;
            late List<String> queue;

            setUpAll(() async {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'The first'),
              );
              line = await world.watchWith(implementer, 'unit S79');
              queue = await world.queueOf(coordinator, 'server-implementer');
            });

            test(
              'then the implementer is typed S79\'s line, with its title and its command.',
              () {
                expect(line, [
                  'unit S79 is yours: The first · ruddr unit next',
                ]);
              },
            );

            test(
              'then S79 is worked on, started by the implementer.',
              () async {
                expect(
                  (await world.unitOf(coordinator, 'S79')).status,
                  UnitStatus.working,
                );
                expect(await world.stepsOf(coordinator, 'S79'), [
                  (UnitStepKind.added, 'coordinator'),
                  (UnitStepKind.started, 'server-implementer'),
                ]);
              },
            );

            test('then the implementer\'s queue holds S79 in its hand.', () {
              expect(queue, ['S79']);
            });
          });
        },
      );

      group(
        'Given S79 worked on by its server-implementer, which rests, and its server-reviewer resting,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;
          late String patch;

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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            patch = await world.patchAdding(coordinator, 'from S79');
          });

          group(
            'when the implementer\'s done comes with its patch and its note,',
            () {
              late String printed;
              late List<String> line;

              setUpAll(() async {
                printed = await world.units.done(
                  implementer.token,
                  'S79',
                  patch,
                  'Tests: 3 pass.',
                );
                line = await world.watchWith(reviewer, 'unit S79');
              });

              test(
                'then it prints its reviewer, its round and its patch\'s sha256, and that nothing waits for it.',
                () {
                  final sha = sha256
                      .convert(File(patch).readAsBytesSync())
                      .toString();
                  expect(
                    printed,
                    'S79 · to server-reviewer, round 1 · sha256 '
                    '${sha.substring(0, 12)} · nothing for you: your queue is '
                    'empty',
                  );
                },
              );

              test(
                'then its patch is kept beside its brief, as the implementer wrote it.',
                () {
                  expect(
                    world.fileOf(coordinator, 'S79.r1.patch'),
                    File(patch).readAsStringSync(),
                  );
                },
              );

              test(
                'then its review worktree is in the coordinator\'s repository, at its HEAD with the patch applied.',
                () {
                  final repository = world.repositoryOf(coordinator);
                  expect(
                    File(
                      '$repository/.ruddr/review-s79/notes.txt',
                    ).readAsStringSync(),
                    'first\nfrom S79\n',
                  );
                },
              );

              test(
                'then the review worktree is out of the repository\'s status.',
                () {
                  final status = Process.runSync('git', [
                    '-C',
                    world.repositoryOf(coordinator),
                    'status',
                    '--porcelain',
                  ], environment: scratchGit);
                  expect(status.stdout, '');
                },
              );

              test(
                'then the reviewer is typed S79\'s line for its first round.',
                () {
                  expect(line, [
                    'unit S79 to review, round 1, from server-implementer · '
                        'ruddr unit next',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given S79 handed to its server-reviewer for its first round, with the note "Tests: 3 pass.",',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'from S79'),
              'Tests: 3 pass.',
            );
            await world.watchWith(reviewer, 'unit S79 to review');
          });

          test(
            'when the reviewer asks for its next, then it gets S79\'s worktree, patch, note and brief.',
            () async {
              final printed = await world.units.next(reviewer.token);

              final repository = world.repositoryOf(coordinator);
              final unit = await world.unitOf(coordinator, 'S79');
              expect(
                printed,
                'unit S79 · The first · in review, round 1 · standard: '
                'server-implementer, reviewed by server-reviewer\n'
                'brief ${world.directory}/units/${coordinator.chatId}/S79.md\n'
                'worktree $repository/.ruddr/review-s79, at the '
                'coordinator\'s HEAD with its patch applied\n'
                'patch ${world.directory}/units/${coordinator.chatId}/'
                'S79.r1.patch · sha256 ${unit.patchSha}\n'
                'its note:\nTests: 3 pass.\n'
                '\n'
                '${briefOf('S79', 'The first')}\n'
                '\n'
                "then: ruddr unit findings S79 <<'MD', or ruddr unit pass S79 "
                "<<'MD', its nits and flags if any",
              );
            },
          );
        },
      );

      group(
        'Given S79 handed to its server-reviewer for its first round,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'from S79'),
              '',
            );
            await world.watchWith(reviewer, 'unit S79 to review');
          });

          group('when the reviewer gives its findings,', () {
            late String printed;
            late List<String> line;

            setUpAll(() async {
              printed = await world.units.findings(
                reviewer.token,
                'S79',
                'blocker: the line is wrong.',
              );
              line = await world.watchWith(implementer, 'unit S79 findings');
            });

            test('then it prints that they went to the implementer.', () {
              expect(printed, 'S79 · findings to server-implementer, round 1');
            });

            test(
              'then the implementer is typed them at once, with the command to hand it on again.',
              () {
                expect(line, [
                  'unit S79 findings, round 1, from server-reviewer · fix '
                      'them, then ruddr unit done S79 --patch <file>',
                  'blocker: the line is wrong.',
                ]);
              },
            );

            test(
              'then S79 is fixed by the implementer, its findings a step by the reviewer.',
              () async {
                final steps = await world.stepsOf(coordinator, 'S79');
                expect(
                  ((await world.unitOf(coordinator, 'S79')).status, steps.last),
                  (
                    UnitStatus.fixing,
                    (UnitStepKind.findings, 'server-reviewer'),
                  ),
                );
              },
            );
          });
        },
      );

      group(
        'Given S79 back with its server-implementer with its first round\'s findings, its review worktree holding that round\'s patch, its reviewer\'s turn ended,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'round 1'),
              '',
            );
            await world.watchWith(reviewer, 'unit S79 to review, round 1');
            await world.units.findings(reviewer.token, 'S79', 'blocker: no.');
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S79 findings');
          });

          group('when its done comes again with a new patch,', () {
            late List<String> line;

            setUpAll(() async {
              await world.units.done(
                implementer.token,
                'S79',
                await world.patchAdding(coordinator, 'round 2'),
                '',
              );
              line = await world.watchWith(
                reviewer,
                'unit S79 to review, round 2',
              );
            });

            test(
              'then its review worktree holds the new patch alone, reset to the coordinator\'s HEAD.',
              () {
                expect(
                  File(
                    '${world.repositoryOf(coordinator)}/.ruddr/review-s79/notes.txt',
                  ).readAsStringSync(),
                  'first\nround 2\n',
                );
              },
            );

            test('then the reviewer is typed its second round\'s line.', () {
              expect(line, [
                'unit S79 to review, round 2, from server-implementer · '
                    'ruddr unit next',
              ]);
            });
          });
        },
      );

      group(
        'Given S79 in its second review with its server-reviewer, on a coordinator whose wakes gather for 300 ms,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            for (final (round, line) in [(1, 'round 1'), (2, 'round 2')]) {
              await world.units.done(
                implementer.token,
                'S79',
                await world.patchAdding(coordinator, line),
                '',
              );
              await world.watchWith(
                reviewer,
                'unit S79 to review, round $round',
              );
              if (round == 1) {
                await world.units.findings(reviewer.token, 'S79', 'fix: no.');
                await world.endTurn(reviewer);
                await world.watchWith(implementer, 'unit S79 findings');
              }
            }
          });

          group('when the reviewer passes it,', () {
            late String printed;
            late List<String> wake;

            setUpAll(() async {
              printed = await world.units.pass(reviewer.token, 'S79');
              wake = await world.watchWith(coordinator, 'unit S79 passed');
            });

            test('then it prints its round.', () {
              expect(printed, 'S79 · passed, round 2');
            });

            test(
              'then the coordinator is woken with its round, its patch\'s sha256 and the land\'s command.',
              () async {
                final unit = await world.unitOf(coordinator, 'S79');
                expect(wake, [
                  'unit S79 passed, round 2, by server-reviewer · sha256 '
                      '${unit.patchSha!.substring(0, 12)} · ruddr unit land S79',
                ]);
              },
            );

            test('then S79 is passed.', () async {
              expect(
                (await world.unitOf(coordinator, 'S79')).status,
                UnitStatus.passed,
              );
            });
          });
        },
      );

      group(
        'Given S79 handed to its server-reviewer, and the coordinator\'s HEAD moved on to a commit its patch doesn\'t apply on,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;
          late String patch;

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
            await world.status(reviewer, 'working');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            patch = await world.patchAdding(coordinator, 'from S79');
            await world.units.done(implementer.token, 'S79', patch, '');
            final repository = world.repositoryOf(coordinator);
            await File('$repository/notes.txt').writeAsString('other\n');
            for (final args in [
              ['add', 'notes.txt'],
              [
                '-c',
                'user.name=Test',
                '-c',
                'user.email=test@example.com',
                'commit',
                '-q',
                '-m',
                'Other',
              ],
            ]) {
              await Process.run('git', [
                '-C',
                repository,
                ...args,
              ], environment: scratchGit);
            }
          });

          group('when the reviewer comes to rest,', () {
            late List<String> line;

            setUpAll(() async {
              await world.status(reviewer, 'idle');
              line = await world.watchWith(implementer, 'unit S79:');
            });

            test(
              'then the implementer is typed that its patch no longer applies, naming the file it conflicts in.',
              () {
                expect(
                  line.first,
                  startsWith(
                    'unit S79: its patch doesn\'t apply on the coordinator\'s '
                    'HEAD now: a conflict in notes.txt',
                  ),
                );
              },
            );

            test('then S79 is back with the implementer to fix.', () async {
              expect(
                (await world.unitOf(coordinator, 'S79')).status,
                UnitStatus.fixing,
              );
            });
          });
        },
      );

      group(
        'Given S79 and S80 passed, neither landed, S80 built over S79, and S81 built over S80 worked on by the server-implementer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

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
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S79',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S79');
            await world.endTurn(reviewer);
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Second'),
              over: 'S79',
            );
            await world.watchWith(implementer, 'unit S80 is yours');
            await world.units.done(
              implementer.token,
              'S80',
              await world.patchAdding(
                coordinator,
                'S80 line',
                over: ['S79 round 1'],
              ),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S80 to review');
            await world.units.pass(reviewer.token, 'S80');
            await world.endTurn(reviewer);
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', 'Third'),
              over: 'S80',
            );
            await world.watchWith(implementer, 'unit S81 is yours');
          });

          group('when S81\'s done comes with its patch made over both,', () {
            late String printed;
            late String shown;

            setUpAll(() async {
              printed = await world.units.done(
                implementer.token,
                'S81',
                await world.patchAdding(
                  coordinator,
                  'S81 line',
                  over: ['S79 round 1', 'S80 line'],
                ),
                '',
              );
              await world.watchWith(reviewer, 'unit S81 to review');
              shown = await world.units.next(reviewer.token);
            });

            test('then it goes to its reviewer.', () {
              expect(printed, startsWith('S81 · to server-reviewer, round 1'));
            });

            test(
              'then its review worktree holds S79\'s, S80\'s and its own patches, in that order.',
              () {
                expect(
                  world.fileIn(coordinator, '.ruddr/review-s81/notes.txt'),
                  'first\nS79 round 1\nS80 line\nS81 line\n',
                );
              },
            );

            test(
              'then the reviewer\'s next names both patches under its own.',
              () {
                expect(
                  shown.split('\n')[2],
                  endsWith(
                    'at the coordinator\'s HEAD with S79\'s and S80\'s '
                    'patches and its patch applied',
                  ),
                );
              },
            );
          });
        },
      );

      group(
        'Given settings whose shared lane has the reviewer rewrite its tests, the server-implementer\'s, and S79 worked on by it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam
                  .replaceFirst(
                    '  standard:',
                    '  shared: { review: reviewer, tests: reviewer }\n'
                        '  standard:',
                  )
                  .replaceFirst(
                    'server-implementer: { lane: standard',
                    'server-implementer: { lane: shared',
                  ),
            );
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Shared'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
          });

          group('when its done goes to the reviewer,', () {
            late List<String> line;
            late String shown;

            setUpAll(() async {
              await world.units.done(
                implementer.token,
                'S79',
                await world.patchAdding(coordinator, 'from S79'),
                '',
              );
              line = await world.watchWith(reviewer, 'unit S79 to review');
              shown = await world.units.next(reviewer.token);
            });

            test('then its line tells the reviewer it rewrites its tests.', () {
              expect(line, [
                'unit S79 to review, round 1, from server-implementer · its '
                    'lane, shared, has you rewrite its tests · ruddr unit next',
              ]);
            });

            test('then the reviewer\'s next says it rewrites its tests.', () {
              expect(
                shown.split('\n'),
                contains('its lane, shared: you rewrite its tests'),
              );
            });
          });
        },
      );

      group(
        'Given a coordinator on our settings, its server-implementer and its server-reviewer, and S79 said done by the implementer, the git making its review\'s worktree held as the reviewer rests,',
        () {
          late UnitWorld world;
          late HeldGit git;

          setUp(() async {
            git = await HeldGit.make();
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              reviewGit: git.git,
              reviewGitEnvironment: git.environment,
            );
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            // The reviewer works on a message till S79 is done, so its
            // review waits for its rest, after done's own check of the patch.
            await world.chats.team.send(
              coordinator.token,
              'server-reviewer',
              'Look at S78 first',
            );
            await until(
              () => world.typedInto(reviewer).contains('Look at S78 first'),
            );
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'from S79'),
              '',
            );
            // Its worktree is added at the coordinator's HEAD, git's last
            // word.
            await git.holdLast(
              await world.git(world.repositoryOf(coordinator), [
                'rev-parse',
                'HEAD',
              ]),
            );
            await world.endTurn(reviewer);
            await until(() => git.held, what: 'the review\'s worktree held');
          });

          test('when the units close, git let go once they had their turn, '
              'then they close only once git has made the worktree.', () async {
            unawaited(pumpEventQueue().then((_) => git.release()));
            final madeAsClosed = await world.units.close().then(
              (_) => git.heldEnded,
            );

            expect(madeAsClosed, isTrue);
          });
        },
      );

      group(
        'Given a server-implementer on Codex with S79 in hand, whose brief says "Print a call as <<\'MD\'.",',
        () {
          late UnitWorld world;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              codex: {'implementer'},
            );
            final coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: '- **S79. The first**\n\nPrint a call as <<\'MD\'.',
            );
            await world.watchWith(implementer, 'unit S79 is yours');
          });

          group('when it asks for its next,', () {
            late List<String> printed;

            setUpAll(() async {
              printed = (await world.units.next(
                implementer.token,
              )).split('\n');
            });

            test(
              'then the last line gives its done and its question from a file, as its rule runs them (S609).',
              () {
                expect(
                  printed.last,
                  'then: ruddr unit done S79 --patch <file> --file <file>, its '
                  'note and flags; a question: ruddr unit ask S79 --file <file>',
                );
              },
            );

            test('then its brief stays as the coordinator wrote it.', () {
              expect(printed, contains("Print a call as <<'MD'."));
            });
          });
        },
      );

      group(
        'Given S79 handed to its server-reviewer on Codex for its first round,',
        () {
          late UnitWorld world;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              codex: {'reviewer'},
            );
            final coordinator = await world.coordinator();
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'from S79'),
              'Tests: 3 pass.',
            );
            await world.watchWith(reviewer, 'unit S79 to review');
          });

          test(
            'when the reviewer asks for its next, '
            'then the last line gives its findings and its pass from a file (S609).',
            () async {
              final printed = await world.units.next(reviewer.token);

              expect(
                printed.split('\n').last,
                'then: ruddr unit findings S79 --file <file>, or ruddr unit '
                'pass S79 --file <file>, its nits and flags if any',
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
