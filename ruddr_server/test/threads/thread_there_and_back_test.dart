import 'dart:io';

import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder, writeLines;
import 'support/thread_world.dart';

/// A thread of a chat back on a session it left, as when it goes back to an
/// agent it had (S674; S648): its agent's words are new by where they stand
/// among the chat's, in their stretch of its transcripts.
void main() {
  withServerpod(
    'A thread of a chat back on a session it left',
    (builder, _) {
      final writtenAt = DateTime.utc(2026, 11, 14, 9);

      /// The time [seconds] after 9:00:00.
      DateTime after(int seconds) => writtenAt.add(Duration(seconds: seconds));

      /// The session [chat]'s tail moved to last.
      String? movedTo(ThreadWorld world, ThreadChat chat) => world.told
          .where((told) => told.chatId == chat.chatId)
          .map((told) => told.event)
          .whereType<TailSwitched>()
          .lastOrNull
          ?.key;

      group(
        'Given your thread "Release notes", answered "They do." at 9:00:05 in a session the chat left with that turn open, then "Under Fixed." in its next, dated 9:00:03 by a clock that stepped back, which you read,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;

          setUp(() async {
            world = await ThreadWorld.start(builder, now: () => writtenAt);
            chat = await world.claudeChat(session: 'thread-first');
            final thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            await world.write(chat, [
              claudePrompt(
                'p1',
                '[thread t1 · Release notes] Shall the notes list the fixes?',
                after(1),
              ),
              claudeReply('r1', 'They do.', after(5), tokens: 9),
            ], read: () => world.threadOf(chat, 1).replies == 1);
            final next = (
              agent: chat.agent,
              chatId: chat.chatId,
              path: '${(await scratchFolder()).path}/thread-next.jsonl',
              token: chat.token,
            );
            await writeLines(next.path, const []);
            await world.chats.labelSession(
              chat.agent.id,
              sessionId: 'thread-next',
              path: next.path,
              source: 'clear',
              at: after(6).millisecondsSinceEpoch,
            );
            await until(
              () => movedTo(world, chat) == 'thread-next',
              what: 'its tail on the next session',
            );
            await world.write(next, [
              claudePrompt(
                'p2',
                '[thread t1 · Release notes] Under which heading?',
                after(2),
              ),
              claudeReply('r2', 'Under Fixed.', after(3), tokens: 9),
              claudeTurnEnd('e2', after(4)),
            ], read: () => world.threadOf(chat, 1).replies == 2);
            await world.threads.read(thread.id!);
          });

          test(
            'when the chat goes back to the session it left, going on from its end, '
            'then the thread is still read, with nothing new in it.',
            () async {
              await world.chats.transcripts.goesOn(
                chat.chatId,
                'thread-first',
                from: await File(chat.path).length(),
                at: after(7),
              );
              await world.chats.labelSession(
                chat.agent.id,
                sessionId: 'thread-first',
                path: chat.path,
                source: 'resume',
                at: after(8).millisecondsSinceEpoch,
              );
              await until(
                () => movedTo(world, chat) == 'thread-first',
                what: 'its tail back on the first session',
              );
              await world.threads.written;

              expect(world.threadOf(chat, 1).unread, isFalse);
            },
          );
        },
      );

      group(
        'Given your thread "Release notes", answered "They do." at 9:00:02 in a session the chat left with that turn open, then "Under Fixed." at 9:00:05 in its next, which you read,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;

          setUp(() async {
            world = await ThreadWorld.start(builder, now: () => writtenAt);
            chat = await world.claudeChat(session: 'thread-first');
            final thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            await world.write(chat, [
              claudePrompt(
                'p1',
                '[thread t1 · Release notes] Shall the notes list the fixes?',
                after(1),
              ),
              claudeReply('r1', 'They do.', after(2), tokens: 9),
            ], read: () => world.threadOf(chat, 1).replies == 1);
            final next = (
              agent: chat.agent,
              chatId: chat.chatId,
              path: '${(await scratchFolder()).path}/thread-next.jsonl',
              token: chat.token,
            );
            await writeLines(next.path, const []);
            await world.chats.labelSession(
              chat.agent.id,
              sessionId: 'thread-next',
              path: next.path,
              source: 'clear',
              at: after(3).millisecondsSinceEpoch,
            );
            await until(
              () => movedTo(world, chat) == 'thread-next',
              what: 'its tail on the next session',
            );
            await world.write(next, [
              claudePrompt(
                'p2',
                '[thread t1 · Release notes] Under which heading?',
                after(4),
              ),
              claudeReply('r2', 'Under Fixed.', after(5), tokens: 9),
              claudeTurnEnd('e2', after(6)),
            ], read: () => world.threadOf(chat, 1).replies == 2);
            await world.threads.read(thread.id!);
          });

          test(
            'when a `/resume` takes up the session it left, nothing kept of where it goes on from, '
            'then the thread is still read, with nothing new in it.',
            () async {
              await world.chats.labelSession(
                chat.agent.id,
                sessionId: 'thread-first',
                path: chat.path,
                source: 'resume',
                at: after(8).millisecondsSinceEpoch,
              );
              await until(
                () => movedTo(world, chat) == 'thread-first',
                what: 'its tail back on the first session',
              );
              await world.threads.written;

              expect(world.threadOf(chat, 1).unread, isFalse);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
