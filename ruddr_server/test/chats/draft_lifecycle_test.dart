import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

void main() {
  withServerpod(
    'A saved draft across chat changes',
    (builder, _) {
      group(
        'Given a chat whose replacement draft is waiting to be written,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late Future<ChatDraft> writing;
          final entered = Completer<void>();
          final released = Completer<void>();
          var holdNextWrite = false;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              agentSessions: <T>(Future<T> Function(Session) action) async {
                if (holdNextWrite && T == Chat) {
                  holdNextWrite = false;
                  entered.complete();
                  await released.future;
                }
                return action(builder.build());
              },
            );
            (agent, _) = await idleChat(world, 'draft-renamed');
            await world.agents.setDraft(agent.chatId, 'Check the parser');
            holdNextWrite = true;
            writing = world.agents.setDraft(agent.chatId, 'Check the lexer');
            addTearDown(() async {
              if (!released.isCompleted) released.complete();
              await writing;
            });
            await untilDone(entered.future, 'the draft\'s write begun');
          });

          group('when you rename the chat and the draft finishes saving,', () {
            late Chat stored;
            late Chat kept;
            late ChatDraft carried;

            setUpAll(() async {
              await world.agents.rename(agent.chatId, 'Parser work');
              released.complete();
              await writing;
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
              kept = world.agents.chat(agent.chatId)!.copyWith();
              carried = (await untilDone(
                world.streams.watch(agent.chatId).first,
                'the chat\'s first event',
              )).draft!;
            });

            test(
              'then both the stored and live chat keep the name and new draft.',
              () {
                expect(
                  (stored.name, stored.draft, stored.draftVersion),
                  ('Parser work', 'Check the lexer', 2),
                );
                expect(
                  (kept.name, kept.draft, kept.draftVersion),
                  ('Parser work', 'Check the lexer', 2),
                );
              },
            );

            test('then a fresh watch carries the new draft numbered 2.', () {
              expect((carried.text, carried.version), ('Check the lexer', 2));
            });
          });
        },
      );

      group(
        'Given a chat whose watcher received the numbered clear after you sent its draft,',
        () {
          late PauseWorld before;
          late AgentView agent;
          late ChatDraft cleared;
          var clock = DateTime.utc(2026, 11, 9, 16);

          setUpAll(() async {
            before = await PauseWorld.start(builder, now: () => clock);
            (agent, _) = await idleChat(before, 'draft-cleared-restart');
            await before.agents.setDraft(agent.chatId, 'Check the parser');
            final events = <ChatEvent>[];
            final subscription = before.streams
                .watch(agent.chatId)
                .listen(events.add);
            addTearDown(subscription.cancel);
            await until(() => events.isNotEmpty);
            clock = DateTime.utc(2026, 11, 9, 16, 1);
            await before.agents.sendToChat(agent.chatId, 'Check the parser');
            await until(() => events.any((e) => e.kind == ChatEventKind.draft));
            cleared = events
                .singleWhere((e) => e.kind == ChatEventKind.draft)
                .draft!;
            await subscription.cancel();
          });

          group('when the server restarts and you write your next draft,', () {
            late ChatDraft carried;
            late ChatDraft answer;
            late Chat stored;

            setUpAll(() async {
              await before.close();
              clock = DateTime.utc(2026, 11, 9, 16, 2);
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                now: () => clock,
              );
              carried = (await untilDone(
                after.streams.watch(agent.chatId).first,
                'the chat\'s first event after the restart',
              )).draft!;
              answer = await after.agents.setDraft(agent.chatId, '  Next: λ\n');
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test(
              'then resync carries the same empty draft, time and number as the clear.',
              () {
                expect(
                  (cleared.text, cleared.at, cleared.version),
                  (
                    '',
                    DateTime.utc(2026, 11, 9, 16, 1),
                    2,
                  ),
                );
                expect(
                  (carried.text, carried.at, carried.version),
                  (cleared.text, cleared.at, cleared.version),
                );
              },
            );

            test(
              'then the new draft keeps its exact text and advances to number 3.',
              () {
                expect(
                  (answer.text, answer.at, answer.version),
                  (
                    '  Next: λ\n',
                    DateTime.utc(2026, 11, 9, 16, 2),
                    3,
                  ),
                );
                expect(
                  (stored.draft, stored.draftAt, stored.draftVersion),
                  (answer.text, answer.at, answer.version),
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
