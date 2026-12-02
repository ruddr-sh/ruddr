import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// A message of yours the app sends with its id is typed once, through a
/// restart (S301; startup.md, *A message is on its way until a caught-up
/// server confirms or refuses it*): a send of an id sent before types
/// nothing and answers as the first did; one the server refused leaves no
/// id, and goes again.
void main() {
  withServerpod('A send typed once by its id', (builder, _) {
    group('Given an idle Claude chat,', () {
      late PauseWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await PauseWorld.start(builder);
        (agent, _) = await idleChat(world, 'send-once-twice');
      });

      group(
        'when you send "Fix the parser" with the id app-1, and send it again with app-1,',
        () {
          late List<bool> answers;

          setUpAll(() async {
            answers = [
              await world.agents.sendToChat(
                agent.chatId,
                'Fix the parser',
                sendId: 'app-1',
              ),
              await world.agents.sendToChat(
                agent.chatId,
                'Fix the parser',
                sendId: 'app-1',
              ),
            ];
          });

          test('then it is typed into its agent once.', () {
            expect(world.typedInto(agent.id), ['Fix the parser']);
          });

          test(
            'then both sends answer that it went in, waiting for nothing.',
            () {
              expect(answers, [false, false]);
            },
          );
        },
      );
    });

    group(
      'Given an idle Claude chat you sent "Fix the parser" with the id app-2, and the server started again,',
      () {
        late PauseWorld after;
        late AgentView agent;

        setUpAll(() async {
          final before = await PauseWorld.start(builder);
          (agent, _) = await idleChat(before, 'send-once-restart');
          await before.agents.sendToChat(
            agent.chatId,
            'Fix the parser',
            sendId: 'app-2',
          );
          await before.close();
          after = await PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
          );
          await until(
            () => after.agents.agents.containsKey(agent.id),
            what: 'the agent in the new server\'s fleet',
          );
        });

        test(
          'when the app sends it again with app-2, as its answer was lost, '
          'then nothing more is typed into its agent.',
          () async {
            await after.agents.sendToChat(
              agent.chatId,
              'Fix the parser',
              sendId: 'app-2',
            );

            expect(after.typedInto(agent.id), ['Fix the parser']);
          },
        );
      },
    );

    group('Given an idle Claude chat whose hc refuses what\'s typed,', () {
      late PauseWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await PauseWorld.start(builder);
        (agent, _) = await idleChat(world, 'send-once-refused');
        world.terminals.refuseSend = 'unavailable';
      });

      group(
        'when you send "Fix the parser" with the id app-3, refused, then send it again with app-3 once hc takes it,',
        () {
          late Object? refused;
          late bool answer;

          setUpAll(() async {
            try {
              await world.agents.sendToChat(
                agent.chatId,
                'Fix the parser',
                sendId: 'app-3',
              );
              refused = null;
            } on AgentException catch (error) {
              refused = error;
            }
            world.terminals.refuseSend = null;
            answer = await world.agents.sendToChat(
              agent.chatId,
              'Fix the parser',
              sendId: 'app-3',
            );
          });

          test('then the first send is refused.', () {
            expect(refused, isA<AgentException>());
          });

          test(
            'then the second goes to its agent too, as hc took nothing the first time.',
            () {
              expect(
                [world.typedInto(agent.id), answer],
                [
                  ['Fix the parser', 'Fix the parser'],
                  false,
                ],
              );
            },
          );
        },
      );
    });

    group(
      'Given an idle Claude chat whose hc types what\'s sent, then loses its connection before it answers,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late Completer<void> typed;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          (agent, _) = await idleChat(world, 'send-once-lost');
          typed = Completer();
          final answers = Completer<void>();
          addTearDown(() {
            if (!answers.isCompleted) answers.complete();
          });
          world.terminals.answeringSend = (terminal, text) async {
            if (text != 'Fix the parser' || typed.isCompleted) return;
            typed.complete();
            await answers.future;
          };
        });

        group(
          'when you send "Fix the parser" with the id app-4, its answer lost, then send it again with app-4 once hc is back,',
          () {
            late Object? lost;

            setUpAll(() async {
              final first = world.agents.sendToChat(
                agent.chatId,
                'Fix the parser',
                sendId: 'app-4',
              );
              await untilDone(typed.future, 'hc to type it');
              await world.core.down();
              try {
                await first;
                lost = null;
              } on AgentException catch (error) {
                lost = error.kind;
              }
              await world.core.listen();
              await until(
                () => world.agents.gateway.connected,
                what: 'hc back',
              );
              await world.agents.sendToChat(
                agent.chatId,
                'Fix the parser',
                sendId: 'app-4',
              );
            });

            test('then the first send fails, hc out of reach.', () {
              expect(lost, AgentErrorKind.unavailable);
            });

            test(
              'then it is typed into its agent once, as hc may have taken it the first time.',
              () {
                expect(world.typedInto(agent.id), ['Fix the parser']);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
