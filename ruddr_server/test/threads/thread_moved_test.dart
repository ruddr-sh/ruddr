import 'dart:io';

import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart'
    show TailSwitched, TailThreadSpan;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../chats/support/held_sessions.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/held_reads.dart' show HeldTranscript;
import 'support/thread_world.dart';

/// A thread keeps its messages once its chat's transcript moves to another
/// file (S778), as Claude takes it along into a worktree: where they lie is
/// kept by the file's path.
void main() {
  final asked = DateTime.utc(2026, 12, 25, 14);

  withServerpod(
    'A chat\'s thread, its transcript moved',
    (builder, _) {
      /// Writes in the transcript at [path] Claude's take of [message] and
      /// its [answer], its turn ended, each named after [id]; [chat] tells
      /// the answer (mechanics only).
      Future<void> answers(
        ThreadWorld world,
        ThreadChat chat,
        String path, {
        required String id,
        required String message,
        required String answer,
      }) async {
        await appendLines(path, [
          claudePrompt('$id-asked', message, asked),
          claudeReply('$id-answer', answer, asked, tokens: 20000),
          claudeTurnEnd('$id-end', asked),
        ]);
        await until(
          () => world.toldItem(chat, '$id-answer'),
          what: 'the answer "$answer"',
        );
        await world.threads.written;
      }

      group(
        'Given a Claude chat\'s thread "Release notes", where Claude answered "Yes.",',
        () {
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
            await answers(
              world,
              chat,
              chat.path,
              id: 'first',
              message:
                  '[thread t1 · Release notes] Shall the notes list the fixes?',
              answer: 'Yes.',
            );
          });

          group(
            'when its transcript moves to a worktree\'s folder, and Claude answers your "And the docs?" there with "Those too.",',
            () {
              late List<ChatItem> shown;
              late List<ChatItem> afterRestart;

              setUpAll(() async {
                final folder = await scratchFolder();
                final moved = '${folder.path}/thread-session.jsonl';
                await File(chat.path).rename(moved);
                await world.chats.labelSession(
                  chat.agent.id,
                  sessionId: 'thread-session',
                  path: moved,
                );
                await world.threads.write(thread.id!, 'And the docs?');
                await answers(
                  world,
                  chat,
                  moved,
                  id: 'second',
                  message: '[thread t1 · Release notes] And the docs?',
                  answer: 'Those too.',
                );
                shown = await world.threadItems(thread.id!);
                await world.close();
                final again = await ThreadWorld.start(
                  builder,
                  directory: world.directory,
                  hcTerminals: world.chats.core.terminals,
                );
                afterRestart = await again.threadItems(thread.id!);
              });

              test(
                'then the thread shows both of your messages, each with its answer.',
                () {
                  expect(
                    [for (final item in shown) item.text],
                    [
                      'Shall the notes list the fixes?',
                      'Yes.',
                      'And the docs?',
                      'Those too.',
                    ],
                  );
                },
              );

              test(
                'then a server started after it shows them too.',
                () {
                  expect(
                    [for (final item in afterRestart) item.text],
                    [
                      'Shall the notes list the fixes?',
                      'Yes.',
                      'And the docs?',
                      'Those too.',
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat\'s thread "Release notes", where Claude answered "Yes.", its server stopped, and its transcript taken to a worktree\'s folder since,',
        () {
          const session = '11111111-7791-4111-8111-111111111111';
          late ThreadWorld before;
          late ThreadChat chat;
          late ChatThread thread;
          late String home;
          late String moved;

          setUp(() async {
            before = await ThreadWorld.start(builder);
            chat = await before.claudeChat(session: session);
            thread = await before.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            await answers(
              before,
              chat,
              chat.path,
              id: 'first',
              message:
                  '[thread t1 · Release notes] Shall the notes list the fixes?',
              answer: 'Yes.',
            );
            await before.close();
            home = (await scratchFolder()).path;
            moved = '$home/projects/-work-worktree/$session.jsonl';
            await Directory(File(moved).parent.path).create(recursive: true);
            await File(chat.path).copy(moved);
            await File(chat.path).delete();
          });

          test(
            'when a server starts, its chat\'s transcript found there before its threads start, '
            'then the thread shows your message and its answer.',
            () async {
              final world = await ThreadWorld.start(
                builder,
                directory: before.directory,
                hcTerminals: before.chats.core.terminals,
                outside: OutsideSessions(homes: {AgentKind.claude: home}),
                beforeThreads: (chats) => until(
                  () async => (await chats.transcripts.transcriptsOf(
                    chat.chatId,
                  )).any((row) => row.path == moved),
                  what: 'its transcript found',
                ),
              );
              final shown = await world.threadItems(thread.id!);

              expect(
                [for (final item in shown) item.text],
                ['Shall the notes list the fixes?', 'Yes.'],
              );
            },
          );

          test(
            'when a server starts, its chat\'s transcript found there once its threads started, '
            'then the thread shows your message and its answer.',
            () async {
              final world = await ThreadWorld.start(
                builder,
                directory: before.directory,
                outside: OutsideSessions(homes: {AgentKind.claude: home}),
              );
              await until(
                () async => (await world.chats.transcripts.transcriptsOf(
                  chat.chatId,
                )).any((row) => row.path == moved),
                what: 'its transcript found',
              );
              await world.threads.written;
              final shown = await world.threadItems(thread.id!);

              expect(
                [for (final item in shown) item.text],
                ['Shall the notes list the fixes?', 'Yes.'],
              );
            },
          );
        },
      );

      group(
        'Given two Claude chats, each with a thread "Release notes" where Claude answered "Yes.", and each one\'s transcript taken to a worktree\'s folder once the server stopped,',
        () {
          const session = '11111111-8401-4111-8111-111111111111';
          const otherSession = '11111111-8402-4111-8111-111111111111';
          late ThreadWorld before;
          late ThreadChat chat;
          late ThreadChat other;
          late ChatThread otherThread;
          late String home;
          late String moved;

          setUpAll(() async {
            before = await ThreadWorld.start(builder);
            home = (await scratchFolder()).path;
            Future<ChatThread> answeredIn(ThreadChat chat, String id) async {
              final thread = await before.threads.begin(
                chat.chatId,
                'Shall the notes list the fixes?',
                topic: 'Release notes',
              );
              await answers(
                before,
                chat,
                chat.path,
                id: id,
                message:
                    '[thread t1 · Release notes] Shall the notes list the fixes?',
                answer: 'Yes.',
              );
              return thread;
            }

            chat = await before.claudeChat(session: session);
            await answeredIn(chat, 'first');
            other = await before.claudeChat(session: otherSession);
            otherThread = await answeredIn(other, 'second');
            await before.close();
            final folder = '$home/projects/-work-worktree';
            await Directory(folder).create(recursive: true);
            moved = '$folder/$session.jsonl';
            await File(chat.path).copy(moved);
            await File(chat.path).delete();
            await File(other.path).copy('$folder/$otherSession.jsonl');
            await File(other.path).delete();
          });

          group(
            'when a server starts, and the write that says where the first chat\'s thread is now never ends,',
            () {
              late List<int> listed;
              late List<ChatItem> inOther;
              late List<ChatItem> inItsThread;

              setUpAll(() async {
                final writes = HeldSessions(builder)
                  ..holdOnceWritten((session) async {
                    final spans = await ThreadSpan.db.find(
                      session,
                      where: (t) => t.chatId.equals(chat.chatId),
                    );
                    return spans.any((span) => span.path == moved);
                  });
                // The other's is looked for once that write is under way, so
                // its own comes after it.
                final looks = HeldTranscript(other.path)..holdLooks();
                final world = await looks.run(
                  () => ThreadWorld.start(
                    builder,
                    directory: before.directory,
                    outside: OutsideSessions(homes: {AgentKind.claude: home}),
                    threadSessions: writes.call,
                  ),
                );
                // Before the world closes, which waits for both.
                addTearDown(() {
                  writes.release();
                  looks.release();
                });
                await untilDone(writes.held, 'that write under way');
                await untilDone(looks.held, 'the look for the other\'s');
                looks.release();
                await untilDone(world.chats.list.ready, 'the list');
                listed = [for (final row in world.chats.list.rows) row.chatId];
                inOther = await untilDone(
                  world.chatItems(other),
                  'the other chat',
                );
                inItsThread = await untilDone(
                  world.threadItems(otherThread.id!),
                  'its thread',
                );
              });

              test('then the list comes, with both chats (S840).', () {
                expect(listed, containsAll([chat.chatId, other.chatId]));
              });

              test(
                'then the other chat comes, its thread\'s line alone in it, and its thread with your message and its answer (S840).',
                () {
                  expect(
                    [
                      [for (final item in inOther) item.kind],
                      [for (final item in inItsThread) item.text],
                    ],
                    [
                      [ChatItemKind.threadLine],
                      ['Shall the notes list the fixes?', 'Yes.'],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat\'s thread "Release notes", where Claude answered "Yes.", its transcript taken to a worktree\'s folder and a new session started since, the server stopped with that thread\'s lines kept at the old file,',
        () {
          const earlier = '11111111-7792-4111-8111-111111111111';
          const newest = '11111111-7793-4111-8111-111111111111';
          late ThreadWorld before;
          late ThreadChat chat;
          late ChatThread thread;
          late String home;
          late String moved;

          setUp(() async {
            before = await ThreadWorld.start(builder);
            chat = await before.claudeChat(session: earlier);
            thread = await before.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            await answers(
              before,
              chat,
              chat.path,
              id: 'first',
              message:
                  '[thread t1 · Release notes] Shall the notes list the fixes?',
              answer: 'Yes.',
            );
            home = (await scratchFolder()).path;
            moved = '$home/projects/-work-worktree/$earlier.jsonl';
            await Directory(File(moved).parent.path).create(recursive: true);
            await File(chat.path).copy(moved);
            await File(chat.path).delete();
            final path = '$home/projects/-work-worktree/$newest.jsonl';
            await writeLines(path, const []);
            await before.chats.labelSession(
              chat.agent.id,
              sessionId: newest,
              path: path,
            );
            await until(
              () async => (await before.chats.transcripts.transcriptsOf(
                chat.chatId,
              )).any((row) => row.sessionId == newest),
              what: 'the new session kept',
            );
            await before.close();
          });

          test(
            'when a server starts, hc holding its terminal still, '
            'then the thread shows your message and its answer.',
            () async {
              final world = await ThreadWorld.start(
                builder,
                directory: before.directory,
                hcTerminals: before.chats.core.terminals,
                outside: OutsideSessions(homes: {AgentKind.claude: home}),
              );
              final shown = await world.threadItems(thread.id!);

              expect(
                [for (final item in shown) item.text],
                ['Shall the notes list the fixes?', 'Yes.'],
              );
            },
          );

          test(
            'when a server starts, its terminal gone, '
            'then the thread shows your message and its answer.',
            () async {
              final world = await ThreadWorld.start(
                builder,
                directory: before.directory,
                outside: OutsideSessions(homes: {AgentKind.claude: home}),
              );
              final shown = await world.threadItems(thread.id!);

              expect(
                [for (final item in shown) item.text],
                ['Shall the notes list the fixes?', 'Yes.'],
              );
            },
          );
        },
      );

      /// Waits until [world]'s tail told that the turn under way ended
      /// (mechanics only).
      Future<void> endTold(ThreadWorld world) => until(
        () => world.told.any(
          (told) => switch (told.event) {
            TailThreadSpan(:final end) => end != null,
            _ => false,
          },
        ),
        what: 'the turn\'s end told',
      );

      /// Takes [chat]'s transcript to [moved], hc's label naming it there,
      /// and waits until its tail reads on there (mechanics only).
      Future<void> takenTo(
        ThreadWorld world,
        ThreadChat chat,
        String moved,
      ) async {
        await File(chat.path).rename(moved);
        await world.chats.labelSession(
          chat.agent.id,
          sessionId: 'thread-session',
          path: moved,
        );
        await until(
          () => world.told.any((told) => told.event is TailSwitched),
          what: 'its tail on the file it moved to',
        );
        await world.threads.written;
      }

      /// [chat]'s turns in its threads as a server started after [world]
      /// has them: in which file, whether over, whether answered.
      Future<List<({String path, bool over, bool answered})>> turnsAfter(
        ThreadWorld world,
        ThreadChat chat,
      ) async {
        await world.close();
        final again = await ThreadWorld.start(
          builder,
          directory: world.directory,
          hcTerminals: world.chats.core.terminals,
        );
        await again.threads.written;
        return [
          for (final span in again.threads.spansOf(chat.chatId))
            (path: span.path, over: span.end != null, answered: span.answered),
        ];
      }

      group(
        'Given a Claude chat\'s thread "Release notes", Claude\'s "Checking." in the turn your message started, which goes on,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late String moved;

          setUp(() async {
            world = await ThreadWorld.start(builder);
            chat = await world.claudeChat();
            await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            await appendLines(chat.path, [
              claudePrompt(
                'asked',
                '[thread t1 · Release notes] Shall the notes list the fixes?',
                asked,
              ),
              claudeReply('checking', 'Checking.', asked, tokens: 9),
            ]);
            await until(
              () => world.toldItem(chat, 'checking'),
              what: 'the answer "Checking."',
            );
            await world.threads.written;
            moved = '${(await scratchFolder()).path}/thread-session.jsonl';
          });

          test(
            'when Claude ends the turn, and its transcript is found in a worktree\'s folder after it, '
            'then the turn is kept there once, over and answered.',
            () async {
              await appendLines(chat.path, [claudeTurnEnd('end', asked)]);
              await endTold(world);
              await takenTo(world, chat, moved);
              final kept = await turnsAfter(world, chat);

              expect(kept, [(path: moved, over: true, answered: true)]);
            },
          );

          test(
            'when its transcript is found in a worktree\'s folder, and its tail tells the turn\'s end from the file it left after it, '
            'then the turn is kept there once, over and answered.',
            () async {
              world.threads.transcriptMoved(
                chat.chatId,
                from: chat.path,
                to: moved,
              );
              await world.threads.written;
              await appendLines(chat.path, [claudeTurnEnd('end', asked)]);
              await endTold(world);
              await takenTo(world, chat, moved);
              await until(
                () => world.threads
                    .spansOf(chat.chatId)
                    .any((span) => span.path == moved && span.end != null),
                what: 'the turn over in the file it moved to',
              );
              final kept = await turnsAfter(world, chat);

              expect(kept, [(path: moved, over: true, answered: true)]);
            },
          );

          test(
            'when its transcript is found in a worktree\'s folder, its tail tells the turn\'s end from the file it left after it, and that find is told again, '
            'then the turn is known there once, over and answered.',
            () async {
              world.threads.transcriptMoved(
                chat.chatId,
                from: chat.path,
                to: moved,
              );
              await world.threads.written;
              await appendLines(chat.path, [claudeTurnEnd('end', asked)]);
              await endTold(world);
              world.threads.transcriptMoved(
                chat.chatId,
                from: chat.path,
                to: moved,
              );
              await world.threads.written;

              expect(
                [
                  for (final span in world.threads.spansOf(chat.chatId))
                    (
                      path: span.path,
                      over: span.end != null,
                      answered: span.answered,
                    ),
                ],
                [(path: moved, over: true, answered: true)],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat\'s thread "Release notes", Claude\'s "Checking." in the turn your message started, and the write that counts that turn answered done, its answer yet to reach the server,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late HeldSessions threads;
          late String moved;

          setUp(() async {
            threads = HeldSessions(builder);
            world = await ThreadWorld.start(
              builder,
              threadSessions: threads.call,
            );
            addTearDown(threads.release);
            chat = await world.claudeChat();
            await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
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
                'asked',
                '[thread t1 · Release notes] Shall the notes list the fixes?',
                asked,
              ),
              claudeReply('checking', 'Checking.', asked, tokens: 9),
            ]);
            await untilDone(threads.held, 'its turn written answered');
            moved = '${(await scratchFolder()).path}/thread-session.jsonl';
          });

          test(
            'when its transcript is found in a worktree\'s folder, its tail tells the turn\'s end from the file it left, and that answer comes, '
            'then the turn is known there, and written there, once, over and answered.',
            () async {
              world.threads.transcriptMoved(
                chat.chatId,
                from: chat.path,
                to: moved,
              );
              await appendLines(chat.path, [claudeTurnEnd('end', asked)]);
              await endTold(world);
              threads.release();
              await world.threads.written;
              final known = [
                for (final span in world.threads.spansOf(chat.chatId))
                  (
                    path: span.path,
                    over: span.end != null,
                    answered: span.answered,
                  ),
              ];
              final kept = [
                for (final span in await ThreadSpan.db.find(
                  builder.build(),
                  where: (t) => t.chatId.equals(chat.chatId),
                ))
                  (
                    path: span.path,
                    over: span.end != null,
                    answered: span.answered,
                  ),
              ];

              expect(known, [(path: moved, over: true, answered: true)]);
              expect(kept, [(path: moved, over: true, answered: true)]);
            },
          );
        },
      );

      group(
        'Given a Claude chat\'s thread "Release notes", the write of the turn your message started done, its answer yet to reach the server, and Claude\'s "Checking." told in it,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;
          late HeldSessions threads;
          late String moved;

          setUp(() async {
            threads = HeldSessions(builder);
            world = await ThreadWorld.start(
              builder,
              threadSessions: threads.call,
            );
            addTearDown(threads.release);
            chat = await world.claudeChat();
            thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            threads.holdOnceWritten(
              (session) async =>
                  await ThreadSpan.db.count(
                    session,
                    where: (t) => t.chatId.equals(chat.chatId),
                  ) >
                  0,
            );
            await appendLines(chat.path, [
              claudePrompt(
                'asked',
                '[thread t1 · Release notes] Shall the notes list the fixes?',
                asked,
              ),
              claudeReply('checking', 'Checking.', asked, tokens: 9),
            ]);
            await untilDone(threads.held, 'its turn written');
            await until(
              () => world.toldItem(chat, 'checking'),
              what: 'the answer "Checking."',
            );
            moved = '${(await scratchFolder()).path}/thread-session.jsonl';
          });

          test(
            'when its transcript is found in a worktree\'s folder, and that answer comes, so that the turn is read on from its start after the move, '
            'then the turn is known there, and written there, once, answered, and the thread has one reply.',
            () async {
              world.threads.transcriptMoved(
                chat.chatId,
                from: chat.path,
                to: moved,
              );
              threads.release();
              await world.threads.written;
              final known = [
                for (final span in world.threads.spansOf(chat.chatId))
                  (path: span.path, answered: span.answered),
              ];
              final kept = [
                for (final span in await ThreadSpan.db.find(
                  builder.build(),
                  where: (t) => t.chatId.equals(chat.chatId),
                ))
                  (path: span.path, answered: span.answered),
              ];
              final row = await ChatThread.db.findById(
                builder.build(),
                thread.id!,
              );

              expect(known, [(path: moved, answered: true)]);
              expect(kept, [(path: moved, answered: true)]);
              expect(row!.replies, 1);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
