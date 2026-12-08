import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A parked unit's release with its ruling (L205): the coordinator's words
/// piped in, a settled decision, or both, typed to its member ahead of the
/// findings it overrules, kept as the release's step, and carried to its
/// reviewer's next round.
void main() {
  withServerpod(
    "A parked unit's ruling",
    (sessionBuilder, _) {
      group(
        "Given S79 parked in its third review, its server-reviewer saying a blocker repeats an earlier round's fix,",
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
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S79',
              round: 3,
            );
            await world.units.findings(
              reviewer.token,
              'S79',
              'blocker: check the code again after the cloud took it. meets: the '
                  'owner lands what the cloud changed.',
              repeats: true,
            );
            await world.endTurn(reviewer);
          });

          test(
            'when the coordinator releases it with a ruling piped in, '
            'then its implementer is typed one line: the ruling first, then the findings.',
            () async {
              await world.units.release(
                coordinator.token,
                ['S79'],
                ruling: 'Nothing checks the code again once the cloud took it.',
              );
              final line = await world.lineIn(
                implementer,
                'unit S79 findings, round 3',
              );

              expect(line, [
                'unit S79 findings, round 3, from server-reviewer · the owner '
                    'allows another fix, with a ruling · fix them as it rules, '
                    'then ruddr unit done S79 --patch <file>',
                'Released for round 4 with this ruling. Where a finding below '
                    'disagrees with it, the ruling stands.',
                'Nothing checks the code again once the cloud took it.',
                'The findings, round 3:',
                'blocker: check the code again after the cloud took it. meets: the '
                    'owner lands what the cloud changed.',
              ]);
            },
          );

          test(
            'when the coordinator releases it with a ruling piped in, '
            'then unit show lists the ruling on its release.',
            () async {
              await world.units.release(
                coordinator.token,
                ['S79'],
                ruling: 'Nothing checks the code again once the cloud took it.',
              );

              final shown = await world.units.show(coordinator.token, 'S79');

              expect(
                shown
                    .split('\n')
                    .where(
                      (line) => line.endsWith(
                        'released by coordinator, round 3: another fix, with '
                        'this ruling: Nothing checks the code again once the '
                        'cloud took it.',
                      ),
                    )
                    .length,
                1,
              );
            },
          );

          test(
            'when the coordinator releases it with a ruling piped in and its implementer asks for its unit, '
            'then unit next prints the ruling ahead of the findings.',
            () async {
              await world.units.release(
                coordinator.token,
                ['S79'],
                ruling: 'Nothing checks the code again once the cloud took it.',
              );
              await world.lineIn(implementer, 'unit S79 findings, round 3');

              final next = await world.units.next(implementer.token);

              expect(
                next,
                contains(
                  '\nReleased for round 4 with this ruling. Where a finding '
                  'below disagrees with it, the ruling stands.\n'
                  'Nothing checks the code again once the cloud took it.\n'
                  'findings, round 3:\n'
                  'blocker: check the code again after the cloud took it. meets: the '
                  'owner lands what the cloud changed.\n',
                ),
              );
            },
          );

          test(
            'when the coordinator releases it with a ruling piped in and its implementer hands round 4 in, '
            "then its reviewer's unit next carries the ruling, to review against.",
            () async {
              await world.units.release(
                coordinator.token,
                ['S79'],
                ruling: 'Nothing checks the code again once the cloud took it.',
              );
              await world.lineIn(implementer, 'unit S79 findings, round 3');
              await world.units.done(
                implementer.token,
                'S79',
                await world.patchAdding(coordinator, 'S79 round 4'),
                '',
              );
              await world.endTurn(implementer);
              await world.watchWith(reviewer, 'unit S79 to review, round 4');

              final next = await world.units.next(reviewer.token);

              expect(
                next,
                contains(
                  '\nits ruling, on its release for round 4: review against '
                  'it, and raise no finding it overrules\n'
                  'Nothing checks the code again once the cloud took it.\n',
                ),
              );
            },
          );

          test(
            'when the coordinator releases it with a ruling piped in and --flag, '
            "then it passes, the ruling its pass's reason.",
            () async {
              await world.units.release(
                coordinator.token,
                ['S79'],
                flag: true,
                ruling: 'The second check is not a blocker.',
              );

              final shown = await world.units.show(coordinator.token, 'S79');

              expect(
                shown
                    .split('\n')
                    .where(
                      (line) => line.endsWith(
                        'passed by coordinator, round 3: The second check is '
                        'not a blocker.',
                      ),
                    )
                    .length,
                1,
              );
            },
          );

          group(
            "and cloud/p1 settled on A, with the owner's note on B and their answer's note,",
            () {
              setUp(() async {
                await world.decisions.open(
                  coordinator.token,
                  topic: 'cloud',
                  kind: DecisionKind.one,
                  waits: true,
                  markdown:
                      '# Once the cloud took the code, is it checked again?\n'
                      'The cloud takes the code once its checks pass.\n'
                      '## A. Nothing checks it again {rec}\n'
                      "The cloud's own checks are the last.\n"
                      '## B. The coordinator checks it again\n'
                      'Before each deploy.',
                );
                final id = world.decisions
                    .decisionIn(
                      world.chats.agents.chat(coordinator.chatId)!.projectId!,
                      'cloud/p1',
                    )!
                    .id!;
                await world.decisions.note(
                  id,
                  version: 1,
                  pin: 'B',
                  text: 'B costs a deploy.',
                );
                await world.decisions.answer(
                  id,
                  version: 1,
                  options: ['A'],
                  note: 'Its checks are enough.',
                );
                await world.decisions.settle(coordinator.token, 'cloud/p1', [
                  'A',
                ]);
              });

              test(
                'when the coordinator releases S79 with --decision cloud/p1 and words piped in, '
                "then its implementer's line carries the decision's question, its option and the owner's notes, then the words, then the findings.",
                () async {
                  await world.units.release(
                    coordinator.token,
                    ['S79'],
                    decision: 'cloud/p1',
                    ruling: 'So round 5 checks nothing again.',
                  );
                  final line = await world.lineIn(
                    implementer,
                    'unit S79 findings, round 3',
                  );

                  expect(line.skip(1), [
                    'Released for round 4 with this ruling. Where a finding '
                        'below disagrees with it, the ruling stands.',
                    'cloud/p1, settled on A: Once the cloud took the code, is '
                        'it checked again?',
                    'A. Nothing checks it again',
                    "The cloud's own checks are the last.",
                    "The owner's notes:",
                    '- n1 on B: B costs a deploy.',
                    '- n2, with their answer A: Its checks are enough.',
                    // The blank line as typed into Claude, with its
                    // zero-width space (S369's flag 58; state-r3/p4 A).
                    '\u200B',
                    'So round 5 checks nothing again.',
                    'The findings, round 3:',
                    'blocker: check the code again after the cloud took it. meets: the '
                        'owner lands what the cloud changed.',
                  ]);
                },
              );
            },
          );

          group("and cloud/p1 waiting on the owner's answer,", () {
            setUp(() async {
              await world.decisions.open(
                coordinator.token,
                topic: 'cloud',
                kind: DecisionKind.one,
                waits: true,
                markdown:
                    '# Once the cloud took the code, is it checked again?\n'
                    '## A. Nothing checks it again\n'
                    '## B. The coordinator checks it again',
              );
            });

            test(
              'when the coordinator releases S79 with --decision cloud/p1, '
              "then it is refused, saying it waits on the owner's answer.",
              () async {
                final failure = await failureOf(
                  () => world.units.release(coordinator.token, [
                    'S79',
                  ], decision: 'cloud/p1'),
                );

                expect(
                  failure,
                  agentError(
                    AgentErrorKind.invalid,
                    "cloud/p1 isn't settled: it waits on the owner's answer",
                  ),
                );
              },
            );
          });
        },
      );

      group('Given S79 held before it started,', () {
        late UnitWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          coordinator = await world.coordinator();
          await world.member(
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
            brief: briefOf('S79', 'The first'),
            hold: true,
          );
        });

        test(
          'when the coordinator releases it with a ruling piped in, '
          'then it is refused, as a ruling is for a parked unit.',
          () async {
            final failure = await failureOf(
              () => world.units.release(coordinator.token, [
                'S79',
              ], ruling: 'Nothing checks the code again.'),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'a ruling is for a parked unit: S79 is held',
              ),
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
