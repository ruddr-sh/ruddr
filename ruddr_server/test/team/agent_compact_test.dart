import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../units/support/unit_world.dart';
import 'support/team_support.dart';

/// `ruddr agent compact` through the team (S165): an agent compacts itself,
/// a coordinator its member, each keeping the focus it names, at its
/// turn's end; a member names no one but itself.
void main() {
  withServerpod('Compacting an agent of the team', (sessionBuilder, _) {
    late UnitWorld world;

    setUp(() async {
      world = await UnitWorld.start(sessionBuilder);
      // As `run` wires them: the team compacts through the compactor.
      world.chats.team.compactor = world.compactor;
    });

    group(
      'Given a coordinator and its member server-implementer, resting after the turn its task started,',
      () {
        late Teammate coordinator;
        late Teammate member;
        late String task;

        setUp(() async {
          coordinator = await world.coordinator();
          member = await world.member(
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
          task = world.typedInto(member).single;
        });

        group(
          'when the coordinator compacts server-implementer with the focus "S165 in hand.",',
          () {
            late String line;

            setUp(() async {
              line = await world.chats.team.compact(
                coordinator.token,
                'server-implementer',
                'S165 in hand.',
              );
              await until(() => world.typedInto(member).length > 1);
            });

            test(
              'then the coordinator reads that server-implementer compacts at its turn\'s end, in its chat.',
              () {
                expect(
                  line,
                  'server-implementer compacts at its turn\'s end, chat '
                  '${member.chatId}',
                );
              },
            );

            test(
              'then /compact goes into server-implementer after its task, with the focus.',
              () {
                expect(world.typedInto(member), [
                  task,
                  '/compact S165 in hand.',
                ]);
              },
            );
          },
        );

        group(
          'when its coordinator mails it "Go on.", it works, compacts itself with the focus "S165 in hand.", its coordinator mails it "Then this.", its turn ends, and it then works on its /compact and rests,',
          () {
            late String line;
            late List<String> beforeItsEnd;

            setUp(() async {
              await world.chats.team.send(
                coordinator.token,
                'server-implementer',
                'Go on.',
              );
              await world.status(member, 'working');
              line = await world.chats.team.compact(
                member.token,
                null,
                'S165 in hand.',
              );
              await world.chats.team.send(
                coordinator.token,
                'server-implementer',
                'Then this.',
              );
              beforeItsEnd = world.typedInto(member);
              await world.endTurn(member);
              await world.status(member, 'idle');
              await until(() => world.typedInto(member).length > 2);
              await world.status(member, 'working');
              await world.status(member, 'idle');
              await until(() => world.typedInto(member).length > 3);
            });

            test(
              'then server-implementer reads that it compacts at this turn\'s end, in its chat.',
              () {
                expect(
                  line,
                  'you compact at this turn\'s end, chat ${member.chatId}',
                );
              },
            );

            test('then "Then this." waits while its turn runs.', () {
              expect(beforeItsEnd, [task, 'Go on.']);
            });

            test(
              'then /compact goes in with the focus before "Then this.".',
              () {
                expect(world.typedInto(member), [
                  task,
                  'Go on.',
                  '/compact S165 in hand.',
                  'Then this.',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator and its members server-implementer and server-reviewer, each resting after the turn its task started,',
      () {
        late Teammate implementer;
        late Teammate reviewer;
        late String reviewerTask;

        setUp(() async {
          final coordinator = await world.coordinator();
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
          reviewerTask = world.typedInto(reviewer).single;
        });

        group('when server-implementer compacts server-reviewer,', () {
          late Object? refused;
          late List<String> typed;

          setUp(() async {
            refused = await failureOf(
              () => world.chats.team.compact(
                implementer.token,
                'server-reviewer',
                'S165 in hand.',
              ),
            );
            typed = world.typedInto(reviewer);
          });

          test(
            'then it is refused: only the coordinator compacts another of the team.',
            () {
              expect(
                refused,
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                    .having(
                      (e) => e.message,
                      'message',
                      'only your coordinator compacts another of your team',
                    ),
              );
            },
          );

          test('then nothing goes into server-reviewer after its task.', () {
            expect(typed, [reviewerTask]);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
