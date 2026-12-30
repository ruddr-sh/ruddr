import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/box_world.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// Of two writes one device makes of a box, the one it made later stands,
/// whichever reaches the server last (S832; chat.md, *Your draft follows you*):
/// a network that goes silent can hold one until Ruddr opened again. Between
/// two devices, when each was typed goes on telling (A589).
void main() {
  withServerpod(
    'A write that comes late',
    (builder, endpoints) {
      DateTime at(int minute) => DateTime.utc(2026, 12, 28, 14, minute);

      /// The phone's write numbered [count] by its own count.
      DraftWrite phones(int count) => DraftWrite(device: 'phone', count: count);

      /// A server by [now]'s clock, which the app's calls reach.
      Future<PauseWorld> served(DateTime Function() now) async {
        final world = await PauseWorld.start(builder, now: now);
        RuddrServices.agents = world.agents;
        addTearDown(() => RuddrServices.agents = null);
        return world;
      }

      group(
        'Given a chat, "Look at" typed in its box on the phone at 14:00 and held by a network that went silent, and "Look at the belt." typed on at 14:01,',
        () {
          var clock = at(0);
          late TestSessionBuilder you;
          late PauseWorld world;
          late AgentView chat;

          setUp(() async {
            clock = at(0);
            world = await served(() => clock);
            you = asOwner(builder);
            (chat, _) = await idleChat(world, 'late');
            clock = at(10);
          });

          /// The first, which says it's typed now, as it was when it went.
          Future<ChatDraft> firstComes() => endpoints.chat.setDraft(
            you,
            chat.chatId,
            'Look at',
            write: phones(1),
          );

          Future<ChatDraft> secondComes() => endpoints.chat.setDraft(
            you,
            chat.chatId,
            'Look at the belt.',
            typedAgo: clock.difference(at(1)),
            write: phones(2),
          );

          ChatDraft stands() => world.agents.draftOf(chat.chatId)!;

          test(
            'when the first comes at 14:10, just before the second, '
            'then the box holds "Look at the belt.", typed at 14:01.',
            () async {
              await firstComes();
              await secondComes();

              expect(
                (stands().text, stands().at),
                ('Look at the belt.', at(1)),
              );
            },
          );

          test(
            'when the second comes at 14:10, just before the first, '
            'then the first is answered with "Look at the belt.", which stays, numbered 1.',
            () async {
              await secondComes();
              final answer = await firstComes();

              expect(
                (answer.text, stands().text, stands().version),
                ('Look at the belt.', 'Look at the belt.', 1),
              );
            },
          );

          test(
            'when the second comes, the phone sends it as a message, and the first comes, '
            'then the message empties the box, which stays empty.',
            () async {
              await secondComes();
              final saved = stands().text;
              await world.agents.sendToChat(chat.chatId, 'Look at the belt.');
              await until(
                () => stands().text.isEmpty,
                what: 'the box emptied by its message',
              );
              await firstComes();

              expect(
                (saved: saved, late: stands().text),
                (saved: 'Look at the belt.', late: ''),
              );
            },
          );

          test(
            'when the first comes, and the phone says its message took what stood before that, '
            'then the box is empty.',
            () async {
              await firstComes();
              await endpoints.chat.setDraft(
                you,
                chat.chatId,
                '',
                typedOver: 0,
                write: phones(3),
              );

              expect(stands().text, '');
            },
          );

          test(
            'when the desktop writes "The pulley first." at 14:05, and the phone\'s second comes at 14:10, just before its first, '
            'then the box holds "The pulley first.".',
            () async {
              clock = at(5);
              await endpoints.chat.setDraft(
                you,
                chat.chatId,
                'The pulley first.',
                write: DraftWrite(device: 'desktop', count: 1),
              );
              clock = at(10);
              await secondComes();
              await firstComes();

              expect(stands().text, 'The pulley first.');
            },
          );

          test(
            'when the second comes, and a tablet whose Ruddr counts none of its writes brings "The pulley first." typed at 14:05, '
            'then the box holds "The pulley first.".',
            () async {
              await secondComes();
              await endpoints.chat.setDraft(
                you,
                chat.chatId,
                'The pulley first.',
                typedAgo: clock.difference(at(5)),
              );

              expect(stands().text, 'The pulley first.');
            },
          );
        },
      );

      group(
        'Given "Look at the belt." written at 14:05 in a chat\'s box by a phone whose Ruddr counted none of its writes, and that Ruddr updated,',
        () {
          var clock = at(5);
          late PauseWorld world;
          late AgentView chat;
          late ChatDraft before;

          setUp(() async {
            clock = at(5);
            world = await served(() => clock);
            (chat, _) = await idleChat(world, 'updated');
            before = await endpoints.chat.setDraft(
              asOwner(builder),
              chat.chatId,
              'Look at the belt.',
            );
            clock = at(10);
          });

          test(
            'when it brings "Look at the pulley." typed at 14:07 over them, its first counted, '
            'then the box holds "Look at the pulley.".',
            () async {
              await endpoints.chat.setDraft(
                asOwner(builder),
                chat.chatId,
                'Look at the pulley.',
                typedAgo: clock.difference(at(7)),
                typedOver: before.version,
                write: phones(1),
              );

              expect(
                world.agents.draftOf(chat.chatId)!.text,
                'Look at the pulley.',
              );
            },
          );
        },
      );

      test(
        'Given "Look at", typed in a chat\'s box on the phone at 14:00, come late at 14:10, and the server started again, '
        'when "Look at the belt.", typed there at 14:01, comes, '
        'then the box holds "Look at the belt.".',
        () async {
          var clock = at(0);
          final before = await PauseWorld.start(builder, now: () => clock);
          final (agent, _) = await idleChat(before, 'late-restart');
          clock = at(10);
          await before.agents.setDraft(
            agent.chatId,
            'Look at',
            typed: (ago: null, over: null, write: phones(1)),
          );
          await before.close();
          final after = await PauseWorld.start(
            builder,
            now: () => clock,
            core: before.core,
            terminals: before.terminals,
          );

          clock = at(11);
          final answer = await after.agents.setDraft(
            agent.chatId,
            'Look at the belt.',
            typed: (
              ago: const Duration(minutes: 10),
              over: null,
              write: phones(2),
            ),
          );

          expect(answer.text, 'Look at the belt.');
        },
      );

      group(
        'Given "Prefer" typed in decision 42\'s note on the phone at 14:00 and held by a network that went silent, and "Prefer B" typed on at 14:01,',
        () {
          var clock = at(0);
          late BoxWorld boxes;

          setUp(() async {
            clock = at(0);
            await clearBoxes(builder);
            boxes = await BoxWorld.start(builder, now: () => clock);
            clock = at(10);
          });

          Future<ChatDraft> firstComes() => endpoints.drafts.set(
            asOwner(builder),
            decisionBox(42),
            'Prefer',
            write: phones(1),
          );

          Future<ChatDraft> secondComes() => endpoints.drafts.set(
            asOwner(builder),
            decisionBox(42),
            'Prefer B',
            typedAgo: clock.difference(at(1)),
            write: phones(2),
          );

          test(
            'when the first comes at 14:10, the server restarts, and the second comes, '
            'then the note holds "Prefer B".',
            () async {
              await firstComes();
              await boxes.restart();
              await secondComes();

              expect(await wordsIn(boxes.drafts, decisionBox(42)), 'Prefer B');
            },
          );

          test(
            'when the second comes at 14:10, just before the first, '
            'then the note holds "Prefer B".',
            () async {
              await secondComes();
              await firstComes();

              expect(await wordsIn(boxes.drafts, decisionBox(42)), 'Prefer B');
            },
          );

          test(
            'when the phone writes "Which gauge?" in another decision\'s note as its third, and the first comes, '
            'then decision 42\'s note holds "Prefer", its own last.',
            () async {
              await endpoints.drafts.set(
                asOwner(builder),
                decisionBox(43),
                'Which gauge?',
                write: phones(3),
              );
              await firstComes();

              expect(await wordsIn(boxes.drafts, decisionBox(42)), 'Prefer');
            },
          );
        },
      );

      test(
        'Given "Sort" typed in a new chat\'s box on the phone and held by a network that went silent, "Sort the crates." saved there after it, and that chat started with those words, '
        'when "Sort" comes, '
        'then the chat\'s box stays empty.',
        () async {
          final boxes = await BoxWorld.start(builder);
          final you = asOwner(builder);
          await endpoints.drafts.set(
            you,
            newChatBox('late-new-chat'),
            'Sort the crates.',
            write: phones(2),
          );
          final agent = await endpoints.agents.launch(
            you,
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: (await scratchFolder()).path,
              task: 'Sort the crates.',
            ),
            sendId: 'late-new-chat',
          );

          await endpoints.drafts.set(
            you,
            newChatBox('late-new-chat'),
            'Sort',
            write: phones(1),
          );

          expect(
            boxes.world.chats.agents.draftOf(agent.chatId)!.text,
            '',
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
