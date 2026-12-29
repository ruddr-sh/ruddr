import 'dart:io';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeImagePrompt,
        claudeImageSources,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexReply,
        codexTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/image_paths_test.dart'
    show enqueueLine, png, removeLine, saved, takenLine;
import '../transcripts/support/fixtures.dart';
import 'support/thread_world.dart';

DateTime at(int minute) => DateTime.utc(2026, 11, 14, 9, minute);

/// The id the chat's images keep gauge.png by, saved at [at] (0).
final gauge = saved('20261114T090000.000Z', 'gauge.png');

/// The id they keep dial.png by, saved at [at] (0).
final dial = saved('20261114T090000.000Z', 'dial.png');

/// A message of yours with images in a thread stays in it (L510): Claude
/// writes it on one line and its images' paths on the next, and the
/// message drawn again with its images is marked with its thread as it
/// was, its tag out of its words. Neither the chat's stream nor its page
/// holds it outside the thread, live, after the server starts again, nor
/// taken mid-turn; Codex's, its paths among its words, and one in no
/// thread show as they did.
void main() {
  withServerpod(
    'A thread\'s message with images',
    (builder, endpoints) {
      /// A world whose images are kept in [folder], or a scratch folder's
      /// `images`, saved at [at] (0); over [directory] and [hcTerminals], as
      /// a server starting again. Returns it and that folder.
      Future<(ThreadWorld, String)> imagesWorld({
        String? folder,
        Directory? directory,
        List<Map<String, Object?>> hcTerminals = const [],
      }) async {
        final images = folder ?? '${(await scratchFolder()).path}/images';
        final world = await ThreadWorld.start(
          builder,
          now: () => at(0),
          directory: directory,
          hcTerminals: hcTerminals,
          images: ChatImages(directory: images, now: () => at(0)),
          pasteHold: const Duration(seconds: 1),
        );
        return (world, images);
      }

      /// [chat]'s stream, as the app watches it, once it began.
      Future<List<ChatEvent>> watched(
        ThreadWorld world,
        ThreadChat chat,
      ) async {
        final events = <ChatEvent>[];
        final watching = world.streams.watch(chat.chatId).listen(events.add);
        addTearDown(watching.cancel);
        await until(
          () => events.any((event) => event.kind == ChatEventKind.resync),
          what: 'its resync',
        );
        return events;
      }

      /// The items [events] told from [from] on, in order.
      List<ChatItem> toldFrom(List<ChatEvent> events, int from) => [
        for (final event in events.skip(from)) ...?event.items,
      ];

      /// What item [id] of [items] shows, as last told: its text, its
      /// images and its thread.
      List<Object?> shown(List<ChatItem> items, String id) {
        final item = items.lastWhere((item) => item.id == id);
        return [item.text, item.images, item.threadId];
      }

      /// [items] as their texts and images, in order.
      List<List<Object?>> texts(List<ChatItem> items) => [
        for (final item in items) [item.text, item.images],
      ];

      group(
        'Given your thread t1 "Drive" of a Claude chat, started with "Is it worn?", its images kept, and the chat\'s stream watched,',
        () {
          late ThreadWorld world;
          late String images;
          late ThreadChat chat;
          late ChatThread thread;
          late List<ChatEvent> events;

          setUpAll(() async {
            (world, images) = await imagesWorld();
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Is it worn?',
              topic: 'Drive',
            );
            events = await watched(world, chat);
          });

          group(
            'when Claude takes your answer "Nothing to worry about" in t1 with gauge.png at rest, names its path on its next line, and replies "It reads Good.",',
            () {
              late List<ChatItem> live;
              late List<ChatItem> chatPage;
              late List<ChatItem> threadPage;

              setUpAll(() async {
                final from = events.length;
                await world.write(chat, [
                  claudeImagePrompt(
                    'p1',
                    '[Image #1][thread t1 · Drive] Nothing to worry about',
                    at(1),
                    images: 1,
                    prompt: 'pr1',
                  ),
                  claudeImageSources(
                    'p1m',
                    ['$images/${chat.chatId}/$gauge'],
                    at(1),
                    prompt: 'pr1',
                  ),
                  claudeReply('r1', 'It reads Good.', at(2), tokens: 9),
                  claudeTurnEnd('e1', at(3)),
                ], read: () => world.toldItem(chat, 'r1'));
                await until(
                  () => toldFrom(events, from).any((item) => item.id == 'r1'),
                  what: 'its stream told "It reads Good."',
                );
                live = toldFrom(events, from);
                chatPage = await world.chatItems(chat);
                threadPage = await world.threadItems(thread.id!);
              });

              test('then the chat\'s stream tells each item in t1 alone.', () {
                expect({for (final item in live) item.threadId}, {thread.id});
              });

              test(
                'then the stream tells your answer last as your words alone, with gauge.png, in t1.',
                () {
                  expect(shown(live, 'p1'), [
                    'Nothing to worry about',
                    [gauge],
                    thread.id,
                  ]);
                },
              );

              test('then the chat\'s page holds t1\'s line alone.', () {
                expect(drawn(chatPage), [
                  (ChatItemKind.threadLine, 'Drive', thread.id),
                ]);
              });

              test(
                'then t1\'s page holds your words alone with gauge.png, then its reply.',
                () {
                  expect(texts(threadPage), [
                    [
                      'Nothing to worry about',
                      [gauge],
                    ],
                    ['It reads Good.', null],
                  ]);
                },
              );

              group('and the server starts again,', () {
                late List<ChatItem> chatPageAfter;
                late List<ChatItem> threadPageAfter;

                setUpAll(() async {
                  await world.close();
                  final (after, _) = await imagesWorld(
                    folder: images,
                    directory: world.directory,
                    hcTerminals: world.chats.terminals.records.values.toList(),
                  );
                  chatPageAfter = await after.chatItems(chat);
                  threadPageAfter = await after.threadItems(thread.id!);
                });

                test('then the chat\'s page holds t1\'s line alone.', () {
                  expect(drawn(chatPageAfter), [
                    (ChatItemKind.threadLine, 'Drive', thread.id),
                  ]);
                });

                test(
                  'then t1\'s page holds your words alone with gauge.png, then its reply.',
                  () {
                    expect(texts(threadPageAfter), [
                      [
                        'Nothing to worry about',
                        [gauge],
                      ],
                      ['It reads Good.', null],
                    ]);
                  },
                );
              });
            },
          );
        },
      );

      group(
        'Given your thread t1 "Drive" of a Claude chat, started with "Is it worn?", its images kept, and the chat\'s stream watched,',
        () {
          late ThreadWorld world;
          late String images;
          late ThreadChat chat;
          late ChatThread thread;
          late List<ChatEvent> events;

          setUpAll(() async {
            (world, images) = await imagesWorld();
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Is it worn?',
              topic: 'Drive',
            );
            events = await watched(world, chat);
          });

          group(
            'when Claude takes your answer "Both read Good" in t1 with gauge.png and dial.png at rest, names their paths on its next line, and replies "Then it is fine.",',
            () {
              late List<ChatItem> live;
              late List<ChatItem> chatPage;
              late List<ChatItem> threadPage;

              setUpAll(() async {
                final from = events.length;
                await world.write(chat, [
                  claudeImagePrompt(
                    'p1',
                    '[Image #1] [Image #2][thread t1 · Drive] Both read Good',
                    at(1),
                    images: 2,
                    prompt: 'pr1',
                  ),
                  claudeImageSources(
                    'p1m',
                    [
                      '$images/${chat.chatId}/$gauge',
                      '$images/${chat.chatId}/$dial',
                    ],
                    at(1),
                    prompt: 'pr1',
                  ),
                  claudeReply('r1', 'Then it is fine.', at(2), tokens: 9),
                  claudeTurnEnd('e1', at(3)),
                ], read: () => world.toldItem(chat, 'r1'));
                await until(
                  () => toldFrom(events, from).any((item) => item.id == 'r1'),
                  what: 'its stream told "Then it is fine."',
                );
                live = toldFrom(events, from);
                chatPage = await world.chatItems(chat);
                threadPage = await world.threadItems(thread.id!);
              });

              test('then the chat\'s stream tells each item in t1 alone.', () {
                expect({for (final item in live) item.threadId}, {thread.id});
              });

              test('then the chat\'s page holds t1\'s line alone.', () {
                expect(drawn(chatPage), [
                  (ChatItemKind.threadLine, 'Drive', thread.id),
                ]);
              });

              test(
                'then t1\'s page holds your words alone with gauge.png and dial.png, in order, then its reply.',
                () {
                  expect(texts(threadPage), [
                    [
                      'Both read Good',
                      [gauge, dial],
                    ],
                    ['Then it is fine.', null],
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given your thread t1 "Drive" of a Claude chat, started with "Is it worn?", its images kept, and the chat\'s stream watched,',
        () {
          late ThreadWorld world;
          late String images;
          late ThreadChat chat;
          late ChatThread thread;
          late List<ChatEvent> events;

          setUpAll(() async {
            (world, images) = await imagesWorld();
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Is it worn?',
              topic: 'Drive',
            );
            events = await watched(world, chat);
          });

          group(
            'when Claude takes your answer in t1, gauge.png alone, at rest, names its path on its next line, and replies "It reads Good.",',
            () {
              late List<ChatItem> live;
              late List<ChatItem> chatPage;
              late List<ChatItem> threadPage;

              setUpAll(() async {
                final from = events.length;
                await world.write(chat, [
                  claudeImagePrompt(
                    'p1',
                    '[Image #1][thread t1 · Drive]',
                    at(1),
                    images: 1,
                    prompt: 'pr1',
                  ),
                  claudeImageSources(
                    'p1m',
                    ['$images/${chat.chatId}/$gauge'],
                    at(1),
                    prompt: 'pr1',
                  ),
                  claudeReply('r1', 'It reads Good.', at(2), tokens: 9),
                  claudeTurnEnd('e1', at(3)),
                ], read: () => world.toldItem(chat, 'r1'));
                await until(
                  () => toldFrom(events, from).any((item) => item.id == 'r1'),
                  what: 'its stream told "It reads Good."',
                );
                live = toldFrom(events, from);
                chatPage = await world.chatItems(chat);
                threadPage = await world.threadItems(thread.id!);
              });

              test('then the chat\'s stream tells each item in t1 alone.', () {
                expect({for (final item in live) item.threadId}, {thread.id});
              });

              test('then the chat\'s page holds t1\'s line alone.', () {
                expect(drawn(chatPage), [
                  (ChatItemKind.threadLine, 'Drive', thread.id),
                ]);
              });

              test(
                'then t1\'s page holds gauge.png with no words, then its reply.',
                () {
                  expect(texts(threadPage), [
                    [
                      '',
                      [gauge],
                    ],
                    ['It reads Good.', null],
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given your thread t1 "Drive" of a Claude chat at work, started with "Is it worn?", its images kept, and the chat\'s stream watched,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;
          late List<ChatEvent> events;

          setUpAll(() async {
            (world, _) = await imagesWorld();
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Is it worn?',
              topic: 'Drive',
            );
            world.chats.terminals.status(chat.agent.id, 'working');
            events = await watched(world, chat);
          });

          group(
            'when you answer "Nothing to worry about" in t1 with gauge.png, and Claude queues it and takes it mid-turn,',
            () {
              late List<ChatItem> live;
              late List<ChatItem> chatPage;

              setUpAll(() async {
                final from = events.length;
                await world.threads.write(
                  thread.id!,
                  'Nothing to worry about',
                  images: [ChatImage(name: 'gauge.png', bytes: png)],
                );
                const prompt =
                    '[Image #1][thread t1 · Drive] Nothing to worry about';
                await appendLines(chat.path, [enqueueLine(prompt, at(1))]);
                await until(
                  () => toldFrom(events, from).any((item) => item.queued),
                  what: 'its stream told it queued',
                );
                await appendLines(chat.path, [
                  removeLine(prompt, at(2), 'taken'),
                  takenLine('taken', prompt, at(1)),
                ]);
                await until(
                  () =>
                      toldFrom(events, from).any((item) => item.id == 'taken'),
                  what: 'its stream told it taken',
                );
                live = toldFrom(events, from);
                chatPage = await world.chatItems(chat);
              });

              test(
                'then the stream tells it taken as your words alone, with gauge.png, in t1.',
                () {
                  expect(shown(live, 'taken'), [
                    'Nothing to worry about',
                    [gauge],
                    thread.id,
                  ]);
                },
              );

              test('then the chat\'s page holds t1\'s line alone.', () {
                expect(drawn(chatPage), [
                  (ChatItemKind.threadLine, 'Drive', thread.id),
                ]);
              });
            },
          );
        },
      );

      group('Given a Claude chat with no threads, its images kept,', () {
        late ThreadWorld world;
        late ThreadChat chat;

        setUp(() async {
          (world, _) = await imagesWorld();
          chat = await world.claudeChat();
        });

        test('when you start a thread with gauge.png alone, '
            'then it is titled Picture.', () async {
          final thread = await world.threads.begin(
            chat.chatId,
            '',
            images: [ChatImage(name: 'gauge.png', bytes: png)],
          );

          expect(thread.topic, 'Picture');
        });

        test('when you start a thread with gauge.png and dial.png alone, '
            'then it is titled 2 pictures.', () async {
          final thread = await world.threads.begin(
            chat.chatId,
            '',
            images: [
              ChatImage(name: 'gauge.png', bytes: png),
              ChatImage(name: 'dial.png', bytes: png),
            ],
          );

          expect(thread.topic, '2 pictures');
        });
      });

      group(
        'Given your thread "Drive", started with gauge.png alone, which its Claude took,',
        () {
          late ThreadWorld world;
          late ChatThread thread;

          setUpAll(() async {
            final (started, images) = await imagesWorld();
            world = started;
            final chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              '',
              topic: 'Drive',
              images: [ChatImage(name: 'gauge.png', bytes: png)],
            );
            await world.write(chat, [
              claudeImagePrompt(
                'p1',
                '[Image #1][thread t1 · Drive]',
                at(1),
                images: 1,
                prompt: 'pr1',
              ),
              claudeImageSources(
                'p1m',
                ['$images/${chat.chatId}/$gauge'],
                at(1),
                prompt: 'pr1',
              ),
            ], read: () => world.toldSpanOf(chat, thread.id!));
          });

          test('when you retitle it blank, '
              'then it is titled Picture.', () async {
            final retitled = await world.threads.retitle(thread.id!, '');

            expect(retitled.topic, 'Picture');
          });
        },
      );

      group(
        'Given a Claude chat in no thread, its images kept, and its stream watched,',
        () {
          late ThreadWorld world;
          late String images;
          late ThreadChat chat;
          late List<ChatEvent> events;

          setUpAll(() async {
            (world, images) = await imagesWorld();
            chat = await world.claudeChat();
            events = await watched(world, chat);
          });

          group(
            'when Claude takes your message "Look at this" with gauge.png at rest, and names its path on its next line,',
            () {
              late List<ChatItem> live;
              late List<ChatItem> chatPage;

              setUpAll(() async {
                final from = events.length;
                await world.write(chat, [
                  claudeImagePrompt(
                    'p1',
                    '[Image #1]Look at this',
                    at(1),
                    images: 1,
                    prompt: 'pr1',
                  ),
                  claudeImageSources(
                    'p1m',
                    ['$images/${chat.chatId}/$gauge'],
                    at(1),
                    prompt: 'pr1',
                  ),
                  claudeReply('r1', 'It reads Good.', at(2), tokens: 9),
                ], read: () => world.toldItem(chat, 'r1'));
                await until(
                  () => toldFrom(events, from).any((item) => item.id == 'r1'),
                  what: 'its stream told "It reads Good."',
                );
                live = toldFrom(events, from);
                chatPage = await world.chatItems(chat);
              });

              test(
                'then the stream tells it last as your words with gauge.png, in no thread.',
                () {
                  expect(shown(live, 'p1'), [
                    'Look at this',
                    [gauge],
                    null,
                  ]);
                },
              );

              test(
                'then the chat\'s page holds it as your words with gauge.png, in no thread.',
                () {
                  expect(shown(chatPage, 'p1'), [
                    'Look at this',
                    [gauge],
                    null,
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given your thread t1 "Drive" of a Codex chat, started with "Is it worn?", its images kept, and the chat\'s stream watched,',
        () {
          late ThreadWorld world;
          late String images;
          late ThreadChat chat;
          late ChatThread thread;
          late List<ChatEvent> events;

          setUpAll(() async {
            (world, images) = await imagesWorld();
            chat = await world.codexChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Is it worn?',
              topic: 'Drive',
            );
            events = await watched(world, chat);
          });

          group(
            'when Codex takes your answer "Nothing to worry about" in t1, gauge.png\'s path on its own line after it, and replies "It reads Good.",',
            () {
              late List<ChatItem> live;
              late List<ChatItem> chatPage;
              late List<ChatItem> threadPage;

              setUpAll(() async {
                final from = events.length;
                await world.write(chat, [
                  codexPrompt(
                    'c1',
                    '[thread t1 · Drive] Nothing to worry about\n'
                        '$images/${chat.chatId}/$gauge',
                    at(1),
                  ),
                  codexReply('c2', 'It reads Good.', at(2)),
                  codexTurnEnd(at(3)),
                ], read: () => world.toldItem(chat, 'c2'));
                await until(
                  () => toldFrom(events, from).any((item) => item.id == 'c2'),
                  what: 'its stream told "It reads Good."',
                );
                live = toldFrom(events, from);
                chatPage = await world.chatItems(chat);
                threadPage = await world.threadItems(thread.id!);
              });

              test('then the chat\'s stream tells each item in t1 alone.', () {
                expect({for (final item in live) item.threadId}, {thread.id});
              });

              test('then the chat\'s page holds t1\'s line alone.', () {
                expect(drawn(chatPage), [
                  (ChatItemKind.threadLine, 'Drive', thread.id),
                ]);
              });

              test(
                'then t1\'s page holds your words alone with gauge.png, then its reply.',
                () {
                  expect(texts(threadPage), [
                    [
                      'Nothing to worry about',
                      [gauge],
                    ],
                    ['It reads Good.', null],
                  ]);
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
