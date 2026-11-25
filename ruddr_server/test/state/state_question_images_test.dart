import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show pngBytes, pngImage;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// The session a pause keeps of the coordinator's.
const session = '5d0c7a21-0000-4000-8000-000000000024';

/// Your questions' images on a block (S192), as a note's on a decision are
/// (S84): kept with the chat's images, named in the thread's entry, and
/// given to its agent in the question's line, the words holding `[image N]`
/// where each stood, the line naming each by its place among the message's
/// images (S97), and each image's path on a line of its own after them.
void main() {
  withServerpod(
    "Your questions' images on a block",
    (sessionBuilder, _) {
      group(
        'Given a coordinator whose s24 "S24 · Pause one agent" is at v1, its agent idle, and the app watching its state,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;

          /// Where the chat's image [id] is kept.
          String keptAt(String id) =>
              '${world.directory}/images/${coordinator.chatId}/$id';

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime.utc(2026, 11, 9, 17, 2),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: 'Through the gate, in review',
            );
            world.chats.terminals.status(coordinator.agent.id, 'idle');
            await until(
              () =>
                  world
                      .chats
                      .agents
                      .agents[coordinator.agent.id]
                      ?.status
                      ?.state ==
                  AgentState.idle,
            );
            events = await world.watching(coordinator.chatId);
          });

          group('when you ask "Like [image 1]?" on s24 at 17:30 with red.png,', () {
            late StateEntry asked;
            late StateBlockView whole;

            setUp(() async {
              world.clock = DateTime.utc(2026, 11, 9, 17, 30);
              asked = await world.state.ask(
                coordinator.chatId,
                's24',
                'Like [image 1]?',
                images: [pngImage('red.png')],
              );
              await until(
                () => world.typedInto(coordinator.agent.id).isNotEmpty,
              );
              whole = await world.wholeOf(coordinator, 's24');
            });

            test(
              "then its entry names red.png, kept with the chat's images.",
              () {
                expect(asked.images, ['20261109T173000.000Z-red.png']);
                expect(
                  File(
                    keptAt('20261109T173000.000Z-red.png'),
                  ).readAsBytesSync(),
                  pngBytes('red.png'),
                );
              },
            );

            test('then the app is told s24 changed.', () {
              expect(
                [events.last.kind, events.last.block?.block],
                [StateEventKind.changed, 's24'],
              );
            });

            test(
              'then the State panel opens s24 with the question in its thread, naming red.png.',
              () {
                final [question] = whole.thread;
                expect(question.text, 'Like [image 1]?');
                expect(question.images, ['20261109T173000.000Z-red.png']);
              },
            );

            test(
              "then its agent is typed the question's line, naming its [image 1] the message's image 1, then red.png's path on a line of its own.",
              () {
                expect(world.typedInto(coordinator.agent.id), [
                  '<ruddr-watch>\n'
                      "s24 question q1 · “Like [image 1]?” · [image 1] is this message's image 1\n"
                      '${keptAt('20261109T173000.000Z-red.png')}\n'
                      '</ruddr-watch>',
                ]);
              },
            );
          });

          test(
            'when you ask on s24 at 17:30 with red.png alone, no words, '
            "then its agent is typed the question's line with no words, naming its [image 1], then red.png's path.",
            () async {
              world.clock = DateTime.utc(2026, 11, 9, 17, 30);

              await world.state.ask(
                coordinator.chatId,
                's24',
                '  ',
                images: [pngImage('red.png')],
              );
              await until(
                () => world.typedInto(coordinator.agent.id).isNotEmpty,
              );

              expect(world.typedInto(coordinator.agent.id), [
                '<ruddr-watch>\n'
                    "s24 question q1 · [image 1] is this message's image 1\n"
                    '${keptAt('20261109T173000.000Z-red.png')}\n'
                    '</ruddr-watch>',
              ]);
            },
          );

          test(
            'when you ask "Like this?" on s24 with red.png, then notes.txt, which is no image, '
            "then the question is refused as invalid, s24's thread staying empty and the chat keeping no image.",
            () async {
              final asking = world.state.ask(
                coordinator.chatId,
                's24',
                'Like this?',
                images: [pngImage('red.png'), textFile('notes.txt')],
              );

              await expectLater(
                asking,
                throwsA(
                  agentError(
                    AgentErrorKind.invalid,
                    'notes.txt is not a PNG, JPEG, GIF or WebP image',
                  ),
                ),
              );
              final whole = await world.wholeOf(coordinator, 's24');
              expect(whole.thread, isEmpty);
              expect(
                Directory(
                  '${world.directory}/images/${coordinator.chatId}',
                ).existsSync(),
                isFalse,
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose s24 "S24 · Pause one agent" and s25 "S25 · Projects and notes" are at v1, and its agent paused,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          /// Where the chat's image [id] is kept.
          String keptAt(String id) =>
              '${world.directory}/images/${coordinator.chatId}/$id';

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime.utc(2026, 11, 9, 17, 2),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: 'Through the gate, in review',
            );
            await world.state.set(
              coordinator.token,
              's25',
              title: 'S25 · Projects and notes',
              markdown: 'Approved · lands after S24',
            );
            await world.chats.pause(coordinator.chatId, session: session);
          });

          test(
            'when you ask "Which tests? [image 1]" on s25 at 17:30 with red.png, then "Like [image 1]?" on s24 at 17:31 with blue.png, and its agent is back and ready, '
            "then both are typed into it in one block, s24's [image 1] named the message's image 2, each image's path after its line.",
            () async {
              world.clock = DateTime.utc(2026, 11, 9, 17, 30);
              await world.state.ask(
                coordinator.chatId,
                's25',
                'Which tests? [image 1]',
                images: [pngImage('red.png')],
              );
              world.clock = DateTime.utc(2026, 11, 9, 17, 31);
              await world.state.ask(
                coordinator.chatId,
                's24',
                'Like [image 1]?',
                images: [pngImage('blue.png')],
              );

              await world.chats.agents.resume(coordinator.chatId);
              final back = await world.chats.readyBack(coordinator.chatId);
              await world.typedUpTo(coordinator, 's24', 1);
              await world.typedUpTo(coordinator, 's25', 1);

              expect(world.typedInto(back.id), [
                '<ruddr-watch>\n'
                    "s25 question q1 · “Which tests? [image 1]” · [image 1] is this message's image 1\n"
                    '${keptAt('20261109T173000.000Z-red.png')}\n'
                    "s24 question q1 · “Like [image 1]?” · [image 1] is this message's image 2\n"
                    '${keptAt('20261109T173100.000Z-blue.png')}\n'
                    '</ruddr-watch>',
              ]);
            },
          );

          test(
            'when you ask "Like [image 1]?" on s24 at 17:30 with red.png, the server starts again, '
            "and its agent is back and ready, "
            "then the question is typed into it with red.png's path, read back from its thread.",
            () async {
              world.clock = DateTime.utc(2026, 11, 9, 17, 30);
              await world.state.ask(
                coordinator.chatId,
                's24',
                'Like [image 1]?',
                images: [pngImage('red.png')],
              );

              await world.restart();
              await world.chats.agents.resume(coordinator.chatId);
              final back = await world.chats.readyBack(coordinator.chatId);
              await until(() => world.typedInto(back.id).isNotEmpty);

              expect(world.typedInto(back.id), [
                '<ruddr-watch>\n'
                    "s24 question q1 · “Like [image 1]?” · [image 1] is this message's image 1\n"
                    '${keptAt('20261109T173000.000Z-red.png')}\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );

      group(
        'Given a coordinator whose s25 "S25 · Projects and notes" is at v1,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime.utc(2026, 11, 9, 17),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's25',
              title: 'S25 · Projects and notes',
              markdown: 'In review',
            );
          });

          test(
            'when its agent is blocked, refusing what is typed into it, you ask "Like [image 1]?" on s25 with red.png, s25 is dropped as Landed and you clear Done, '
            "then red.png, which its agent never got, is gone from the chat's images.",
            () async {
              world.chats.terminals
                ..status(coordinator.agent.id, 'blocked')
                ..refuseSend = 'blocked';
              await until(
                () =>
                    world
                        .chats
                        .agents
                        .agents[coordinator.agent.id]
                        ?.status
                        ?.state ==
                    AgentState.blocked,
              );
              final asked = await world.state.ask(
                coordinator.chatId,
                's25',
                'Like [image 1]?',
                images: [pngImage('red.png')],
              );
              await until(
                () => world.logLines.any(
                  (line) => line.contains("didn't take its questions"),
                ),
              );
              await world.state.drop(coordinator.token, 's25', 'Landed');
              final kept = File(
                world.images.pathOf(coordinator.chatId, asked.images!.single),
              );

              await world.state.clearDone(coordinator.chatId);

              expect(kept.existsSync(), isFalse);
            },
          );

          test(
            'when its agent is idle, you ask "Like [image 1]?" on s25 with red.png, it is typed into its agent, s25 is dropped as Landed and you clear Done, '
            "then red.png stays with the chat's images, as the line its agent got names it.",
            () async {
              world.chats.terminals.status(coordinator.agent.id, 'idle');
              await until(
                () =>
                    world
                        .chats
                        .agents
                        .agents[coordinator.agent.id]
                        ?.status
                        ?.state ==
                    AgentState.idle,
              );
              final asked = await world.state.ask(
                coordinator.chatId,
                's25',
                'Like [image 1]?',
                images: [pngImage('red.png')],
              );
              await world.typedUpTo(coordinator, 's25', 1);
              await world.state.drop(coordinator.token, 's25', 'Landed');
              final kept = File(
                world.images.pathOf(coordinator.chatId, asked.images!.single),
              );

              await world.state.clearDone(coordinator.chatId);

              expect(kept.readAsBytesSync(), pngBytes('red.png'));
            },
          );

          test(
            'when its agent is idle, you ask "Like [image 1]?" on s25 with red.png, hc types it, its agent starts working and hc goes away before it answers, then comes back, s25 is dropped as Landed and you clear Done, '
            "then red.png stays with the chat's images, as the line hc may have typed names it.",
            () async {
              world.chats.terminals.status(coordinator.agent.id, 'idle');
              await until(
                () =>
                    world
                        .chats
                        .agents
                        .agents[coordinator.agent.id]
                        ?.status
                        ?.state ==
                    AgentState.idle,
              );
              final typed = Completer<void>();
              final answer = Completer<void>();
              addTearDown(() {
                if (!answer.isCompleted) answer.complete();
              });
              world.chats.terminals.answeringSend = (terminal, text) async {
                if (terminal != coordinator.agent.id ||
                    !text.contains('s25 question q1')) {
                  return;
                }
                typed.complete();
                await answer.future;
              };
              final asked = await world.state.ask(
                coordinator.chatId,
                's25',
                'Like [image 1]?',
                images: [pngImage('red.png')],
              );
              await untilDone(typed.future, 'hc to type the question');
              // Working, it isn't ready again, so nothing types the
              // question again once hc is back.
              world.chats.terminals.status(coordinator.agent.id, 'working');
              await until(
                () =>
                    world
                        .chats
                        .agents
                        .agents[coordinator.agent.id]
                        ?.status
                        ?.state ==
                    AgentState.working,
              );
              await world.chats.core.down();
              await until(
                () => world.logLines.any(
                  (line) => line.contains("didn't take its questions"),
                ),
              );
              answer.complete();
              world.chats.terminals.answeringSend = null;
              await world.chats.core.listen();
              await until(
                () =>
                    world.chats.agents.gateway.connected &&
                    world
                            .chats
                            .agents
                            .agents[coordinator.agent.id]
                            ?.status
                            ?.state ==
                        AgentState.working,
              );
              await world.state.drop(coordinator.token, 's25', 'Landed');
              final kept = File(
                world.images.pathOf(coordinator.chatId, asked.images!.single),
              );

              await world.state.clearDone(coordinator.chatId);

              expect(kept.readAsBytesSync(), pngBytes('red.png'));
            },
          );

          test(
            'when its agent is blocked, refusing what is typed into it, you ask "Like [image 1]?" on s25 with red.png, the server starts again, s25 is dropped as Landed and you clear Done, '
            "then red.png stays with the chat's images, as the server started since can't tell whether its agent got it.",
            () async {
              world.chats.terminals
                ..status(coordinator.agent.id, 'blocked')
                ..refuseSend = 'blocked';
              await until(
                () =>
                    world
                        .chats
                        .agents
                        .agents[coordinator.agent.id]
                        ?.status
                        ?.state ==
                    AgentState.blocked,
              );
              final asked = await world.state.ask(
                coordinator.chatId,
                's25',
                'Like [image 1]?',
                images: [pngImage('red.png')],
              );
              await until(
                () => world.logLines.any(
                  (line) => line.contains("didn't take its questions"),
                ),
              );
              await world.restart();
              await world.state.drop(coordinator.token, 's25', 'Landed');
              final kept = File(
                world.images.pathOf(coordinator.chatId, asked.images!.single),
              );

              await world.state.clearDone(coordinator.chatId);

              expect(kept.readAsBytesSync(), pngBytes('red.png'));
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A file named [name] the app sends as an image that holds no image's
/// bytes.
ChatImage textFile(String name) => ChatImage(
  name: name,
  bytes: ByteData.sublistView(Uint8List.fromList('Only words'.codeUnits)),
);
