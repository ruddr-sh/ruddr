import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/send_images_test.dart' show png, readyChatIn;
import '../hc/support/fake_core.dart' show FakeHcError;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate;
import 'support/chat_world.dart';
import 'support/compaction_world.dart' show claudePrompt;
import 'support/model_world.dart';
import 'support/pause_chats.dart' show idleChat;
import 'support/pause_world.dart';
import 'support/sends.dart';
import '../threads/support/thread_world.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;

/// Each message the app sends with its id has a fate the server says
/// (S307; startup.md, *A message is on its way until a caught-up server
/// confirms or refuses it*): saved, typed or never received, across a
/// restart. A send saved before a stop is typed once the server is back,
/// however late hc is, before its chat is caught up, and a send of its id
/// again waits for that, and types nothing more unless hc refused it; one
/// a stop caught waiting behind a pull of its agent's queue is typed too;
/// one whose line came while the server was down is found typed, and typed
/// nothing again; one you canceled while it waited is refused, and never
/// typed; one that never reached the server has no record, and one the
/// server refused has its why; and each line the server typed carries its
/// own send's id, two of the same words included, in a page as live.
void main() {
  withServerpod(
    'Each send\'s fate, across a restart',
    (builder, _) {
      /// [chat]'s agent at rest in [world], its transcript, which it
      /// returns, named and followed (mechanics only).
      Future<String> atRest(ModelWorld world, Teammate chat) async {
        final path = await world.world.recordFor(
          chat,
          const [],
          session: 'send-fate-${chat.chatId}',
        );
        await world.rests(chat);
        return path;
      }

      group(
        'Given chat "ada" at rest, whose server saved your "Fix the parser" with the id app-1 and stopped before it typed it,',
        () {
          late ModelWorld before;
          late Teammate ada;
          late String path;

          setUpAll(() async {
            before = await ModelWorld.start(builder);
            ada = await before.world.coordinatorOf('ada');
            path = await atRest(before, ada);
            await savedUnsent(
              before.chats,
              ada.chatId,
              'app-1',
              'Fix the parser',
            );
            await before.close();
          });

          group(
            'when the server starts again, its agent writes that message\'s line, and the app sends it again with app-1,',
            () {
              late ModelWorld after;
              late List<String> typedBeforeLine;
              late SendFate fate;
              late List<String> typed;

              setUpAll(() async {
                after = await ModelWorld.start(builder, after: before);
                await until(
                  () => after.chats.typedInto(ada.agent.id).isNotEmpty,
                  what: 'the saved send typed',
                );
                typedBeforeLine = after.chats.typedInto(ada.agent.id);
                await writeLines(path, [
                  claudePrompt('line-1', 'Fix the parser', DateTime.now()),
                ]);
                fate = await fateOnce(after.chats, 'app-1', SendFateKind.typed);
                await after.chats.agents.sendToChat(
                  ada.chatId,
                  'Fix the parser',
                  sendId: 'app-1',
                );
                typed = after.chats.typedInto(ada.agent.id);
              });

              test('then the server types it into its agent.', () {
                expect(typedBeforeLine, ['Fix the parser']);
              });

              test(
                'then its fate is typed, as the line its agent wrote.',
                () {
                  expect(
                    (fate.kind, fate.chatItemId),
                    (SendFateKind.typed, 'line-1'),
                  );
                },
              );

              test(
                'then the send again types nothing more into its agent.',
                () {
                  expect(typed, ['Fix the parser']);
                },
              );
            },
          );
        },
      );

      group(
        'Given chat "bea" at rest, whose server saved your "Fix the parser" with the id app-2 and stopped before it typed it, and hc holding what is typed,',
        () {
          late ModelWorld before;
          late ModelWorld after;
          late Teammate bea;
          late Completer<void> answers;

          setUpAll(() async {
            before = await ModelWorld.start(builder);
            bea = await before.world.coordinatorOf('bea');
            await atRest(before, bea);
            await savedUnsent(
              before.chats,
              bea.chatId,
              'app-2',
              'Fix the parser',
            );
            await before.close();
            answers = Completer();
            addTearDown(() {
              if (!answers.isCompleted) answers.complete();
            });
            before.chats.terminals.answeringSend = (terminal, text) =>
                answers.future;
          });

          group(
            'when the server starts again and the app watches the models, while hc holds its typing,',
            () {
              late ModelStream stream;
              late ChatModel model;

              setUpAll(() async {
                after = await ModelWorld.start(builder, after: before);
                stream = after.watch();
                await until(
                  () => after.chats.typedInto(bea.agent.id).isNotEmpty,
                  what: 'the saved send typed',
                );
                model = await stream.modelOf(bea.chatId);
              });

              test(
                'then bea\'s model says the server isn\'t caught up with it.',
                () {
                  expect(model.caughtUp, isFalse);
                },
              );

              group('when hc then answers its typing,', () {
                setUpAll(() async {
                  answers.complete();
                  await stream.until(
                    (events) => events.any(
                      (event) =>
                          event.chatId == bea.chatId &&
                          event.kind == ChatModelEventKind.caughtUp &&
                          event.caughtUp == true,
                    ),
                    what: 'bea caught up',
                  );
                });

                test('then the server is caught up with bea.', () {
                  expect(
                    stream
                        .after(bea.chatId)
                        .where(
                          (event) => event.kind == ChatModelEventKind.caughtUp,
                        )
                        .map((event) => event.caughtUp),
                    [true],
                  );
                });
              });
            },
          );
        },
      );

      group(
        'Given chat "fay" at rest, whose server saved your "Fix the parser" with the id app-7 and stopped before it typed it, with hc down, and refusing the first typing it\'s asked for,',
        () {
          late ModelWorld before;
          late Teammate fay;

          setUpAll(() async {
            before = await ModelWorld.start(builder);
            fay = await before.world.coordinatorOf('fay');
            await atRest(before, fay);
            await savedUnsent(
              before.chats,
              fay.chatId,
              'app-7',
              'Fix the parser',
            );
            await before.close();
            await before.chats.core.down();
            var refused = false;
            before.chats.terminals.answeringSend = (terminal, text) {
              if (refused) return null;
              refused = true;
              throw FakeHcError('internal', 'refused: internal');
            };
          });

          group(
            'when the server starts again, the app sends it again with app-7 before hc is back, and hc comes back,',
            () {
              late List<String> typed;

              setUpAll(() async {
                final after = await ChatWorld.start(
                  builder,
                  core: before.chats.core,
                  terminals: before.chats.terminals,
                  waitsForHc: false,
                );
                await after.agents.gateway.firstTry;
                final again = after.agents.sendToChat(
                  fay.chatId,
                  'Fix the parser',
                  sendId: 'app-7',
                );
                await before.chats.core.listen();
                await again;
                typed = after.typedInto(fay.agent.id);
              });

              test(
                'then the send again types it, after the typing hc refused.',
                () {
                  expect(typed, ['Fix the parser', 'Fix the parser']);
                },
              );
            },
          );
        },
      );

      group(
        'Given chat "gus" at rest, whose server saved your "Fix the parser" with the id app-8 and stopped before it typed it, with hc down,',
        () {
          late ModelWorld before;
          late Teammate gus;

          setUpAll(() async {
            before = await ModelWorld.start(builder);
            gus = await before.world.coordinatorOf('gus');
            await atRest(before, gus);
            await savedUnsent(
              before.chats,
              gus.chatId,
              'app-8',
              'Fix the parser',
            );
            await before.close();
            await before.chats.core.down();
          });

          group(
            'when the server starts again, misses hc at first, and hc comes back,',
            () {
              late List<String> typed;

              setUpAll(() async {
                final after = await ChatWorld.start(
                  builder,
                  core: before.chats.core,
                  terminals: before.chats.terminals,
                  waitsForHc: false,
                );
                await after.agents.gateway.firstTry;
                await before.chats.core.listen();
                await until(
                  () => after.list.caughtUp(gus.chatId),
                  what: 'gus caught up',
                );
                typed = after.typedInto(gus.agent.id);
              });

              test(
                'then the server types it into its agent once, before it\'s caught up with gus.',
                () {
                  expect(typed, ['Fix the parser']);
                },
              );
            },
          );
        },
      );

      group(
        'Given chat "hal" idle, and a pull of its agent\'s queue holding its lane,',
        () {
          late PauseWorld before;
          late AgentView hal;
          late Future<void> Function() releasePull;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (hal, _) = await idleChat(before, 'send-fate-hal');
            (release: releasePull) = await holdPull(before.agents, hal.id);
          });

          group(
            'when your "Saved ahead of hc" is sent to it with the id app-9, the server stops while it waits for the pull, starts again, and the app sends it again with app-9 once caught up,',
            () {
              late List<String> typed;

              setUpAll(() async {
                final send = before.agents
                    .sendToChat(
                      hal.chatId,
                      'Saved ahead of hc',
                      sendId: 'app-9',
                    )
                    .then<Object?>((value) => value, onError: (Object e) => e);
                await turnAsked(before.agents, hal.chatId);
                await before.close();
                await releasePull();
                await send;
                final after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                );
                await until(
                  () => after.list.caughtUp(hal.chatId),
                  what: 'hal caught up',
                );
                await after.agents.sendToChat(
                  hal.chatId,
                  'Saved ahead of hc',
                  sendId: 'app-9',
                );
                typed = after.typedInto(hal.id);
              });

              test('then its agent gets it once.', () {
                expect(typed, ['Saved ahead of hc']);
              });
            },
          );
        },
      );

      group(
        'Given chat "mo" idle, your "Typed while stopping" sent to it with the id app-16, waiting behind a pull of its agent\'s queue,',
        () {
          late PauseWorld before;
          late AgentView mo;
          late String path;
          late Future<void> Function() releasePull;
          late Future<Object?> send;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (mo, path) = await idleChat(before, 'send-fate-mo');
            (release: releasePull) = await holdPull(before.agents, mo.id);
            send = before.agents
                .sendToChat(mo.chatId, 'Typed while stopping', sendId: 'app-16')
                .then<Object?>((value) => value, onError: (Object e) => e);
            await turnAsked(before.agents, mo.chatId);
          });

          group(
            'when the server starts stopping, the pull lets go before hc\'s connection stops, its agent writes the message\'s line if hc typed it, and the server starts again,',
            () {
              late List<String> typed;

              setUpAll(() async {
                final stopping = Completer<void>();
                final hcStops = Completer<void>();
                addTearDown(() {
                  if (!hcStops.isCompleted) hcStops.complete();
                });
                before.agents.beforeHcStops = () {
                  stopping.complete();
                  return hcStops.future;
                };
                final stopped = before.close();
                await untilDone(
                  stopping.future,
                  'the server to start stopping',
                );
                await releasePull();
                await send;
                final typedBefore = before.typedInto(mo.id);
                hcStops.complete();
                await stopped;
                // Claude records what hc typed into it.
                if (typedBefore.isNotEmpty) {
                  await writeLines(path, [
                    claudePrompt(
                      'line-16',
                      'Typed while stopping',
                      DateTime.now(),
                    ),
                  ]);
                }
                final after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                );
                await until(
                  () => after.list.caughtUp(mo.chatId),
                  what: 'mo caught up',
                );
                typed = after.typedInto(mo.id);
              });

              test('then its agent gets it once in all.', () {
                expect(typed, ['Typed while stopping']);
              });
            },
          );
        },
      );

      group(
        'Given chat "nia" idle, its images kept in a folder, and your "See the screenshot" with its screen.png sent to it with the id app-17, waiting behind a pull of its agent\'s queue,',
        () {
          late Directory folder;
          late ChatWorld before;
          late AgentView nia;
          late Future<void> Function() releasePull;
          late Future<Object?> send;

          setUpAll(() async {
            folder = await scratchFolder();
            before = await ChatWorld.start(
              builder,
              images: ChatImages(directory: folder.path),
            );
            nia = await readyChatIn(before);
            await before.recordFor(nia, const [], session: 'send-fate-nia');
            (release: releasePull) = await holdPull(before.agents, nia.id);
            send = before.agents
                .sendToChat(
                  nia.chatId,
                  'See the screenshot',
                  sendId: 'app-17',
                  images: [
                    ChatImage(name: 'screen.png', bytes: png([0, 1, 2])),
                  ],
                )
                .then<Object?>((value) => value, onError: (Object e) => e);
            await turnAsked(before.agents, nia.chatId);
          });

          group(
            'when the server stops before the pull lets go, and starts again,',
            () {
              late String image;
              late List<String> typed;
              late bool kept;

              setUpAll(() async {
                image = folder
                    .listSync(recursive: true)
                    .whereType<File>()
                    .singleWhere((file) => file.path.endsWith('screen.png'))
                    .path;
                await before.close();
                await releasePull();
                await send;
                final after = await ChatWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  images: ChatImages(directory: folder.path),
                );
                await until(
                  () => after.list.caughtUp(nia.chatId),
                  what: 'nia caught up',
                );
                typed = after.typedInto(nia.id);
                kept = File(image).existsSync();
              });

              test(
                'then its agent gets the message naming the image it saved.',
                () {
                  expect(typed, [contains(image)]);
                },
              );

              test('then that image is still in its folder.', () {
                expect(kept, isTrue);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat\'s thread "Topic", resolved, and your reply "A reply across restart" written to it with the id app-18, waiting behind a pull of its agent\'s queue,',
        () {
          late ThreadWorld before;
          late ThreadChat chat;
          late ChatThread thread;
          late List<Map<String, Object?>> terminals;
          late Future<void> Function() releasePull;
          late Future<Object?> write;

          setUpAll(() async {
            before = await ThreadWorld.start(builder);
            chat = await before.claudeChat(session: 'send-fate-thread');
            thread = await before.threads.begin(
              chat.chatId,
              'First message',
              topic: 'Topic',
            );
            await before.threads.resolve(thread.id!);
            final earlier = {
              for (final ask
                  in before.chats.agents.recordOf(chat.chatId)!.liveAsks)
                ask.id,
            };
            (release: releasePull) = await holdPull(
              before.chats.agents,
              chat.agent.id,
            );
            write = before.threads
                .write(
                  thread.id!,
                  'A reply across restart',
                  sendId: 'app-18',
                )
                .then<Object?>((value) => value, onError: (Object e) => e);
            await turnAsked(before.chats.agents, chat.chatId, earlier: earlier);
            terminals = before.chats.terminals.records.values.toList();
          });

          group(
            'when the server stops before the pull lets go, starts again, and its agent writes the reply\'s line,',
            () {
              late ChatThread updated;

              setUpAll(() async {
                await before.chats.close();
                await releasePull();
                await write;
                await before.close();
                final after = await ThreadWorld.start(
                  builder,
                  directory: before.directory,
                  hcTerminals: terminals,
                );
                await until(
                  () => after.chats.list.caughtUp(chat.chatId),
                  what: 'its chat caught up',
                );
                await writeLines(chat.path, [
                  claudePrompt(
                    'line-18',
                    after.typedInto(chat).single,
                    DateTime.now(),
                  ),
                ]);
                await fateOnce(after.chats, 'app-18', SendFateKind.typed);
                updated = after.threadOf(chat, thread.number);
              });

              test('then the thread is open again, counting your reply.', () {
                expect(
                  (updated.replies, updated.resolvedAt),
                  (thread.replies + 1, null),
                );
              });
            },
          );
        },
      );

      group(
        'Given chat "ola" at rest, whose server saved your "For Monday" with the id app-19 and stopped before it typed it,',
        () {
          late ModelWorld before;
          late Teammate ola;

          setUpAll(() async {
            before = await ModelWorld.start(builder);
            ola = await before.world.coordinatorOf('ola');
            await atRest(before, ola);
            await savedUnsent(before.chats, ola.chatId, 'app-19', 'For Monday');
            await before.close();
          });

          group('when the server starts again two days later,', () {
            late List<String> typed;

            setUpAll(() async {
              final later = DateTime.now().add(const Duration(days: 2));
              final after = await ChatWorld.start(
                builder,
                core: before.chats.core,
                terminals: before.chats.terminals,
                now: () => later,
              );
              await until(
                () => after.list.caughtUp(ola.chatId),
                what: 'ola caught up',
              );
              typed = after.typedInto(ola.agent.id);
            });

            test('then the server types it into its agent once.', () {
              expect(typed, ['For Monday']);
            });
          });
        },
      );

      group(
        'Given chat "pia" paused, and your "Check the report when you are back" sent to it on a Friday with the id app-20, held for its resume,',
        () {
          final friday = DateTime.utc(2026, 11, 27, 17);
          late PauseWorld before;
          late AgentView pia;
          late String path;

          setUpAll(() async {
            before = await PauseWorld.start(builder, now: () => friday);
            (pia, path) = await before.pausedChat('send-fate-pia');
            await before.agents.sendToChat(
              pia.chatId,
              'Check the report when you are back',
              sendId: 'app-20',
            );
            await until(
              () => before.resumedAgentOf(pia) != null,
              what: 'pia resuming',
            );
            await before.close();
          });

          group(
            'when the server starts again two days later, its message still held,',
            () {
              late PauseWorld after;
              late SendFate fate;

              setUpAll(() async {
                after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  now: () => friday.add(const Duration(days: 2)),
                );
                await after.labelSession(
                  after.resumedAgentOf(pia)!.id,
                  sessionId: 'send-fate-pia',
                  path: path,
                  source: 'resume',
                );
                await until(
                  () => after.list.caughtUp(pia.chatId),
                  what: 'pia caught up',
                );
                fate = await after.agents.sendOnce.fateOf('app-20');
              });

              test('then its send reads saved.', () {
                expect(fate.kind, SendFateKind.saved);
              });

              group('when the app sends it again with the id app-20,', () {
                late List<String?> held;

                setUpAll(() async {
                  await after.agents.sendToChat(
                    pia.chatId,
                    'Check the report when you are back',
                    sendId: 'app-20',
                  );
                  held = [
                    for (final item in after.agents.heldOf(pia.chatId))
                      item.text,
                  ];
                });

                test('then the server holds it once.', () {
                  expect(held, ['Check the report when you are back']);
                });
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat\'s thread "Topic", resolved, and your reply "A refused reply" written to it with the id app-21, which hc refuses as its agent\'s terminal has ended, the refusal coming as the server stops,',
        () {
          late ThreadWorld before;
          late ThreadChat chat;
          late ChatThread resolved;
          late List<Map<String, Object?>> terminals;

          setUpAll(() async {
            before = await ThreadWorld.start(builder);
            chat = await before.claudeChat(session: 'send-fate-refused');
            final thread = await before.threads.begin(
              chat.chatId,
              'First message',
              topic: 'Topic',
            );
            resolved = await before.threads.resolve(thread.id!);
            final sending = Completer<void>();
            final refuse = Completer<void>();
            final closing = Completer<void>();
            final hcStops = Completer<void>();
            addTearDown(() {
              if (!refuse.isCompleted) refuse.complete();
              if (!hcStops.isCompleted) hcStops.complete();
            });
            before.chats.terminals.answeringSend = (_, text) async {
              if (text != '[thread t1 · Topic] A refused reply') return;
              sending.complete();
              await refuse.future;
              throw FakeHcError('finished', 't1 has finished');
            };
            before.chats.agents.beforeHcStops = () {
              closing.complete();
              return hcStops.future;
            };
            final write = before.threads
                .write(thread.id!, 'A refused reply', sendId: 'app-21')
                .then<Object?>((value) => value, onError: (Object e) => e);
            await untilDone(
              sending.future,
              'hc asked to type "A refused reply"',
            );
            terminals = before.chats.terminals.records.values.toList();
            final stopped = before.chats.close();
            await untilDone(closing.future, 'the server to start stopping');
            refuse.complete();
            await write;
            hcStops.complete();
            await stopped;
            await before.close();
          });

          group('when the server starts again,', () {
            late SendFate fate;
            late ChatThread updated;

            setUpAll(() async {
              final after = await ThreadWorld.start(
                builder,
                directory: before.directory,
                hcTerminals: terminals,
              );
              await until(
                () => after.chats.list.caughtUp(chat.chatId),
                what: 'its chat caught up',
              );
              fate = await after.chats.agents.sendOnce.fateOf('app-21');
              updated = after.threadOf(chat, resolved.number);
            });

            test('then the reply reads refused, saying why.', () {
              expect(
                (fate.kind, fate.reason),
                (SendFateKind.refused, 'the agent\'s terminal has ended'),
              );
            });

            test('then the thread stays resolved, not counting the reply.', () {
              expect(
                (updated.resolvedAt, updated.replies),
                (resolved.resolvedAt, resolved.replies),
              );
            });
          });
        },
      );

      group(
        'Given chat "ivy" paused, and your "Canceled before restart" sent to it with the id app-10, held for its resume, then canceled,',
        () {
          late PauseWorld before;
          late AgentView ivy;
          late String path;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (ivy, path) = await before.pausedChat('send-fate-ivy');
            await before.agents.sendToChat(
              ivy.chatId,
              'Canceled before restart',
              sendId: 'app-10',
            );
            await until(
              () => before.resumedAgentOf(ivy) != null,
              what: 'ivy resuming',
            );
            final held = before.agents.heldOf(ivy.chatId).single;
            await before.agents.cancelHeld(ivy.chatId, held.id);
          });

          group(
            'when the server starts again, and the app sends "Sent after restart" to it with the id app-11 once it\'s ready,',
            () {
              late PauseWorld after;
              late AgentView resumed;
              late SendFate fate;

              setUpAll(() async {
                await before.close();
                after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                );
                resumed = await after.readyResumed(ivy);
                await after.labelSession(
                  resumed.id,
                  sessionId: 'send-fate-ivy',
                  path: path,
                );
                await after.agents.sendToChat(
                  ivy.chatId,
                  'Sent after restart',
                  sendId: 'app-11',
                );
                fate = await after.agents.sendOnce.fateOf('app-10');
              });

              test(
                'then its agent gets only the message sent after the restart.',
                () {
                  expect(after.typedInto(resumed.id), ['Sent after restart']);
                },
              );

              test(
                'then the canceled send\'s fate is canceled, with no reason, never refused (S335).',
                () {
                  expect(
                    (fate.kind, fate.reason),
                    (SendFateKind.canceled, null),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given chat "kit" paused, and your "Check the tests." sent to it from one device with the id app-25, held for its resume,',
        () {
          late PauseWorld world;
          late AgentView kit;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (kit, _) = await world.pausedChat('send-fate-kit');
            await world.agents.sendToChat(
              kit.chatId,
              'Check the tests.',
              sendId: 'app-25',
            );
            await until(
              () => world.resumedAgentOf(kit) != null,
              what: 'kit resuming',
            );
          });

          group(
            'when you cancel it on that device, and another device asks its fate,',
            () {
              late SendFate fate;

              setUpAll(() async {
                final held = world.agents.heldOf(kit.chatId).single;
                await world.agents.cancelHeld(kit.chatId, held.id);
                fate = await world.agents.sendOnce.fateOf('app-25');
              });

              test(
                'then its fate is canceled, which that device tells from a refusal (S335).',
                () {
                  expect(
                    (fate.kind, fate.reason),
                    (SendFateKind.canceled, null),
                  );
                },
              );
            },
          );
        },
      );

      test(
        'Given chat "jo" deleted, '
        'when the app sends "Fix the parser" to it with the id app-12, '
        'then its fate is refused, with why.',
        () async {
          final world = await ModelWorld.start(builder);
          final jo = await world.world.coordinatorOf('jo');
          await atRest(world, jo);
          await world.chats.agents.forget([jo.chatId]);

          await world.chats.agents
              .sendToChat(jo.chatId, 'Fix the parser', sendId: 'app-12')
              .then<Object?>((value) => value, onError: (Object e) => e);

          final fate = await world.chats.agents.sendOnce.fateOf('app-12');
          expect(
            (fate.kind, fate.reason),
            (SendFateKind.refused, 'no chat ${jo.chatId}'),
          );
        },
      );

      test(
        'Given the server caught up with chat "cy" at rest, '
        'when the app asks the fate of app-3, a send that never reached the server, '
        'then it has none.',
        () async {
          final world = await ModelWorld.start(builder);
          final cy = await world.world.coordinatorOf('cy');
          await atRest(world, cy);

          final fate = await world.chats.agents.sendOnce.fateOf('app-3');

          expect(fate.kind, SendFateKind.none);
        },
      );

      group(
        'Given chat "dee" at rest, and your "Fix the parser" sent to it with the id app-4, typed into its agent,',
        () {
          late ModelWorld before;
          late Teammate dee;
          late String path;

          setUpAll(() async {
            before = await ModelWorld.start(builder);
            dee = await before.world.coordinatorOf('dee');
            path = await atRest(before, dee);
            await before.chats.agents.sendToChat(
              dee.chatId,
              'Fix the parser',
              sendId: 'app-4',
            );
          });

          group(
            'when the server stops, its agent writes that message\'s line meanwhile, and the server starts again,',
            () {
              late ModelWorld after;
              late SendFate fate;

              setUpAll(() async {
                await before.close();
                await writeLines(path, [
                  claudePrompt('line-4', 'Fix the parser', DateTime.now()),
                ]);
                after = await ModelWorld.start(builder, after: before);
                fate = await fateOnce(after.chats, 'app-4', SendFateKind.typed);
              });

              test(
                'then its fate is typed, as the line its agent wrote.',
                () {
                  expect(
                    (fate.kind, fate.chatItemId),
                    (SendFateKind.typed, 'line-4'),
                  );
                },
              );

              test('then nothing more is typed into its agent.', () {
                expect(after.chats.typedInto(dee.agent.id), ['Fix the parser']);
              });
            },
          );
        },
      );

      group(
        'Given chat "eve" at rest, and the app watching the models,',
        () {
          late ModelWorld world;
          late Teammate eve;
          late String path;
          late ModelStream stream;

          setUpAll(() async {
            world = await ModelWorld.start(builder);
            eve = await world.world.coordinatorOf('eve');
            path = await atRest(world, eve);
            stream = world.watch();
            await stream.modelOf(eve.chatId);
          });

          group(
            'when two windows send "Fix the parser" to it, with the ids app-5, then app-6, and its agent writes both lines,',
            () {
              late Map<String, String?> sendIds;

              setUpAll(() async {
                await world.chats.agents.sendToChat(
                  eve.chatId,
                  'Fix the parser',
                  sendId: 'app-5',
                );
                await world.chats.agents.sendToChat(
                  eve.chatId,
                  'Fix the parser',
                  sendId: 'app-6',
                );
                await writeLines(path, [
                  claudePrompt('line-5', 'Fix the parser', DateTime.now()),
                  claudePrompt('line-6', 'Fix the parser', DateTime.now()),
                ]);
                Map<String, String?> told() => {
                  for (final event in stream.after(eve.chatId))
                    for (final item in event.items ?? const <ChatItem>[])
                      if (item.id == 'line-5' || item.id == 'line-6')
                        item.id: item.sendId,
                };
                await stream.until(
                  (_) =>
                      told().values.every((id) => id != null) &&
                      told().length == 2,
                  what: 'both lines with their send ids',
                );
                sendIds = told();
              });

              test(
                'then the first line carries app-5, and the second app-6.',
                () {
                  expect(sendIds, {'line-5': 'app-5', 'line-6': 'app-6'});
                },
              );
            },
          );
        },
      );

      group(
        'Given chat "kai" at rest, and your "Fix the parser" sent to it with the id app-13, its line written as "line-13",',
        () {
          late ModelWorld world;
          late Teammate kai;

          setUpAll(() async {
            world = await ModelWorld.start(builder);
            kai = await world.world.coordinatorOf('kai');
            final path = await atRest(world, kai);
            await world.chats.agents.sendToChat(
              kai.chatId,
              'Fix the parser',
              sendId: 'app-13',
            );
            await writeLines(path, [
              claudePrompt('line-13', 'Fix the parser', DateTime.now()),
            ]);
            await fateOnce(world.chats, 'app-13', SendFateKind.typed);
          });

          test(
            'when the app reads its newest page, '
            'then its line carries app-13.',
            () async {
              final page = await world.chats.streams.page(kai.chatId);

              expect(
                page.items.singleWhere((item) => item.id == 'line-13').sendId,
                'app-13',
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
