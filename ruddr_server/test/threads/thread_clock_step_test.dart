import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/thread_world.dart';

/// A thread's agent's words are new to you, and its last, by where their
/// line stands, on a computer whose clock steps back (S674).
void main() {
  withServerpod(
    'A thread on a clock that steps back',
    (builder, _) {
      final writtenAt = DateTime.utc(2026, 11, 14, 9);

      /// The time [ms] milliseconds after your message went in.
      DateTime after(int ms) => writtenAt.add(Duration(milliseconds: ms));

      group(
        'Given your thread "Release notes" started at 9:00:00 with "Shall the notes list the fixes?",',
        () {
          late ThreadWorld world;
          late ThreadChat chat;

          setUp(() async {
            world = await ThreadWorld.start(builder, now: () => writtenAt);
            chat = await world.claudeChat();
            await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
          });

          test(
            'when its agent takes it and answers, both dated 2.4 s before, '
            'then the thread waits on you, its agent\'s word the last.',
            () async {
              await world.write(chat, [
                claudePrompt(
                  'p1',
                  '[thread t1 · Release notes] Shall the notes list the fixes?',
                  after(-2400),
                ),
                claudeReply('r1', 'They do.', after(-2300), tokens: 9),
                claudeTurnEnd('e1', after(-2200)),
              ], read: () => world.threadOf(chat, 1).replies == 1);

              final thread = world.threadOf(chat, 1);

              expect((thread.lastByAgent, thread.waitsOnYou), (true, true));
            },
          );
        },
      );

      group(
        'Given your thread "Release notes", whose agent\'s "They do." of 9:00:05 you read,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;

          setUp(() async {
            world = await ThreadWorld.start(builder, now: () => writtenAt);
            chat = await world.claudeChat();
            final thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            await world.write(chat, [
              claudePrompt(
                'p1',
                '[thread t1 · Release notes] Shall the notes list the fixes?',
                after(1000),
              ),
              claudeReply('r1', 'They do.', after(5000), tokens: 9),
            ], read: () => world.threadOf(chat, 1).replies == 1);
            await world.threads.read(thread.id!);
          });

          test(
            'when its agent goes on with "Under Fixed.", dated 9:00:03, '
            'then the thread is unread.',
            () async {
              await world.write(chat, [
                claudeReply('r2', 'Under Fixed.', after(3000), tokens: 9),
              ], read: () => world.toldItem(chat, 'r2'));

              expect(world.threadOf(chat, 1).unread, isTrue);
            },
          );
        },
      );

      group(
        'Given your thread "Release notes", resolved by you at 9:00:00 after its agent\'s answer,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;

          setUp(() async {
            world = await ThreadWorld.start(builder, now: () => writtenAt);
            chat = await world.claudeChat();
            final thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            await world.write(chat, [
              claudePrompt(
                'p1',
                '[thread t1 · Release notes] Shall the notes list the fixes?',
                after(-3000),
              ),
              claudeReply('r1', 'They do.', after(-2900), tokens: 9),
            ], read: () => world.threadOf(chat, 1).replies == 1);
            await world.threads.resolve(thread.id!);
          });

          test(
            'when its agent goes on with "Under Fixed.", dated 2.4 s before you resolved it, '
            'then the thread is open again.',
            () async {
              await world.write(chat, [
                claudeReply('r2', 'Under Fixed.', after(-2400), tokens: 9),
              ], read: () => world.toldItem(chat, 'r2'));

              expect(world.threadOf(chat, 1).resolvedAt, isNull);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
