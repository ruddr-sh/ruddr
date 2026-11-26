import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A unit stopped, waited on and shown (S79; design page 10, The
/// coordinator): `hold` takes a unit from its member, who keeps its work
/// as a patch, and `release` hands it back; `--after-land` waits for
/// another's land; `--over` reviews it over another's patch; `--item`
/// writes the state's item as it goes; `show` prints it, and `agent ls`
/// each member's unit, queue and context.
void main() {
  withServerpod(
    'A unit stopped, waited on and shown',
    (sessionBuilder, _) {
      group('Given S79 worked on by its server-implementer,', () {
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
          await world.member(coordinator, 'reviewer', name: 'server-reviewer');
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S79', 'The first'),
          );
          await world.watchWith(implementer, 'unit S79 is yours');
        });

        group('when the coordinator holds it,', () {
          late String printed;
          late List<String> line;

          setUpAll(() async {
            printed = await world.units.hold(coordinator.token, ['S79']);
            line = await world.watchWith(implementer, 'unit S79 is held');
          });

          test('then it prints that S79 is held.', () {
            expect(printed, 'S79 · held');
          });

          test(
            'then the implementer is told to keep its work as a patch and take it out of its tree.',
            () {
              expect(line, [
                'unit S79 is held: keep your work on it as a patch and take '
                    'it out of your tree; it comes back when it\'s released',
              ]);
            },
          );

          test('then S79 is held from where it was worked on.', () async {
            final unit = await world.unitOf(coordinator, 'S79');
            expect(
              (unit.status, unit.heldFrom),
              (
                UnitStatus.held,
                UnitStatus.working,
              ),
            );
          });
        });
      });

      group(
        'Given S79 held while its server-implementer worked on it, the implementer resting,',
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.hold(coordinator.token, ['S79']);
            await world.watchWith(implementer, 'unit S79 is held');
            await world.endTurn(implementer);
          });

          group('when the coordinator releases it,', () {
            late String printed;
            late List<String> line;

            setUpAll(() async {
              printed = await world.units.release(coordinator.token, ['S79']);
              line = await world.watchWith(implementer, 'unit S79 is released');
            });

            test('then it prints that S79 is released.', () {
              expect(printed, 'S79 · released');
            });

            test(
              'then the implementer is handed it back, to put back the work it kept.',
              () {
                expect(line, [
                  'unit S79 is released: put back the work you kept, then '
                      'ruddr unit next',
                ]);
              },
            );

            test('then S79 is worked on again.', () async {
              expect(
                (await world.unitOf(coordinator, 'S79')).status,
                UnitStatus.working,
              );
            });
          });
        },
      );

      group(
        'Given S81 queued for the server-implementer after S79\'s land, and S79 in review, the implementer resting with nothing in hand,',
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', 'After the land'),
              afterLand: 'S79',
            );
          });

          group('when S79 passes, and then lands,', () {
            late String nextOnPass;
            late List<String> line;
            late (String?, String?) briefs;

            setUpAll(() async {
              await world.units.pass(reviewer.token, 'S79');
              nextOnPass = await world.units.next(implementer.token);
              await world.units.landed(coordinator.chatId, [
                'S79',
              ], commit: 'abc1234');
              line = await world.watchWith(implementer, 'unit S81');
              briefs = (
                world.fileOf(coordinator, 'S79.md'),
                world.fileOf(coordinator, 'done/S79.md'),
              );
            });

            test(
              'then `ruddr unit next` said S81 waited for S79\'s land, once S79 passed.',
              () {
                expect(
                  nextOnPass,
                  'nothing for you now\n'
                  'your queue:\n'
                  '  S81 · queued, after S79\'s land · After the land',
                );
              },
            );

            test(
              'then the implementer is handed S81, its hand-off asking first to remove what it made for S79 (L228).',
              () {
                expect(line, [
                  'S79 landed as abc1234: remove the trees and copies you made '
                      'for it, keeping what you still need.',
                  'unit S81 is yours: After the land · ruddr unit next',
                ]);
              },
            );

            test(
              'then S79\'s brief stays where it was, landed by its row.',
              () {
                expect(briefs, ('${briefOf('S79', 'Reviewed')}\n', null));
              },
            );

            test('then S79 is landed, its step by Ruddr.', () async {
              expect(
                (
                  (await world.unitOf(coordinator, 'S79')).status,
                  (await world.stepsOf(coordinator, 'S79')).last,
                ),
                (UnitStatus.landed, (UnitStepKind.landed, 'ruddr')),
              );
            });
          });
        },
      );

      group(
        'Given S79 passed with its patch adding "S79 round 1", its reviewer\'s turn ended, and S80 built over S79, worked on by the server-implementer,',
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
              round: 1,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Over S79'),
              over: 'S79',
            );
            await world.watchWith(implementer, 'unit S80 is yours');
            await world.units.pass(reviewer.token, 'S79');
            await world.endTurn(reviewer);
          });

          test(
            'when S80\'s done comes with a patch made over S79\'s, then its review worktree holds both patches.',
            () async {
              await world.units.done(
                implementer.token,
                'S80',
                await world.patchAdding(
                  coordinator,
                  'from S80',
                  over: ['S79 round 1'],
                ),
                '',
              );
              await world.watchWith(reviewer, 'unit S80 to review');

              expect(
                world.fileIn(coordinator, '.ruddr/review-s80/notes.txt'),
                'first\nS79 round 1\nfrom S80\n',
              );
            },
          );

          test(
            'when S80\'s done comes with a patch made on the HEAD alone, then the done is refused with git\'s words.',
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
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  startsWith(
                    'S80\'s patch doesn\'t apply on the coordinator\'s HEAD '
                    'over S79: error: patch failed: notes.txt:1',
                  ),
                ),
              );
            },
          );
        },
      );

      group(
        'Given the coordinator\'s item s79 up next, and its server-implementer resting,',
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
            await world.state.next(
              coordinator.token,
              's79',
              kind: StateItemKind.feature,
              title: 'The team through Ruddr',
              line: 'Next: S79',
            );
          });

          group('when S79 is added for the implementer with --item s79,', () {
            final itemAsTyped = <String?>[];
            late String shown;

            setUpAll(() async {
              world.chats.terminals.answeringSend = (terminal, text) {
                if (terminal == implementer.agent.id &&
                    text.contains('unit S79 is yours')) {
                  itemAsTyped.add(world.itemLineOf(coordinator, 's79'));
                }
              };
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'The first'),
                item: 's79',
              );
              await world.watchWith(implementer, 'unit S79 is yours');
              shown = await world.state.show(coordinator.token);
            });

            test('then the item\'s line says the implementer works on it.', () {
              expect(shown, contains('S79 · server-implementer works on it'));
            });

            test(
              'then the item said so as the implementer\'s line was typed.',
              () {
                expect(itemAsTyped, ['S79 · server-implementer works on it']);
              },
            );
          });
        },
      );

      group(
        'Given S79 in the server-implementer\'s hand, its context 120k tokens, and S80 queued after it,',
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
            await world.endTurn(implementer, tokens: 120000);
            for (final (name, title) in [('S79', 'First'), ('S80', 'Next')]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, title),
              );
            }
            await world.watchWith(implementer, 'unit S79 is yours');
          });

          test(
            'when the implementer asks for its next, '
            'then it gives S79, and its queue after it from the rows, S80.',
            () async {
              final next = await world.units.next(implementer.token);

              expect(
                next,
                allOf(
                  startsWith('unit S79 · First · working'),
                  contains('\nyour queue after it:\n  S80 · queued · Next\n'),
                ),
              );
            },
          );

          group('when the coordinator lists its team,', () {
            late List<TeamMemberView> listed;

            setUpAll(() async {
              listed = world.units.withWork(
                await world.chats.team.list(coordinator.token),
              );
            });

            test(
              'then the list gives the implementer\'s unit, queue and context.',
              () {
                final view = listed.firstWhere(
                  (view) => view.name == 'server-implementer',
                );
                expect(
                  (view.unit, view.queue?.join(' '), view.contextTokens),
                  ('S79', 'S80', 120000),
                );
              },
            );
          });
        },
      );

      group('Given S79 in its first review with its server-reviewer,', () {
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
          await world.inReview(
            coordinator,
            implementer,
            reviewer,
            'S79',
            round: 1,
          );
        });

        group('when the coordinator shows it,', () {
          late List<String> printed;
          late TeamUnit unit;

          setUpAll(() async {
            printed = (await world.units.show(coordinator.token, 'S79'))
                .replaceAll(RegExp(r'\d{4}-\d\d-\d\d \d\d:\d\d'), '<time>')
                .split('\n');
            unit = await world.unitOf(coordinator, 'S79');
          });

          test(
            'then it prints its status and people, its patch, its steps and its brief.',
            () {
              expect(printed, [
                'unit S79 · Reviewed · in review, round 1 · standard: '
                    'server-implementer, reviewed by server-reviewer',
                'patch ${world.directory}/units/${coordinator.chatId}/'
                    'S79.r1.patch · sha256 ${unit.patchSha}',
                'steps:',
                '  <time> added by coordinator',
                '  <time> started by server-implementer',
                '  <time> done by server-implementer, round 1',
                '',
                '- **S79. Reviewed** (a made-up unit)',
                '  Build it.',
              ]);
            },
          );
        });
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
