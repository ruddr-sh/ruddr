import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart' show Teammate;
import 'support/box_world.dart';

/// Of two devices' words in one box, those typed last win, by when they were
/// typed, and clearing it is typing (A589; chat.md, *Your draft follows you*):
/// a device that held its words while it couldn't reach the server says how
/// long ago you typed them, and over which draft, and one typed or cleared
/// after them stays.
void main() {
  withServerpod(
    'Words a device held',
    (builder, endpoints) {
      DateTime at(int minute) => DateTime.utc(2026, 12, 26, 14, minute);

      /// What [draft] holds: its text, when it was typed, its number.
      (String, DateTime, int) whole(ChatDraft draft) =>
          (draft.text, draft.at, draft.version);

      group(
        'Given a chat with the draft "Check both widths.", numbered 1, written at 14:00, and cleared on the phone at 14:20,',
        () {
          var clock = at(0);
          late TestSessionBuilder you;
          late Teammate chat;

          setUp(() async {
            clock = at(0);
            final boxes = await BoxWorld.start(builder, now: () => clock);
            you = asOwner(builder);
            chat = await boxes.world.coordinatorOf('typed-last');
            await endpoints.chat.setDraft(
              you,
              chat.chatId,
              'Check both widths.',
            );
            clock = at(20);
            await endpoints.chat.setDraft(you, chat.chatId, '');
            clock = at(30);
          });

          test(
            'when the desktop writes, at 14:30, "And the footer." typed 20 minutes ago over number 1, '
            'then it is answered with the empty draft of 14:20, numbered 2.',
            () async {
              final answer = await endpoints.chat.setDraft(
                you,
                chat.chatId,
                'And the footer.',
                typedAgo: const Duration(minutes: 20),
                typedOver: 1,
              );

              expect(whole(answer), ('', at(20), 2));
            },
          );

          test(
            'when the desktop writes, at 14:30, "And the footer." typed 5 minutes ago over number 1, '
            'then it is the draft, typed at 14:25, numbered 3.',
            () async {
              final answer = await endpoints.chat.setDraft(
                you,
                chat.chatId,
                'And the footer.',
                typedAgo: const Duration(minutes: 5),
                typedOver: 1,
              );

              expect(whole(answer), ('And the footer.', at(25), 3));
            },
          );

          test(
            'when the desktop writes, at 14:30, "And the footer." typed 20 minutes ago over number 2, which it took, '
            'then it is the draft, numbered 3.',
            () async {
              final answer = await endpoints.chat.setDraft(
                you,
                chat.chatId,
                'And the footer.',
                typedAgo: const Duration(minutes: 20),
                typedOver: 2,
              );

              expect(
                (answer.text, answer.version),
                ('And the footer.', 3),
              );
            },
          );

          test(
            'when an app that says nothing of when it was typed writes "And the footer.", '
            'then it is the draft, typed at 14:30, numbered 3.',
            () async {
              final answer = await endpoints.chat.setDraft(
                you,
                chat.chatId,
                'And the footer.',
              );

              expect(whole(answer), ('And the footer.', at(30), 3));
            },
          );
        },
      );

      test(
        'Given a chat with no draft, "Both widths." typed on the desktop at 14:10 and "The footer." on the phone at 14:15, each with no connection, '
        'when the phone\'s comes at 14:20 and the desktop\'s at 14:30, '
        'then the draft is "The footer.", typed at 14:15.',
        () async {
          var clock = at(0);
          final boxes = await BoxWorld.start(builder, now: () => clock);
          final you = asOwner(builder);
          final chat = await boxes.world.coordinatorOf('both-held');

          clock = at(20);
          await endpoints.chat.setDraft(
            you,
            chat.chatId,
            'The footer.',
            typedAgo: const Duration(minutes: 5),
          );
          clock = at(30);
          await endpoints.chat.setDraft(
            you,
            chat.chatId,
            'Both widths.',
            typedAgo: const Duration(minutes: 20),
          );

          final stands = boxes.world.chats.agents.draftOf(chat.chatId)!;
          expect(whole(stands), ('The footer.', at(15), 1));
        },
      );

      test(
        'Given a chat that staged "The tests first." at 14:00, its draft empty, "Both widths." typed on the desktop at 14:10 with no connection, and the staged message discarded on the phone at 14:20, '
        'when the desktop\'s words come at 14:30, '
        'then they are the draft, as nothing was typed after them.',
        () async {
          var clock = at(0);
          final boxes = await BoxWorld.start(builder, now: () => clock);
          final you = asOwner(builder);
          final chat = await boxes.world.coordinatorOf('discarded');
          final staged = await endpoints.chat.stage(
            you,
            chat.chatId,
            'The tests first.',
          );
          clock = at(20);
          await endpoints.chat.discardStaged(
            you,
            chat.chatId,
            staged.staged!.single.id,
          );

          clock = at(30);
          final answer = await endpoints.chat.setDraft(
            you,
            chat.chatId,
            'Both widths.',
            typedAgo: const Duration(minutes: 20),
            typedOver: staged.version,
          );

          expect((answer.text, answer.at), ('Both widths.', at(10)));
        },
      );

      group(
        'Given a chat with the draft "Why May?", numbered 1, written on the desktop at 14:00 and sent from it at 14:10 with no connection, and "It moves to June." typed there on the phone at 14:05 with none,',
        () {
          var clock = at(0);
          late TestSessionBuilder you;
          late Teammate chat;

          setUp(() async {
            clock = at(0);
            final boxes = await BoxWorld.start(builder, now: () => clock);
            you = asOwner(builder);
            chat = await boxes.world.coordinatorOf('went-late');
            await endpoints.chat.setDraft(you, chat.chatId, 'Why May?');
          });

          Future<ChatDraft> phoneWritesAt(int minute) {
            clock = at(minute);
            return endpoints.chat.setDraft(
              you,
              chat.chatId,
              'It moves to June.',
              typedAgo: clock.difference(at(5)),
              typedOver: 1,
            );
          }

          /// The desktop's message went, and it took number 1 with it.
          Future<ChatDraft> messageGoesAt(int minute) {
            clock = at(minute);
            return endpoints.chat.setDraft(
              you,
              chat.chatId,
              '',
              typedOver: 1,
            );
          }

          test(
            'when the phone\'s words come at 14:20, and the message goes at 14:30, '
            'then the phone\'s words stay the draft (the coordinator on A622, round 2).',
            () async {
              await phoneWritesAt(20);
              final answer = await messageGoesAt(30);

              expect(whole(answer), ('It moves to June.', at(5), 2));
            },
          );

          test(
            'when the message goes at 14:20, and the phone\'s words come at 14:30, '
            'then the message takes "Why May?" out, and the phone\'s words are the draft (the coordinator on A622, round 2).',
            () async {
              final emptied = await messageGoesAt(20);
              final answer = await phoneWritesAt(30);

              expect(
                (whole(emptied), whole(answer)),
                (('', at(0), 2), ('It moves to June.', at(5), 3)),
              );
            },
          );
        },
      );

      group(
        'Given "Prefer B" in decision 42\'s note, written at 14:00 and cleared on the phone at 14:20, and "Prefer B, wider" typed there on the desktop at 14:10 with no connection,',
        () {
          var clock = at(0);
          late BoxWorld boxes;
          late ChatDraft first;

          setUp(() async {
            clock = at(0);
            boxes = await BoxWorld.start(builder, now: () => clock);
            final you = asOwner(builder);
            first = await endpoints.drafts.set(
              you,
              decisionBox(42),
              'Prefer B',
            );
            clock = at(20);
            await endpoints.drafts.set(you, decisionBox(42), '');
            clock = at(30);
          });

          Future<ChatDraft> desktopWrites() => endpoints.drafts.set(
            asOwner(builder),
            decisionBox(42),
            'Prefer B, wider',
            typedAgo: const Duration(minutes: 20),
            typedOver: first.version,
          );

          test(
            'when the desktop writes them at 14:30, '
            'then the note stays empty.',
            () async {
              final answer = await desktopWrites();

              expect(
                (answer.text, await wordsIn(boxes.drafts, decisionBox(42))),
                ('', null),
              );
            },
          );

          test(
            'when the server restarts and the desktop writes them at 14:30, '
            'then the note stays empty.',
            () async {
              await boxes.restart();

              final answer = await desktopWrites();

              expect(
                (answer.text, await wordsIn(boxes.drafts, decisionBox(42))),
                ('', null),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
