import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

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
/// its way by it (A368). The chats are made up.
void main() {
  withServerpod(
    'A goal or a loop sent with its id',
    (builder, _) {
      /// An idle Claude chat in [world], its transcript named [session];
      /// returns it and its transcript's path (mechanics only).
      Future<(AgentView, String)> idleIn(
        ChatWorld world,
        String session,
      ) async {
        final agent = await world.launch();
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
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
