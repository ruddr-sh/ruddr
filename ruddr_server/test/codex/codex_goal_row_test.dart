import 'package:ruddr_server/src/agents/agent_service.dart' show LiveLine;
import 'package:ruddr_server/src/chats/chat_goals.dart';
import 'package:ruddr_server/src/chats/met_goals.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show codexCommandOutput, codexPrompt, codexReply, codexTurnEnd;
import '../chats/support/pause_chats.dart' show noEarlierChats;
import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/codex_goals.dart';

/// A Codex chat's goal as its own database alone tells it (S534; goals.md, *It
/// stands on the box's head*, *The thread tells each step*): Codex stops it at
/// its budget with no line to say so, and its agent's script may print nothing
/// as it meets it. Its strip moves all the same, and its thread closes it.
void main() {
  withServerpod(
    'A Codex goal its database alone tells',
    (builder, _) {
      /// When the goal was set.
      final set = DateTime.utc(2026, 12, 26, 14, 30);
      late CodexGoals goals;
      late PauseWorld world;
      late ReadsAside reads;
      late MetGoals met;
      late ChatGoals chatGoals;
      late AgentView agent;
      late String session;

      /// The lines the server showed in the chat's thread as they came.
      late List<LiveLine> shown;

      Future<T> withSession<T>(Future<T> Function(Session session) action) =>
          action(builder.build());

      /// The chats' goals over [world], as `run` reads them (mechanics only).
      Future<void> readsGoals() async {
        met = MetGoals(
          withSession: withSession,
          tellLine: world.agents.tellLine,
        );
        await met.start();
        chatGoals = ChatGoals(
          read: world.transcripts.goals,
          heldAt: (chatIds) =>
              world.agents.goalsHeldAt(chatIds, aside: reads.run),
          met: met,
          every: const Duration(milliseconds: 50),
        );
        addTearDown(chatGoals.close);
      }

      setUp(() async {
        await noEarlierChats(builder);
        reads = ReadsAside(log: printOnFailure);
        addTearDown(reads.close);
        goals = await CodexGoals.start();
        world = await PauseWorld.start(
          builder,
          homes: {AgentKind.codex: goals.home},
        );
        session = 's534-row-${DateTime.now().microsecondsSinceEpoch}';
        shown = [];
        final showing = world.agents.liveLines
            .where((live) => live.line.goalLine != null)
            .listen(shown.add);
        addTearDown(showing.cancel);
        await readsGoals();
        agent = await codexIn(world, session: session, state: 'idle');
      });

      group(
        'Given a Codex chat whose goal "The build is green", with a budget of 4,000 tokens, stands working, as last read,',
        () {
          setUp(() async {
            goals.put(
              session,
              objective: 'The build is green',
              status: 'active',
              setAt: set,
              tokens: 3100,
              budget: 4000,
            );
            await chatGoals.readNow(agent.chatId);
          });

          test(
            'when Codex stops it over its budget, at 12,508 tokens, writing no line, '
            'then it stands over its budget, with both, taking Clear alone.',
            () async {
              goals.put(
                session,
                objective: 'The build is green',
                status: 'budget_limited',
                setAt: set,
                changedAt: set.add(const Duration(minutes: 3)),
                tokens: 12508,
                budget: 4000,
              );
              await chatGoals.moved
                  .firstWhere((chatId) => chatId == agent.chatId)
                  .timeout(hangAfter);

              final goal = chatGoals.standOf(agent.chatId)?.goal;
              expect(
                [goal?.state, goal?.tokens, goal?.budget, ...?goal?.actions],
                [ChatGoalState.overBudget, 12508, 4000, GoalAction.clear],
              );
            },
          );
        },
      );

      group(
        'Given two Codex chats whose goals "The build is green" and "The docs are read", with a budget of 4,000 tokens each, stand working, as last read,',
        () {
          late AgentView other;
          late List<int> moved;

          setUp(() async {
            other = await codexIn(
              world,
              session: '$session-docs',
              state: 'idle',
            );
            goals
              ..put(
                session,
                objective: 'The build is green',
                status: 'active',
                setAt: set,
                tokens: 3100,
                budget: 4000,
              )
              ..put(
                '$session-docs',
                objective: 'The docs are read',
                status: 'active',
                setAt: set,
                tokens: 200,
                budget: 4000,
              );
            await chatGoals.readNow(agent.chatId);
            await chatGoals.readNow(other.chatId);
            moved = [];
            final moves = chatGoals.moved.listen(moved.add);
            addTearDown(moves.cancel);
          });

          group(
            'when Codex stops the first over its budget, writing no line,',
            () {
              setUp(() async {
                goals.put(
                  session,
                  objective: 'The build is green',
                  status: 'budget_limited',
                  setAt: set,
                  changedAt: set.add(const Duration(minutes: 3)),
                  tokens: 12508,
                  budget: 4000,
                );
                await until(() => moved.isNotEmpty, what: 'a goal\'s move');
              });

              test(
                'then the first stands over its budget, and the second works on.',
                () {
                  expect(
                    [
                      for (final chatId in [agent.chatId, other.chatId])
                        chatGoals.standOf(chatId)?.goal?.state,
                    ],
                    [ChatGoalState.overBudget, ChatGoalState.working],
                  );
                },
              );

              test('then the first alone is told to have moved.', () {
                expect(moved, [agent.chatId]);
              });
            },
          );
        },
      );

      group(
        'Given a Codex chat whose agent met its goal "The build is green" at 14:33:20, after 200 seconds and 41,200 tokens, its script printing nothing of it, in a turn that goes on,',
        () {
          final metAt = set.add(const Duration(minutes: 3, seconds: 20));
          final ended = set.add(const Duration(minutes: 3, seconds: 40));

          setUp(() async {
            goals.put(
              session,
              objective: 'The build is green',
              status: 'complete',
              setAt: set,
              changedAt: metAt,
              tokens: 41200,
              seconds: 200,
            );
            await appendLines(transcriptOf(world, agent), [
              codexTurnStarts(set),
              codexGoalTurn('t1', set),
              codexCommandOutput('call-1', 'done', metAt),
            ]);
          });

          /// Ends that turn at 14:33:40, and reads the chat's goal (mechanics
          /// only).
          Future<void> turnEnds() async {
            await appendLines(transcriptOf(world, agent), [
              codexReply('r1', 'The build is green.', ended),
              codexTurnEnd(ended),
            ]);
            await chatGoals.readNow(agent.chatId);
          }

          test(
            'when its goal is read, '
            'then no line of its thread says it met yet, as one its script prints may come.',
            () async {
              await chatGoals.readNow(agent.chatId);

              expect(met.linesOf(agent.chatId), isEmpty);
            },
          );

          group('when the turn ends at 14:33:40,', () {
            setUp(turnEnds);

            test(
              'then a line of its thread closes it there, met by its agent, with its time and its tokens.',
              () {
                expect(
                  [
                    for (final line in met.linesOf(agent.chatId))
                      (
                        line.at,
                        line.goalLine?.step,
                        line.goalLine?.by,
                        line.goalLine?.durationMs,
                        line.goalLine?.tokens,
                      ),
                  ],
                  [(ended, GoalStep.met, GoalActor.agent, 200000, 41200)],
                );
              },
            );

            test('then the open thread is shown that line, once.', () {
              expect(
                [for (final live in shown) live.line.id],
                [for (final line in met.linesOf(agent.chatId)) line.id],
              );
            });
          });

          test(
            'when the turn ends, the server starts again, and your next turn ends, '
            'then its thread has that line once still.',
            () async {
              await turnEnds();
              await readsGoals();
              final next = ended.add(const Duration(minutes: 5));
              await appendLines(transcriptOf(world, agent), [
                codexTurnStarts(next),
                codexPrompt('p2', 'Thanks.', next),
                codexReply('r2', 'Any time.', next),
                codexTurnEnd(next),
              ]);
              await chatGoals.readNow(agent.chatId);

              expect(
                [for (final line in met.linesOf(agent.chatId)) line.at],
                [ended],
              );
            },
          );

          test(
            'when the turn ends and your next one does too, before the server read either, '
            'then its thread has that line as it was met, and the open one is shown none, whose end is past it.',
            () async {
              final next = ended.add(const Duration(minutes: 5));
              await appendLines(transcriptOf(world, agent), [
                codexTurnEnd(ended),
                codexTurnStarts(next),
                codexPrompt('p2', 'Thanks.', next),
                codexReply('r2', 'Any time.', next),
                codexTurnEnd(next),
              ]);
              await chatGoals.readNow(agent.chatId);

              expect(
                [
                  [for (final line in met.linesOf(agent.chatId)) line.at],
                  shown,
                ],
                [
                  [metAt],
                  isEmpty,
                ],
              );
            },
          );

          test(
            'when the turn ends, and the chat is deleted, '
            'then nothing of that line is kept.',
            () async {
              await turnEnds();
              await world.agents.forget([agent.chatId]);

              final kept = await withSession(
                (session) => MetGoal.db.count(
                  session,
                  where: (t) => t.chatId.equals(agent.chatId),
                ),
              );
              expect(kept, 0);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
