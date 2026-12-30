import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/land_pool.dart';
import 'support/unit_world.dart';

/// A unit's review moves to another reviewer (S395): `ruddr unit move`
/// with `--review`, for a review that waits in its reviewer's queue or a
/// unit with its member, its rounds, findings, answers and
/// rulings kept. The new reviewer takes it by when it was handed in, and
/// its first `unit next` on it carries the findings and the questions it
/// missed; the old reviewer's findings and pass are refused.
void main() {
  withServerpod(
    'A review moves to another reviewer',
    (sessionBuilder, _) {
      group(
        'Given S79 handed in for its second review, with the note "Kept the row.", while its server-reviewer works on something else, '
        'and round 1\'s findings, its server-implementer\'s question and the coordinator\'s answer before it, with server-reviewer-2 resting,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer2;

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
            reviewer2 = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer-2',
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
              'blocker: the list forgets its last row.\n'
                  'meets: the owner misses a chat in the list.',
            );
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S79 findings, round 1');
            await world.units.ask(
              implementer.token,
              'S79',
              'Keep the row or the chat?\nMy default: the row.',
            );
            await world.units.answer(
              coordinator.token,
              'S79',
              'The row, as the brief says.',
            );
            await world.status(reviewer, 'working');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'S79 round 2'),
              'Kept the row.',
            );
            await world.endTurn(implementer);
          });

          group(
            'when the coordinator moves its review to server-reviewer-2, and server-reviewer-2 takes it with unit next,',
            () {
              late String printed;
              late List<String> told;
              late String next;
              late List<String> oldQueue;

              setUpAll(() async {
                printed = await world.units.move(
                  coordinator.token,
                  'S79',
                  review: 'server-reviewer-2',
                );
                told = await world.watchWith(
                  reviewer2,
                  'unit S79 to review, round 2',
                );
                next = await world.units.next(reviewer2.token);
                oldQueue = await world.queueOf(coordinator, 'server-reviewer');
              });

              test(
                'then the move prints its new reviewer and its place in that reviewer\'s queue.',
                () {
                  expect(
                    printed,
                    'S79 · reviewed by server-reviewer-2 · its 1st',
                  );
                },
              );

              test(
                'then server-reviewer-2 is told its review, as a done waiting for its reviewer is.',
                () {
                  expect(
                    told.first,
                    'unit S79 to review, round 2, from server-implementer · '
                    'ruddr unit next',
                  );
                },
              );

              test(
                'then its unit next carries round 1\'s findings, the question and its answer, each whole.',
                () {
                  expect(_missedIn(next), [
                    '  <time> findings by server-reviewer, round 1:',
                    '    blocker: the list forgets its last row.',
                    '    meets: the owner misses a chat in the list.',
                    '  <time> asked by server-implementer, round 1:',
                    '    Keep the row or the chat?',
                    '    My default: the row.',
                    '  <time> answered by coordinator, round 1:',
                    '    The row, as the brief says.',
                  ]);
                },
              );

              test('then its unit next carries the note of its done.', () {
                expect(next, contains('its note:\nKept the row.\n'));
              });

              test('then server-reviewer\'s queue no longer lists it.', () {
                expect(oldQueue, isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given S79\'s second review moved from server-reviewer, which gave round 1\'s findings, to server-reviewer-2, which took it with unit next,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer2;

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
            reviewer2 = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer-2',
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
              'blocker: the list forgets its last row.',
            );
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S79 findings, round 1');
            await world.status(reviewer, 'working');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'S79 round 2'),
              'Kept the row.',
            );
            await world.endTurn(implementer);
            await world.units.move(
              coordinator.token,
              'S79',
              review: 'server-reviewer-2',
            );
            await world.watchWith(reviewer2, 'unit S79 to review, round 2');
            await world.units.next(reviewer2.token);
          });

          group(
            'when server-reviewer-2 gives its findings, and takes the server-implementer\'s round 3, with the note "Kept it again.", with unit next,',
            () {
              late List<String> findings;
              late String next;

              setUpAll(() async {
                await world.units.findings(
                  reviewer2.token,
                  'S79',
                  'blocker: the row still goes. meets: the owner misses a '
                      'chat.',
                );
                await world.endTurn(reviewer2);
                findings = await world.lineIn(
                  implementer,
                  'unit S79 findings, round 2',
                );
                await world.units.done(
                  implementer.token,
                  'S79',
                  await world.patchAdding(coordinator, 'S79 round 3'),
                  'Kept it again.',
                );
                await world.endTurn(implementer);
                await world.watchWith(reviewer2, 'unit S79 to review, round 3');
                next = await world.units.next(reviewer2.token);
              });

              test(
                'then its findings go back to the server-implementer, from server-reviewer-2.',
                () {
                  expect(findings, [
                    'unit S79 findings, round 2, from server-reviewer-2 · '
                        'fix them, then ruddr unit done S79 --patch <file>',
                    'blocker: the row still goes. meets: the owner misses '
                        'a chat.',
                  ]);
                },
              );

              test(
                'then its unit next carries the note of its done, and none of what came before the move.',
                () {
                  expect(
                    (
                      next.contains('its note:\nKept it again.\n'),
                      next.contains('before its review came to you:'),
                    ),
                    (true, false),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given S79 handed in for its second review while its server-reviewer works on something else, after round 1\'s findings and its server-implementer\'s question,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer2;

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
            reviewer2 = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer-2',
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
              'blocker: the list forgets its last row.',
            );
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S79 findings, round 1');
            await world.units.ask(
              implementer.token,
              'S79',
              'Keep the row or the chat?',
            );
            await world.status(reviewer, 'working');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'S79 round 2'),
              '',
            );
            await world.endTurn(implementer);
          });

          group(
            'when the coordinator moves its review to server-reviewer-2, then answers the question and corrects its answer, and server-reviewer-2 takes it with unit next,',
            () {
              late String next;

              setUpAll(() async {
                await world.units.move(
                  coordinator.token,
                  'S79',
                  review: 'server-reviewer-2',
                );
                await world.units.answer(coordinator.token, 'S79', 'The row.');
                await world.units.answer(
                  coordinator.token,
                  'S79',
                  'The chat, as the brief says.',
                );
                await world.watchWith(reviewer2, 'unit S79 to review, round 2');
                next = await world.units.next(reviewer2.token);
              });

              test(
                'then its unit next carries round 1\'s findings, the question and both answers given after the move.',
                () {
                  expect(_missedIn(next), [
                    '  <time> findings by server-reviewer, round 1:',
                    '    blocker: the list forgets its last row.',
                    '  <time> asked by server-implementer, round 1:',
                    '    Keep the row or the chat?',
                    '  <time> answered by coordinator, round 2:',
                    '    The row.',
                    '  <time> answered by coordinator, round 2:',
                    '    The chat, as the brief says.',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given S79 handed in for its first review while its server-reviewer works on something else, its review then moved to server-reviewer-2,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;
          late Teammate reviewer2;

          setUp(() async {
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
            reviewer2 = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer-2',
            );
            await world.status(reviewer, 'working');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Reviewed'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'S79 round 1'),
              '',
            );
            await world.units.move(
              coordinator.token,
              'S79',
              review: 'server-reviewer-2',
            );
          });

          test(
            'when server-reviewer gives findings on it, then they are refused, naming server-reviewer-2.',
            () async {
              final failure = await failureOf(
                () => world.units.findings(
                  reviewer.token,
                  'S79',
                  'blocker: the list forgets its last row.',
                ),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'S79 is server-reviewer-2\'s to review',
                ),
              );
            },
          );

          test(
            'when server-reviewer passes it, then the pass is refused, naming server-reviewer-2.',
            () async {
              final failure = await failureOf(
                () => world.units.pass(reviewer.token, 'S79'),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'S79 is server-reviewer-2\'s to review',
                ),
              );
            },
          );

          test(
            'when server-reviewer-2 passes it, then S79 is passed.',
            () async {
              final printed = await world.units.pass(reviewer2.token, 'S79');
              final status = (await world.unitOf(coordinator, 'S79')).status;

              expect(
                (printed, status),
                ('S79 · passed, round 1', UnitStatus.passed),
              );
            },
          );
        },
      );

      group(
        'Given S79 back with its server-implementer with round 1\'s findings from its server-reviewer, and server-reviewer-2 resting,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;
          late Teammate reviewer2;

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
            reviewer2 = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer-2',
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
              'blocker: the list forgets its last row.',
            );
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S79 findings, round 1');
          });

          group(
            'when the coordinator moves its review to server-reviewer-2, and the server-implementer then hands in round 2,',
            () {
              late String printed;
              late String done;
              late List<String> told;
              late List<UnitStep> stateSteps;

              setUpAll(() async {
                printed = await world.units.move(
                  coordinator.token,
                  'S79',
                  review: 'server-reviewer-2',
                );
                done = await world.units.done(
                  implementer.token,
                  'S79',
                  await world.patchAdding(coordinator, 'S79 round 2'),
                  '',
                );
                await world.endTurn(implementer);
                told = await world.watchWith(
                  reviewer2,
                  'unit S79 to review, round 2',
                );
                final snapshot = await untilDone(
                  world.state.watch(coordinator.chatId).first,
                  'the read of its state',
                );
                stateSteps = snapshot.units!
                    .singleWhere((unit) => unit.name == 'S79')
                    .steps;
              });

              test(
                'then the move prints its new reviewer and where it stands.',
                () {
                  expect(
                    printed,
                    'S79 · reviewed by server-reviewer-2 · fixing round 1\'s '
                    'findings',
                  );
                },
              );

              test('then the done says it goes to server-reviewer-2.', () {
                expect(
                  done,
                  startsWith('S79 · to server-reviewer-2, round 2 · '),
                );
              });

              test('then server-reviewer-2 is told its review.', () {
                expect(
                  told.first,
                  'unit S79 to review, round 2, from server-implementer · '
                  'ruddr unit next',
                );
              });

              test(
                'then the coordinator\'s state sends its move\'s step with the reviewers it names, and its findings without their words.',
                () {
                  expect(
                    [
                      for (final step in stateSteps)
                        if (step.kind == UnitStepKind.moved ||
                            step.kind == UnitStepKind.findings)
                          (step.kind, step.text),
                    ],
                    [
                      (UnitStepKind.findings, null),
                      (
                        UnitStepKind.moved,
                        'its review from server-reviewer to server-reviewer-2',
                      ),
                    ],
                  );
                },
              );

              test('then server-reviewer is told no review of round 2.', () {
                expect(
                  world
                      .watchesOf(reviewer)
                      .expand((lines) => lines)
                      .where(
                        (line) =>
                            line.startsWith('unit S79 to review, round 2'),
                      ),
                  isEmpty,
                );
              });
            },
          );
        },
      );

      group(
        'Given S80 for server-reviewer-2, added first, and S79 for server-reviewer, both handed in, S79 first, while both reviewers work on something else,',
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
            final reviewer2 = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer-2',
            );
            await world.status(implementer, 'working');
            await world.status(reviewer, 'working');
            await world.status(reviewer2, 'working');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'The second'),
              review: 'server-reviewer-2',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.units.move(coordinator.token, 'S79', first: true);
            await world.status(implementer, 'idle');
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'S79 round 1'),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(implementer, 'unit S80 is yours');
            await world.units.done(
              implementer.token,
              'S80',
              await world.patchAdding(coordinator, 'S80 round 1'),
              '',
            );
          });

          group(
            'when the coordinator moves S79\'s review to server-reviewer-2,',
            () {
              late String printed;
              late List<String> queue;

              setUpAll(() async {
                printed = await world.units.move(
                  coordinator.token,
                  'S79',
                  review: 'server-reviewer-2',
                );
                queue = await world.queueOf(coordinator, 'server-reviewer-2');
              });

              test('then the move prints that S79 is its 1st.', () {
                expect(
                  printed,
                  'S79 · reviewed by server-reviewer-2 · its 1st',
                );
              });

              test(
                'then server-reviewer-2\'s queue lists S79 before S80, by when each was handed in.',
                () {
                  expect(queue, ['S79', 'S80']);
                },
              );
            },
          );
        },
      );

      group(
        'Given S79 in its server-reviewer\'s hands, S80 queued for the light-implementer, and server-reviewer-2,',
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
            final light = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer-2',
            );
            await world.status(light, 'working');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S79',
              round: 1,
            );
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf('S80', 'Light'),
            );
          });

          test(
            'when the coordinator moves S79\'s review to server-reviewer-2, then the move is refused, naming server-reviewer.',
            () async {
              final failure = await failureOf(
                () => world.units.move(
                  coordinator.token,
                  'S79',
                  review: 'server-reviewer-2',
                ),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'S79 is in server-reviewer\'s hands, in review, round 1: a '
                  'review moves before its reviewer takes it',
                ),
              );
            },
          );

          test(
            'when the coordinator moves S80\'s review to server-reviewer-2, then the move is refused, as the coordinator reviews a light unit.',
            () async {
              final failure = await failureOf(
                () => world.units.move(
                  coordinator.token,
                  'S80',
                  review: 'server-reviewer-2',
                ),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'S80\'s lane, light, is reviewed by you',
                ),
              );
            },
          );

          test(
            'when the coordinator moves S79\'s review to server-reviewer-3, then the move is refused, as the team has none.',
            () async {
              final failure = await failureOf(
                () => world.units.move(
                  coordinator.token,
                  'S79',
                  review: 'server-reviewer-3',
                ),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.notFound,
                  'no server-reviewer-3 in your team',
                ),
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, '
        'and S79, writing notes/s79.txt, landing, its check waiting at the gate, with server-reviewer-2,',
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
      notes: { paths: [notes/], check: '${ownGateCheck(scripts, 'notes')}' }
''',
              passed: {
                'S79': {'notes/s79.txt': 'S79\n'},
              },
            );
            await pool.world.member(
              pool.coordinator,
              'reviewer',
              name: 'server-reviewer-2',
            );
            await pool.land('S79');
            await untilGated(pool.scripts, 1);
          });

          test(
            'when the coordinator moves S79\'s review to server-reviewer-2, then the move is refused, as S79 is queued to land.',
            () async {
              final failure = await failureOf(
                () => pool.world.units.move(
                  pool.coordinator.token,
                  'S79',
                  review: 'server-reviewer-2',
                ),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'S79 is queued to land: its review stays',
                ),
              );
            },
          );
        },
      );

      group(
        'Given S80 in the shared lane, whose reviewer rewrites its tests, built by its server-implementer, and server-reviewer-2 paused,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer2;

          setUp(() async {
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
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            reviewer2 = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer-2',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Shared'),
            );
            await world.watchWith(implementer, 'unit S80 is yours');
            await world.chats.pause(
              reviewer2.chatId,
              session: '5d0c7a21-0000-4000-8000-000000000395',
            );
          });

          test(
            'when the coordinator moves its review to server-reviewer-2, and the server-implementer hands it in, '
            'then server-reviewer-2 is woken and told its review, its lane having it rewrite its tests.',
            () async {
              await world.units.move(
                coordinator.token,
                'S80',
                review: 'server-reviewer-2',
              );
              await world.units.done(
                implementer.token,
                'S80',
                await world.patchAdding(coordinator, 'S80'),
                '',
              );
              final back = await world.chats.readyBack(reviewer2.chatId);
              final line = await world.watchWith((
                agent: back,
                chatId: reviewer2.chatId,
                token: reviewer2.token,
              ), 'unit S80 to review');

              expect(line, [
                'unit S80 to review, round 1, from server-implementer · '
                    'its lane, shared, has you rewrite its tests · ruddr unit '
                    'next',
              ]);
            },
          );
        },
      );

      group(
        'Given S79 handed in at 09:30 while its server-reviewer works on something else, a request of server-reviewer\'s of 7,000 tokens at 09:40 on that, and one of server-reviewer-2\'s of 5,000 at 09:45,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer2;
          var clock = _at(9, 0);

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              now: () => clock,
            );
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
            reviewer2 = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer-2',
            );
            await world.status(reviewer, 'working');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Reviewed'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            clock = _at(9, 30);
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'S79'),
              '',
            );
            await world.requestAt(reviewer, _at(9, 40), tokens: 7000);
            await world.requestAt(reviewer2, _at(9, 45), tokens: 5000);
          });

          group(
            'when the coordinator moves its review to server-reviewer-2 at 10:00, which makes a request of 3,000 tokens at 10:10 and passes it at 10:20, and you read the team\'s report,',
            () {
              late String report;

              setUpAll(() async {
                clock = _at(10, 0);
                await world.units.move(
                  coordinator.token,
                  'S79',
                  review: 'server-reviewer-2',
                );
                await world.watchWith(reviewer2, 'unit S79 to review');
                await world.requestAt(reviewer2, _at(10, 10), tokens: 3000);
                clock = _at(10, 20);
                await world.units.pass(reviewer2.token, 'S79');
                report = await world.units.report(coordinator.token, null);
              });

              test(
                'then its round 1 counts server-reviewer-2\'s request after the move alone.',
                () {
                  expect(
                    report.split('\n').last,
                    '  r1 · server-reviewer-2 3,000',
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given S79 given round 1\'s findings by server-reviewer, then its review moved to server-reviewer-2, which passed round 2, in a project app landing on main,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUp(() async {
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
            final reviewer2 = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer-2',
            );
            await File(world.teamYaml).writeAsString(
              '$quietTeam\nprojects:\n  app:\n    branch: main\n',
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
              'blocker: the list forgets its last row.',
            );
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S79 findings, round 1');
            await world.units.move(
              coordinator.token,
              'S79',
              review: 'server-reviewer-2',
            );
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'S79 round 2'),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer2, 'unit S79 to review, round 2');
            await world.units.pass(reviewer2.token, 'S79');
            await world.endTurn(reviewer2);
          });

          test(
            'when you land it, then server-reviewer is asked to remove the trees and copies it made for it.',
            () async {
              await world.units.land(coordinator.token, [
                'S79',
              ], message: 'feat: Add S79\'s line');
              await world.units.lands;
              final commit = (await world.git(world.repositoryOf(coordinator), [
                'rev-parse',
                'main',
              ])).substring(0, 7);
              final told = await world.watchWith(reviewer, 'S79 landed as');

              expect(told, [
                'S79 landed as $commit: remove the trees and copies you made '
                    'for it, keeping what you still need.',
              ]);
            },
          );

          test(
            'when you drop it, then server-reviewer is asked to remove the trees and copies it made for it.',
            () async {
              await world.units.drop(coordinator.token, 'S79');
              final told = await world.watchWith(reviewer, 'S79 was dropped');

              expect(told, [
                'S79 was dropped: remove the trees and copies you made for '
                    'it, keeping what you still need.',
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The lines of `unit next`'s [next] under `before its review came to
/// you:`, each step's time as `<time>` (mechanics only).
List<String> _missedIn(String next) {
  final lines = next.split('\n');
  final at = lines.indexOf('before its review came to you:');
  if (at < 0) return const [];
  return [
    for (final line in lines.skip(at + 1).takeWhile((l) => l.startsWith('  ')))
      line.replaceFirst(
        RegExp(r'^  \d{4}-\d\d-\d\d \d\d:\d\d '),
        '  <time> ',
      ),
  ];
}

/// [hour]:[minute] of a made-up day, UTC, as a units' clock reads it.
DateTime _at(int hour, int minute) => DateTime.utc(2026, 12, 7, hour, minute);
