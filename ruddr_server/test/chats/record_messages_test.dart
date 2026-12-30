import 'dart:async';

import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/chats/chat_finds.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/said_files.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../agents/support/agent_boxes.dart' show codexScreen;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../threads/support/thread_world.dart';
import '../transcripts/image_paths_test.dart' show png, saved;
import '../transcripts/said_files_test.dart' show clock, dated, fileOf, saidIn;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudeOwnCommand, codexPrompt, codexReply, codexTurnEnd;

/// What you send that no line of its agent's transcript holds (S752), as a
/// command its agent runs itself, is a message like any other to all that
/// reads its chat (S805): the file its next agent reads, a thread on it or on
/// its words, and a Find. Should its own line come late, each goes on with
/// that line, across a restart too.
void main() {
  DateTime at(int minute) => DateTime.utc(2026, 12, 23, 15, minute);

  /// The id harbour.png is kept by, sent at 15:04.
  final harbour = saved('20261223T150400.000Z', 'harbour.png');

  withServerpod(
    'What you send that only Ruddr\'s record holds',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      // The server's clock, which what each test does moves.
      late DateTime now;

      /// An id that no session, send or line of this file had yet: the tests
      /// share its database.
      var ids = 0;
      String newId() =>
          's805-${DateTime.now().microsecondsSinceEpoch}-${++ids}';

      /// Starts a server, which looks at once for what no line shows, or one
      /// again on the hc and the data that [after] left. Its threads write
      /// through [threadSessions], when given, and each read of all its record's
      /// lines waits for [recordedLinesWait].
      Future<ThreadWorld> server({
        ThreadWorld? after,
        ChatImages? images,
        WithSession? threadSessions,
        Future<void> Function(int chatId)? recordedLinesWait,
      }) {
        now = at(0);
        return ThreadWorld.start(
          builder,
          now: () => now,
          directory: after?.directory,
          hcTerminals:
              after?.chats.terminals.records.values.toList() ?? const [],
          images: images,
          settleAfter: Duration.zero,
          threadSessions: threadSessions,
          recordedLinesWait: recordedLinesWait,
        );
      }

      /// Your messages that [world] draws in [chat] with no line of theirs.
      List<ChatItem> standing(ThreadWorld world, ThreadChat chat) =>
          world.chats.agents.sentLinesOf(chat.chatId);

      /// Waits until [chat] draws your message [sendId] with no line of its
      /// own, and gives the item that draws it (mechanics only).
      Future<String> stands(
        ThreadWorld world,
        ThreadChat chat,
        String sendId,
      ) async {
        await until(
          () => standing(world, chat).any((item) => item.sendId == sendId),
          what: '$sendId standing with no line',
        );
        return standing(
          world,
          chat,
        ).singleWhere((item) => item.sendId == sendId).id;
      }

      /// Sends [chat], a Codex chat at rest with its box empty, your [text]
      /// with [images] at [when], as [sendId], which Codex writes no line of.
      /// Gives the item that draws it (mechanics only).
      Future<String> sendsUnseen(
        ThreadWorld world,
        ThreadChat chat,
        String text, {
        required String sendId,
        required DateTime when,
        List<ChatImage> images = const [],
      }) async {
        now = when;
        world.chats.terminals.screens[chat.agent.id] = codexScreen('');
        await world.chats.agents.sendToChat(
          chat.chatId,
          text,
          sendId: sendId,
          images: images,
        );
        return stands(world, chat, sendId);
      }

      /// All that a Find of [words] in [chat] finds, in the order it's told.
      Future<List<(String, ChatFoundKind, String)>> found(
        ThreadWorld world,
        ThreadChat chat,
        String words,
      ) async {
        final finds = ChatFinds(
          transcripts: world.chats.transcripts,
          nameOf: (_) => null,
        );
        addTearDown(finds.close);
        final told = await untilDone(
          finds.find(chat.chatId, words).toList(),
          'the search to end',
        );
        return [
          for (final each in told)
            for (final item in each.items) (item.itemId, item.kind, item.text),
        ];
      }

      group(
        'Given a Codex chat that answered your "Are you there?" at 15:01 UTC with "At the moorings.", then took your "/goal Count the moorings." at 15:02, your "/ps" at 15:03 and your "Look at the quay." with harbour.png at 15:04, each with no line of its own, and said "Twelve moorings." at 15:05,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late String images;
          late String goal;
          late String picture;

          setUpAll(() async {
            images = '${(await scratchFolder()).path}/images';
            world = await server(
              images: ChatImages(directory: images, now: () => now),
            );
            chat = await world.codexChat(session: newId());
            await world.write(chat, [
              codexPrompt('p1', 'Are you there?', at(1)),
              codexReply('r1', 'At the moorings.', at(1)),
              codexTurnEnd(at(1)),
            ], read: () => world.latestIs(chat, 'At the moorings.'));
            goal = await sendsUnseen(
              world,
              chat,
              '/goal Count the moorings.',
              sendId: 'goal',
              when: at(2),
            );
            await sendsUnseen(
              world,
              chat,
              '/ps',
              sendId: 'command',
              when: at(3),
            );
            picture = await sendsUnseen(
              world,
              chat,
              'Look at the quay.',
              sendId: 'picture',
              when: at(4),
              images: [ChatImage(name: 'harbour.png', bytes: png)],
            );
            await world.write(chat, [
              codexReply('r2', 'Twelve moorings.', at(5)),
              codexTurnEnd(at(5)),
            ], read: () => world.latestIs(chat, 'Twelve moorings.'));
          });

          test(
            'when what was said is written for its next agent, '
            'then the file holds all three as yours, in their places, the picture by its path.',
            () async {
              final said = saidIn(
                world,
                directory: '${(await scratchFolder()).path}/said',
              );
              await said.write(chat.chatId);
              final file = await fileOf(said, chat.chatId);

              expect(
                file,
                '**You, ${dated(at(1))}**\n'
                'Are you there?\n'
                '\n'
                '**Codex, ${clock(at(1))}**\n'
                'At the moorings.\n'
                '\n'
                '**You, ${clock(at(2))}**\n'
                '/goal Count the moorings.\n'
                '\n'
                '**You, ${clock(at(3))}**\n'
                '/ps\n'
                '\n'
                '**You, ${clock(at(4))}**\n'
                'Look at the quay.\n'
                '$images/${chat.chatId}/$harbour\n'
                '\n'
                '**Codex, ${clock(at(5))}**\n'
                'Twelve moorings.\n',
              );
            },
          );

          test(
            'when "moorings" is looked for, '
            'then its last answer is found, then your goal, then its first answer.',
            () async {
              final items = await found(world, chat, 'moorings');

              expect(items, [
                ('r2', ChatFoundKind.agent, 'Twelve moorings.'),
                (goal, ChatFoundKind.yours, '/goal Count the moorings.'),
                ('r1', ChatFoundKind.agent, 'At the moorings.'),
              ]);
            },
          );

          test(
            'when your "Are you there?" is asked for by its id, far back, '
            'then it is given as its line has it.',
            () async {
              final message = await world.chats.transcripts.message(
                chat.chatId,
                'p1',
              );

              expect(
                (message?.id, message?.kind, message?.text, message?.at),
                ('p1', ChatItemKind.userText, 'Are you there?', at(1)),
              );
            },
          );

          test(
            'when your "Look at the quay." is asked for by its id, '
            'then it is given as it is recorded, with its picture.',
            () async {
              final message = await world.chats.transcripts.message(
                chat.chatId,
                picture,
              );

              expect(
                (message?.id, message?.text, message?.images?.single),
                (picture, 'Look at the quay.', harbour),
              );
            },
          );

          test(
            'when a message it never held is asked for, '
            'then none is given.',
            () async {
              final message = await world.chats.transcripts.message(
                chat.chatId,
                'none-such',
              );

              expect(message, isNull);
            },
          );

          test(
            'when "harbour" is looked for, '
            'then your message is found by its picture\'s name.',
            () async {
              final items = await found(world, chat, 'harbour');

              expect(items, [(picture, ChatFoundKind.attached, 'harbour.png')]);
            },
          );
        },
      );

      group(
        'Given a Codex chat that took your "Look at the quay." with harbour.png with no line of its own,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late String picture;

          setUpAll(() async {
            final images = '${(await scratchFolder()).path}/images';
            world = await server(
              images: ChatImages(directory: images, now: () => now),
            );
            chat = await world.codexChat(session: newId());
            picture = await sendsUnseen(
              world,
              chat,
              'Look at the quay.',
              sendId: newId(),
              when: at(4),
              images: [ChatImage(name: 'harbour.png', bytes: png)],
            );
          });

          group(
            'when you start the thread "The quay" on its words "the quay", at 8, with "Which one?",',
            () {
              late ChatThread thread;
              late String typed;
              late ChatItem first;
              late List<ChatItem> chatPage;

              setUpAll(() async {
                now = at(5);
                thread = await world.threads.begin(
                  chat.chatId,
                  'Which one?',
                  topic: 'The quay',
                  fromItem: picture,
                  words: QuotedWords(text: 'the quay', start: 8),
                );
                typed = world.typedInto(chat).last;
                first = (await world.threadItems(thread.id!)).first;
                chatPage = await world.chatItems(chat);
              });

              test(
                'then its agent is typed your words, then "on the words “the quay”".',
                () {
                  expect(
                    typed,
                    '[thread t1 · The quay] Which one?\n'
                    '\n'
                    'on the words “the quay”',
                  );
                },
              );

              test(
                'then the thread\'s page starts on that message, its picture on it.',
                () {
                  expect(
                    (
                      first.id,
                      first.text,
                      first.threadId,
                      first.images?.single,
                    ),
                    (
                      picture,
                      'Look at the quay.',
                      thread.id,
                      harbour,
                    ),
                  );
                },
              );

              test(
                'then the chat\'s page holds that message, then the thread\'s line.',
                () {
                  expect(drawn(chatPage), [
                    (ChatItemKind.userText, 'Look at the quay.', null),
                    (ChatItemKind.threadLine, 'The quay', thread.id),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat that ran your "/context" itself, on a line that draws nothing,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late String command;

          setUp(() async {
            world = await server();
            chat = await world.claudeChat(session: newId());
            final sendId = newId();
            now = at(1);
            await world.chats.agents.sendToChat(
              chat.chatId,
              '/context',
              sendId: sendId,
            );
            await appendLines(chat.path, [
              claudeOwnCommand('ran', 'context', at(1)),
            ]);
            command = await stands(world, chat, sendId);
          });

          test(
            'when what was said is written for its next agent, '
            'then the file holds "/context" as yours.',
            () async {
              final said = saidIn(
                world,
                directory: '${(await scratchFolder()).path}/said',
              );
              await said.write(chat.chatId);
              final file = await fileOf(said, chat.chatId);

              expect(file, '**You, ${dated(at(1))}**\n/context\n');
            },
          );

          test(
            'when you start a thread on it with "How full is it?", '
            'then the thread\'s page starts on "/context".',
            () async {
              now = at(2);
              final thread = await world.threads.begin(
                chat.chatId,
                'How full is it?',
                fromItem: command,
              );
              final first = (await world.threadItems(thread.id!)).first;

              expect((first.id, first.text), (command, '/context'));
            },
          );
        },
      );

      group(
        'Given a Codex chat whose thread "The quay" you started from nothing with "Which one?", which went in with no line of its own,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;

          setUpAll(() async {
            world = await server();
            chat = await world.codexChat(session: newId());
            world.chats.terminals.screens[chat.agent.id] = codexScreen('');
            final sendId = newId();
            thread = await world.threads.begin(
              chat.chatId,
              'Which one?',
              topic: 'The quay',
              sendId: sendId,
            );
            await stands(world, chat, sendId);
          });

          test(
            'when the thread\'s page is read, '
            'then it holds "Which one?".',
            () async {
              final page = await world.threadItems(thread.id!);

              expect(drawn(page), [
                (ChatItemKind.userText, 'Which one?', thread.id),
              ]);
            },
          );

          test(
            'when the chat\'s page is read, '
            'then it holds the thread\'s line alone.',
            () async {
              final page = await world.chatItems(chat);

              expect(drawn(page), [
                (ChatItemKind.threadLine, 'The quay', thread.id),
              ]);
            },
          );
        },
      );

      group(
        'Given a Codex chat whose thread "The quay" you started from nothing with "Which one?" at 15:01 UTC, which went in with no line of its own, and what was said written for its next agent,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late SaidFiles said;

          setUp(() async {
            world = await server();
            chat = await world.codexChat(session: newId());
            world.chats.terminals.screens[chat.agent.id] = codexScreen('');
            final sendId = newId();
            now = at(1);
            await world.threads.begin(
              chat.chatId,
              'Which one?',
              topic: 'The quay',
              sendId: sendId,
            );
            await stands(world, chat, sendId);
            said = saidIn(
              world,
              directory: '${(await scratchFolder()).path}/said',
            );
            await said.write(chat.chatId);
          });

          test(
            'when its line comes late, at 15:02, and what was said is written again, '
            'then the file holds it once.',
            () async {
              final line = newId();
              await appendLines(chat.path, [
                codexPrompt(line, '[thread t1 · The quay] Which one?', at(2)),
              ]);
              await until(
                () => world.chats.agents.sendOnce.isSends(line),
                what: 'its line known as yours',
              );
              await said.write(chat.chatId);
              final file = await fileOf(said, chat.chatId);

              expect(
                file,
                '**You, ${dated(at(1))}, in the thread *The quay***\n'
                'Which one?\n',
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat whose "/goal Finish" of an artifact\'s address went in with no line of its own,',
        () {
          const chart = 'https://claude.ai/code/artifact/0a1b2c3d';
          late ThreadWorld world;
          late ThreadChat chat;

          setUp(() async {
            world = await server();
            chat = await world.codexChat(session: newId());
            await sendsUnseen(
              world,
              chat,
              '/goal Finish $chart',
              sendId: newId(),
              when: at(1),
            );
          });

          test(
            'when its Pages are read, '
            'then they hold that artifact.',
            () async {
              final links = await world.chats.transcripts.links(chat.chatId);

              expect(
                [for (final each in links.artifacts) (each.url, each.at)],
                [(chart, at(1))],
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat that answered "Drawn at https://atlas.example/plan", then took your "/goal Finish" of an artifact\'s address with no line of its own, '
        'and each read of all its record\'s lines held,',
        () {
          const plan = 'https://atlas.example/plan';
          const chart = 'https://claude.ai/code/artifact/0a1b2c3d';
          late ThreadWorld world;
          late ThreadChat chat;

          setUp(() async {
            final goesOn = Completer<void>();
            addTearDown(goesOn.complete);
            var holds = false;
            world = await server(
              recordedLinesWait: (_) async {
                if (holds) await untilDone(goesOn.future, 'the read let on');
              },
            );
            chat = await world.codexChat(session: newId());
            await appendLines(chat.path, [
              codexPrompt(newId(), 'Draw it.', at(1)),
              codexReply(newId(), 'Drawn at $plan', at(1)),
              codexTurnEnd(at(1)),
            ]);
            await sendsUnseen(
              world,
              chat,
              '/goal Finish $chart',
              sendId: newId(),
              when: at(2),
            );
            holds = true;
          });

          test(
            'when its Pages are read (S1008), '
            'then they hold the link and that artifact, waiting for none of those lines.',
            () async {
              final read = await untilDone(
                world.chats.transcripts.links(chat.chatId),
                'its Pages',
                within: const Duration(seconds: 30),
              );

              expect(
                [
                  [for (final link in read.links) link.url],
                  [for (final artifact in read.artifacts) artifact.url],
                ],
                [
                  [plan],
                  [chart],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat whose "Go on." at 15:01 UTC stands with no line of it, your thread "Next" on it, and what was said written for its next agent,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;
          late SaidFiles said;

          setUpAll(() async {
            world = await server();
            chat = await world.codexChat(session: newId());
            final stood = await sendsUnseen(
              world,
              chat,
              'Go on.',
              sendId: newId(),
              when: at(1),
            );
            now = at(2);
            thread = await world.threads.begin(
              chat.chatId,
              'To where?',
              topic: 'Next',
              fromItem: stood,
            );
            said = saidIn(
              world,
              directory: '${(await scratchFolder()).path}/said',
            );
            await said.write(chat.chatId);
          });

          group(
            'when its line comes late, then those of the thread\'s "To where?" and of Codex\'s "On to the parser.", and what was said is written again,',
            () {
              late List<ChatItem> threadPage;
              late List<ChatItem> chatPage;
              late String file;
              late List<(String, ChatFoundKind, String)> items;

              setUpAll(() async {
                await world.write(
                  chat,
                  [
                    codexPrompt('late', 'Go on.', at(1)),
                    codexPrompt('next', '[thread t1 · Next] To where?', at(2)),
                    codexReply('answer', 'On to the parser.', at(3)),
                    codexTurnEnd(at(3)),
                  ],
                  read: () =>
                      world.threadOf(chat, 1).fromItem == 'late' &&
                      standing(world, chat).isEmpty,
                );
                threadPage = await world.threadItems(thread.id!);
                chatPage = await world.chatItems(chat);
                await said.write(chat.chatId);
                file = await fileOf(said, chat.chatId);
                items = await found(world, chat, '"go on"');
              });

              test('then the thread\'s page starts on it, by its line.', () {
                expect(
                  [for (final item in threadPage.take(2)) (item.id, item.text)],
                  [('late', 'Go on.'), ('next', 'To where?')],
                );
              });

              test(
                'then the chat\'s page holds it once, the thread\'s line under it.',
                () {
                  expect(drawn(chatPage), [
                    (ChatItemKind.userText, 'Go on.', null),
                    (ChatItemKind.threadLine, 'Next', thread.id),
                    (ChatItemKind.assistantText, 'On to the parser.', null),
                  ]);
                },
              );

              test('then the file holds it once.', () {
                expect(
                  file,
                  '**You, ${dated(at(1))}**\n'
                  'Go on.\n'
                  '\n'
                  '**You, ${clock(at(2))}, in the thread *Next***\n'
                  'To where?\n'
                  '\n'
                  '**Codex, ${clock(at(3))}**\n'
                  'On to the parser.\n',
                );
              });

              test('then a Find of it finds it once, by its line.', () {
                expect(items, [('late', ChatFoundKind.yours, 'Go on.')]);
              });
            },
          );
        },
      );

      group(
        'Given a Codex chat whose "Go on." stands with no line of it, and your thread "Next" on it,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          // Whether the threads' writes are refused.
          late bool refused;

          setUp(() async {
            refused = false;
            world = await server(
              threadSessions: <T>(Future<T> Function(Session) action) async {
                if (refused) throw StateError('no writes now');
                return action(builder.build());
              },
            );
            chat = await world.codexChat(session: newId());
            final stood = await sendsUnseen(
              world,
              chat,
              'Go on.',
              sendId: newId(),
              when: at(1),
            );
            now = at(2);
            await world.threads.begin(
              chat.chatId,
              'To where?',
              topic: 'Next',
              fromItem: stood,
            );
          });

          test(
            'when the server stops, its line is written, and the server starts again, '
            'then the thread starts on that line.',
            () async {
              final line = newId();
              await world.close();
              await appendLines(chat.path, [
                codexPrompt(line, 'Go on.', at(1)),
              ]);
              final again = await server(after: world);
              await until(
                () => again.threadOf(chat, 1).fromItem == line,
                what: 'its thread on its line',
              );
              final first = (await again.threadItems(
                again.threadOf(chat, 1).id!,
              )).first;

              expect((first.id, first.text), (line, 'Go on.'));
            },
          );

          test(
            'when its line comes as the database refuses its threads\' writes, and the server starts again, '
            'then the thread starts on that line.',
            () async {
              final line = newId();
              refused = true;
              await appendLines(chat.path, [
                codexPrompt(line, 'Go on.', at(1)),
              ]);
              await until(
                () => world.chats.agents.sendOnce.isSends(line),
                what: 'its line known as yours',
              );
              await world.close();
              final again = await server(after: world);
              await until(
                () => again.threadOf(chat, 1).fromItem == line,
                what: 'its thread on its line',
              );
              final first = (await again.threadItems(
                again.threadOf(chat, 1).id!,
              )).first;

              expect((first.id, first.text), (line, 'Go on.'));
            },
          );
        },
      );

      group(
        'Given a Codex chat whose "Go on." stood with no line of it,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late String stood;
          // What the threads' writes wait for, when a test holds them, and
          // when the first of them came to wait.
          Future<void>? kept;
          late Completer<void> waiting;

          setUp(() async {
            kept = null;
            waiting = Completer();
            world = await server(
              threadSessions: <T>(Future<T> Function(Session) action) async {
                if (kept case final held?) {
                  if (!waiting.isCompleted) waiting.complete();
                  await held;
                }
                return action(builder.build());
              },
            );
            chat = await world.codexChat(session: newId());
            stood = await sendsUnseen(
              world,
              chat,
              'Go on.',
              sendId: newId(),
              when: at(1),
            );
          });

          /// Writes its line, late, and waits until the server knows it. Gives
          /// that line's id (mechanics only).
          Future<String> lineComes() async {
            final line = newId();
            await appendLines(chat.path, [
              codexPrompt(line, 'Go on.', at(1)),
            ]);
            await until(
              () => world.chats.agents.sendOnce.isSends(line),
              what: 'its line known as yours',
            );
            return line;
          }

          test(
            'when its line has come, and you start a thread on it as an app that hasn\'t heard still shows it, '
            'then the thread starts on that line.',
            () async {
              final line = await lineComes();
              now = at(2);
              final thread = await world.threads.begin(
                chat.chatId,
                'To where?',
                fromItem: stood,
              );

              expect(thread.fromItem, line);
            },
          );

          test(
            'when you start a thread on it, and its line comes once that message was read and before the thread is written, '
            'then the thread starts on that line.',
            () async {
              final writes = Completer<void>();
              kept = writes.future;
              now = at(2);
              final starting = world.threads.begin(
                chat.chatId,
                'To where?',
                fromItem: stood,
              );
              await untilDone(waiting.future, 'the thread being written');
              final line = await lineComes();
              writes.complete();
              await untilDone(starting, 'the thread started');
              await world.threads.written;

              expect(world.threadOf(chat, 1).fromItem, line);
            },
          );
        },
      );

      group(
        'Given a Codex chat whose "/ps" at 15:01 UTC went in with no line of its own, and what was said written for its next agent,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late String directory;

          setUp(() async {
            world = await server();
            chat = await world.codexChat(session: newId());
            await sendsUnseen(
              world,
              chat,
              '/ps',
              sendId: newId(),
              when: at(1),
            );
            directory = '${(await scratchFolder()).path}/said';
            await saidIn(world, directory: directory).write(chat.chatId);
          });

          test(
            'when your "Go on." at 15:02 goes in with no line either, and a server started again writes the file, '
            'then it holds each once, in order.',
            () async {
              await sendsUnseen(
                world,
                chat,
                'Go on.',
                sendId: newId(),
                when: at(2),
              );
              final said = saidIn(world, directory: directory);
              await said.write(chat.chatId);
              final file = await fileOf(said, chat.chatId);

              expect(
                file,
                '**You, ${dated(at(1))}**\n'
                '/ps\n'
                '\n'
                '**You, ${clock(at(2))}**\n'
                'Go on.\n',
              );
            },
          );
        },
      );
    },
  );
}
