import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show typedNote;
import 'package:ruddr_server/src/transcripts/chat_tail.dart'
    show TailItems, TailThreadSpan;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeCompaction,
        claudeEnqueue,
        claudePrompt,
        claudeRemove,
        claudeReply,
        claudeTakenMidTurn,
        claudeTurnEnd,
        claudeWork;
import '../chats/support/held_sessions.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/thread_world.dart';

DateTime at(int minute) => DateTime.utc(2026, 11, 14, 9, minute);

/// Your message in a chat's thread reaches its agent tagged with it, and
/// the turn it starts answers in the thread: the thread's pages hold its
/// lines, and the chat's pages its line alone (S94; threads.md, The agent's
/// answer lands in the thread). One its agent takes mid-turn is the
/// thread's alone, the turn the chat's. The routing holds across a
/// restart: a turn under way goes on in its thread, and one that ended
/// while the server was away ends where it did.
void main() {
  withServerpod(
    'A chat\'s threads\' turns',
    (builder, _) {
      group('Given an idle Claude chat,', () {
        late ThreadWorld world;
        late ThreadChat chat;

        setUpAll(() async {
          world = await ThreadWorld.start(builder, now: () => at(0));
          chat = await world.claudeChat();
        });

        test(
          'when you start the thread "Release notes" from nothing with "Shall the notes list the fixes?", '
          'then its agent gets your words tagged with the thread.',
          () async {
            await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );

            expect(
              world.typedInto(chat).last,
              '[thread t1 · Release notes] Shall the notes list the fixes?',
            );
          },
        );
      });

      group(
        'Given an idle Claude chat, and your thread "Release notes" started from nothing with "Shall the notes list the fixes?",',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;

          setUpAll(() async {
            world = await ThreadWorld.start(builder, now: () => at(0));
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
          });

          group(
            'when Claude takes them, answers "They do, under Fixed." and ends its turn, and after it takes your "Thanks" in the chat and answers "Welcome",',
            () {
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;
              late ChatThread after;

              setUpAll(() async {
                await world.write(chat, [
                  claudePrompt(
                    'p1',
                    '[thread t1 · Release notes] Shall the notes list the fixes?',
                    at(1),
                  ),
                  claudeReply('r1', 'They do, under Fixed.', at(2), tokens: 9),
                  claudeTurnEnd('e1', at(3)),
                  claudePrompt('p2', 'Thanks', at(4)),
                  claudeReply('r2', 'Welcome', at(5), tokens: 9),
                  claudeTurnEnd('e2', at(6)),
                ], read: () => world.latestIs(chat, 'Welcome'));
                inThread = await world.threadItems(thread.id!);
                inChat = await world.chatItems(chat);
                after = world.threadOf(chat, 1);
              });

              test(
                'then the thread holds your words and its answer, each marked with it.',
                () {
                  expect(drawn(inThread), [
                    (
                      ChatItemKind.userText,
                      'Shall the notes list the fixes?',
                      thread.id,
                    ),
                    (
                      ChatItemKind.assistantText,
                      'They do, under Fixed.',
                      thread.id,
                    ),
                  ]);
                },
              );

              test(
                'then the chat holds the thread\'s line and its own messages alone.',
                () {
                  expect(drawn(inChat), [
                    (ChatItemKind.threadLine, 'Release notes', thread.id),
                    (ChatItemKind.userText, 'Thanks', null),
                    (ChatItemKind.assistantText, 'Welcome', null),
                  ]);
                },
              );

              test('then the thread waits on you, with its one reply.', () {
                expect((after.replies, after.waitsOnYou), (1, true));
              });
            },
          );
        },
      );

      group(
        'Given an idle Claude chat with no message of its own, and your thread "Release notes" started from nothing,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;

          setUpAll(() async {
            world = await ThreadWorld.start(builder, now: () => at(0));
            chat = await world.claudeChat();
            await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
          });

          group(
            'when Claude takes your words and answers "They do, under Fixed." in the turn they start,',
            () {
              late String? latest;

              setUpAll(() async {
                await world.write(chat, [
                  claudePrompt(
                    'p1',
                    '[thread t1 · Release notes] Shall the notes list the fixes?',
                    at(1),
                  ),
                  claudeReply('r1', 'They do, under Fixed.', at(2), tokens: 9),
                  claudeTurnEnd('e1', at(3)),
                ], read: () => world.threadOf(chat, 1).replies == 1);
                latest = world.chats.list.rowOf(chat.chatId)?.latestMessage;
              });

              test(
                'then the chat\'s row shows none of the thread\'s messages as its latest.',
                () {
                  expect(latest, isNull);
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle Claude chat, and your thread "Release notes" started from nothing with "Shall the notes list the fixes?",',
        () {
          final note = typedNote([
            'harbor-review page note n3 on the review · “Why?”',
          ]);
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;

          setUpAll(() async {
            world = await ThreadWorld.start(builder, now: () => at(0));
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
          });

          group(
            'when Claude takes them, takes your note on a review as it works, answers "They do, under Fixed." and ends its turn,',
            () {
              late List<ChatItem> inThread;
              late List<ChatItem> asTold;

              setUpAll(() async {
                await world.write(chat, [
                  claudePrompt(
                    'p1',
                    '[thread t1 · Release notes] Shall the notes list the fixes?',
                    at(1),
                  ),
                  claudeEnqueue(note, at(2)),
                  claudeRemove(note, at(3)),
                  claudeTakenMidTurn('m1', note, at(3)),
                  claudeReply('r1', 'They do, under Fixed.', at(4), tokens: 9),
                  claudeTurnEnd('e1', at(5)),
                ], read: () => world.toldItem(chat, 'r1'));
                inThread = await world.threadItems(thread.id!);
                asTold = [
                  for (final (:chatId, :event) in world.told)
                    if (chatId == chat.chatId && event is TailItems)
                      ...event.items,
                ];
              });

              test(
                'then its answer is told as the thread\'s, no message to you in the chat (S941).',
                () {
                  expect(answersIn(asTold), [
                    ('They do, under Fixed.', thread.id, null),
                  ]);
                },
              );

              test(
                'then the thread\'s page holds it as its answer there, no message to you in the chat (S941).',
                () {
                  expect(answersIn(inThread), [
                    ('They do, under Fixed.', thread.id, null),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat working on your "Draft the notes", and your thread "Release notes" started meanwhile with "Do they list the fixes?",',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;
          var clock = at(0);

          setUpAll(() async {
            world = await ThreadWorld.start(builder, now: () => clock);
            chat = await world.claudeChat();
            await world.write(chat, [
              claudePrompt('p1', 'Draft the notes', at(0)),
              claudeReply('r1', 'Drafting.', at(1), tokens: 9),
            ], read: () => world.latestIs(chat, 'Drafting.'));
            clock = at(2);
            thread = await world.threads.begin(
              chat.chatId,
              'Do they list the fixes?',
              topic: 'Release notes',
            );
          });

          group(
            'when Claude takes your words mid-turn, runs a call, answers "Drafted." and ends its turn,',
            () {
              const tagged =
                  '[thread t1 · Release notes] Do they list the fixes?';
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                await world.write(chat, [
                  claudeEnqueue(tagged, at(2)),
                  claudeRemove(tagged, at(3)),
                  claudeTakenMidTurn('m1', tagged, at(3)),
                  ...claudeWork('c1', at(4), size: 8),
                  claudeReply('r2', 'Drafted.', at(5), tokens: 9),
                  claudeTurnEnd('e1', at(6)),
                ], read: () => world.latestIs(chat, 'Drafted.'));
                inThread = await world.threadItems(thread.id!);
                inChat = await world.chatItems(chat);
              });

              test('then the thread holds your words alone.', () {
                expect(drawn(inThread), [
                  (ChatItemKind.userText, 'Do they list the fixes?', thread.id),
                ]);
              });

              test(
                'then the chat\'s messages are its turn\'s, the thread\'s line among them, without your words in the thread.',
                () {
                  expect(
                    drawn([
                      for (final item in inChat)
                        if (item.kind != ChatItemKind.toolCall &&
                            item.kind != ChatItemKind.toolResult)
                          item,
                    ]),
                    [
                      (ChatItemKind.userText, 'Draft the notes', null),
                      (ChatItemKind.assistantText, 'Drafting.', null),
                      (ChatItemKind.threadLine, 'Release notes', thread.id),
                      (ChatItemKind.assistantText, 'Drafted.', null),
                    ],
                  );
                },
              );

              test('then the chat holds the call its turn ran.', () {
                expect(
                  [
                    for (final item in inChat)
                      if (item.kind == ChatItemKind.toolCall)
                        (item.toolCallId, item.threadId),
                  ],
                  [('c1', null)],
                );
              });
            },
          );
        },
      );

      group(
        'Given your thread "Parser" whose turn its Claude was in, having answered "Checking.", as the server stopped,',
        () {
          late ThreadWorld before;
          late ThreadChat chat;
          late ChatThread thread;

          setUpAll(() async {
            before = await ThreadWorld.start(builder, now: () => at(0));
            chat = await before.claudeChat(session: 'restarted-mid-turn');
            thread = await before.threads.begin(
              chat.chatId,
              'Is the parser done?',
              topic: 'Parser',
            );
            await before.write(chat, [
              claudePrompt(
                'p1',
                '[thread t1 · Parser] Is the parser done?',
                at(1),
              ),
              claudeReply('r1', 'Checking.', at(2), tokens: 9),
            ], read: () => before.threadOf(chat, 1).replies == 1);
            await before.close();
          });

          group(
            'when the server starts again, the turn answers "Checked." and ends, and Claude takes your "Thanks" in the chat,',
            () {
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;
              late String? latestAtStart;

              setUpAll(() async {
                final after = await ThreadWorld.start(
                  builder,
                  now: () => at(0),
                  directory: before.directory,
                  hcTerminals: before.chats.terminals.records.values.toList(),
                );
                // Its row read its transcript's end, and its tail read the
                // turn under way back.
                await until(
                  () =>
                      after.chats.list.transcriptsRead(chat.chatId) &&
                      after.toldSpanOf(chat, thread.id!),
                );
                latestAtStart = after.chats.list
                    .rowOf(chat.chatId)
                    ?.latestMessage;
                await after.write(chat, [
                  claudeReply('r2', 'Checked.', at(3), tokens: 9),
                  claudeTurnEnd('e1', at(4)),
                  claudePrompt('p2', 'Thanks', at(5)),
                ], read: () => after.latestIs(chat, 'Thanks'));
                inThread = await after.threadItems(thread.id!);
                inChat = await after.chatItems(chat);
              });

              test(
                'then, as it started again, the chat\'s row showed none of the thread\'s messages as its latest.',
                () {
                  expect(latestAtStart, isNull);
                },
              );

              test('then the thread holds the whole turn.', () {
                expect(drawn(inThread), [
                  (ChatItemKind.userText, 'Is the parser done?', thread.id),
                  (ChatItemKind.assistantText, 'Checking.', thread.id),
                  (ChatItemKind.assistantText, 'Checked.', thread.id),
                ]);
              });

              test(
                'then the chat holds the thread\'s line and your "Thanks", and none of the turn.',
                () {
                  expect(drawn(inChat), [
                    (ChatItemKind.threadLine, 'Parser', thread.id),
                    (ChatItemKind.userText, 'Thanks', null),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given your thread "Parser" whose turn its Claude ended with "Checked." while the server was stopped, and your "Thanks" it took in the chat after,',
        () {
          late ThreadWorld before;
          late ThreadChat chat;
          late ChatThread thread;

          setUpAll(() async {
            before = await ThreadWorld.start(builder, now: () => at(0));
            chat = await before.claudeChat(session: 'ended-while-away');
            thread = await before.threads.begin(
              chat.chatId,
              'Is the parser done?',
              topic: 'Parser',
            );
            await before.write(chat, [
              claudePrompt(
                'p1',
                '[thread t1 · Parser] Is the parser done?',
                at(1),
              ),
              claudeReply('r1', 'Checking.', at(2), tokens: 9),
            ], read: () => before.threadOf(chat, 1).replies == 1);
            await before.close();
            await appendLines(chat.path, [
              claudeReply('r2', 'Checked.', at(3), tokens: 9),
              claudeTurnEnd('e1', at(4)),
              claudePrompt('p2', 'Thanks', at(5)),
            ]);
          });

          group('when the server starts again,', () {
            late List<ChatItem> inThread;
            late List<ChatItem> inChat;

            setUpAll(() async {
              final after = await ThreadWorld.start(
                builder,
                now: () => at(0),
                directory: before.directory,
                hcTerminals: before.chats.terminals.records.values.toList(),
              );
              await after.threads.written;
              inThread = await after.threadItems(thread.id!);
              inChat = await after.chatItems(chat);
            });

            test('then the thread holds its turn to its end.', () {
              expect(drawn(inThread), [
                (ChatItemKind.userText, 'Is the parser done?', thread.id),
                (ChatItemKind.assistantText, 'Checking.', thread.id),
                (ChatItemKind.assistantText, 'Checked.', thread.id),
              ]);
            });

            test(
              'then the chat holds the thread\'s line and your "Thanks" after it.',
              () {
                expect(drawn(inChat), [
                  (ChatItemKind.threadLine, 'Parser', thread.id),
                  (ChatItemKind.userText, 'Thanks', null),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given your thread "Parser" whose words its Claude took, with no answer yet, as the server stopped,',
        () {
          late ThreadWorld before;
          late ThreadChat chat;
          late ChatThread thread;

          setUpAll(() async {
            before = await ThreadWorld.start(builder, now: () => at(0));
            chat = await before.claudeChat(session: 'answered-while-away');
            thread = await before.threads.begin(
              chat.chatId,
              'Is the parser done?',
              topic: 'Parser',
            );
            await before.write(chat, [
              claudePrompt(
                'p1',
                '[thread t1 · Parser] Is the parser done?',
                at(1),
              ),
            ], read: () => before.toldSpanOf(chat, thread.id!));
            await before.close();
          });

          group(
            'when Claude answers "Checked." and ends the turn while the server is stopped, and the server starts again,',
            () {
              late ChatThread after;

              setUpAll(() async {
                await appendLines(chat.path, [
                  claudeReply('r1', 'Checked.', at(2), tokens: 9),
                  claudeTurnEnd('e1', at(3)),
                ]);
                final world = await ThreadWorld.start(
                  builder,
                  now: () => at(4),
                  directory: before.directory,
                  hcTerminals: before.chats.terminals.records.values.toList(),
                );
                await world.threads.written;
                after = world.threadOf(chat, 1);
              });

              test(
                'then the thread counts its answer, unread, and waits on you.',
                () {
                  expect(
                    (
                      after.replies,
                      after.agentAt,
                      after.unread,
                      after.waitsOnYou,
                    ),
                    (1, at(2), true, true),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given your thread "Parser" started as the server stopped, before its Claude took its words,',
        () {
          late ThreadWorld before;
          late ThreadChat chat;
          late ChatThread thread;

          setUpAll(() async {
            before = await ThreadWorld.start(builder, now: () => at(0));
            chat = await before.claudeChat(session: 'taken-while-away');
            thread = await before.threads.begin(
              chat.chatId,
              'Is the parser done?',
              topic: 'Parser',
            );
            await before.close();
          });

          group(
            'when Claude takes them and answers "Checking." while the server is stopped, and the server starts again,',
            () {
              late ChatThread after;

              setUpAll(() async {
                await appendLines(chat.path, [
                  claudePrompt(
                    'p1',
                    '[thread t1 · Parser] Is the parser done?',
                    at(1),
                  ),
                  claudeReply('r1', 'Checking.', at(2), tokens: 9),
                ]);
                final world = await ThreadWorld.start(
                  builder,
                  now: () => at(3),
                  directory: before.directory,
                  hcTerminals: before.chats.terminals.records.values.toList(),
                );
                await until(() => world.toldSpanOf(chat, thread.id!));
                await world.threads.written;
                after = world.threadOf(chat, 1);
              });

              test(
                'then the thread counts its answer, unread, and waits on you.',
                () {
                  expect(
                    (
                      after.replies,
                      after.agentAt,
                      after.unread,
                      after.waitsOnYou,
                    ),
                    (1, at(2), true, true),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle Claude chat that compacted after its turn on your "Check the parser.", and your thread "Parser" started from nothing with "What changed?",',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;
          var clock = at(0);

          setUpAll(() async {
            world = await ThreadWorld.start(builder, now: () => clock);
            chat = await world.claudeChat();
            await world.write(chat, [
              claudePrompt('p1', 'Check the parser.', at(0)),
              claudeReply('r1', 'Checked.', at(1), tokens: 9),
              claudeTurnEnd('e1', at(2)),
              claudeCompaction(
                'k1',
                at(3),
                trigger: 'manual',
                before: 1000,
                after: 100,
              ),
            ], read: () => world.toldItem(chat, 'k1'));
            clock = at(4);
            thread = await world.threads.begin(
              chat.chatId,
              'What changed?',
              topic: 'Parser',
            );
          });

          group(
            'when Claude takes your words and answers "The parser." in the turn they start,',
            () {
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                await world.write(chat, [
                  claudePrompt(
                    'p2',
                    '[thread t1 · Parser] What changed?',
                    at(5),
                  ),
                  claudeReply('r2', 'The parser.', at(6), tokens: 9),
                  claudeTurnEnd('e2', at(7)),
                ], read: () => world.toldItem(chat, 'r2'));
                inThread = await world.threadItems(thread.id!);
                inChat = await world.chatItems(chat);
              });

              test('then the thread holds your words and its answer.', () {
                expect(drawn(inThread), [
                  (ChatItemKind.userText, 'What changed?', thread.id),
                  (ChatItemKind.assistantText, 'The parser.', thread.id),
                ]);
              });

              test(
                'then the chat holds its own turn, its compaction and the thread\'s line alone.',
                () {
                  expect(drawn(inChat), [
                    (ChatItemKind.userText, 'Check the parser.', null),
                    (ChatItemKind.assistantText, 'Checked.', null),
                    (ChatItemKind.compaction, 'manual', null),
                    (ChatItemKind.threadLine, 'Parser', thread.id),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given your thread "Parser" whose turn its Claude is in, having answered "Checking.",',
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
              claudeReply('r1', 'Checking.', at(2), tokens: 9),
            ], read: () => world.threadOf(chat, 1).replies == 1);
          });

          group(
            'when another agent\'s mail "Parser checked." comes in that turn, and Claude answers "Checked." and ends it,',
            () {
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                await world.write(chat, [
                  claudePrompt(
                    'm1',
                    '<hc from="t7 reviewer">Parser checked.</hc>',
                    at(3),
                  ),
                  claudeReply('r2', 'Checked.', at(4), tokens: 9),
                  claudeTurnEnd('e1', at(5)),
                ], read: () => world.toldItem(chat, 'r2'));
                inThread = await world.threadItems(thread.id!);
                inChat = await world.chatItems(chat);
              });

              test(
                'then the chat holds the thread\'s line and the mail, as its live stream does.',
                () {
                  expect(drawn(inChat), [
                    (ChatItemKind.threadLine, 'Parser', thread.id),
                    (ChatItemKind.fromAgent, 'Parser checked.', null),
                  ]);
                },
              );

              test(
                'then the thread holds your words and its answers alone.',
                () {
                  expect(drawn(inThread), [
                    (ChatItemKind.userText, 'Is the parser done?', thread.id),
                    (ChatItemKind.assistantText, 'Checking.', thread.id),
                    (ChatItemKind.assistantText, 'Checked.', thread.id),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given your question in the thread "Parser", Claude\'s "Checking." in the turn it started, and the write that counts that turn answered done, its answer yet to reach the server,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late HeldSessions threads;

          setUpAll(() async {
            threads = HeldSessions(builder);
            world = await ThreadWorld.start(
              builder,
              now: () => at(0),
              threadSessions: threads.call,
            );
            addTearDown(threads.release);
            chat = await world.claudeChat();
            await world.threads.begin(
              chat.chatId,
              'Is the parser done?',
              topic: 'Parser',
            );
            threads.holdOnceWritten((session) async {
              final spans = await ThreadSpan.db.find(
                session,
                where: (t) => t.chatId.equals(chat.chatId),
              );
              return spans.any((span) => span.answered);
            });
            await appendLines(chat.path, [
              claudePrompt(
                'p1',
                '[thread t1 · Parser] Is the parser done?',
                at(1),
              ),
              claudeReply('r1', 'Checking.', at(2), tokens: 9),
            ]);
            await untilDone(threads.held, 'its turn written answered');
          });

          group('when Claude ends the turn, and that answer comes,', () {
            late List<ThreadSpan> kept;

            setUpAll(() async {
              await appendLines(chat.path, [claudeTurnEnd('e1', at(3))]);
              await until(
                () => world.told.any(
                  (told) => switch (told.event) {
                    TailThreadSpan(:final end) => end != null,
                    _ => false,
                  },
                ),
                what: 'the turn\'s end told',
              );
              threads.release();
              await world.threads.written;
              kept = await ThreadSpan.db.find(
                builder.build(),
                where: (t) => t.chatId.equals(chat.chatId),
              );
            });

            test('then the turn is over for the server, and answered.', () {
              expect(
                [
                  for (final span in world.threads.spansOf(chat.chatId))
                    (over: span.end != null, answered: span.answered),
                ],
                [(over: true, answered: true)],
              );
            });

            test('then a restart finds it over, and answered.', () {
              expect(
                [
                  for (final span in kept)
                    (over: span.end != null, answered: span.answered),
                ],
                [(over: true, answered: true)],
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The agent's words in [items], each with its thread and whether it's a message
/// to you though its turn isn't yours.
List<(String?, int?, bool?)> answersIn(List<ChatItem> items) => [
  for (final item in items)
    if (item.kind == ChatItemKind.assistantText)
      (item.text, item.threadId, item.toYou),
];
