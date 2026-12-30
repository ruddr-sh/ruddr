import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeDequeue,
        claudeEnqueue,
        claudePrompt,
        claudeRemove,
        claudeReply,
        claudeTakenMidTurn,
        claudeTurnEnd,
        codexPrompt,
        codexReply;
import '../chats/support/resume_world.dart' show codexTurnEnd;
import '../chats/support/link_lines.dart' show claudeOutput, claudeToolUse;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/held_reads.dart' show HeldReads;
import 'support/thread_world.dart';

DateTime at(int minute) => DateTime.utc(2026, 11, 14, 9, minute);

/// What a chat's agent does in its threads while no server reads its
/// transcript, as Ruddr restarts, is its threads' as if a server had read it
/// as it came (S869; threads.md, The agent's answer lands in the thread): a
/// thread's turn that began and ended meanwhile, beside another's and the
/// chat's own; your message its agent took mid-turn; and a turn under way as
/// the server stopped, or that began before it opened the chat again. So is one
/// that came before a server that never stopped took its first look at the
/// chat. Each answer counts once, unread. The chats are made up.
void main() {
  withServerpod(
    'A chat\'s threads while the server is away',
    (builder, _) {
      /// A server started again at 10:00 on what [before], stopped, left it.
      /// Each of its reads of a chat's transcripts waits for [startPace].
      Future<ThreadWorld> startedAgain(
        ThreadWorld before, {
        Future<void> Function()? startPace,
      }) async {
        final after = await ThreadWorld.start(
          builder,
          now: () => DateTime.utc(2026, 11, 14, 10),
          directory: before.directory,
          hcTerminals: before.chats.terminals.records.values.toList(),
          startPace: startPace,
        );
        await after.threads.written;
        return after;
      }

      /// What the app draws of [thread]: its replies, when its agent last wrote
      /// in it, whether you have yet to read that, and whether it waits on you.
      (int, DateTime?, bool?, bool?) said(ChatThread thread) =>
          (thread.replies, thread.agentAt, thread.unread, thread.waitsOnYou);

      group(
        'Given your thread "Fixed notes", started with "Which notes?" in an idle Claude chat as the server stopped, before Claude took it,',
        () {
          group(
            'when Claude answers it "The fixed ones." and your "And here?" in the chat "None here.", each in a turn of its own, and the server starts again,',
            () {
              late ChatThread begun;
              late ChatThread thread;
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                final before = await ThreadWorld.start(
                  builder,
                  now: () => at(0),
                );
                final chat = await before.claudeChat(session: 's869-turns');
                begun = await before.threads.begin(
                  chat.chatId,
                  'Which notes?',
                  topic: 'Fixed notes',
                );
                await before.close();

                await appendLines(chat.path, [
                  claudePrompt(
                    'p1',
                    '[thread t1 · Fixed notes] Which notes?',
                    at(1),
                  ),
                  claudeReply('r1', 'The fixed ones.', at(2), tokens: 9),
                  claudeTurnEnd('e1', at(3)),
                  claudePrompt('p2', 'And here?', at(4)),
                  claudeReply('r2', 'None here.', at(5), tokens: 9),
                  claudeTurnEnd('e2', at(6)),
                ]);
                final after = await startedAgain(before);
                thread = after.threadOf(chat, 1);
                inThread = await after.threadItems(begun.id!);
                inChat = await after.chatItems(chat);
              });

              test(
                'then the thread holds your words and Claude\'s, in their order.',
                () {
                  expect(drawn(inThread), [
                    (ChatItemKind.userText, 'Which notes?', begun.id),
                    (ChatItemKind.assistantText, 'The fixed ones.', begun.id),
                  ]);
                },
              );

              test(
                'then the thread counts one answer, unread, and waits on you.',
                () {
                  expect(said(thread), (1, at(2), true, true));
                },
              );

              test(
                'then the chat holds the thread\'s line and its own two messages.',
                () {
                  expect(drawn(inChat), [
                    (ChatItemKind.threadLine, 'Fixed notes', begun.id),
                    (ChatItemKind.userText, 'And here?', null),
                    (ChatItemKind.assistantText, 'None here.', null),
                  ]);
                },
              );
            },
          );

          group(
            'when Claude answers it "The fixed ones." and ends, its terminal too, and the server starts again,',
            () {
              late ChatThread begun;
              late ChatThread thread;
              late List<ChatItem> inThread;

              setUpAll(() async {
                final before = await ThreadWorld.start(
                  builder,
                  now: () => at(0),
                );
                final chat = await before.claudeChat(session: 's869-gone');
                begun = await before.threads.begin(
                  chat.chatId,
                  'Which notes?',
                  topic: 'Fixed notes',
                );
                await before.close();

                await appendLines(chat.path, [
                  claudePrompt(
                    'p1',
                    '[thread t1 · Fixed notes] Which notes?',
                    at(1),
                  ),
                  claudeReply('r1', 'The fixed ones.', at(2), tokens: 9),
                  claudeTurnEnd('e1', at(3)),
                ]);
                before.chats.terminals.finishedAway(
                  chat.agent.id,
                  reason: 'exited',
                );
                final after = await startedAgain(before);
                thread = after.threadOf(chat, 1);
                inThread = await after.threadItems(begun.id!);
              });

              test(
                'then the thread holds your words and Claude\'s, in their order.',
                () {
                  expect(drawn(inThread), [
                    (ChatItemKind.userText, 'Which notes?', begun.id),
                    (ChatItemKind.assistantText, 'The fixed ones.', begun.id),
                  ]);
                },
              );

              test(
                'then the thread counts one answer, unread, and waits on you.',
                () {
                  expect(said(thread), (1, at(2), true, true));
                },
              );
            },
          );

          group(
            'when the server starts again, and Claude answers it "The fixed ones." and ends its turn before the server follows the chat,',
            () {
              late ChatThread begun;
              late ChatThread thread;
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                final before = await ThreadWorld.start(
                  builder,
                  now: () => at(0),
                );
                final chat = await before.claudeChat(session: 's869-between');
                begun = await before.threads.begin(
                  chat.chatId,
                  'Which notes?',
                  topic: 'Fixed notes',
                );
                await before.close();

                final follows = Completer<void>();
                final after = await startedAgain(
                  before,
                  startPace: () => follows.future,
                );
                await appendLines(chat.path, [
                  claudePrompt(
                    'p1',
                    '[thread t1 · Fixed notes] Which notes?',
                    at(1),
                  ),
                  claudeReply('r1', 'The fixed ones.', at(2), tokens: 9),
                  claudeTurnEnd('e1', at(3)),
                ]);
                follows.complete();
                await until(
                  () => after.chats.list.follows(chat.chatId),
                  what: 'the chat followed',
                );
                await after.threads.written;
                thread = after.threadOf(chat, 1);
                inThread = await after.threadItems(begun.id!);
                inChat = await after.chatItems(chat);
              });

              test(
                'then the thread holds your words and Claude\'s, in their order.',
                () {
                  expect(drawn(inThread), [
                    (ChatItemKind.userText, 'Which notes?', begun.id),
                    (ChatItemKind.assistantText, 'The fixed ones.', begun.id),
                  ]);
                },
              );

              test(
                'then the thread counts one answer, unread, and waits on you.',
                () {
                  expect(said(thread), (1, at(2), true, true));
                },
              );

              test('then the chat holds the thread\'s line alone.', () {
                expect(drawn(inChat), [
                  (ChatItemKind.threadLine, 'Fixed notes', begun.id),
                ]);
              });
            },
          );
        },
      );

      group(
        'Given your thread "Fixed notes", started with "Which notes?" in an idle Claude chat that the server, on since before it, doesn\'t follow yet, '
        'when Claude answers it "The fixed ones." and ends its turn before the server follows the chat,',
        () {
          late ChatThread begun;
          late ChatThread thread;
          late List<ChatItem> inThread;
          late List<ChatItem> inChat;

          setUpAll(() async {
            final follows = Completer<void>();
            final world = await ThreadWorld.start(
              builder,
              now: () => at(0),
              tailPace: (_) => follows.future,
            );
            final chat = await world.claudeChat(
              session: 's869-first-look',
              followed: false,
            );
            begun = await world.threads.begin(
              chat.chatId,
              'Which notes?',
              topic: 'Fixed notes',
            );

            await appendLines(chat.path, [
              claudePrompt(
                'p1',
                '[thread t1 · Fixed notes] Which notes?',
                at(1),
              ),
              claudeReply('r1', 'The fixed ones.', at(2), tokens: 9),
              claudeTurnEnd('e1', at(3)),
            ]);
            follows.complete();
            await until(
              () => world.chats.list.follows(chat.chatId),
              what: 'the chat followed',
            );
            await world.threads.written;
            thread = world.threadOf(chat, 1);
            inThread = await world.threadItems(begun.id!);
            inChat = await world.chatItems(chat);
          });

          test(
            'then the thread holds your words and Claude\'s, in their order.',
            () {
              expect(drawn(inThread), [
                (ChatItemKind.userText, 'Which notes?', begun.id),
                (ChatItemKind.assistantText, 'The fixed ones.', begun.id),
              ]);
            },
          );

          test(
            'then the thread counts one answer, unread, and waits on you.',
            () {
              expect(said(thread), (1, at(2), true, true));
            },
          );

          test('then the chat holds the thread\'s line alone.', () {
            expect(drawn(inChat), [
              (ChatItemKind.threadLine, 'Fixed notes', begun.id),
            ]);
          });
        },
      );

      group(
        'Given your thread "Fixed notes", started with "Which notes?" in an idle Claude chat as the server stopped, which Claude answered since after 60 calls, '
        'and another chat, its last message "None here.",',
        () {
          late ThreadWorld before;
          late ThreadChat chat;
          late ThreadChat other;
          late ChatThread begun;

          setUpAll(() async {
            before = await ThreadWorld.start(builder, now: () => at(0));
            chat = await before.claudeChat(session: 's840-slow');
            other = await before.claudeChat(session: 's840-other');
            await before.write(
              other,
              [
                claudePrompt('q1', 'And here?', at(0)),
                claudeReply('a1', 'None here.', at(1), tokens: 9),
                claudeTurnEnd('d1', at(1)),
              ],
              read: () =>
                  before.chats.list.rowOf(other.chatId)?.latestMessage ==
                  'None here.',
            );
            begun = await before.threads.begin(
              chat.chatId,
              'Which notes?',
              topic: 'Fixed notes',
            );
            await before.close();
            await appendLines(chat.path, [
              claudePrompt(
                'p1',
                '[thread t1 · Fixed notes] Which notes?',
                at(1),
              ),
              for (var call = 0; call < 60; call++) ...[
                claudeToolUse('c$call', 'Read', {
                  'file_path': 'note-$call.md',
                }, at(2)),
                claudeOutput('c$call-out', 'c$call', 'Note $call.', at(2)),
              ],
              claudeReply('r1', 'The fixed ones.', at(3), tokens: 9),
              claudeTurnEnd('e1', at(4)),
            ]);
          });

          group(
            'when the server starts again, its reads of the first chat\'s transcript held until the list and the other chat came, then let go,',
            () {
              late List<int> listed;
              late List<ChatItem> inOther;
              late bool drawnMeanwhile;
              late ChatThread thread;
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                final reads = HeldReads(chat.path)..hold();
                addTearDown(reads.release);
                final after = await reads.run(
                  () => ThreadWorld.start(
                    builder,
                    now: () => DateTime.utc(2026, 11, 14, 10),
                    directory: before.directory,
                    hcTerminals: before.chats.terminals.records.values.toList(),
                  ),
                );
                await untilDone(reads.held, 'the read on for its threads');
                await untilDone(after.chats.list.ready, 'the list');
                listed = [for (final row in after.chats.list.rows) row.chatId];
                inOther = await after.chatItems(other);
                var came = false;
                final drawing = after.chatItems(chat).whenComplete(() {
                  came = true;
                });
                await pumpEventQueue();
                drawnMeanwhile = came;
                reads.release();
                inChat = await drawing;
                await after.threads.written;
                thread = after.threadOf(chat, 1);
                inThread = await after.threadItems(begun.id!);
              });

              test(
                'then the list and the other chat came, waiting for none of it (S840).',
                () {
                  expect(listed, containsAll([chat.chatId, other.chatId]));
                  expect(drawn(inOther).last.$2, 'None here.');
                },
              );

              test(
                'then the first chat waited, and holds the thread\'s line alone.',
                () {
                  expect(drawnMeanwhile, isFalse);
                  expect(drawn(inChat), [
                    (ChatItemKind.threadLine, 'Fixed notes', begun.id),
                  ]);
                },
              );

              test(
                'then the thread holds your words, then Claude\'s after its 60 calls, unread.',
                () {
                  expect(
                    (
                      drawn(inThread).first.$2,
                      drawn(inThread).last.$2,
                      said(thread),
                    ),
                    (
                      'Which notes?',
                      'The fixed ones.',
                      (1, at(3), true, true),
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given your thread "Fixed notes", started with "Which notes?" in an idle Codex chat as the server stopped, before Codex took it,',
        () {
          group(
            'when Codex answers it "The fixed ones." and ends its turn, and the server starts again,',
            () {
              late ChatThread begun;
              late ChatThread thread;
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                final before = await ThreadWorld.start(
                  builder,
                  now: () => at(0),
                );
                final chat = await before.codexChat(session: 's869-codex');
                begun = await before.threads.begin(
                  chat.chatId,
                  'Which notes?',
                  topic: 'Fixed notes',
                );
                await before.close();

                await appendLines(chat.path, [
                  codexPrompt(
                    'p1',
                    '[thread t1 · Fixed notes] Which notes?',
                    at(1),
                  ),
                  codexReply('r1', 'The fixed ones.', at(2)),
                  codexTurnEnd(at(3)),
                ]);
                final after = await startedAgain(before);
                thread = after.threadOf(chat, 1);
                inThread = await after.threadItems(begun.id!);
                inChat = await after.chatItems(chat);
              });

              test(
                'then the thread holds your words and Codex\'s, in their order.',
                () {
                  expect(drawn(inThread), [
                    (ChatItemKind.userText, 'Which notes?', begun.id),
                    (ChatItemKind.assistantText, 'The fixed ones.', begun.id),
                  ]);
                },
              );

              test(
                'then the thread counts one answer, unread, and waits on you.',
                () {
                  expect(said(thread), (1, at(2), true, true));
                },
              );

              test('then the chat holds the thread\'s line alone.', () {
                expect(drawn(inChat), [
                  (ChatItemKind.threadLine, 'Fixed notes', begun.id),
                ]);
              });
            },
          );
        },
      );

      test(
        'Given your "Which notes?" in the thread "Fixed notes" of a paused Claude chat, which you canceled before it went, '
        'when the server starts again, '
        'then it looks for its line nowhere in the chat\'s transcripts.',
        () async {
          final before = await ThreadWorld.start(builder);
          final chat = await before.claudeChat(session: 's869-canceled');
          await before.chats.pause(chat.chatId, session: 's869-canceled');
          await until(
            () => before.chats.agents.rowOf(chat.chatId)?.pausedAt != null,
            what: 'the chat paused',
          );
          await before.threads.begin(
            chat.chatId,
            'Which notes?',
            topic: 'Fixed notes',
          );
          final held = before.chats.agents.heldOf(chat.chatId).single;
          await before.chats.agents.cancelHeld(chat.chatId, held.id);
          await before.close();

          final agents = (await startedAgain(before)).chats.agents;

          expect(
            (agents.askedFrom(chat.chatId), agents.lateFrom(chat.chatId)),
            (null, null),
          );
        },
      );

      group(
        'Given a Claude chat working on your "Draft the notes", and your threads "Fixed notes" and "Added notes" in its queue, "Which are fixed?" and "Which are added?", as the server stopped,',
        () {
          const fixed = '[thread t1 · Fixed notes] Which are fixed?';
          const added = '[thread t2 · Added notes] Which are added?';

          group(
            'when Claude answers "Drafted.", then the first, your "And here?" in the chat, and the second, each in a turn of its own, and the server starts again,',
            () {
              late ChatThread first;
              late ChatThread second;
              late List<ChatThread> threads;
              late List<ChatItem> inFirst;
              late List<ChatItem> inSecond;
              late List<ChatItem> inChat;

              setUpAll(() async {
                final before = await ThreadWorld.start(
                  builder,
                  now: () => at(2),
                );
                final chat = await before.claudeChat(session: 's869-two');
                await before.write(chat, [
                  claudePrompt('p1', 'Draft the notes', at(0)),
                  claudeReply('r1', 'Drafting.', at(1), tokens: 9),
                ], read: () => before.latestIs(chat, 'Drafting.'));
                first = await before.threads.begin(
                  chat.chatId,
                  'Which are fixed?',
                  topic: 'Fixed notes',
                );
                second = await before.threads.begin(
                  chat.chatId,
                  'Which are added?',
                  topic: 'Added notes',
                );
                await before.close();

                await appendLines(chat.path, [
                  claudeEnqueue(fixed, at(2)),
                  claudeEnqueue(added, at(2)),
                  claudeReply('r2', 'Drafted.', at(3), tokens: 9),
                  claudeTurnEnd('e1', at(4)),
                  claudeDequeue(at(5)),
                  claudePrompt('p2', fixed, at(5)),
                  claudeReply('r3', 'The fold.', at(6), tokens: 9),
                  claudeTurnEnd('e2', at(7)),
                  claudePrompt('p3', 'And here?', at(8)),
                  claudeReply('r4', 'None here.', at(9), tokens: 9),
                  claudeTurnEnd('e3', at(10)),
                  claudeDequeue(at(11)),
                  claudePrompt('p4', added, at(11)),
                  claudeReply('r5', 'The threads.', at(12), tokens: 9),
                  claudeTurnEnd('e4', at(13)),
                ]);
                final after = await startedAgain(before);
                threads = [after.threadOf(chat, 1), after.threadOf(chat, 2)];
                inFirst = await after.threadItems(first.id!);
                inSecond = await after.threadItems(second.id!);
                inChat = await after.chatItems(chat);
              });

              test('then the first thread holds its question and answer.', () {
                expect(drawn(inFirst), [
                  (ChatItemKind.userText, 'Which are fixed?', first.id),
                  (ChatItemKind.assistantText, 'The fold.', first.id),
                ]);
              });

              test('then the second thread holds its question and answer.', () {
                expect(drawn(inSecond), [
                  (ChatItemKind.userText, 'Which are added?', second.id),
                  (ChatItemKind.assistantText, 'The threads.', second.id),
                ]);
              });

              test('then each counts its one answer, unread.', () {
                expect(threads.map(said), [
                  (1, at(6), true, true),
                  (1, at(12), true, true),
                ]);
              });

              test(
                'then the chat holds its own turns and the threads\' lines.',
                () {
                  expect(drawn(inChat), [
                    (ChatItemKind.userText, 'Draft the notes', null),
                    (ChatItemKind.assistantText, 'Drafting.', null),
                    (ChatItemKind.threadLine, 'Fixed notes', first.id),
                    (ChatItemKind.threadLine, 'Added notes', second.id),
                    (ChatItemKind.assistantText, 'Drafted.', null),
                    (ChatItemKind.userText, 'And here?', null),
                    (ChatItemKind.assistantText, 'None here.', null),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat working on your "Draft the notes", and your thread "Fixed notes", started meanwhile with "Which are fixed?", in its queue as the server stopped,',
        () {
          const fixed = '[thread t1 · Fixed notes] Which are fixed?';

          group(
            'when Claude takes your words mid-turn, answers "Drafted." and ends its turn, and the server starts again,',
            () {
              late ChatThread begun;
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                final before = await ThreadWorld.start(
                  builder,
                  now: () => at(2),
                );
                final chat = await before.claudeChat(session: 's869-mid-turn');
                await before.write(chat, [
                  claudePrompt('p1', 'Draft the notes', at(0)),
                  claudeReply('r1', 'Drafting.', at(1), tokens: 9),
                ], read: () => before.latestIs(chat, 'Drafting.'));
                begun = await before.threads.begin(
                  chat.chatId,
                  'Which are fixed?',
                  topic: 'Fixed notes',
                );
                await before.close();

                await appendLines(chat.path, [
                  claudeEnqueue(fixed, at(2)),
                  claudeRemove(fixed, at(3)),
                  claudeTakenMidTurn('m1', fixed, at(3)),
                  claudeReply('r2', 'Drafted.', at(4), tokens: 9),
                  claudeTurnEnd('e1', at(5)),
                ]);
                final after = await startedAgain(before);
                inThread = await after.threadItems(begun.id!);
                inChat = await after.chatItems(chat);
              });

              test('then the thread holds your words alone.', () {
                expect(drawn(inThread), [
                  (ChatItemKind.userText, 'Which are fixed?', begun.id),
                ]);
              });

              test(
                'then the chat holds its turn and the thread\'s line, without your words in the thread.',
                () {
                  expect(drawn(inChat), [
                    (ChatItemKind.userText, 'Draft the notes', null),
                    (ChatItemKind.assistantText, 'Drafting.', null),
                    (ChatItemKind.threadLine, 'Fixed notes', begun.id),
                    (ChatItemKind.assistantText, 'Drafted.', null),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given your thread "Fixed notes", whose "Which notes?" Claude took as the server stopped,',
        () {
          group(
            'when Claude writes "Looking." meanwhile, and "The fixed ones." and its turn\'s end once the server started again,',
            () {
              late ChatThread begun;
              late ChatThread thread;
              late List<ChatItem> inThread;

              setUpAll(() async {
                final before = await ThreadWorld.start(
                  builder,
                  now: () => at(0),
                );
                final chat = await before.claudeChat(session: 's869-across');
                begun = await before.threads.begin(
                  chat.chatId,
                  'Which notes?',
                  topic: 'Fixed notes',
                );
                await before.write(chat, [
                  claudePrompt(
                    'p1',
                    '[thread t1 · Fixed notes] Which notes?',
                    at(1),
                  ),
                ], read: () => before.toldSpanOf(chat, begun.id!));
                await before.close();

                await appendLines(chat.path, [
                  claudeReply('r1', 'Looking.', at(2), tokens: 9),
                ]);
                final after = await startedAgain(before);
                await until(
                  () => after.chats.list.follows(chat.chatId),
                  what: 'the chat followed',
                );
                await after.write(chat, [
                  claudeReply('r2', 'The fixed ones.', at(3), tokens: 9),
                  claudeTurnEnd('e1', at(4)),
                ], read: () => after.toldItem(chat, 'r2'));
                await until(
                  () => after.threadOf(chat, 1).agentAt == at(3),
                  what: 'its answer in the thread',
                );
                thread = after.threadOf(chat, 1);
                inThread = await after.threadItems(begun.id!);
              });

              test('then the thread holds the whole turn, in its order.', () {
                expect(drawn(inThread), [
                  (ChatItemKind.userText, 'Which notes?', begun.id),
                  (ChatItemKind.assistantText, 'Looking.', begun.id),
                  (ChatItemKind.assistantText, 'The fixed ones.', begun.id),
                ]);
              });

              test(
                'then the thread counts one answer, unread, and waits on you.',
                () {
                  expect(said(thread), (1, at(3), true, true));
                },
              );
            },
          );
        },
      );

      group(
        'Given your thread "Fixed notes", its question answered while the server was away, and which you read once it started again,',
        () {
          group('when the server starts once more,', () {
            late (int, DateTime?, bool?, bool?) was;
            late List<(ChatItemKind, String?, int?)> held;
            late (int, DateTime?, bool?, bool?) now;
            late List<(ChatItemKind, String?, int?)> holds;

            setUpAll(() async {
              final first = await ThreadWorld.start(
                builder,
                now: () => at(0),
              );
              final chat = await first.claudeChat(session: 's869-twice');
              final begun = await first.threads.begin(
                chat.chatId,
                'Which notes?',
                topic: 'Fixed notes',
              );
              await first.close();
              await appendLines(chat.path, [
                claudePrompt(
                  'p1',
                  '[thread t1 · Fixed notes] Which notes?',
                  at(1),
                ),
                claudeReply('r1', 'The fixed ones.', at(2), tokens: 9),
                claudeTurnEnd('e1', at(3)),
              ]);
              final second = await startedAgain(first);
              await second.threads.read(begun.id!);
              was = said(second.threadOf(chat, 1));
              held = drawn(await second.threadItems(begun.id!));
              await second.close();

              final third = await startedAgain(second);
              await until(
                () => third.chats.list.follows(chat.chatId),
                what: 'the chat followed',
              );
              await third.threads.written;
              now = said(third.threadOf(chat, 1));
              holds = drawn(await third.threadItems(begun.id!));
            });

            test('then the thread counts its one answer still, read.', () {
              expect(
                (was, now),
                (
                  (1, at(2), false, false),
                  (1, at(2), false, false),
                ),
              );
            });

            test('then the thread holds the two lines it held.', () {
              expect(
                [held.length, holds],
                [2, held],
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
