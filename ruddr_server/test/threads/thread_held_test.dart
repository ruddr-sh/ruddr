import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../chats/support/compaction_world.dart' show claudePrompt;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/thread_world.dart';

/// Your message in a thread of a paused chat waits for its agent as the
/// chat's own do (SPEC §21), shown in its thread, and goes once its agent's
/// transcript holds it, its tag and all: it is typed once (S94).
void main() {
  withServerpod(
    'A chat\'s thread\'s message held for its agent',
    (builder, _) {
      group('Given a paused Claude chat with your thread "Release notes",', () {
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
          await world.chats.pause(chat.chatId, session: 'thread-session');
          await until(
            () => world.chats.agents.rowOf(chat.chatId)?.pausedAt != null,
          );
        });

        group(
          'when you write "And the docs?" in the thread, its agent resumes for it, and Claude takes it,',
          () {
            const tagged = '[thread t1 · Release notes] And the docs?';
            late List<ChatItem> waiting;
            late List<(String, HeldState)> held;
            late int typed;

            setUpAll(() async {
              await world.threads.write(thread.id!, 'And the docs?');
              waiting = world.chats.agents.heldOf(chat.chatId);
              final back = await world.chats.readyBack(chat.chatId);
              await world.chats.labelSession(
                back.id,
                sessionId: 'thread-session',
                path: chat.path,
                source: 'resume',
              );
              await untilHeld(builder, chat.chatId, [
                (tagged, HeldState.typed),
              ]);
              await appendLines(chat.path, [
                claudePrompt('p1', tagged, DateTime.now().toUtc()),
              ]);
              await untilHeld(builder, chat.chatId, []);
              held = await heldOnDisk(builder, chat.chatId);
              typed = world.typed().where((text) => text == tagged).length;
            });

            test('then, while it waited, it showed in its thread.', () {
              expect(
                [
                  for (final item in waiting)
                    (item.text, item.threadId, item.held),
                ],
                [('And the docs?', thread.id, true)],
              );
            });

            test(
              'then it went once its transcript held it, typed once.',
              () {
                expect(held, isEmpty);
                expect(typed, 1);
              },
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
