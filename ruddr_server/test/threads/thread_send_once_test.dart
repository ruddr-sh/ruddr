import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/thread_world.dart';

/// Your message in a thread, which the app sends with its id, is typed
/// once (S301; startup.md, *A message is on its way until a caught-up
/// server confirms or refuses it*): a write of an id sent before types
/// nothing, counts no reply, and returns the thread as it is.
void main() {
  withServerpod(
    'A thread\'s message typed once by its id',
    (builder, _) {
      group('Given your thread "Release notes" in an idle Claude chat,', () {
        late ThreadWorld world;
        late ThreadChat chat;
        late ChatThread thread;

        setUpAll(() async {
          world = await ThreadWorld.start(builder);
          chat = await world.claudeChat();
          thread = await world.threads.begin(
            chat.chatId,
            'Shall the notes list the fixes?',
            topic: 'Release notes',
          );
        });

        group(
          'when you write "One more thing" in it with the id app-1, and write it again with app-1,',
          () {
            late List<ChatThread> written;

            setUpAll(() async {
              written = [
                await world.threads.write(
                  thread.id!,
                  'One more thing',
                  sendId: 'app-1',
                ),
                await world.threads.write(
                  thread.id!,
                  'One more thing',
                  sendId: 'app-1',
                ),
              ];
            });

            test('then its agent got your words once, tagged with it.', () {
              expect(world.typedInto(chat), [
                '[thread t1 · Release notes] Shall the notes list the fixes?',
                '[thread t1 · Release notes] One more thing',
              ]);
            });

            test(
              'then both writes return the thread with one reply of yours.',
              () {
                expect(
                  [for (final each in written) each.replies],
                  [1, 1],
                );
              },
            );
          },
        );
      });

      group(
        'Given your thread "Release notes" in an idle Claude chat whose hc types what\'s sent, then loses its connection before it answers,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;
          late Completer<void> typed;

          setUpAll(() async {
            world = await ThreadWorld.start(builder);
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            typed = Completer();
            final answers = Completer<void>();
            addTearDown(() {
              if (!answers.isCompleted) answers.complete();
            });
            world.chats.terminals.answeringSend = (terminal, text) async {
              if (!text.endsWith('One more thing') || typed.isCompleted) {
                return;
              }
              typed.complete();
              await answers.future;
            };
          });

          group(
            'when you write "One more thing" in it with the id app-2, its answer lost, then write it again with app-2 once hc is back,',
            () {
              late Object? lost;
              late ChatThread again;

              setUpAll(() async {
                final first = world.threads.write(
                  thread.id!,
                  'One more thing',
                  sendId: 'app-2',
                );
                await untilDone(typed.future, 'hc to type it');
                await world.chats.core.down();
                try {
                  await first;
                  lost = null;
                } on AgentException catch (error) {
                  lost = error.kind;
                }
                await world.chats.core.listen();
                await until(
                  () => world.chats.agents.gateway.connected,
                  what: 'hc back',
                );
                again = await world.threads.write(
                  thread.id!,
                  'One more thing',
                  sendId: 'app-2',
                );
              });

              test('then the first write fails, hc out of reach.', () {
                expect(lost, AgentErrorKind.unavailable);
              });

              test('then its agent got your words once, tagged with it.', () {
                expect(world.typedInto(chat), [
                  '[thread t1 · Release notes] Shall the notes list the fixes?',
                  '[thread t1 · Release notes] One more thing',
                ]);
              });

              test(
                'then the second write returns the thread with your reply counted, as it may have gone.',
                () {
                  expect(again.replies, 1);
                },
              );
            },
          );
        },
      );

      group(
        'Given your thread "Release notes" in an idle Claude chat, and hc holding what it types there,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;
          late Completer<void> types;

          setUpAll(() async {
            world = await ThreadWorld.start(builder);
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            types = Completer();
            addTearDown(() {
              if (!types.isCompleted) types.complete();
            });
            world.chats.terminals.answeringSend = (_, _) => types.future;
          });

          test(
            'when you write "First", then "Second" with the id app-3, sent twice at once, then "Third", '
            'then the thread holds all three, each once, while hc still types.',
            () async {
              final written = [
                world.threads.write(thread.id!, 'First'),
                world.threads.write(thread.id!, 'Second', sendId: 'app-3'),
                world.threads.write(thread.id!, 'Second', sendId: 'app-3'),
                world.threads.write(thread.id!, 'Third'),
              ];
              await until(
                () => world.threadOf(chat, 1).replies >= 3,
                what: 'the third in the thread',
                within: const Duration(seconds: 30),
              );
              final replies = world.threadOf(chat, 1).replies;
              types.complete();
              await Future.wait(written);

              expect(
                [replies, world.typedInto(chat).skip(1)],
                [
                  3,
                  [
                    '[thread t1 · Release notes] First',
                    '[thread t1 · Release notes] Second',
                    '[thread t1 · Release notes] Third',
                  ],
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
