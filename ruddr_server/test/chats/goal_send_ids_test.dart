import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../codex/support/codex_goals.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/goal_lines.dart'
    show claudeGoalStatus, claudeLoopCommand, claudeLoopCommandMessageFirst;
import 'support/chat_world.dart';
import 'support/sends.dart' show fateOnce, writeLines;

/// A `/goal` or a `/loop` you set from the box, sent with its send's id
/// (S531; goals.md, What you set shows as your message): its agent writes
/// no line of its words, but its own trace of it, Claude's `goal_status`
/// or its `/loop` command's line, which proves it typed by the command it
/// stands for (S529, D2; GoalLine.typedAs) and comes back as your message
/// carrying that id, as the app takes the landed copy of what it showed on
/// its way by it (A368). So does the line of a goal's Clear, which tells it from
/// the clear Codex writes itself as you set a goal over another (S534). The
/// chats are made up.
void main() {
  /// Each goal's step among [items] and the id of the send it proved.
  List<(GoalStep, String?)> goalSends(List<ChatItem> items) => [
    for (final item in items)
      if (item.goalLine case final line?) (line.step, item.sendId),
  ];

  withServerpod(
    'A goal or a loop sent with its id',
    (builder, _) {
      /// An idle chat in [world] with [kind], Claude unless given, its
      /// transcript named [session]; returns it and its transcript's path
      /// (mechanics only).
      Future<(AgentView, String)> idleIn(
        ChatWorld world,
        String session, {
        AgentKind kind = AgentKind.claude,
      }) async {
        final agent = await world.launch(kind: kind);
        final path = await world.recordFor(agent, const [], session: session);
        world.terminals.status(agent.id, 'idle');
        await until(
          () =>
              world.agents.recordOf(agent.chatId)?.liveTerminal?.status ==
              AgentState.idle,
          what: 'its terminal idle',
        );
        return (agent, path);
      }

      group(
        'Given an idle Claude chat, "/goal The nightly build is green" sent from the box with the id goal-1, then Claude\'s goal_status setting that goal, as Claude records it,',
        () {
          const condition = 'The nightly build is green';
          late SendFate fate;
          late ChatItem line;

          setUpAll(() async {
            final world = await ChatWorld.start(builder);
            final (agent, path) = await idleIn(world, 'goal-send-1');
            await world.agents.sendToChat(
              agent.chatId,
              '/goal $condition',
              sendId: 'goal-1',
            );
            // Its line comes after it was typed, as Claude writes it.
            final at = DateTime.now().toUtc();
            await writeLines(path, [
              claudeGoalStatus(
                'goal-line-1',
                at,
                condition: condition,
                met: false,
                sentinel: true,
              ),
            ]);
            fate = await fateOnce(world, 'goal-1', SendFateKind.typed);
            line = (await world.transcripts.page(
              agent.chatId,
            )).items.singleWhere((item) => item.id == 'goal-line-1');
          });

          test(
            'then the send goal-1 is typed, by that line.',
            () {
              expect(fate.chatItemId, 'goal-line-1');
            },
          );

          test(
            'then that line is your message, its condition its words, set as a goal, carrying the id goal-1.',
            () {
              expect(
                (
                  line.kind,
                  line.text,
                  line.goalLine?.step,
                  line.goalLine?.loop,
                  line.sendId,
                ),
                (
                  ChatItemKind.userText,
                  condition,
                  GoalStep.started,
                  false,
                  'goal-1',
                ),
              );
            },
          );
        },
      );

      group(
        'Given an idle Claude chat, "/loop 5m Check the nightly build" sent from the box with the id loop-1, then Claude\'s line of that command, as Claude records it,',
        () {
          const words = 'Check the nightly build';
          late SendFate fate;
          late ChatItem line;

          setUpAll(() async {
            final world = await ChatWorld.start(builder);
            final (agent, path) = await idleIn(world, 'loop-send-1');
            await world.agents.sendToChat(
              agent.chatId,
              '/loop 5m $words',
              sendId: 'loop-1',
            );
            // Its line comes after it was typed, as Claude writes it.
            final at = DateTime.now().toUtc();
            await writeLines(path, [
              claudeLoopCommand('loop-line-1', '5m $words', at),
            ]);
            fate = await fateOnce(world, 'loop-1', SendFateKind.typed);
            line = (await world.transcripts.page(
              agent.chatId,
            )).items.singleWhere((item) => item.id == 'loop-line-1');
          });

          test(
            'then the send loop-1 is typed, by that line.',
            () {
              expect(fate.chatItemId, 'loop-line-1');
            },
          );

          test(
            'then that line is your message, the loop\'s words its words, set as a loop every 5 minutes, carrying the id loop-1.',
            () {
              expect(
                (
                  line.kind,
                  line.text,
                  line.goalLine?.step,
                  line.goalLine?.everySeconds,
                  line.sendId,
                ),
                (
                  ChatItemKind.userText,
                  words,
                  GoalStep.started,
                  300,
                  'loop-1',
                ),
              );
            },
          );
        },
      );

      group(
        'Given an idle Claude chat, '
        'when "/loop 5m Check the nightly build" is sent from the box with the id loop-2 and Claude writes that command\'s line, its tags message first, as Claude 2.1.353 does,',
        () {
          const words = 'Check the nightly build';
          late SendFate fate;
          late ChatItem line;

          setUpAll(() async {
            final world = await ChatWorld.start(builder);
            final (agent, path) = await idleIn(world, 'loop-send-2');
            await world.agents.sendToChat(
              agent.chatId,
              '/loop 5m $words',
              sendId: 'loop-2',
            );
            // Its line comes after it was typed, as Claude writes it.
            final at = DateTime.now().toUtc();
            await writeLines(path, [
              claudeLoopCommandMessageFirst('loop-line-2', '5m $words', at),
            ]);
            fate = await fateOnce(world, 'loop-2', SendFateKind.typed);
            line = (await world.transcripts.page(
              agent.chatId,
            )).items.singleWhere((item) => item.id == 'loop-line-2');
          });

          test('then the send loop-2 is typed, by that line (L473).', () {
            expect(fate.chatItemId, 'loop-line-2');
          });

          test(
            'then that line is your message, the loop\'s words its words, set as a loop every 5 minutes, carrying the id loop-2 (L473).',
            () {
              expect(
                (
                  line.kind,
                  line.text,
                  line.goalLine?.step,
                  line.goalLine?.everySeconds,
                  line.sendId,
                ),
                (
                  ChatItemKind.userText,
                  words,
                  GoalStep.started,
                  300,
                  'loop-2',
                ),
              );
            },
          );
        },
      );

      group(
        'Given an idle Codex chat whose goal the strip\'s Clear cleared, "/goal clear" sent with the id clear-1, and "/goal The docs are current" sent from the box right after with the id goal-2, each as Codex records it,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUp(() async {
            world = await ChatWorld.start(builder);
            final (chat, path) = await idleIn(
              world,
              'goal-clear-1',
              kind: AgentKind.codex,
            );
            agent = chat;
            await world.agents.sendToChat(
              agent.chatId,
              '/goal clear',
              sendId: 'clear-1',
            );
            // Each line comes after its command was typed, as Codex writes it.
            await writeLines(path, [
              codexGoalNoteLine(
                'clear-line',
                'User cleared the goal.',
                DateTime.now().toUtc(),
              ),
            ]);
            await fateOnce(world, 'clear-1', SendFateKind.typed);
            await world.agents.sendToChat(
              agent.chatId,
              '/goal The docs are current',
              sendId: 'goal-2',
            );
            await writeLines(path, [
              codexGoalUpdated(
                DateTime.now().toUtc(),
                objective: 'The docs are current',
                status: 'active',
              ),
            ]);
            await fateOnce(world, 'goal-2', SendFateKind.typed);
          });

          test(
            'when a page of its thread is read, '
            'then the clear\'s line carries the id clear-1, and your goal goal-2.',
            () async {
              final items = (await world.transcripts.page(agent.chatId)).items;

              expect(goalSends(items), [
                (GoalStep.cleared, 'clear-1'),
                (GoalStep.started, 'goal-2'),
              ]);
            },
          );

          test(
            'when the server starts again two days later and a page of its thread is read, '
            'then the clear\'s line still carries the id clear-1: its record is kept as long as its chat.',
            () async {
              await world.close();
              final after = await ChatWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
                now: () => DateTime.now().toUtc().add(const Duration(days: 2)),
              );
              await until(
                () => after.list.caughtUp(agent.chatId),
                what: 'the chat caught up',
              );

              final items = (await after.transcripts.page(agent.chatId)).items;

              expect(
                goalSends(items),
                contains((GoalStep.cleared, 'clear-1')),
              );
            },
          );
        },
      );

      test(
        'Given an idle Codex chat with a goal, '
        'when "/goal The docs are current" is sent over it from the box with the id goal-3 and Codex records it, its own clear of the one before 20 ms ahead, '
        'then that clear carries no id, and your goal goal-3.',
        () async {
          final world = await ChatWorld.start(builder);
          final (agent, path) = await idleIn(
            world,
            'goal-over-1',
            kind: AgentKind.codex,
          );

          await world.agents.sendToChat(
            agent.chatId,
            '/goal The docs are current',
            sendId: 'goal-3',
          );
          final cleared = DateTime.now().toUtc();
          await writeLines(path, [
            codexGoalNoteLine('own-clear', 'User cleared the goal.', cleared),
            codexGoalUpdated(
              cleared.add(const Duration(milliseconds: 20)),
              objective: 'The docs are current',
              status: 'active',
            ),
          ]);
          await fateOnce(world, 'goal-3', SendFateKind.typed);

          final items = (await world.transcripts.page(agent.chatId)).items;
          expect(goalSends(items), [
            (GoalStep.cleared, null),
            (GoalStep.started, 'goal-3'),
          ]);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
