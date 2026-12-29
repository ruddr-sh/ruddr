import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/sends.dart' show holdPull;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/thread_world.dart';

/// Your start of a thread, and your Resolve of one, which the app sends
/// with an id of its own, act once (S629), as your messages do (S301):
/// sent again at once, a minute later, or after the server started again,
/// neither starts a second thread nor resolves one that opened since. Each
/// is on the thread, by which the app knows the one it already shows.
void main() {
  withServerpod(
    'A thread started and resolved once by its id',
    (builder, _) {
      group('Given an idle Claude chat with no thread,', () {
        late ThreadWorld world;
        late ThreadChat chat;

        setUpAll(() async {
          world = await ThreadWorld.start(builder);
          chat = await world.claudeChat();
        });

        group(
          'when the app starts "Release notes" there with the id start-1, and sends it again at once,',
          () {
            late List<ChatThread> answers;

            setUpAll(() async {
              answers = await Future.wait([
                for (var sent = 0; sent < 2; sent++)
                  world.threads.begin(
                    chat.chatId,
                    'Shall the notes list the fixes?',
                    topic: 'Release notes',
                    sendId: 'start-1',
                  ),
              ]);
            });

            test('then the chat has that one thread, with its id.', () {
              expect(
                [
                  for (final thread in world.threads.threadsOf(chat.chatId))
                    (thread.id, thread.topic, thread.sendId),
                ],
                [(answers.first.id, 'Release notes', 'start-1')],
              );
            });

            test('then both are answered with it.', () {
              expect(
                [for (final thread in answers) (thread.id, thread.sendId)],
                [
                  (answers.first.id, 'start-1'),
                  (answers.first.id, 'start-1'),
                ],
              );
            });

            test('then its agent got your words once.', () {
              expect(world.typedInto(chat), [
                '[thread t1 · Release notes] Shall the notes list the fixes?',
              ]);
            });
          },
        );
      });

      group('Given an idle Claude chat with no thread, at 09:00,', () {
        late ThreadWorld world;
        late ThreadChat chat;
        late DateTime now;

        setUp(() async {
          now = DateTime.utc(2026, 12, 23, 9);
          world = await ThreadWorld.start(builder, now: () => now);
          chat = await world.claudeChat();
        });

        test(
          'when the app starts "Release notes" there with the id start-2, and sends it again a minute later, '
          'then the chat has one thread, your words typed once.',
          () async {
            Future<ChatThread> start() => world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
              sendId: 'start-2',
            );
            await start();
            now = DateTime.utc(2026, 12, 23, 9, 1);
            await start();

            expect(
              [
                world.threads.threadsOf(chat.chatId).length,
                world.typedInto(chat),
              ],
              [
                1,
                ['[thread t1 · Release notes] Shall the notes list the fixes?'],
              ],
            );
          },
        );

        test(
          'when hc refuses the start sent with the id start-3, and takes it sent again with start-3, '
          'then the chat has one thread, started by the second.',
          () async {
            Future<ChatThread> start() => world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
              sendId: 'start-3',
            );
            world.chats.terminals.refuseSend = 'finished';
            final refused = await start().then<Object?>(
              (thread) => thread,
              onError: (Object error) => error,
            );
            world.chats.terminals.refuseSend = null;
            final taken = await start();

            expect(
              [
                refused is AgentException,
                [
                  for (final thread in world.threads.threadsOf(chat.chatId))
                    (thread.id, thread.number),
                ],
              ],
              [
                true,
                [(taken.id, 1)],
              ],
            );
          },
        );

        test(
          'when an older app, which sends no id, starts "Release notes" there twice, '
          'then the chat has two threads, with no id.',
          () async {
            for (var sent = 0; sent < 2; sent++) {
              await world.threads.begin(
                chat.chatId,
                'Shall the notes list the fixes?',
                topic: 'Release notes',
              );
            }

            expect(
              [
                for (final thread in world.threads.threadsOf(chat.chatId))
                  (thread.number, thread.sendId),
              ],
              [(1, null), (2, null)],
            );
          },
        );
      });

      group(
        'Given your start of "Release notes" with the id start-4, whose thread the server kept, and which it stopped before typing,',
        () {
          late ThreadWorld before;
          late ThreadChat chat;
          late int threadId;

          setUpAll(() async {
            before = await ThreadWorld.start(builder);
            chat = await before.claudeChat();
            final pull = await holdPull(before.chats.agents, chat.agent.id);
            final started = before.threads
                .begin(
                  chat.chatId,
                  'Shall the notes list the fixes?',
                  topic: 'Release notes',
                  sendId: 'start-4',
                )
                .then<Object?>((thread) => thread, onError: (Object e) => e);
            await until(
              () => before.threads.threadsOf(chat.chatId).isNotEmpty,
              what: 'the thread to show',
            );
            threadId = before.threadOf(chat, 1).id!;
            await before.chats.agents.close();
            await pull.release();
            await untilDone(started, 'the start the stop broke off');
            await before.close();
          });

          group(
            'when the server starts again and the app sends it again with start-4,',
            () {
              late ThreadWorld world;
              late ChatThread again;

              setUpAll(() async {
                world = await ThreadWorld.start(
                  builder,
                  directory: before.directory,
                  hcTerminals: before.chats.terminals.records.values.toList(),
                );
                again = await untilDone(
                  world.threads.begin(
                    chat.chatId,
                    'Shall the notes list the fixes?',
                    topic: 'Release notes',
                    sendId: 'start-4',
                  ),
                  'the start sent again',
                );
              });

              test('then it\'s answered with the thread the server kept.', () {
                expect(
                  [
                    (again.id, again.sendId),
                    world.threads.threadsOf(chat.chatId).length,
                  ],
                  [(threadId, 'start-4'), 1],
                );
              });

              test('then its agent got your words once.', () {
                expect(
                  [...before.typedInto(chat), ...world.typedInto(chat)],
                  [
                    '[thread t1 · Release notes] Shall the notes list the fixes?',
                  ],
                );
              });
            },
          );
        },
      );

      group(
        'Given a paused Claude chat, and your start of "Release notes" there with the id start-5, held for its agent, then canceled,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;

          setUpAll(() async {
            world = await ThreadWorld.start(builder);
            chat = await world.claudeChat();
            await world.chats.pause(chat.chatId, session: 'thread-session');
            await until(
              () => world.chats.agents.rowOf(chat.chatId)?.pausedAt != null,
              what: 'the chat paused',
            );
            await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
              sendId: 'start-5',
            );
            final held = world.chats.agents.heldOf(chat.chatId).single;
            await world.chats.agents.cancelHeld(chat.chatId, held.id);
          });

          test(
            'when the app sends it again with start-5, '
            'then your words wait for its agent in the thread it started.',
            () async {
              await world.threads.begin(
                chat.chatId,
                'Shall the notes list the fixes?',
                topic: 'Release notes',
                sendId: 'start-5',
              );

              expect(
                [
                  [
                    for (final thread in world.threads.threadsOf(chat.chatId))
                      thread.number,
                  ],
                  [
                    for (final item in world.chats.agents.heldOf(chat.chatId))
                      (item.text, item.threadId),
                  ],
                ],
                [
                  [1],
                  [
                    (
                      'Shall the notes list the fixes?',
                      world.threadOf(chat, 1).id,
                    ),
                  ],
                ],
              );
            },
          );
        },
      );

      group('Given your open thread "Release notes", at 09:00,', () {
        late ThreadWorld world;
        late ThreadChat chat;
        late ChatThread thread;
        late DateTime now;
        late List<ThreadEvent> told;

        setUp(() async {
          now = DateTime.utc(2026, 12, 23, 9);
          world = await ThreadWorld.start(builder, now: () => now);
          chat = await world.claudeChat();
          thread = await world.threads.begin(
            chat.chatId,
            'Shall the notes list the fixes?',
            topic: 'Release notes',
          );
          told = [];
          final watch = world.threads.watch(chat.chatId).listen(told.add);
          addTearDown(watch.cancel);
          await until(() => told.isNotEmpty, what: 'the threads watched');
        });

        test(
          'when the app sends your Resolve of it with the id resolve-1 twice at once, '
          'then the app is told of it resolved once, with its id.',
          () async {
            await Future.wait([
              world.threads.resolve(thread.id!, sendId: 'resolve-1'),
              world.threads.resolve(thread.id!, sendId: 'resolve-1'),
            ]);
            await pumpEventQueue();

            expect(
              [
                for (final event in told.skip(1))
                  (event.thread?.resolvedAt, event.thread?.resolveSendId),
              ],
              [(DateTime.utc(2026, 12, 23, 9), 'resolve-1')],
            );
          },
        );

        test(
          'when your Resolve of it goes with the id resolve-2, its agent\'s reply opens it again, and resolve-2 comes again a minute later, '
          'then it stays open.',
          () async {
            await world.threads.resolve(thread.id!, sendId: 'resolve-2');
            await world.threads.reply(chat.token, 't1', 'They do now.');
            now = DateTime.utc(2026, 12, 23, 9, 1);
            final again = await world.threads.resolve(
              thread.id!,
              sendId: 'resolve-2',
            );

            expect(
              (again.resolvedAt, world.threadOf(chat, 1).resolvedAt),
              (null, null),
            );
          },
        );

        test(
          'when its agent resolves it, then your Resolve of it comes with the id resolve-3, '
          'then it stays resolved by its agent, and the app is told so with resolve-3.',
          () async {
            await world.threads.resolveByAgent(chat.token, 't1');
            await world.threads.resolve(thread.id!, sendId: 'resolve-3');
            await pumpEventQueue();

            expect(
              switch (told.last.thread) {
                final thread? => (
                  thread.resolvedByAgent,
                  thread.resolveSendId,
                ),
                null => null,
              },
              (true, 'resolve-3'),
            );
          },
        );

        test(
          'when an older app, which sends no id, resolves it, its agent\'s reply opens it again, and that app resolves it again, '
          'then it\'s resolved.',
          () async {
            await world.threads.resolve(thread.id!);
            await world.threads.reply(chat.token, 't1', 'They do now.');
            await world.threads.resolve(thread.id!);

            expect(
              world.threadOf(chat, 1).resolvedAt,
              DateTime.utc(2026, 12, 23, 9),
            );
          },
        );
      });

      group(
        'Given your thread "Release notes", resolved with the id resolve-4 as the server stopped before it answered, then opened by its agent\'s reply once the server started again,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;

          setUpAll(() async {
            final before = await ThreadWorld.start(builder);
            chat = await before.claudeChat();
            thread = await before.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            await before.threads.resolve(thread.id!, sendId: 'resolve-4');
            await before.close();
            world = await ThreadWorld.start(
              builder,
              directory: before.directory,
              hcTerminals: before.chats.terminals.records.values.toList(),
            );
            await world.threads.reply(chat.token, 't1', 'They do now.');
          });

          test(
            'when the app sends resolve-4 again, then the thread stays open.',
            () async {
              final again = await world.threads.resolve(
                thread.id!,
                sendId: 'resolve-4',
              );

              expect(again.resolvedAt, isNull);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
