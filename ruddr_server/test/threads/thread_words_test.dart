import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeImagePrompt, claudePrompt, claudeReply, claudeTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/thread_world.dart';
import '../support/sessions.dart';

DateTime at(int minute) => DateTime.utc(2026, 11, 14, 9, minute);

/// A thread started on a message's words keeps them (S409; docs.md, A note
/// on words): their text and where they start in the message, in the
/// thread's own file, never the database (SPEC §6), its row carrying them
/// as the app's watch and the Threads list get it, through a restart; its
/// first message to its agent quotes them after your words. One started
/// from a whole message, or from nothing, carries none, and so does one
/// whose file was written before S409.
void main() {
  withServerpod(
    'A thread on a message\'s words',
    (builder, endpoints) {
      Future<ThreadChat> chatWithAnswer(
        ThreadWorld world, {
        required String id,
        required String text,
      }) async {
        final chat = await world.claudeChat();
        await world.write(chat, [
          claudePrompt('p1', 'Shall the notes list the fixes?', at(1)),
          claudeReply(id, text, at(2), tokens: 9),
          claudeTurnEnd('e1', at(3)),
        ], read: () => world.latestIs(chat, text));
        return chat;
      }

      group(
        'Given a Claude chat whose agent answered "They do, under Fixed.", its threads watched,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late List<ThreadEvent> events;

          setUpAll(() async {
            world = await ThreadWorld.start(builder, now: () => at(5));
            chat = await chatWithAnswer(
              world,
              id: 'r1',
              text: 'They do, under Fixed.',
            );
            events = [];
            final watching = world.threads
                .watch(chat.chatId)
                .listen(events.add);
            addTearDown(watching.cancel);
            await until(() => events.isNotEmpty);
          });

          group(
            'when you start a thread on the words "under Fixed", at 9 of that answer, with "And the docs?",',
            () {
              late String typed;

              setUpAll(() async {
                RuddrServices.threads = world.threads;
                addTearDown(() => RuddrServices.threads = null);
                await endpoints.threads.start(
                  asOwner(builder),
                  chat.chatId,
                  'And the docs?',
                  topic: 'They do, under Fixed.',
                  fromItem: 'r1',
                  words: QuotedWords(text: 'under Fixed', start: 9),
                );
                await until(() => events.length >= 2);
                typed = world.typedInto(chat).last;
              });

              test(
                'then its agent is typed your words, then "on the words “under Fixed”".',
                () {
                  // Claude's paste keeps its blank line with a zero-width
                  // space (S369).
                  expect(
                    typed,
                    '[thread t1 · They do, under Fixed.] And the docs?\n'
                    '\u200B\n'
                    'on the words “under Fixed”',
                  );
                },
              );

              test(
                'then the app\'s watch is told the thread with those words, at 9.',
                () {
                  expect(
                    [
                      for (final event in events.skip(1))
                        (
                          event.kind,
                          event.thread?.number,
                          event.thread?.words?.text,
                          event.thread?.words?.start,
                        ),
                    ],
                    [(ThreadEventKind.changed, 1, 'under Fixed', 9)],
                  );
                },
              );

              test(
                'then the chat\'s threads list t1 with those words, at 9.',
                () {
                  expect(
                    [
                      for (final thread in world.threads.threadsOf(
                        chat.chatId,
                      ))
                        (
                          thread.number,
                          thread.words?.text,
                          thread.words?.start,
                        ),
                    ],
                    [(1, 'under Fixed', 9)],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given your thread t1 on the words "under Fixed", at 9 of a Claude chat\'s answer "They do, under Fixed.",',
        () {
          late ThreadWorld before;
          late ThreadChat chat;
          late ChatThread thread;

          setUpAll(() async {
            before = await ThreadWorld.start(builder, now: () => at(5));
            chat = await chatWithAnswer(
              before,
              id: 'r1',
              text: 'They do, under Fixed.',
            );
            thread = await before.threads.begin(
              chat.chatId,
              'And the docs?',
              topic: 'They do, under Fixed.',
              fromItem: 'r1',
              words: QuotedWords(text: 'under Fixed', start: 9),
            );
          });

          group('when its agent replies "Docs too." in it,', () {
            late List<ChatItem> told;

            setUpAll(() async {
              told = [];
              final telling = before.threads.chatLines.listen(
                (event) => told.add(event.line),
              );
              addTearDown(telling.cancel);
              await before.threads.reply(chat.token, 't1', 'Docs too.');
              await until(() => told.isNotEmpty);
            });

            test(
              'then the chat\'s live stream is told that reply as t1\'s first message.',
              () {
                expect(
                  [for (final line in told) (line.id, line.text)],
                  [('thread:${thread.id}:m1', 'Docs too.')],
                );
              },
            );

            group('and the server starts again,', () {
              late QuotedWords? words;
              late List<ChatItem> items;

              setUpAll(() async {
                await before.close();
                final after = await ThreadWorld.start(
                  builder,
                  now: () => at(7),
                  directory: before.directory,
                  hcTerminals: before.chats.terminals.records.values.toList(),
                );
                words = after.threadOf(chat, 1).words;
                items = await after.threadItems(thread.id!);
              });

              test('then t1 still carries those words, at 9.', () {
                expect((words?.text, words?.start), ('under Fixed', 9));
              });

              test(
                'then t1 holds that answer, then its agent\'s reply as its first message.',
                () {
                  expect(
                    [for (final item in items) (item.id, item.text)],
                    [
                      ('r1', 'They do, under Fixed.'),
                      ('thread:${thread.id}:m1', 'Docs too.'),
                    ],
                  );
                },
              );
            });
          });
        },
      );

      group(
        'Given your thread t1 on the words "under Fixed", at 9 of a Claude chat\'s answer "They do, under Fixed.", started with "And the docs?",',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;

          setUp(() async {
            world = await ThreadWorld.start(builder, now: () => at(5));
            chat = await chatWithAnswer(
              world,
              id: 'r1',
              text: 'They do, under Fixed.',
            );
            thread = await world.threads.begin(
              chat.chatId,
              'And the docs?',
              topic: 'They do, under Fixed.',
              fromItem: 'r1',
              words: QuotedWords(text: 'under Fixed', start: 9),
            );
          });

          test(
            'when Claude takes your message, the words told after it, and answers "Docs too.", '
            'then t1 holds that answer, then your words alone, then its agent\'s answer (L421).',
            () async {
              await world.write(chat, [
                claudePrompt(
                  'p2',
                  '[thread t1 · They do, under Fixed.] And the docs?\n'
                      '\n'
                      'on the words “under Fixed”',
                  at(6),
                ),
                claudeReply('r2', 'Docs too.', at(7), tokens: 9),
                claudeTurnEnd('e2', at(8)),
              ], read: () => world.toldItem(chat, 'r2'));

              final items = await world.threadItems(thread.id!);

              expect(
                [for (final item in items) (item.kind, item.text)],
                [
                  (ChatItemKind.assistantText, 'They do, under Fixed.'),
                  (ChatItemKind.userText, 'And the docs?'),
                  (ChatItemKind.assistantText, 'Docs too.'),
                ],
              );
            },
          );

          test(
            'when Claude takes your message with an image, its line losing the blank line before the words told, '
            'then t1 holds your words alone, then the image\'s mark (L421).',
            () async {
              await world.write(chat, [
                claudeImagePrompt(
                  'p2',
                  '[Image #1] [thread t1 · They do, under Fixed.] And the docs?\n'
                      'on the words “under Fixed”',
                  at(6),
                  images: 1,
                ),
                claudeReply('r2', 'Docs too.', at(7), tokens: 9),
                claudeTurnEnd('e2', at(8)),
              ], read: () => world.toldItem(chat, 'r2'));

              final items = await world.threadItems(thread.id!);

              expect(
                [
                  for (final item in items)
                    if (item.kind == ChatItemKind.userText) item.text,
                ],
                ['And the docs?\n[image]'],
              );
            },
          );
        },
      );

      group(
        'Given your thread t1 from a Claude chat\'s whole answer "They do, under Fixed.", started with "And the docs?",',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;

          setUp(() async {
            world = await ThreadWorld.start(builder, now: () => at(5));
            chat = await chatWithAnswer(
              world,
              id: 'r1',
              text: 'They do, under Fixed.',
            );
            thread = await world.threads.begin(
              chat.chatId,
              'And the docs?',
              topic: 'They do, under Fixed.',
              fromItem: 'r1',
            );
          });

          test(
            'when Claude takes your message, and answers "Docs too.", '
            'then t1 holds that whole answer, then your message as you wrote it, then its agent\'s answer (L421).',
            () async {
              await world.write(chat, [
                claudePrompt(
                  'p2',
                  '[thread t1 · They do, under Fixed.] And the docs?',
                  at(6),
                ),
                claudeReply('r2', 'Docs too.', at(7), tokens: 9),
                claudeTurnEnd('e2', at(8)),
              ], read: () => world.toldItem(chat, 'r2'));

              final items = await world.threadItems(thread.id!);

              expect(
                [for (final item in items) (item.kind, item.text)],
                [
                  (ChatItemKind.assistantText, 'They do, under Fixed.'),
                  (ChatItemKind.userText, 'And the docs?'),
                  (ChatItemKind.assistantText, 'Docs too.'),
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent answered "They do.", then "Under Fixed." in a paragraph of its own,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;

          setUpAll(() async {
            world = await ThreadWorld.start(builder, now: () => at(5));
            chat = await chatWithAnswer(
              world,
              id: 'r1',
              text: 'They do.\n\nUnder Fixed.',
            );
          });

          test(
            'when you start a thread on the words "do.", then "Under", across its paragraphs, at 5, '
            'then its agent is typed those words on one line, "on the words “do. Under”".',
            () async {
              await world.threads.begin(
                chat.chatId,
                'And the docs?',
                topic: 'They do.',
                fromItem: 'r1',
                words: QuotedWords(text: 'do.\n\nUnder', start: 5),
              );

              // Claude's paste keeps its blank line with a zero-width space
              // (S369).
              expect(
                world.typedInto(chat).last,
                '[thread t1 · They do.] And the docs?\n'
                '\u200B\n'
                'on the words “do. Under”',
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent answered "They do, under Fixed.",',
        () {
          late ThreadWorld world;
          late ThreadChat chat;

          setUp(() async {
            world = await ThreadWorld.start(builder, now: () => at(5));
            chat = await chatWithAnswer(
              world,
              id: 'r1',
              text: 'They do, under Fixed.',
            );
          });

          test(
            'when you start a thread from that whole answer with "And the docs?", '
            'then its agent is typed your words alone, and t1 carries no words.',
            () async {
              await world.threads.begin(
                chat.chatId,
                'And the docs?',
                topic: 'They do, under Fixed.',
                fromItem: 'r1',
              );

              expect(
                (world.typedInto(chat).last, world.threadOf(chat, 1).words),
                ('[thread t1 · They do, under Fixed.] And the docs?', null),
              );
            },
          );

          test(
            'when you start a thread "Docs" from nothing with "And the docs?", '
            'then its agent is typed your words alone, and t1 carries no words.',
            () async {
              await world.threads.begin(
                chat.chatId,
                'And the docs?',
                topic: 'Docs',
              );

              expect(
                (world.typedInto(chat).last, world.threadOf(chat, 1).words),
                ('[thread t1 · Docs] And the docs?', null),
              );
            },
          );
        },
      );

      group(
        'Given your thread t1 from a Claude chat\'s whole answer "They do, under Fixed.", '
        'and its file as a server before S409 wrote it, holding its agent\'s reply "Docs too." alone,',
        () {
          late ThreadWorld before;
          late ThreadChat chat;
          late ChatThread thread;

          setUpAll(() async {
            before = await ThreadWorld.start(builder, now: () => at(5));
            chat = await chatWithAnswer(
              before,
              id: 'r1',
              text: 'They do, under Fixed.',
            );
            thread = await before.threads.begin(
              chat.chatId,
              'And the docs?',
              topic: 'They do, under Fixed.',
              fromItem: 'r1',
            );
            await before.close();
            final file = File(
              '${before.directory.path}/threads/${chat.chatId}/t1.jsonl',
            );
            await file.parent.create(recursive: true);
            await file.writeAsString(
              '${jsonEncode({'kind': 'message', 'at': at(6).toIso8601String(), 'text': 'Docs too.'})}\n',
            );
          });

          group('when the server starts again,', () {
            late QuotedWords? words;
            late List<ChatItem> items;

            setUpAll(() async {
              final after = await ThreadWorld.start(
                builder,
                now: () => at(7),
                directory: before.directory,
                hcTerminals: before.chats.terminals.records.values.toList(),
              );
              words = after.threadOf(chat, 1).words;
              items = await after.threadItems(thread.id!);
            });

            test('then t1 carries no words.', () {
              expect(words, isNull);
            });

            test(
              'then t1 holds that answer, then its agent\'s reply as its first message.',
              () {
                expect(
                  [for (final item in items) (item.id, item.text)],
                  [
                    ('r1', 'They do, under Fixed.'),
                    ('thread:${thread.id}:m1', 'Docs too.'),
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat whose agent answered "They do, under Fixed.", '
        'and your thread on the words "under Fixed" refused for an image that is no picture,',
        () {
          late ThreadWorld before;
          late ThreadChat chat;
          late Object? refusal;

          setUpAll(() async {
            before = await ThreadWorld.start(builder, now: () => at(5));
            chat = await chatWithAnswer(
              before,
              id: 'r1',
              text: 'They do, under Fixed.',
            );
            try {
              await before.threads.begin(
                chat.chatId,
                'And the docs?',
                topic: 'They do, under Fixed.',
                fromItem: 'r1',
                words: QuotedWords(text: 'under Fixed', start: 9),
                images: [
                  ChatImage(
                    name: 'notes.txt',
                    bytes: ByteData.sublistView(utf8.encode('not a picture')),
                  ),
                ],
              );
              refusal = null;
            } on AgentException catch (error) {
              refusal = error.kind;
            }
          });

          group(
            'when you start t1 again from that whole answer, and the server starts again,',
            () {
              late ChatThread started;
              late List<ChatThread> kept;

              setUpAll(() async {
                started = await before.threads.begin(
                  chat.chatId,
                  'And the docs?',
                  topic: 'They do, under Fixed.',
                  fromItem: 'r1',
                );
                await before.close();
                final after = await ThreadWorld.start(
                  builder,
                  now: () => at(7),
                  directory: before.directory,
                  hcTerminals: before.chats.terminals.records.values.toList(),
                );
                kept = after.threads.threadsOf(chat.chatId);
              });

              test(
                'then the refused one was refused as invalid, and t1 carries no words.',
                () {
                  expect(
                    refusal,
                    AgentErrorKind.invalid,
                  );
                  expect(
                    [for (final row in kept) (row.id, row.number, row.words)],
                    [(started.id, 1, null)],
                  );
                },
              );
            },
          );
        },
      );
      group(
        'Given your thread t1 on the words "under Fixed", at 9 of a Claude chat\'s answer "They do, under Fixed.", '
        'and its file then holding a reply cut short, as a disk can leave it,',
        () {
          late ThreadWorld before;
          late ThreadChat chat;

          setUpAll(() async {
            before = await ThreadWorld.start(builder, now: () => at(5));
            chat = await chatWithAnswer(
              before,
              id: 'r1',
              text: 'They do, under Fixed.',
            );
            await before.threads.begin(
              chat.chatId,
              'And the docs?',
              topic: 'They do, under Fixed.',
              fromItem: 'r1',
              words: QuotedWords(text: 'under Fixed', start: 9),
            );
            await before.close();
            await File(
              '${before.directory.path}/threads/${chat.chatId}/t1.jsonl',
            ).writeAsString('{"kind":"message","te', mode: FileMode.append);
          });

          test(
            'when the server starts again, then it starts, and t1 still carries those words, at 9.',
            () async {
              final after = await ThreadWorld.start(
                builder,
                now: () => at(7),
                directory: before.directory,
                hcTerminals: before.chats.terminals.records.values.toList(),
              );
              final words = after.threadOf(chat, 1).words;

              expect((words?.text, words?.start), ('under Fixed', 9));
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent answered "They do, under Fixed.", '
        'and a file t1.jsonl another thread t1 left there, on the words "under Fixed", as a stop cut its forget short,',
        () {
          late ThreadWorld before;
          late ThreadChat chat;

          setUp(() async {
            before = await ThreadWorld.start(builder, now: () => at(5));
            chat = await chatWithAnswer(
              before,
              id: 'r1',
              text: 'They do, under Fixed.',
            );
            final file = File(
              '${before.directory.path}/threads/${chat.chatId}/t1.jsonl',
            );
            await file.parent.create(recursive: true);
            await file.writeAsString(
              '${jsonEncode({
                'kind': 'words',
                'at': at(4).toIso8601String(),
                'thread': 999,
                'words': {'text': 'under Fixed', 'start': 9},
              })}\n',
            );
          });

          test(
            'when you start t1 from that whole answer, and the server starts again, '
            'then t1 carries no words.',
            () async {
              await before.threads.begin(
                chat.chatId,
                'And the docs?',
                topic: 'They do, under Fixed.',
                fromItem: 'r1',
              );
              await before.close();
              final after = await ThreadWorld.start(
                builder,
                now: () => at(7),
                directory: before.directory,
                hcTerminals: before.chats.terminals.records.values.toList(),
              );

              expect(after.threadOf(chat, 1).words, isNull);
            },
          );

          test(
            'when you start t1 on the words "They do", at 0 of that answer, and the server starts again, '
            'then t1 carries "They do", at 0.',
            () async {
              await before.threads.begin(
                chat.chatId,
                'And the docs?',
                topic: 'They do, under Fixed.',
                fromItem: 'r1',
                words: QuotedWords(text: 'They do', start: 0),
              );
              await before.close();
              final after = await ThreadWorld.start(
                builder,
                now: () => at(7),
                directory: before.directory,
                hcTerminals: before.chats.terminals.records.values.toList(),
              );
              final words = after.threadOf(chat, 1).words;

              expect((words?.text, words?.start), ('They do', 0));
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
