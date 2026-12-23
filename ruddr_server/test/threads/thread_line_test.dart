import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../chats/support/model_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../state/support/held_folders.dart';
import 'support/thread_world.dart';

/// Your message in a thread waits for its own thread's rows alone (S600;
/// docs/probes/s597-slow-calls.md): never for another message's typing, nor
/// for a transcript's read. It shows as its row is written, goes to its
/// agent after, in the order you wrote it, and one hc refuses leaves its
/// thread as it stood, or no thread for the one that would have started it.
void main() {
  /// How long a when waits for what a held typing or read would hold back:
  /// less than a test's bound, so what waits for one fails in it.
  const whileHeld = Duration(seconds: 30);

  withServerpod(
    'What your message in a thread waits for',
    (builder, _) {
      group(
        'Given the Claude chats ada and bea, each with a thread, and hc still typing your "Still typing", sent with the id app-1, into ada\'s,',
        () {
          late ThreadWorld world;
          late ThreadChat ada;
          late ThreadChat bea;
          late ChatThread beasThread;
          late Completer<void> takes;
          late Future<ChatThread> typing;

          setUpAll(() async {
            world = await ThreadWorld.start(builder);
            ada = await world.claudeChat(session: 'ada');
            bea = await world.claudeChat(session: 'bea');
            final adasThread = await world.threads.begin(
              ada.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            beasThread = await world.threads.begin(
              bea.chatId,
              'Is the parser done?',
              topic: 'Parser',
            );
            takes = Completer();
            addTearDown(() {
              if (!takes.isCompleted) takes.complete();
            });
            final reached = Completer<void>();
            world.chats.terminals.answeringSend = (terminal, text) async {
              if (terminal != ada.agent.id) return;
              if (!reached.isCompleted) reached.complete();
              await untilDone(takes.future, 'the test to let hc type it');
            };
            typing = world.threads.write(
              adasThread.id!,
              'Still typing',
              sendId: 'app-1',
            );
            await untilDone(reached.future, 'hc typing into ada');
          });

          group(
            'when you reply "At once" in bea\'s, the app sends "Still typing" again with app-1, and you start the thread "Next week" in ada,',
            () {
              late ChatThread replied;
              late bool adaTook;
              late List<ChatThread> adasThreads;

              setUpAll(() async {
                replied = await untilDone(
                  world.threads.write(beasThread.id!, 'At once'),
                  'the reply in bea\'s thread',
                  within: whileHeld,
                );
                final again = world.threads.write(
                  world.threadOf(ada, 1).id!,
                  'Still typing',
                  sendId: 'app-1',
                );
                final started = world.threads.begin(
                  ada.chatId,
                  'What goes in next week?',
                  topic: 'Next week',
                );
                adaTook = false;
                unawaited(started.then((_) => adaTook = true));
                await until(
                  () => world.threads.threadsOf(ada.chatId).length == 2,
                  what: 'the thread "Next week" to show',
                  within: whileHeld,
                );
                adasThreads = world.threads.threadsOf(ada.chatId);
                final tookMeanwhile = adaTook;
                takes.complete();
                await Future.wait([typing, again, started]);
                adaTook = tookMeanwhile;
              });

              test('then bea\'s agent got your reply, its thread at one.', () {
                expect(
                  [world.typedInto(bea).last, replied.replies],
                  ['[thread t1 · Parser] At once', 1],
                );
              });

              test(
                'then "Next week" shows in ada while its message is still being typed.',
                () {
                  expect(
                    [
                      [for (final thread in adasThreads) thread.topic],
                      adaTook,
                    ],
                    [
                      ['Release notes', 'Next week'],
                      false,
                    ],
                  );
                },
              );

              test(
                'then ada\'s agent got "Still typing" once, counted once.',
                () {
                  expect(
                    [world.typedInto(ada).skip(1), adasThreads.first.replies],
                    [
                      [
                        '[thread t1 · Release notes] Still typing',
                        '[thread t2 · Next week] What goes in next week?',
                      ],
                      1,
                    ],
                  );
                },
              );
            },
          );
        },
      );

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
          'when you write "First" in it with the id app-2, whose record is looked up first, and at once "Second" with none,',
          () {
            setUpAll(
              () => Future.wait([
                world.threads.write(thread.id!, 'First', sendId: 'app-2'),
                world.threads.write(thread.id!, 'Second'),
              ]),
            );

            test('then its agent gets "First", then "Second".', () {
              expect(world.typedInto(chat).skip(1), [
                '[thread t1 · Release notes] First',
                '[thread t1 · Release notes] Second',
              ]);
            });

            test('then the thread counts both.', () {
              expect(world.threadOf(chat, 1).replies, 2);
            });
          },
        );
      });

      group(
        'Given a Claude chat with its answer r1 and your thread "Release notes", '
        'and its transcript slow to read,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;
          late HeldFiles held;

          setUpAll(() async {
            world = await ThreadWorld.start(builder);
            chat = await world.claudeChat();
            await world.write(chat, [
              claudePrompt('p1', 'Is it done?', DateTime.utc(2026, 12, 21, 9)),
              claudeReply(
                'r1',
                'It is.',
                DateTime.utc(2026, 12, 21, 9, 1),
                tokens: 9,
              ),
              claudeTurnEnd('e1', DateTime.utc(2026, 12, 21, 9, 2)),
            ], read: () => world.latestIs(chat, 'It is.'));
            thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            held = HeldFiles((path) => path == chat.path);
            addTearDown(held.open);
          });

          group(
            'when you start a thread from r1, and reply "At once" in "Release notes" while r1 is looked for,',
            () {
              late List<String> typedMeanwhile;
              late ChatThread started;

              setUpAll(() async {
                final starting = held.run(
                  () => world.threads.begin(
                    chat.chatId,
                    'And the docs?',
                    topic: 'Docs',
                    fromItem: 'r1',
                  ),
                );
                await untilDone(held.reached, 'r1 looked for');
                await untilDone(
                  world.threads.write(thread.id!, 'At once'),
                  'the reply',
                  within: whileHeld,
                );
                typedMeanwhile = world.typedInto(chat);
                held.open();
                started = await untilDone(starting, 'the thread from r1');
              });

              test('then your reply went in before r1 was found.', () {
                expect(typedMeanwhile, [
                  '[thread t1 · Release notes] Shall the notes list the fixes?',
                  '[thread t1 · Release notes] At once',
                ]);
              });

              test('then the thread starts from r1 once it is.', () {
                expect(
                  [
                    started.number,
                    started.fromItem,
                    world.typedInto(chat).last,
                  ],
                  [2, 'r1', '[thread t2 · Docs] And the docs?'],
                );
              });
            },
          );
        },
      );

      group(
        'Given ada\'s thread "Release notes", its agent at work in it as the server stopped, and bea\'s thread "Parser", '
        'and ada\'s transcript slow to read as the server starts again,',
        () {
          late ThreadWorld world;
          late ThreadChat bea;
          late HeldFiles held;

          setUpAll(() async {
            final before = await ThreadWorld.start(builder);
            final ada = await before.claudeChat(session: 'ada');
            bea = await before.claudeChat(session: 'bea');
            final notes = await before.threads.begin(
              ada.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            await before.threads.begin(
              bea.chatId,
              'Is the parser done?',
              topic: 'Parser',
            );
            await before.write(ada, [
              claudePrompt(
                'p1',
                before.typedInto(ada).single,
                DateTime.utc(2026, 12, 21, 9),
              ),
            ], read: () => before.toldSpanOf(ada, notes.id!));
            final terminals = before.chats.terminals.records.values.toList();
            await before.close();
            held = HeldFiles((path) => path == ada.path);
            world = await untilDone(
              held.run(
                () => ThreadWorld.start(
                  builder,
                  directory: before.directory,
                  hcTerminals: terminals,
                ),
              ),
              'the server started again',
              within: whileHeld,
            );
            // Before the server's own stop, which waits for what it reads.
            addTearDown(held.open);
            await untilDone(held.reached, 'ada\'s transcript read');
          });

          test(
            'when you reply "At once" in "Parser", '
            'then its agent gets it before ada\'s transcript is read.',
            () async {
              await untilDone(
                world.threads.write(
                  world.threadOf(bea, 1).id!,
                  'At once',
                ),
                'your reply',
                within: whileHeld,
              );

              expect(world.typedInto(bea), ['[thread t1 · Parser] At once']);
            },
          );
        },
      );

      group(
        'Given a thread you resolved, and hc holding your "First" then your "Second" written in it,',
        () {
          late ThreadWorld world;
          late ChatThread resolved;
          late Completer<void> firstAnswer;
          late Completer<void> secondAnswer;
          late Future<Object?> first;
          late Future<Object?> second;

          setUp(() async {
            world = await ThreadWorld.start(builder);
            final chat = await world.claudeChat();
            final thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            resolved = await world.threads.resolve(thread.id!);
            firstAnswer = Completer();
            secondAnswer = Completer();
            addTearDown(() {
              for (final answer in [firstAnswer, secondAnswer]) {
                if (!answer.isCompleted) answer.complete();
              }
            });
            final reached = Completer<void>();
            world.chats.terminals.answeringSend = (_, text) async {
              if (text.endsWith('First')) {
                await untilDone(firstAnswer.future, 'hc\'s answer to "First"');
              }
              if (text.endsWith('Second')) {
                reached.complete();
                await untilDone(
                  secondAnswer.future,
                  'hc\'s answer to "Second"',
                );
              }
            };
            Future<Object?> written(String text) => world.threads
                .write(thread.id!, text)
                .then<Object?>((thread) => thread, onError: (Object e) => e);
            first = written('First');
            second = written('Second');
            await untilDone(reached.future, 'hc asked to type both');
          });

          test(
            'when hc refuses "First" and takes "Second", '
            'then "First" fails with hc\'s reason, and the thread is open with "Second" alone counted.',
            () async {
              firstAnswer.completeError(
                FakeHcError('blocked', 'Waiting for your approval'),
              );
              final refused = await first;
              secondAnswer.complete();
              await second;

              final now = world.threads
                  .threadsOf(resolved.chatId)
                  .singleWhere((thread) => thread.id == resolved.id);
              expect(
                (
                  (refused as AgentException?)?.message,
                  now.replies,
                  now.resolvedAt,
                  now.lastByAgent,
                ),
                (
                  'Waiting for your approval',
                  resolved.replies + 1,
                  null,
                  false,
                ),
              );
            },
          );

          test(
            'when hc refuses both, "First" first, '
            'then the thread is resolved, as it was before them.',
            () async {
              firstAnswer.completeError(
                FakeHcError('blocked', 'Waiting for your approval'),
              );
              await first;
              secondAnswer.completeError(
                FakeHcError('blocked', 'Waiting for your approval'),
              );
              await second;

              final now = world.threads
                  .threadsOf(resolved.chatId)
                  .singleWhere((thread) => thread.id == resolved.id);
              expect(
                (now.replies, now.resolvedAt, now.lastAt),
                (resolved.replies, resolved.resolvedAt, resolved.lastAt),
              );
            },
          );
        },
      );

      group(
        'Given a chat your phone follows, and hc holding the message that starts your thread "Next week" there,',
        () {
          late ModelWorld world;
          late int chatId;
          late ModelStream phone;
          late Completer<void> answer;
          late Future<Object?> starting;
          late List<ChatThread> shown;

          /// The chat's threads as your phone was last told them.
          List<ChatThread> onPhone() => [
            for (final event in phone.events)
              if (event.chatId == chatId)
                ?event.threads ?? event.model?.threads,
          ].last;

          setUpAll(() async {
            world = await ModelWorld.start(builder);
            final chat = await world.chatWith('app', [
              claudePrompt('p1', 'Is it done?', DateTime.utc(2026, 12, 21, 9)),
              claudeReply(
                'r1',
                'It is.',
                DateTime.utc(2026, 12, 21, 9, 1),
                tokens: 9,
              ),
              claudeTurnEnd('e1', DateTime.utc(2026, 12, 21, 9, 2)),
            ], last: 'It is.');
            chatId = chat.chatId;
            await world.rests(chat);
            phone = world.watch();
            await phone.modelOf(chatId);
            answer = Completer();
            addTearDown(() {
              if (!answer.isCompleted) answer.complete();
            });
            final reached = Completer<void>();
            world.chats.terminals.answeringSend = (_, _) {
              if (!reached.isCompleted) reached.complete();
              return answer.future;
            };
            starting = world.threads
                .begin(chatId, 'What goes in next week?', topic: 'Next week')
                .then<Object?>((thread) => thread, onError: (Object e) => e);
            await untilDone(reached.future, 'hc asked to type it');
            await phone.until(
              (_) => onPhone().isNotEmpty,
              what: 'the thread on your phone',
            );
            shown = onPhone();
          });

          group('when hc refuses it, waiting for your approval,', () {
            late Object? refused;
            late List<ChatThread> now;
            late List<String> removed;
            late ChatThread next;

            setUpAll(() async {
              answer.completeError(
                FakeHcError('blocked', 'Waiting for your approval'),
              );
              refused = await starting;
              await phone.until(
                (events) =>
                    onPhone().isEmpty &&
                    events.any((event) => event.removedIds != null),
                what: 'the thread and its line to leave your phone',
              );
              now = onPhone();
              removed = [
                for (final event in phone.events) ...?event.removedIds,
              ];
              world.chats.terminals.answeringSend = null;
              next = await world.threads.begin(
                chatId,
                'What goes in this week?',
                topic: 'This week',
              );
            });

            test('then its start fails with hc\'s reason.', () {
              expect(
                (refused as AgentException?)?.message,
                'Waiting for your approval',
              );
            });

            test(
              'then the thread, which showed on your phone meanwhile, is there no more.',
              () {
                expect(
                  [
                    [for (final thread in shown) thread.topic],
                    [for (final thread in now) thread.topic],
                  ],
                  [
                    ['Next week'],
                    <String>[],
                  ],
                );
              },
            );

            test('then its line leaves the chat with it.', () {
              expect(removed, ['thread:${shown.single.id}']);
            });

            test('then the next thread you start there is t1.', () {
              expect((next.number, next.topic), (1, 'This week'));
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
