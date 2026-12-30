import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/pull_world.dart' show claudeScreen;
import '../hc/support/unsure_answers.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// Claude's Haiku and Opus, at low and high.
const listed = '''
claude:
  models:
    Haiku: claude-haiku-5-5
    Opus: claude-opus-5-5
  efforts: [low, high]
''';

/// What a pick of Opus types into Claude first.
const command = '/model claude-opus-5-5';

/// A command Ruddr types by itself, as a pick's, may stay in its agent's box, its
/// Enter lost, as a message of yours may (S853). Its Enter goes again, and only
/// while the box holds that command and nothing else: with words of yours beside
/// it, only you press Enter. A window's goes so too (window_reach_test.dart).
void main() {
  withServerpod(
    'A command Ruddr typed, left in its agent\'s box',
    (builder, _) {
      group(
        'Given an idle Claude chat on Haiku · low, whose agent takes what a pick types once its Enter comes,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: unhurried,
              // No watch of its box ends by its time, however slow the machine.
              pasteHold: const Duration(minutes: 1),
            );
            agent = await claudeIn(
              world,
              session: 's853-pick-${DateTime.now().microsecondsSinceEpoch}',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            takesPicks(world, agent);
          });

          /// Has its box keep the pick's /model as [box] shows it, its Enter lost,
          /// until another comes (mechanics only).
          void keeps(String box) {
            final terminals = world.terminals;
            final takes = terminals.answeringSend!;
            terminals
              ..screens[agent.id] = claudeScreen('')
              ..answeringSend = (terminal, text) {
                if (text != command) return takes(terminal, text);
                terminals.screens[terminal] = claudeScreen(box);
              }
              ..onKeys = (terminal, keys) {
                terminals.screens[terminal] = claudeScreen('');
                return takes(terminal, command);
              };
          }

          /// Waits until its chat says what it runs on from here (mechanics only).
          Future<void> untilTaken() => until(
            () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
            what: 'the pick taken',
          );

          test(
            'when you pick Opus at high, and its box keeps the pick\'s /model, '
            'then its Enter goes again, once, and it takes the pick.',
            () async {
              keeps(command);
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await untilTaken();

              expect(
                [
                  ...world.terminals.pressed,
                  world.list.rowOf(agent.chatId)?.runsOn?.model,
                ],
                ['${agent.id} enter', 'Opus'],
              );
            },
          );

          test(
            'when you pick Opus at high, hc types the pick\'s /model and can\'t tell of it, and its box keeps it, '
            'then its Enter goes again, once, and it takes the pick.',
            () async {
              keeps(command);
              nextUnsure(
                world.core,
                (method, params) =>
                    typing(method, params) && params['text'] == command,
                does: true,
              );
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await untilTaken();

              expect(
                [
                  ...world.terminals.pressed,
                  world.list.rowOf(agent.chatId)?.runsOn?.model,
                ],
                ['${agent.id} enter', 'Opus'],
              );
            },
          );

          test(
            'when you pick Opus at high, its box keeps the pick\'s /model with "and the tests" that you typed after it, and Ruddr types /effort high next, '
            'then no Enter is pressed.',
            () async {
              keeps('$command and the tests');
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await until(
                () => world.typedInto(agent.id).contains(command),
                what: 'the pick typed',
              );
              // It goes in once the look at the box is over.
              await world.agents.typeWhenReady(
                agent.id,
                () => '/effort high',
                ready: () => true,
              );

              expect(world.terminals.pressed, isEmpty);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
