import 'dart:async';
import 'dart:typed_data';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeEnqueue,
        claudePopAll,
        claudePrompt,
        claudeRemove,
        takenWithImage;
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import '../support/picture_ids.dart';
import 'support/pull_world.dart';

/// A PNG's first bytes: what the server knows one by.
final png = ByteData.sublistView(
  Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1]),
);

/// The path the chat's folder in [world] gives blue.png, saved at 18:00.
String bluePath(PullWorld world, String images) =>
    '$images/${world.agent.chatId}/'
    '${pictureId('20261113T180000.000Z', 'blue.png', Uint8List.sublistView(png))}';

/// What the server did in [world]'s agent's terminal, in order.
List<String> typedAndPressed(PullWorld world) =>
    world.chats.core.typedAndPressed(world.agent.id);

/// Claude's screen with "Pasting…" under its box, which holds [box], as
/// Claude Code 2.1.323 draws it while it pastes a big image
/// (docs/probes/l103-probe.txt).
String pastingScreen(String box) => '${claudeScreen(box)}\n  Pasting…';

/// A message of yours goes in alone (L103; docs/probes/l103-probe.txt):
/// Claude Code loses the Enter of a message whose image is big while it
/// pastes it, and keeps the message in its box, where what's typed next
/// would join it. So a message with images holds its agent's lane until
/// its enqueue or its line is in the transcript, ten seconds at most, and
/// Enter is pressed again while the box still holds it once Claude no
/// longer shows "Pasting…".
void main() {
  withServerpod(
    'A message with an image going in',
    (sessionBuilder, _) {
      final at = DateTime.utc(2026, 11, 13, 18);

      group(
        'Given a working Claude chat whose agent, typed "Look" with blue.png, shows "Pasting…" for two reads of its screen, then holds the message in its box, and queues it when Enter is pressed,',
        () {
          late PullWorld world;
          late String images;
          final pastingWhenPressed = <bool>[];

          setUpAll(() async {
            images = '${(await scratchFolder()).path}/images';
            world = await PullWorld.start(
              sessionBuilder,
              images: ChatImages(directory: images, now: () => at),
              pasteHold: const Duration(seconds: 30),
            );
            final terminals = world.chats.terminals;
            var reads = 0;
            terminals.answeringSend = (terminal, text) {
              if (text.startsWith('Look')) {
                // The server's looks before its Enter aren't among the two.
                reads = 0;
                terminals.screens[terminal] = pastingScreen(
                  'Press up to edit queued messages',
                );
              }
            };
            terminals.onRead = (terminal) {
              reads++;
              if (reads == 3) world.showBox('[Image #1]Look');
            };
            terminals.onKeys = (terminal, keys) async {
              pastingWhenPressed.add(
                terminals.screens[terminal]!.contains('Pasting'),
              );
              if (keys.single != 'enter') return;
              world.showBox('Press up to edit queued messages');
              await appendLines(world.path, [
                claudeEnqueue('[Image #1]Look', DateTime.now().toUtc()),
              ]);
            };
          });

          group('when you send it, then "Next",', () {
            setUpAll(() async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                'Look',
                images: [ChatImage(name: 'blue.png', bytes: png)],
              );
              await world.chats.agents
                  .sendToChat(world.agent.chatId, 'Next')
                  .timeout(hangAfter);
            });

            test(
              'then Enter is pressed again for "Look", and "Next" goes in once Claude queued it.',
              () {
                expect(typedAndPressed(world), [
                  'send Look\n${bluePath(world, images)}',
                  'keys enter',
                  'send Next',
                ]);
              },
            );

            test('then no Enter is pressed while Claude shows "Pasting…".', () {
              expect(pastingWhenPressed, [false]);
            });
          });
        },
      );

      group(
        'Given a working Claude chat whose agent, typed "Look" with blue.png, holds the message in its box and never takes its Enter,',
        () {
          late PullWorld world;
          late String images;
          final pressedAt = <DateTime>[];

          setUpAll(() async {
            images = '${(await scratchFolder()).path}/images';
            world = await PullWorld.start(
              sessionBuilder,
              images: ChatImages(directory: images, now: () => at),
              pasteHold: const Duration(milliseconds: 2500),
            );
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              if (text.startsWith('Look')) world.showBox('[Image #1]Look');
            };
            terminals.onKeys = (terminal, keys) {
              pressedAt.add(DateTime.now());
            };
          });

          group('when you send it, then "Next",', () {
            late Object? next;

            setUpAll(() async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                'Look',
                images: [ChatImage(name: 'blue.png', bytes: png)],
              );
              next = await world.chats.agents
                  .sendToChat(world.agent.chatId, 'Next')
                  .then<Object?>((_) => null, onError: (Object error) => error);
            });

            test(
              'then Enter is pressed again for "Look", and nothing is typed after it.',
              () {
                final done = typedAndPressed(world);

                expect(
                  [done.first, ...done.skip(1).toSet()],
                  ['send Look\n${bluePath(world, images)}', 'keys enter'],
                );
              },
            );

            test(
              'then "Next" is refused once the hold lets go, as "Look" stays in its box (S335).',
              () {
                expect(
                  switch (next) {
                    AgentException(:final kind) => kind,
                    _ => next,
                  },
                  AgentErrorKind.invalid,
                );
              },
            );

            test(
              'then each Enter comes a second or more after the one before.',
              () {
                expect(
                  [
                    for (var i = 1; i < pressedAt.length; i++)
                      pressedAt[i].difference(pressedAt[i - 1]) >=
                          world.chats.agents.enterAgainEvery * 0.95,
                  ],
                  everyElement(isTrue),
                );
              },
            );
          });
        },
      );

      group(
        'Given a working Claude chat whose agent, typed "Look" with blue.png, holds the message in its box and never takes its Enter, and whose core presses the first Enter and answers it 300 ms late,',
        () {
          late PullWorld world;
          late String images;
          final pressedAt = <DateTime>[];

          setUpAll(() async {
            images = '${(await scratchFolder()).path}/images';
            world = await PullWorld.start(
              sessionBuilder,
              images: ChatImages(directory: images, now: () => at),
              pasteHold: const Duration(seconds: 5),
            );
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              if (text.startsWith('Look')) world.showBox('[Image #1]Look');
            };
            terminals.onKeys = (terminal, keys) async {
              if (pressedAt.isEmpty) {
                // hc's latency, under load, on its first press (L426).
                final late = Completer<void>();
                Timer(const Duration(milliseconds: 300), late.complete);
                await late.future.timeout(hangAfter);
              }
              pressedAt.add(DateTime.now());
            };
          });

          group('when you send it, then "Next",', () {
            setUpAll(() async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                'Look',
                images: [ChatImage(name: 'blue.png', bytes: png)],
              );
              await world.chats.agents
                  .sendToChat(world.agent.chatId, 'Next')
                  .then<Object?>((_) => null, onError: (Object error) => error);
            });

            test(
              'then each Enter comes a second or more after hc pressed the one before (L426).',
              () {
                expect(
                  [
                    for (var i = 1; i < pressedAt.length; i++)
                      pressedAt[i].difference(pressedAt[i - 1]) >=
                          world.chats.agents.enterAgainEvery * 0.95,
                  ],
                  allOf(isNotEmpty, everyElement(isTrue)),
                );
              },
            );
          });
        },
      );

      group(
        'Given a working Claude chat whose agent queues "Look" with blue.png as it is typed,',
        () {
          late PullWorld world;
          late String images;

          setUpAll(() async {
            images = '${(await scratchFolder()).path}/images';
            world = await PullWorld.start(
              sessionBuilder,
              images: ChatImages(directory: images, now: () => at),
              pasteHold: const Duration(seconds: 30),
            );
            world.showBox('Press up to edit queued messages');
            world.chats.terminals.answeringSend = (terminal, text) async {
              if (!text.startsWith('Look')) return;
              await appendLines(world.path, [
                claudeEnqueue('[Image #1]Look', DateTime.now().toUtc()),
              ]);
              await until(
                () =>
                    world.chats.transcripts.queueEmpty(world.agent.chatId) ==
                    false,
              );
            };
          });

          group('when you send it, then "Next",', () {
            setUpAll(() async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                'Look',
                images: [ChatImage(name: 'blue.png', bytes: png)],
              );
              await world.chats.agents
                  .sendToChat(world.agent.chatId, 'Next')
                  .timeout(hangAfter);
            });

            test('then no Enter is pressed again, and "Next" goes in.', () {
              expect(typedAndPressed(world), [
                'send Look\n${bluePath(world, images)}',
                'send Next',
              ]);
            });
          });
        },
      );

      group(
        'Given a working Claude chat whose agent holds "Look" with blue.png in its box, and whose core shows it there once before "Look"\'s Enter, and answers neither of the two reads its hold asks for after it,',
        () {
          late PullWorld world;
          late Completer<void> answer;

          setUpAll(() async {
            world = await PullWorld.start(
              sessionBuilder,
              images: ChatImages(
                directory: '${(await scratchFolder()).path}/images',
              ),
              pasteHold: const Duration(seconds: 2),
            );
            answer = Completer<void>();
            addTearDown(() {
              if (!answer.isCompleted) answer.complete();
            });
            world.showBox('[Image #1]Look');
            // The look before its Enter and its hold's first read, each answered
            // once both are asked: so that read is asked before the Enter.
            var before = 0;
            final both = Completer<void>();
            var unanswered = 0;
            world.chats.terminals.onPaste = (terminal, words) => before = 2;
            world.chats.terminals.answeringSend = (terminal, text) {
              if (text.startsWith('Look')) unanswered = 2;
            };
            final answers = world.chats.core.onCall;
            world.chats.core.onCall = (method, params) {
              if (method != 'terminal.read' ||
                  params['terminal'] != world.agent.id) {
                return answers(method, params);
              }
              if (unanswered > 0) {
                unanswered--;
                return answer.future.then((_) => answers(method, params));
              }
              if (before > 0) {
                before--;
                if (before == 0) both.complete();
                return both.future.then((_) => answers(method, params));
              }
              return answers(method, params);
            };
          });

          test(
            'when you send it with the id app-1, and its hold ends, '
            'then it never says Not sent, by what its box held before its Enter.',
            () async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                'Look',
                images: [ChatImage(name: 'blue.png', bytes: png)],
                sendId: 'app-1',
              );
              final fate = await world.chats.agents.sendOnce.fateOf('app-1');

              expect(fate.kind, SendFateKind.saved);
            },
          );
        },
      );

      group(
        'Given a working Claude chat whose agent holds "Look" with blue.png in its box, and whose core answers neither of the two reads of its screen that its hold, of two seconds, asks for after "Look"\'s Enter,',
        () {
          late PullWorld world;
          late Completer<void> reading;
          late Completer<void> answer;

          setUpAll(() async {
            world = await PullWorld.start(
              sessionBuilder,
              images: ChatImages(
                directory: '${(await scratchFolder()).path}/images',
              ),
              pasteHold: const Duration(seconds: 2),
            );
            reading = Completer<void>();
            answer = Completer<void>();
            addTearDown(() {
              if (!answer.isCompleted) answer.complete();
            });
            world.showBox('[Image #1]Look');
            var unanswered = 0;
            world.chats.terminals.answeringSend = (terminal, text) {
              if (text.startsWith('Look')) unanswered = 2;
            };
            final answers = world.chats.core.onCall;
            world.chats.core.onCall = (method, params) {
              if (unanswered > 0 &&
                  method == 'terminal.read' &&
                  params['terminal'] == world.agent.id) {
                unanswered--;
                if (!reading.isCompleted) reading.complete();
                return answer.future.then((_) => answers(method, params));
              }
              return answers(method, params);
            };
          });

          group(
            'when you send it, and the server\'s typed note waits behind it while the read goes unanswered,',
            () {
              late bool typed;

              setUpAll(() async {
                await world.chats.agents.sendToChat(
                  world.agent.chatId,
                  'Look',
                  images: [ChatImage(name: 'blue.png', bytes: png)],
                );
                await untilDone(reading.future, 'the read of its screen');
                final note = world.chats.agents.typeFor(
                  world.agent.chatId,
                  '<ruddr-watch>\nnote n1\n</ruddr-watch>',
                );
                typed = await note.timeout(
                  hangAfter,
                  onTimeout: () => false,
                );
                answer.complete();
                await untilDone(note, 'the note going in');
              });

              test(
                'then the note goes in once the hold ends, without the read\'s answer.',
                () {
                  expect(typed, isTrue);
                },
              );
            },
          );
        },
      );

      group(
        'Given a working Claude chat whose agent queues "Look" with first.png at once, and still pastes "Look" with second.png sent after it,',
        () {
          late PullWorld world;

          setUpAll(() async {
            world = await PullWorld.start(
              sessionBuilder,
              images: ChatImages(
                directory: '${(await scratchFolder()).path}/images',
              ),
              pasteHold: const Duration(seconds: 30),
            );
            var sent = 0;
            world.chats.terminals.answeringSend = (terminal, text) async {
              if (!text.startsWith('Look')) return;
              sent++;
              if (sent == 1) {
                await appendLines(world.path, [
                  claudeEnqueue('[Image #1]Look', DateTime.now().toUtc()),
                ]);
                await until(
                  () =>
                      world.chats.transcripts.queueEmpty(world.agent.chatId) ==
                      false,
                );
              } else {
                world.chats.terminals.screens[terminal] = pastingScreen(
                  '[Image #2]Look',
                );
              }
            };
            await world.chats.agents.sendToChat(
              world.agent.chatId,
              'Look',
              images: [ChatImage(name: 'first.png', bytes: png)],
            );
            await world.chats.agents.sendToChat(
              world.agent.chatId,
              'Look',
              images: [ChatImage(name: 'second.png', bytes: png)],
            );
          });

          group(
            'when the server\'s typed note waits, and Claude takes the first mid-turn,',
            () {
              late bool overtook;

              setUpAll(() async {
                final note = world.chats.agents.typeFor(
                  world.agent.chatId,
                  '<ruddr-watch>\nnote n2\n</ruddr-watch>',
                );
                final takenAt = DateTime.now().toUtc();
                await appendLines(world.path, [
                  claudeRemove('[Image #1]Look', takenAt),
                  takenWithImage('first-taken', '[Image #1]Look', takenAt),
                ]);
                await until(
                  () =>
                      world.chats.list
                          .rowOf(world.agent.chatId)
                          ?.latestMessageAt ==
                      takenAt,
                );
                overtook = await note.timeout(
                  const Duration(seconds: 2),
                  onTimeout: () => false,
                );
                // The second's enqueue lets the note go, so nothing is left
                // typing as the test ends.
                await appendLines(world.path, [
                  claudeEnqueue('[Image #2]Look', DateTime.now().toUtc()),
                ]);
                await untilDone(note, 'the note going in');
              });

              test(
                'then the note waits for the second, still in Claude\'s box.',
                () {
                  expect(overtook, isFalse);
                },
              );
            },
          );
        },
      );

      group(
        'Given a working Claude chat whose agent queued "Waiting", and a first Up whose keys call hc hasn\'t answered yet,',
        () {
          late PullWorld world;
          late Completer<void> pressed;
          late Completer<void> answer;
          late Future<PulledMessages?> first;

          setUpAll(() async {
            world = await PullWorld.start(
              sessionBuilder,
              images: ChatImages(
                directory: '${(await scratchFolder()).path}/images',
              ),
              pasteHold: const Duration(milliseconds: 300),
              typedByRuddr: typedThroughHcIn,
            );
            pressed = Completer<void>();
            answer = Completer<void>();
            addTearDown(() {
              if (!answer.isCompleted) answer.complete();
            });
            final queuedAt = DateTime.now().toUtc();
            await appendLines(world.path, [
              claudeEnqueue('Waiting', queuedAt),
            ]);
            await until(
              () =>
                  world.chats.transcripts.queueEmpty(world.agent.chatId) ==
                  false,
            );
            world.showBox('Press up to edit queued messages');
            world.chats.terminals.onKeys = (terminal, keys) async {
              if (keys.first != 'up' || pressed.isCompleted) return;
              pressed.complete();
              await answer.future;
              await appendLines(world.path, [
                claudePopAll('Waiting', queuedAt),
              ]);
            };
            first = world.pulls.pull(world.agent.chatId);
            await untilDone(pressed.future, 'the first Up pressed');
          });

          group(
            'when Up is pressed again, you send "Look" with blue.png behind it, and then the first Up\'s keys are answered,',
            () {
              late bool ended;

              setUpAll(() async {
                final second = world.pulls.pull(world.agent.chatId);
                final send = world.chats.agents.sendToChat(
                  world.agent.chatId,
                  'Look',
                  images: [ChatImage(name: 'blue.png', bytes: png)],
                );
                await until(
                  () => world.chats.agents.unansweredIn(world.agent.id) == 1,
                );
                answer.complete();
                await untilDone(first, 'the first Up answered');
                ended = await Future.wait<Object?>([second, send])
                    .then((_) => true)
                    .timeout(
                      hangAfter,
                      onTimeout: () => false,
                    );
              });

              test('then the second Up and your message both end.', () {
                expect(ended, isTrue);
              });

              test('then "Look" is typed into the agent once.', () {
                expect(
                  world.typed.where((text) => text.startsWith('Look')),
                  hasLength(1),
                );
              });
            },
          );
        },
      );

      group(
        'Given a working Claude chat whose agent queued nine messages with an image each, "Look 0" to "Look 8", and still pastes a tenth, "Look 0" with another image,',
        () {
          late PullWorld world;

          setUpAll(() async {
            world = await PullWorld.start(
              sessionBuilder,
              images: ChatImages(
                directory: '${(await scratchFolder()).path}/images',
              ),
              pasteHold: const Duration(seconds: 30),
            );
            const words = [
              'Look 0',
              'Look 1',
              'Look 2',
              'Look 3',
              'Look 4',
              'Look 5',
              'Look 6',
              'Look 7',
              'Look 8',
            ];
            var sent = 0;
            world.chats.terminals.answeringSend = (terminal, text) async {
              if (!text.startsWith('Look')) return;
              final index = sent++;
              if (index < words.length) {
                await appendLines(world.path, [
                  claudeEnqueue(
                    '[Image #${index + 1}]${words[index]}',
                    DateTime.now().toUtc(),
                  ),
                ]);
              } else {
                world.chats.terminals.screens[terminal] = pastingScreen(
                  '[Image #10]Look 0',
                );
              }
            };
            for (final (index, text) in [...words, 'Look 0'].indexed) {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                text,
                images: [ChatImage(name: 'image-$index.png', bytes: png)],
              );
            }
          });

          group(
            'when the server\'s typed note waits, and Claude takes the first mid-turn,',
            () {
              late bool overtook;

              setUpAll(() async {
                final note = world.chats.agents.typeFor(
                  world.agent.chatId,
                  '<ruddr-watch>\nnote n3\n</ruddr-watch>',
                );
                final takenAt = DateTime.now().toUtc();
                await appendLines(world.path, [
                  claudeRemove('[Image #1]Look 0', takenAt),
                  takenWithImage('look-0', '[Image #1]Look 0', takenAt),
                ]);
                await until(
                  () =>
                      world.chats.list
                          .rowOf(world.agent.chatId)
                          ?.latestMessageAt ==
                      takenAt,
                );
                overtook = await note.timeout(
                  const Duration(seconds: 2),
                  onTimeout: () => false,
                );
                // The tenth's enqueue lets the note go, so nothing is left
                // typing as the test ends.
                await appendLines(world.path, [
                  claudeEnqueue('[Image #10]Look 0', DateTime.now().toUtc()),
                ]);
                await untilDone(note, 'the note going in');
              });

              test(
                'then the note waits for the tenth, still in Claude\'s box.',
                () {
                  expect(overtook, isFalse);
                },
              );
            },
          );
        },
      );

      group(
        'Given a working Claude chat whose agent queued "Look" with first.png, and an Up that pulled it back into Claude\'s box,',
        () {
          late PullWorld world;

          setUpAll(() async {
            world = await PullWorld.start(
              sessionBuilder,
              images: ChatImages(
                directory: '${(await scratchFolder()).path}/images',
              ),
              // Outlasting the wait for the note (S306), so its line
              // alone lets it go in.
              pasteHold: hangAfter * 2,
            );
            var queued = false;
            world.chats.terminals.answeringSend = (terminal, text) async {
              if (text.startsWith('Look') && !queued) {
                queued = true;
                // Stamped as Claude queues it, once typed (S306): an
                // enqueue stamped before the server typed it isn't this
                // message's, and the lane would wait out the hold.
                await appendLines(world.path, [
                  claudeEnqueue('[Image #1]Look', DateTime.now().toUtc()),
                ]);
              }
            };
            await world.chats.agents.sendToChat(
              world.agent.chatId,
              'Look',
              images: [ChatImage(name: 'first.png', bytes: png)],
            );
            await until(
              () =>
                  world.chats.transcripts.queueEmpty(world.agent.chatId) ==
                  false,
            );
            world.showBox('Press up to edit queued messages');
            world.onUp([
              claudePopAll('[Image #1]Look', DateTime.now().toUtc()),
            ]);
            await world.pulls.pull(world.agent.chatId);
          });

          group(
            'when you send "Look" with second.png, the server\'s typed note waits behind it, and its line comes as Claude takes it,',
            () {
              late bool typed;

              setUpAll(() async {
                await world.chats.agents.sendToChat(
                  world.agent.chatId,
                  'Look',
                  images: [ChatImage(name: 'second.png', bytes: png)],
                );
                final note = world.chats.agents.typeFor(
                  world.agent.chatId,
                  '<ruddr-watch>\nnote n4\n</ruddr-watch>',
                );
                await appendLines(world.path, [
                  takenWithImage(
                    'second',
                    '[Image #1]Look',
                    DateTime.now().toUtc(),
                  ),
                ]);
                typed = await note.timeout(
                  hangAfter,
                  onTimeout: () => false,
                );
                await untilDone(note, 'the note going in');
              });

              test('then the note goes in once the line comes.', () {
                expect(typed, isTrue);
              });
            },
          );
        },
      );

      group(
        'Given a working Claude chat whose agent queued "Look" with first.png, and then moved to a new transcript, as a clear does,',
        () {
          late PullWorld world;
          late String next;

          setUpAll(() async {
            world = await PullWorld.start(
              sessionBuilder,
              images: ChatImages(
                directory: '${(await scratchFolder()).path}/images',
              ),
              // Outlasting the wait for the note (S306), so its line
              // alone lets it go in.
              pasteHold: hangAfter * 2,
            );
            var queued = false;
            world.chats.terminals.answeringSend = (terminal, text) async {
              if (text.startsWith('Look') && !queued) {
                queued = true;
                // Stamped as Claude queues it, once typed (S306): an
                // enqueue stamped before the server typed it isn't this
                // message's, and the lane would wait out the hold.
                await appendLines(world.path, [
                  claudeEnqueue('[Image #1]Look', DateTime.now().toUtc()),
                ]);
              }
            };
            await world.chats.agents.sendToChat(
              world.agent.chatId,
              'Look',
              images: [ChatImage(name: 'first.png', bytes: png)],
            );
            await until(
              () =>
                  world.chats.transcripts.queueEmpty(world.agent.chatId) ==
                  false,
            );
            next = '${(await scratchFolder()).path}/cleared.jsonl';
            await writeLines(next, [
              claudePrompt('cleared', 'Start again.', DateTime.now().toUtc()),
            ]);
            await world.chats.labelSession(
              world.agent.id,
              sessionId: 'cleared',
              path: next,
              source: 'clear',
            );
            await until(
              () =>
                  world.chats.transcripts.queueEmpty(world.agent.chatId) ==
                  true,
            );
          });

          group(
            'when you send "Look" with second.png, the server\'s typed note waits behind it, and its line comes in the new transcript as Claude takes it,',
            () {
              late bool typed;

              setUpAll(() async {
                await world.chats.agents.sendToChat(
                  world.agent.chatId,
                  'Look',
                  images: [ChatImage(name: 'second.png', bytes: png)],
                );
                final note = world.chats.agents.typeFor(
                  world.agent.chatId,
                  '<ruddr-watch>\nnote n5\n</ruddr-watch>',
                );
                await appendLines(next, [
                  takenWithImage(
                    'second',
                    '[Image #1]Look',
                    DateTime.now().toUtc(),
                  ),
                ]);
                typed = await note.timeout(
                  hangAfter,
                  onTimeout: () => false,
                );
                await untilDone(note, 'the note going in');
              });

              test('then the note goes in once the line comes.', () {
                expect(typed, isTrue);
              });
            },
          );
        },
      );

      group(
        'Given a working Claude chat whose agent queued "Look" with blue.png,',
        () {
          late PullWorld world;

          setUpAll(() async {
            world = await PullWorld.start(
              sessionBuilder,
              images: ChatImages(
                directory: '${(await scratchFolder()).path}/images',
              ),
            );
            world.chats.terminals.answeringSend = (terminal, text) async {
              if (!text.startsWith('Look')) return;
              await appendLines(world.path, [
                claudeEnqueue('[Image #1]Look', DateTime.now().toUtc()),
              ]);
            };
            await world.chats.agents.sendToChat(
              world.agent.chatId,
              'Look',
              images: [ChatImage(name: 'blue.png', bytes: png)],
            );
            await until(
              () => world.chats.agents.dueLinesOf(world.agent.chatId) == 1,
            );
          });

          group('when you stop its agent and its chat ends,', () {
            late int due;

            setUpAll(() async {
              await world.chats.agents.stop(world.agent.id);
              await until(
                () =>
                    world.chats.agents.rowOf(world.agent.chatId)?.endedAt !=
                    null,
              );
              due = world.chats.agents.dueLinesOf(world.agent.chatId);
            });

            test(
              'then the server keeps none of its messages waiting for a line.',
              () {
                expect(due, 0);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
