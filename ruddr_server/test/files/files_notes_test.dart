import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show pngId, pngImage;
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../reviews/support/work_records.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';

/// Files' note on any lines (S132; review.md, Round 3, Files): a thread of
/// the chat whose agent last wrote that file, or of one you name,
/// anchored at the worktree, the file and its lines; its agent told your
/// words, then those lines, as a review's note shows them; in the chat's
/// threads, and in Files' margin beside that file.
void main() {
  withServerpod('Files\' notes', (sessionBuilder, _) {
    /// lib/sled.sled: "brake" calls "slow", which returns 1.
    const sled =
        'fn brake(speed) {\n'
        '  return slow(speed)\n'
        '}\n'
        'fn slow(grip) {\n'
        '  return 1\n'
        '}\n';

    group(
      'Given app holding lib/sled.sled, a chat started in app whose agent wrote app/lib/sled.sled there, '
      'and a second chat started in app since, whose agent wrote nothing,',
      () {
        late FilesWorld world;
        late String app;
        late Teammate writer;
        late int projectId;

        setUpAll(() async {
          world = await FilesWorld.start(sessionBuilder);
          app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'lib/sled.sled': sled},
          );
          writer = await world.chatIn(app);
          await world.chats.recordFor(writer.agent, [
            claudeWrite(
              '$app/lib/sled.sled',
              cwd: app,
              at: DateTime.utc(2026, 11, 20, 9),
            ),
          ], session: 'writer-session');
          await world.chatIn(app);
          projectId = world.projectOf(writer);
        });

        group(
          'when you note lines 4 to 5 of lib/sled.sled, "Why slow here?", naming no chat,',
          () {
            late ChatThread thread;

            setUpAll(() async {
              thread = await world.files.note(
                projectId,
                app,
                'lib/sled.sled',
                4,
                5,
                'Why slow here?',
              );
            });

            test(
              'then it\'s a thread of the chat that wrote it, on app\'s lib/sled.sled, lines 4 to 5, titled by your words.',
              () {
                expect(
                  [
                    thread.chatId,
                    thread.folder,
                    thread.path,
                    thread.firstLine,
                    thread.lastLine,
                    thread.topic,
                  ],
                  [
                    writer.chatId,
                    app,
                    'lib/sled.sled',
                    4,
                    5,
                    'Why slow here?',
                  ],
                );
              },
            );

            test(
              'then its agent is told your words in that thread, a blank line, which goes into Claude holding a zero-width space (S369), then the file, its lines and the worktree, then those lines.',
              () {
                expect(
                  [
                    for (final text in world.typedInto(writer))
                      if (text.startsWith('[thread ')) text,
                  ],
                  [
                    '[thread t1 · Why slow here?] Why slow here?\n'
                        '\u200B\n'
                        'on lib/sled.sled:4-5 in $app:\n'
                        '  4 | fn slow(grip) {\n'
                        '  5 |   return 1',
                  ],
                );
              },
            );

            test('then it\'s among the chat\'s threads.', () {
              expect(
                [
                  for (final each in world.threads.threadsOf(writer.chatId))
                    each.id,
                ],
                [thread.id],
              );
            });
          },
        );
      },
    );

    group(
      'Given app holding lib/sled.sled, and a chat started in app whose agent wrote nothing there,',
      () {
        late FilesWorld world;
        late String app;
        late Teammate chat;
        late int projectId;

        setUpAll(() async {
          world = await FilesWorld.start(sessionBuilder);
          app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'lib/sled.sled': sled},
          );
          chat = await world.chatIn(app);
          projectId = world.projectOf(chat);
        });

        test(
          'when you note line 2 of lib/sled.sled naming no chat, '
          'then the note is refused: no chat wrote it, so you name the one that answers.',
          () async {
            expect(
              await failureOf(
                () => world.files.note(
                  projectId,
                  app,
                  'lib/sled.sled',
                  2,
                  2,
                  'Is this slow?',
                ),
              ),
              agentError(
                AgentErrorKind.invalid,
                'no chat wrote lib/sled.sled in $app: name the chat that '
                'answers your note',
              ),
            );
          },
        );

        group(
          'when Files\' margin follows app, and you note line 2 of lib/sled.sled, "Is this slow?", naming that chat,',
          () {
            late List<ThreadEvent> told;
            late ChatThread thread;

            setUpAll(() async {
              told = <ThreadEvent>[];
              final subscription = (await world.files.notes(
                projectId,
                app,
              )).listen(told.add);
              addTearDown(subscription.cancel);
              await until(() => told.isNotEmpty);
              thread = await world.files.note(
                projectId,
                app,
                'lib/sled.sled',
                2,
                2,
                'Is this slow?',
                chatId: chat.chatId,
              );
              await until(() => told.length > 1);
            });

            test('then it\'s a thread of that chat, on line 2 alone.', () {
              expect(
                [thread.chatId, thread.path, thread.firstLine, thread.lastLine],
                [chat.chatId, 'lib/sled.sled', 2, 2],
              );
            });

            test(
              'then the margin is told it: none at first, then that thread.',
              () {
                expect(
                  [
                    for (final event in told)
                      [
                        event.kind,
                        [
                          for (final each
                              in event.threads ?? const <ChatThread>[])
                            each.id,
                        ],
                        event.thread?.id,
                      ],
                  ],
                  [
                    [ThreadEventKind.snapshot, <int?>[], null],
                    [ThreadEventKind.changed, <int?>[], thread.id],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given app holding lib/sled.sled, and two chats started in app, each with a note on its lines, '
      'the first\'s on line 2, the second\'s on line 4, Files\' margin following app,',
      () {
        late FilesWorld world;
        late Teammate first;
        late ChatThread kept;
        late List<ThreadEvent> told;

        setUpAll(() async {
          world = await FilesWorld.start(sessionBuilder);
          final app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'lib/sled.sled': sled},
          );
          first = await world.chatIn(app);
          final second = await world.chatIn(app);
          final projectId = world.projectOf(first);
          await world.files.note(
            projectId,
            app,
            'lib/sled.sled',
            2,
            2,
            'Is this slow?',
            chatId: first.chatId,
          );
          kept = await world.files.note(
            projectId,
            app,
            'lib/sled.sled',
            4,
            4,
            'Why here?',
            chatId: second.chatId,
          );
          told = <ThreadEvent>[];
          final subscription = (await world.files.notes(
            projectId,
            app,
          )).listen(told.add);
          addTearDown(subscription.cancel);
          await until(() => told.isNotEmpty);
        });

        group(
          'when the first chat\'s threads are forgotten, as its Delete forgets them,',
          () {
            setUpAll(() async {
              await world.threads.forgetChats([first.chatId]);
              await until(() => told.length > 1);
            });

            test('then the margin is told the second\'s note alone.', () {
              expect(
                [
                  told.last.kind,
                  [
                    for (final each
                        in told.last.threads ?? const <ChatThread>[])
                      each.id,
                  ],
                ],
                [
                  ThreadEventKind.snapshot,
                  [kept.id],
                ],
              );
            });
          },
        );
      },
    );

    group(
      'Given app holding lib/sled.sled, and a chat started in app whose agent wrote nothing there,',
      () {
        late FilesWorld world;
        late String app;
        late Teammate chat;
        late int projectId;

        setUpAll(() async {
          world = await FilesWorld.start(sessionBuilder);
          app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'lib/sled.sled': sled},
          );
          chat = await world.chatIn(app);
          projectId = world.projectOf(chat);
        });

        test(
          'when you note line 5 of lib/sled.sled, "Like this?", with a PNG named pasted-1.png, naming that chat, '
          'then its agent is typed your words, a blank line holding a zero-width space (S369), the place and its line, then the image\'s path on a line of its own.',
          () async {
            await world.files.note(
              projectId,
              app,
              'lib/sled.sled',
              5,
              5,
              'Like this?',
              chatId: chat.chatId,
              images: [pngImage('pasted-1.png')],
            );

            expect(
              [
                for (final text in world.typedInto(chat))
                  if (text.startsWith('[thread ')) text,
              ],
              [
                '[thread t1 · Like this?] Like this?\n'
                    '\u200B\n'
                    'on lib/sled.sled:5 in $app:\n'
                    '  5 |   return 1\n'
                    '${world.images}/${chat.chatId}/'
                    '${pngId('20261120T100000.000Z', 'pasted-1.png')}',
              ],
            );
          },
        );
      },
    );

    group(
      'Given app holding lib/sled.sled, and an idle chat started in app,',
      () {
        late FilesWorld world;
        late String app;
        late Teammate chat;
        late int projectId;

        /// Your note "Is this slow?" on line 5 of lib/sled.sled, naming the
        /// chat, sent with [sendId].
        Future<ChatThread> noted(String sendId) => world.files.note(
          projectId,
          app,
          'lib/sled.sled',
          5,
          5,
          'Is this slow?',
          chatId: chat.chatId,
          sendId: sendId,
        );

        /// The threads the chat holds.
        List<int> threads() => [
          for (final each in world.threads.threadsOf(chat.chatId)) each.id!,
        ];

        /// lib/sled.sled cut to its first line since.
        Future<void> cutToOneLine() =>
            File('$app/lib/sled.sled').writeAsString('fn brake(speed) {\n');

        setUp(() async {
          world = await FilesWorld.start(sessionBuilder);
          app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'lib/sled.sled': sled},
          );
          chat = await world.chatIn(app);
          projectId = world.projectOf(chat);
        });

        test(
          'when you note line 5, "Is this slow?", with the id note-1, and the app sends it again as it\'s typed, which hc then refuses, '
          'then the first fails, and the second starts the chat\'s one thread.',
          () async {
            final typed = Completer<void>();
            final refuses = Completer<void>();
            world.chats.terminals.answeringSend = (_, _) {
              if (typed.isCompleted) return Future.value();
              typed.complete();
              return refuses.future;
            };

            final first = noted('note-1').then<Object>(
              (thread) => thread,
              onError: (Object error) => error,
            );
            await untilDone(typed.future, 'the note typed');
            final again = noted('note-1');
            await pumpEventQueue();
            refuses.completeError(
              FakeHcError('finished', 't1 has finished'),
            );

            expect(
              [
                (await untilDone(first, 'the first note')) is AgentException,
                (await untilDone(again, 'the note sent again')).id,
              ],
              [true, threads().single],
            );
          },
        );

        test(
          'when the chat is paused, you note line 5 with the id note-2, cancel it as it waits for its agent, and the app sends it again, '
          'then it waits for its agent, in the thread it started.',
          () async {
            await world.chats.pause(chat.chatId, session: 'files-session');
            await until(
              () => world.chats.agents.rowOf(chat.chatId)?.pausedAt != null,
              what: 'the chat paused',
            );
            final started = await noted('note-2');
            await world.chats.agents.cancelHeld(
              chat.chatId,
              world.chats.agents.heldOf(chat.chatId).single.id,
            );
            await noted('note-2');

            expect(
              [
                threads(),
                [
                  for (final item in world.chats.agents.heldOf(chat.chatId))
                    (item.text, item.threadId),
                ],
              ],
              [
                [started.id],
                [
                  (
                    'Is this slow?\n'
                        '\n'
                        'on lib/sled.sled:5 in $app:\n'
                        '  5 |   return 1',
                    started.id,
                  ),
                ],
              ],
            );
          },
        );

        test(
          'when you note line 5 with the id note-3, lib/sled.sled then loses that line, and the app sends the note again, '
          'then it\'s answered with the thread it started, its agent told once.',
          () async {
            final started = await noted('note-3');
            await cutToOneLine();
            final again = await noted('note-3');

            expect(
              [
                again.id,
                threads(),
                world.typedInto(chat).where((text) => text.contains('slow?')),
              ],
              [
                started.id,
                [started.id],
                hasLength(1),
              ],
            );
          },
        );

        test(
          'when the chat is paused, you note line 5 with the id note-4 and cancel it, lib/sled.sled then loses that line, and the app sends the note again, '
          'then it\'s refused, as the line isn\'t the file\'s, and nothing waits for its agent.',
          () async {
            await world.chats.pause(chat.chatId, session: 'files-session');
            await until(
              () => world.chats.agents.rowOf(chat.chatId)?.pausedAt != null,
              what: 'the chat paused',
            );
            await noted('note-4');
            await world.chats.agents.cancelHeld(
              chat.chatId,
              world.chats.agents.heldOf(chat.chatId).single.id,
            );
            await cutToOneLine();
            final again = await noted('note-4').then<Object>(
              (thread) => thread,
              onError: (Object error) => error,
            );

            expect(
              [
                (again as AgentException).message,
                world.chats.agents.heldOf(chat.chatId),
              ],
              [
                'lines 5 to 5 aren\'t lib/sled.sled\'s: it has 1, from 1',
                isEmpty,
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
