import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../units/support/unit_world.dart';
import 'support/team_support.dart';

/// `ruddr agent compact` through the team's endpoint (S165, S175): a
/// coordinator compacts its member by name, keeping the focus it names, at
/// the member's turn's end, what comes for it meanwhile going in after. No
/// agent compacts itself (rollback/p1 A): a member's call is refused, and
/// a coordinator's naming none.
void main() {
  withServerpod('Compacting an agent of the team', (sessionBuilder, endpoints) {
    late UnitWorld world;

    setUp(() async {
      world = await UnitWorld.start(sessionBuilder);
      // As `run` wires them: the endpoint reaches the team, which compacts
      // through the compactor.
      world.chats.team.compactor = world.compactor;
      RuddrServices.team = world.chats.team;
      addTearDown(() => RuddrServices.team = null);
    });

    /// The compactions recorded for [teammate]'s chat.
    Future<List<Compaction>> compactionsOf(Teammate teammate) =>
        Compaction.db.find(
          sessionBuilder.build(),
          where: (t) => t.chatId.equals(teammate.chatId),
        );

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
          'when the coordinator compacts server-implementer with the focus "S175 in hand.",',
          () {
            late String line;

            setUp(() async {
              line = await endpoints.team.compact(
                sessionBuilder,
                coordinator.token,
                'server-implementer',
                'S175 in hand.',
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
                  '/compact S175 in hand.',
                ]);
              },
            );
          },
        );

        group(
          'when its coordinator mails it "Go on.", it works, its coordinator compacts it with the focus "S175 in hand." and mails it "Then this.", its turn ends at 40,000 tokens, and it then works on its /compact, its compaction line comes, to 8,000 tokens, and it rests,',
          () {
            late List<String> beforeItsEnd;
            late List<String> whileItCompacts;
            late List<(CompactionCause?, int?, int?)> lines;

            setUp(() async {
              await world.chats.team.send(
                coordinator.token,
                'server-implementer',
                'Go on.',
              );
              await world.status(member, 'working');
              await endpoints.team.compact(
                sessionBuilder,
                coordinator.token,
                'server-implementer',
                'S175 in hand.',
              );
              await world.chats.team.send(
                coordinator.token,
                'server-implementer',
                'Then this.',
              );
              beforeItsEnd = world.typedInto(member);
              await world.endTurn(member, tokens: 40000);
              await world.status(member, 'idle');
              await until(() => world.typedInto(member).length > 2);
              await world.status(member, 'working');
              whileItCompacts = world.typedInto(member);
              await world.compactionLine(member, before: 40000, after: 8000);
              await world.status(member, 'idle');
              await until(() => world.typedInto(member).length > 3);
              lines = await world.compactionLinesOf(member);
            });

            test('then "Then this." waits while its turn runs.', () {
              expect(beforeItsEnd, [task, 'Go on.']);
            });

            test(
              'then "Then this." still waits once /compact went in, while it compacts.',
              () {
                expect(whileItCompacts, [
                  task,
                  'Go on.',
                  '/compact S175 in hand.',
                ]);
              },
            );

            test(
              'then /compact goes in with the focus before "Then this.".',
              () {
                expect(world.typedInto(member), [
                  task,
                  'Go on.',
                  '/compact S175 in hand.',
                  'Then this.',
                ]);
              },
            );

            test(
              'then its compaction line is the agent\'s ask, from 40,000 tokens to 8,000.',
              () {
                expect(lines, [(CompactionCause.agent, 40000, 8000)]);
              },
            );
          },
        );

        group(
          'when server-implementer compacts itself, naming none, and its coordinator then mails it "Then this.",',
          () {
            late Object? refused;
            late List<Compaction> recorded;

            setUp(() async {
              refused = await failureOf(
                () => endpoints.team.compact(
                  sessionBuilder,
                  member.token,
                  null,
                  'S175 in hand.',
                ),
              );
              recorded = await compactionsOf(member);
              await world.chats.team.send(
                coordinator.token,
                'server-implementer',
                'Then this.',
              );
              await until(() => world.typedInto(member).length > 1);
            });

            test(
              'then it is refused: only its coordinator compacts members, by name.',
              () {
                expect(
                  refused,
                  isA<AgentException>()
                      .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                      .having(
                        (e) => e.message,
                        'message',
                        'only your coordinator compacts members, by name: '
                            '`ruddr agent compact <name>`',
                      ),
                );
              },
            );

            test('then no compaction of server-implementer is recorded.', () {
              expect(recorded, isEmpty);
            });

            test(
              'then "Then this." alone goes into server-implementer after its task.',
              () {
                expect(world.typedInto(member), [task, 'Then this.']);
              },
            );
          },
        );

        group('when the coordinator compacts, naming none,', () {
          late Object? refused;
          late List<Compaction> recorded;

          setUp(() async {
            refused = await failureOf(
              () => endpoints.team.compact(
                sessionBuilder,
                coordinator.token,
                null,
                'S175 in hand.',
              ),
            );
            recorded = await compactionsOf(coordinator);
          });

          test(
            'then it is refused: no agent compacts itself, and the coordinator names its member.',
            () {
              expect(
                refused,
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                    .having(
                      (e) => e.message,
                      'message',
                      'no agent compacts itself: name your member, '
                          '`ruddr agent compact <name>`',
                    ),
              );
            },
          );

          test('then no compaction of the coordinator is recorded.', () {
            expect(recorded, isEmpty);
          });
        });
      },
    );

    group(
      'Given a coordinator and its members server-implementer and server-reviewer, each resting after the turn its task started,',
      () {
        late Teammate coordinator;
        late Teammate implementer;
        late Teammate reviewer;
        late String reviewerTask;

        setUp(() async {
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
          reviewerTask = world.typedInto(reviewer).single;
        });

        group(
          'when server-implementer compacts server-reviewer, and their coordinator then mails server-reviewer "Then this.",',
          () {
            late Object? refused;
            late List<Compaction> recorded;

            setUp(() async {
              refused = await failureOf(
                () => endpoints.team.compact(
                  sessionBuilder,
                  implementer.token,
                  'server-reviewer',
                  'S175 in hand.',
                ),
              );
              recorded = await compactionsOf(reviewer);
              await world.chats.team.send(
                coordinator.token,
                'server-reviewer',
                'Then this.',
              );
              await until(() => world.typedInto(reviewer).length > 1);
            });

            test(
              'then it is refused: only the coordinator compacts members, by name.',
              () {
                expect(
                  refused,
                  isA<AgentException>()
                      .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                      .having(
                        (e) => e.message,
                        'message',
                        'only your coordinator compacts members, by name: '
                            '`ruddr agent compact <name>`',
                      ),
                );
              },
            );

            test('then no compaction of server-reviewer is recorded.', () {
              expect(recorded, isEmpty);
            });

            test(
              'then "Then this." alone goes into server-reviewer after its task.',
              () {
                expect(world.typedInto(reviewer), [reviewerTask, 'Then this.']);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
