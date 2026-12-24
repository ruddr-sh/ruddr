import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/thread_world.dart';

DateTime at(int minute) => DateTime.utc(2026, 11, 14, 9, minute);

/// A chat's threads' calls (S94; threads.md): the app's watch, start from
/// a message or from nothing, write, resolve, read and retitle; its agent's
/// `ruddr thread open`, `reply` and `resolve`. A thread waits on you, as the
/// Threads door counts it, once you wrote in it and its agent's word is
/// its last; its agent's message in a thread you wrote in, or one it
/// started, is its chat's news, its row naming the thread until you read it
/// (p4 B). Writing in a resolved thread opens it again. Retitled, it keeps
/// its number, and blank, it takes its first message's first words again.
void main() {
  withServerpod(
    'A chat\'s threads\' calls',
    (builder, _) {
      group('Given a Claude chat whose threads the app watches,', () {
        late ThreadWorld world;
        late ThreadChat chat;
        late List<ThreadEvent> events;

        setUpAll(() async {
          world = await ThreadWorld.start(builder, now: () => at(0));
          chat = await world.claudeChat();
          events = [];
          final watching = world.threads.watch(chat.chatId).listen(events.add);
          addTearDown(watching.cancel);
          await until(() => events.isNotEmpty);
        });

        group(
          'when you start "Release notes" and its agent opens "Parser",',
          () {
            setUpAll(() async {
              await world.threads.begin(
                chat.chatId,
                'Shall the notes list the fixes?',
                topic: 'Release notes',
              );
              await world.threads.open(
                chat.token,
                'Parser',
                'The parser is done.',
              );
              await until(() => events.length >= 3);
            });

            test(
              'then the watch told none at first, and each as it started.',
              () {
                expect(
                  [
                    for (final event in events)
                      (
                        event.kind,
                        event.threads?.map((thread) => thread.topic).join(', '),
                        (event.thread?.number, event.thread?.topic),
                      ),
                  ],
                  [
                    (ThreadEventKind.snapshot, '', (null, null)),
                    (ThreadEventKind.changed, null, (1, 'Release notes')),
                    (ThreadEventKind.changed, null, (2, 'Parser')),
                  ],
                );
              },
            );
          },
        );
      });

      group(
        'Given a Claude chat whose agent answered "They do, under Fixed.",',
        () {
          late ThreadWorld world;
          late ThreadChat chat;

          setUpAll(() async {
            world = await ThreadWorld.start(builder, now: () => at(5));
            chat = await world.claudeChat();
            await world.write(chat, [
              claudePrompt('p1', 'Shall the notes list the fixes?', at(1)),
              claudeReply('r1', 'They do, under Fixed.', at(2), tokens: 9),
              claudeTurnEnd('e1', at(3)),
            ], read: () => world.latestIs(chat, 'They do, under Fixed.'));
          });

          group(
            'when you reply to that answer in a thread with "And the docs?", and Claude takes it,',
            () {
              late ChatThread thread;
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                thread = await world.threads.begin(
                  chat.chatId,
                  'And the docs?',
                  topic: 'They do, under Fixed.',
                  fromItem: 'r1',
                );
                await world.write(chat, [
                  claudePrompt(
                    'p2',
                    '[thread t1 · They do, under Fixed.] And the docs?',
                    at(6),
                  ),
                ], read: () => world.toldSpanOf(chat, thread.id!));
                inThread = await world.threadItems(thread.id!);
                inChat = await world.chatItems(chat);
                thread = world.threadOf(chat, 1);
              });

              test(
                'then the thread starts from that answer, your words after it.',
                () {
                  expect(drawn(inThread), [
                    (
                      ChatItemKind.assistantText,
                      'They do, under Fixed.',
                      thread.id,
                    ),
                    (ChatItemKind.userText, 'And the docs?', thread.id),
                  ]);
                },
              );

              test('then the chat holds its line under that answer.', () {
                expect(drawn(inChat), [
                  (
                    ChatItemKind.userText,
                    'Shall the notes list the fixes?',
                    null,
                  ),
                  (ChatItemKind.assistantText, 'They do, under Fixed.', null),
                  (ChatItemKind.threadLine, 'They do, under Fixed.', thread.id),
                ]);
              });

              test(
                'then your words are its first reply, and it waits on its agent.',
                () {
                  expect((thread.replies, thread.waitsOnYou), (1, false));
                },
              );
            },
          );

          test(
            'when you reply to a message the chat doesn\'t hold, '
            'then it is refused as not found, and no thread starts.',
            () async {
              final threads = world.threads.threadsOf(chat.chatId).length;
              final typed = world.typedInto(chat).length;
              final refused = world.threads.begin(
                chat.chatId,
                'And the docs?',
                fromItem: 'no-such-item',
              );

              await expectLater(
                refused,
                throwsA(
                  isA<AgentException>().having(
                    (error) => error.kind,
                    'kind',
                    AgentErrorKind.notFound,
                  ),
                ),
              );
              expect(
                (
                  world.threads.threadsOf(chat.chatId).length,
                  world.typedInto(chat).length,
                ),
                (threads, typed),
              );
            },
          );
        },
      );

      group('Given a Claude chat with no thread, at 09:00,', () {
        late ThreadWorld world;
        late ThreadChat chat;
        var clock = at(0);

        setUpAll(() async {
          world = await ThreadWorld.start(builder, now: () => clock);
          chat = await world.claudeChat();
        });

        group(
          'when its agent opens "Parser" at 09:10 with "The parser is done.",',
          () {
            late String printed;
            late List<ChatItem> inThread;
            late List<ChatItem> inChat;
            late ChatThread thread;
            late ChatListRow row;

            setUpAll(() async {
              clock = at(10);
              printed = await world.threads.open(
                chat.token,
                'Parser',
                '\nThe parser is done.\n\n',
              );
              thread = world.threadOf(chat, 1);
              inThread = await world.threadItems(thread.id!);
              inChat = await world.chatItems(chat);
              await until(
                () => world.chats.list.rowOf(chat.chatId)?.forYouAt != null,
              );
              row = world.chats.list.rowOf(chat.chatId)!;
            });

            test('then the CLI prints its number and topic.', () {
              expect(printed, 't1 · Parser');
            });

            test('then the thread holds its message, marked with it.', () {
              expect(drawn(inThread), [
                (ChatItemKind.assistantText, 'The parser is done.', thread.id),
              ]);
            });

            test('then the chat holds its line alone.', () {
              expect(drawn(inChat), [
                (ChatItemKind.threadLine, 'Parser', thread.id),
              ]);
            });

            test(
              'then the chat\'s row has news at 09:10, its event for you then, naming the thread.',
              () {
                expect(
                  (row.newsAt, row.forYouAt, row.newsThread?.id),
                  (at(10), at(10), thread.id),
                );
              },
            );

            test(
              'then the thread doesn\'t wait on you, its one reply unread.',
              () {
                expect(
                  (thread.waitsOnYou, thread.unread, thread.replies),
                  (false, true, 1),
                );
              },
            );
          },
        );
      });

      group('Given a Claude chat with no thread,', () {
        late ThreadWorld world;
        late ThreadChat chat;

        setUp(() async {
          world = await ThreadWorld.start(builder, now: () => at(0));
          chat = await world.claudeChat();
        });

        test(
          'when its agent opens a thread with no topic, '
          'then it is refused as invalid.',
          () async {
            await expectLater(
              world.threads.open(chat.token, ' ', 'The parser is done.'),
              throwsA(
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  AgentErrorKind.invalid,
                ),
              ),
            );
          },
        );

        test(
          'when its agent replies in a thread t9, '
          'then it is refused as not found.',
          () async {
            await expectLater(
              world.threads.reply(chat.token, 't9', 'Done.'),
              throwsA(
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  AgentErrorKind.notFound,
                ),
              ),
            );
          },
        );

        test(
          'when you retitle a thread 999, '
          'then it is refused as not found.',
          () async {
            await expectLater(
              world.threads.retitle(999, 'Fixed list'),
              throwsA(
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  AgentErrorKind.notFound,
                ),
              ),
            );
          },
        );
      });

      group(
        'Given your thread "Release notes", started at 09:00,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;
          var clock = at(0);

          setUp(() async {
            clock = at(0);
            world = await ThreadWorld.start(builder, now: () => clock);
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
          });

          group('when its agent replies "Fixed are listed." at 09:10,', () {
            late String printed;
            late ChatThread replied;
            late ChatListRow row;
            late List<ChatItem> inThread;

            setUp(() async {
              clock = at(10);
              printed = await world.threads.reply(
                chat.token,
                't1',
                'Fixed are listed.',
              );
              replied = world.threadOf(chat, 1);
              await until(
                () => world.chats.list.rowOf(chat.chatId)?.forYouAt != null,
              );
              row = world.chats.list.rowOf(chat.chatId)!;
              inThread = await world.threadItems(thread.id!);
            });

            test('then the CLI prints that it replied.', () {
              expect(printed, 't1 · replied');
            });

            test('then the thread holds its reply.', () {
              expect(drawn(inThread), [
                (ChatItemKind.assistantText, 'Fixed are listed.', thread.id),
              ]);
            });

            test(
              'then the thread waits on you, its reply unread, as the Threads door counts it.',
              () {
                expect(
                  (replied.waitsOnYou, replied.unread, replied.replies),
                  (true, true, 1),
                );
              },
            );

            test(
              'then the chat\'s row has news at 09:10, its event for you then, naming the thread.',
              () {
                expect(
                  (row.newsAt, row.forYouAt, row.newsThread?.id),
                  (at(10), at(10), thread.id),
                );
              },
            );
          });

          group(
            'when its agent replies, and you read the thread once the app shows it whole,',
            () {
              late ChatThread read;
              late ChatListRow row;

              setUp(() async {
                clock = at(10);
                await world.threads.reply(
                  chat.token,
                  't1',
                  'Fixed are listed.',
                );
                clock = at(11);
                read = await world.threads.read(thread.id!);
                row = world.chats.list.rowOf(chat.chatId)!;
              });

              test('then its reply is no longer unread.', () {
                expect((read.unread, read.readAt), (false, at(10)));
              });

              test(
                'then it waits on you no more, answered and still open, as the Threads door no longer counts it.',
                () {
                  expect(
                    (read.waitsOnYou, read.resolvedAt),
                    (false, null),
                  );
                },
              );

              test('then the chat\'s row names no thread.', () {
                expect(row.newsThread, isNull);
              });
            },
          );

          group(
            'when its agent replies at 09:10, you read the thread at 09:11, and its agent replies "One more fix." at 09:12,',
            () {
              late ChatThread again;

              setUp(() async {
                clock = at(10);
                await world.threads.reply(
                  chat.token,
                  't1',
                  'Fixed are listed.',
                );
                clock = at(11);
                await world.threads.read(thread.id!);
                clock = at(12);
                await world.threads.reply(chat.token, 't1', 'One more fix.');
                again = world.threadOf(chat, 1);
              });

              test(
                'then it waits on you again, its new reply unread.',
                () {
                  expect((again.waitsOnYou, again.unread), (true, true));
                },
              );
            },
          );

          group(
            'when its agent replies at 09:10, and you write "And the docs?" in it at 09:20 without reading it,',
            () {
              late ChatThread answered;
              late ChatListRow row;

              setUp(() async {
                clock = at(10);
                await world.threads.reply(
                  chat.token,
                  't1',
                  'Fixed are listed.',
                );
                clock = at(20);
                answered = await world.threads.write(
                  thread.id!,
                  'And the docs?',
                );
                row = world.chats.list.rowOf(chat.chatId)!;
              });

              test(
                'then its reply is new to you no more, and it doesn\'t wait on you.',
                () {
                  expect(
                    (answered.unread, answered.waitsOnYou),
                    (false, false),
                  );
                },
              );

              test('then the chat\'s row names no thread.', () {
                expect(row.newsThread, isNull);
              });
            },
          );

          test(
            'when its agent replies at 09:10, you write "And the docs?" in it at 09:20, and its agent replies "Those too." at 09:30, '
            'then it waits on you, its new reply unread.',
            () async {
              clock = at(10);
              await world.threads.reply(chat.token, 't1', 'Fixed are listed.');
              clock = at(20);
              await world.threads.write(thread.id!, 'And the docs?');
              clock = at(30);
              await world.threads.reply(chat.token, 't1', 'Those too.');

              final again = world.threadOf(chat, 1);
              expect((again.unread, again.waitsOnYou), (true, true));
            },
          );

          group(
            'when its agent replies at 09:10, and you resolve it at 09:20 without reading it,',
            () {
              late ChatThread resolved;

              setUp(() async {
                clock = at(10);
                await world.threads.reply(
                  chat.token,
                  't1',
                  'Fixed are listed.',
                );
                clock = at(20);
                resolved = await world.threads.resolve(thread.id!);
              });

              test('then it waits on you no more, resolved.', () {
                expect(
                  (resolved.waitsOnYou, resolved.resolvedAt),
                  (false, at(20)),
                );
              });
            },
          );

          group('when you resolve it at 09:20,', () {
            late ChatThread resolved;

            setUp(() async {
              clock = at(20);
              resolved = await world.threads.resolve(thread.id!);
            });

            test('then it is resolved by you, at 09:20.', () {
              expect(
                (resolved.resolvedAt, resolved.resolvedByAgent),
                (at(20), false),
              );
            });
          });

          group('when you resolve it, and its agent replies in it after,', () {
            late ChatThread replied;

            setUp(() async {
              clock = at(20);
              await world.threads.resolve(thread.id!);
              clock = at(25);
              await world.threads.reply(chat.token, 't1', 'One more fix.');
              replied = world.threadOf(chat, 1);
            });

            test('then it is open again.', () {
              expect(
                (replied.resolvedAt, replied.resolvedByAgent),
                (null, null),
              );
            });
          });

          group('when its agent resolves it,', () {
            late String printed;
            late ChatThread resolved;

            setUp(() async {
              clock = at(20);
              printed = await world.threads.resolveByAgent(chat.token, 't1');
              resolved = world.threadOf(chat, 1);
            });

            test('then the CLI prints it resolved, by its agent.', () {
              expect(
                (printed, resolved.resolvedAt, resolved.resolvedByAgent),
                ('t1 · resolved', at(20), true),
              );
            });
          });
        },
      );

      group(
        'Given your thread "Release notes", which its agent resolved at 09:20,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;
          var clock = at(0);

          setUpAll(() async {
            world = await ThreadWorld.start(builder, now: () => clock);
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            clock = at(20);
            await world.threads.resolveByAgent(chat.token, 't1');
          });

          group('when you write "One more thing" in it at 09:30,', () {
            late ChatThread written;

            setUpAll(() async {
              clock = at(30);
              written = await world.threads.write(thread.id!, 'One more thing');
            });

            test('then it is open again, its last word yours.', () {
              expect(
                (written.resolvedAt, written.lastAt, written.lastByAgent),
                (null, at(30), false),
              );
            });

            test('then its agent got your words tagged with it.', () {
              expect(
                world.typedInto(chat).last,
                '[thread t1 · Release notes] One more thing',
              );
            });
          });
        },
      );

      group(
        'Given your thread "Parser" whose turn its Claude is in, having answered "Checking." at 09:02,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;
          var clock = at(0);

          setUp(() async {
            clock = at(0);
            world = await ThreadWorld.start(builder, now: () => clock);
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Is the parser done?',
              topic: 'Parser',
            );
            await world.write(chat, [
              claudePrompt(
                'p1',
                '[thread t1 · Parser] Is the parser done?',
                at(1),
              ),
              claudeReply('r1', 'Checking.', at(2), tokens: 9),
            ], read: () => world.threadOf(chat, 1).replies == 1);
          });

          group(
            'when you resolve it at 09:03, and Claude answers "Checked." in that turn at 09:04,',
            () {
              late ChatThread after;

              setUp(() async {
                clock = at(3);
                await world.threads.resolve(thread.id!);
                await world.write(chat, [
                  claudeReply('r2', 'Checked.', at(4), tokens: 9),
                ], read: () => world.threadOf(chat, 1).agentAt == at(4));
                after = world.threadOf(chat, 1);
              });

              test('then it is open again, waiting on you.', () {
                expect(
                  (after.resolvedAt, after.resolvedByAgent, after.waitsOnYou),
                  (null, null, true),
                );
              });
            },
          );

          group(
            'when its Claude resolves it at 09:03, and answers "Resolved." in that turn at 09:04,',
            () {
              late ChatThread after;

              setUp(() async {
                clock = at(3);
                await world.threads.resolveByAgent(chat.token, 't1');
                await world.write(chat, [
                  claudeReply('r2', 'Resolved.', at(4), tokens: 9),
                ], read: () => world.threadOf(chat, 1).agentAt == at(4));
                after = world.threadOf(chat, 1);
              });

              test('then it stays resolved, by its agent.', () {
                expect(
                  (after.resolvedAt, after.resolvedByAgent),
                  (at(3), true),
                );
              });
            },
          );
        },
      );

      group(
        'Given your thread "Release notes", started with "Shall the notes list the fixes?", which the app watches,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;
          late List<ThreadEvent> events;

          setUp(() async {
            world = await ThreadWorld.start(builder, now: () => at(0));
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            events = [];
            final watching = world.threads
                .watch(chat.chatId)
                .listen(events.add);
            addTearDown(watching.cancel);
            await until(() => events.isNotEmpty);
          });

          group('when you retitle it "  Fixed   list ",', () {
            late ChatThread retitled;

            setUp(() async {
              retitled = await world.threads.retitle(
                thread.id!,
                '  Fixed   list ',
              );
              await until(() => events.length >= 2);
            });

            test(
              'then it is titled "Fixed list", its runs of whitespace one space, '
              'and t1 still.',
              () {
                expect((retitled.topic, retitled.number), ('Fixed list', 1));
              },
            );

            test('then the watch tells it with its new title.', () {
              expect(
                (events.last.kind, events.last.thread?.topic),
                (ThreadEventKind.changed, 'Fixed list'),
              );
            });
          });

          test(
            'when you retitle it "Fixed list" and its agent replies "Listed." in t1, '
            'then the CLI prints t1 replied, and the thread holds its reply.',
            () async {
              await world.threads.retitle(thread.id!, 'Fixed list');

              final printed = await world.threads.reply(
                chat.token,
                't1',
                'Listed.',
              );

              expect(
                (printed, (await world.threadItems(thread.id!)).last.text),
                ('t1 · replied', 'Listed.'),
              );
            },
          );

          test(
            'when you retitle it "Fixed list" and write "One more thing" in it, '
            'then its agent gets your words tagged t1 with its new title.',
            () async {
              await world.threads.retitle(thread.id!, 'Fixed list');

              await world.threads.write(thread.id!, 'One more thing');

              expect(
                world.typedInto(chat).last,
                '[thread t1 · Fixed list] One more thing',
              );
            },
          );
        },
      );

      group(
        'Given your thread "Parser", started with "Is the parser done?", which its Claude took,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;

          setUpAll(() async {
            world = await ThreadWorld.start(builder, now: () => at(0));
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Is the parser done?',
              topic: 'Parser',
            );
            await world.write(chat, [
              claudePrompt(
                'p1',
                '[thread t1 · Parser] Is the parser done?',
                at(1),
              ),
            ], read: () => world.toldSpanOf(chat, thread.id!));
          });

          test(
            'when you retitle it blank, '
            'then it is titled by its first words, "Is the parser done?".',
            () async {
              final retitled = await world.threads.retitle(thread.id!, '  ');

              expect(retitled.topic, 'Is the parser done?');
            },
          );
        },
      );

      group(
        'Given your thread "Docs" from its agent\'s answer "They do, under Fixed.", your words "And the docs?",',
        () {
          late ThreadWorld world;
          late ChatThread thread;

          setUpAll(() async {
            world = await ThreadWorld.start(builder, now: () => at(5));
            final chat = await world.claudeChat();
            await world.write(chat, [
              claudePrompt('p1', 'Shall the notes list the fixes?', at(1)),
              claudeReply('r1', 'They do, under Fixed.', at(2), tokens: 9),
              claudeTurnEnd('e1', at(3)),
            ], read: () => world.latestIs(chat, 'They do, under Fixed.'));
            thread = await world.threads.begin(
              chat.chatId,
              'And the docs?',
              topic: 'Docs',
              fromItem: 'r1',
            );
          });

          test(
            'when you retitle it blank, '
            'then it is titled by the first words of the answer it started from.',
            () async {
              final retitled = await world.threads.retitle(thread.id!, '');

              expect(retitled.topic, 'They do, under Fixed.');
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
