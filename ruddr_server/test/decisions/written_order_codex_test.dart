import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/decision_world.dart';
import 'support/written_chat.dart';

/// What you wrote a Codex agent goes in in the order you wrote it, as
/// written_order_test's Claude (S967; SPEC §22).
void main() {
  withServerpod('What you wrote a Codex agent', (sessions, _) {
    late DecisionWorld world;

    setUp(() async {
      world = await DecisionWorld.start(sessions, typesNotes: true);
    });

    group(
      'Given a Codex chat with shell/p1 open, its agent waiting on your answer to a card,',
      () {
        late WrittenChat chat;

        setUp(() async {
          chat = await WrittenChat.atRest(sessions, world, AgentKind.codex);
          await chat.asksYou();
        });

        test(
          'when you note "Too small" and send "Go on.", and you answer the card, '
          'then the note goes in first, and then the message, each once.',
          () async {
            await chat.notes('Too small');
            await chat.sends('Go on.');
            chat.rests();
            final went = await chat.wentIn(2);

            expect(went, ['Too small', 'Go on.']);
          },
        );

        test(
          'when you send "Go on." and note "Too small", and you answer the card, '
          'then the message goes in first, and then the note, each once.',
          () async {
            await chat.sends('Go on.');
            await chat.notes('Too small');
            chat.rests();
            final went = await chat.wentIn(2);

            expect(went, ['Go on.', 'Too small']);
          },
        );

        test(
          'when you note "Too small", then "And darker", and send "Go on.", and you answer the card, '
          'then both notes go in first, and then the message, each once.',
          () async {
            await chat.notes('Too small');
            await chat.notes('And darker');
            await chat.sends('Go on.');
            chat.rests();
            final went = await chat.wentIn(3);

            expect(went, ['Too small', 'And darker', 'Go on.']);
          },
        );

        test(
          'when you note "Too small" and send "Go on.", the server restarts, and you answer the card, '
          'then the note goes in first, and then the message, each once.',
          () async {
            await chat.notes('Too small');
            await chat.sends('Go on.');
            await chat.serverRestarts();
            chat.rests();
            final went = await chat.wentIn(2);

            expect(went, ['Too small', 'Go on.']);
          },
        );
      },
    );

    group(
      'Given a Codex chat with shell/p1 open, its agent paused,',
      () {
        late WrittenChat chat;

        setUp(() async {
          chat = await WrittenChat.atRest(sessions, world, AgentKind.codex);
          await chat.paused();
        });

        test(
          'when you note "Too small" and send "Go on.", and its agent comes back ready, '
          'then the note goes in first, and then the message, each once.',
          () async {
            await chat.notes('Too small');
            await chat.sends('Go on.');
            await chat.comesBack();
            final went = await chat.wentIn(2);

            expect(went, ['Too small', 'Go on.']);
          },
        );

        test(
          'when you send "Go on." and note "Too small", and its agent comes back ready, '
          'then the message goes in first, and then the note, each once.',
          () async {
            await chat.sends('Go on.');
            await chat.notes('Too small');
            await chat.comesBack();
            final went = await chat.wentIn(2);

            expect(went, ['Go on.', 'Too small']);
          },
        );

        test(
          'when you note "Too small", then "And darker", and send "Go on.", and its agent comes back ready, '
          'then both notes go in first, and then the message, each once.',
          () async {
            await chat.notes('Too small');
            await chat.notes('And darker');
            await chat.sends('Go on.');
            await chat.comesBack();
            final went = await chat.wentIn(3);

            expect(went, ['Too small', 'And darker', 'Go on.']);
          },
        );

        test(
          'when you note "Too small" and send "Go on.", the server restarts, and its agent comes back ready, '
          'then the note goes in first, and then the message, each once.',
          () async {
            await chat.notes('Too small');
            await chat.sends('Go on.');
            await chat.startsBack();
            await chat.serverRestarts();
            chat.rests();
            final went = await chat.wentIn(2);

            expect(went, ['Too small', 'Go on.']);
          },
        );
      },
    );

    group(
      'Given a new Codex chat with shell/p1 open, its agent yet to give its first word,',
      () {
        late WrittenChat chat;

        setUp(() async {
          chat = await WrittenChat.starting(sessions, world, AgentKind.codex);
        });

        test(
          'when you note "Too small" and send "Go on.", and it comes to rest, '
          'then the note goes in first, and then the message, each once.',
          () async {
            await chat.notes('Too small');
            await chat.sends('Go on.');
            chat.rests();
            final went = await chat.wentIn(2);

            expect(went, ['Too small', 'Go on.']);
          },
        );

        test(
          'when you send "Go on." and note "Too small", and it comes to rest, '
          'then the message goes in first, and then the note, each once.',
          () async {
            await chat.sends('Go on.');
            await chat.notes('Too small');
            chat.rests();
            final went = await chat.wentIn(2);

            expect(went, ['Go on.', 'Too small']);
          },
        );

        test(
          'when you note "Too small", then "And darker", and send "Go on.", and it comes to rest, '
          'then both notes go in first, and then the message, each once.',
          () async {
            await chat.notes('Too small');
            await chat.notes('And darker');
            await chat.sends('Go on.');
            chat.rests();
            final went = await chat.wentIn(3);

            expect(went, ['Too small', 'And darker', 'Go on.']);
          },
        );

        test(
          'when you note "Too small" and send "Go on.", the server restarts, and it comes to rest, '
          'then the note goes in first, and then the message, each once.',
          () async {
            await chat.notes('Too small');
            await chat.sends('Go on.');
            await chat.serverRestarts();
            chat.rests();
            final went = await chat.wentIn(2);

            expect(went, ['Too small', 'Go on.']);
          },
        );
      },
    );

    group(
      'Given a Codex chat with shell/p1 open, its agent at rest, hc refusing what it\'s asked to type,',
      () {
        late WrittenChat chat;

        setUp(() async {
          chat = await WrittenChat.atRest(sessions, world, AgentKind.codex);
          chat.refused();
        });

        test(
          'when you note "Too small" and send "Go on.", and hc takes what it\'s asked to type again, '
          'then the note goes in first, and then the message, each once.',
          () async {
            await chat.notesRefused('Too small');
            await chat.sends('Go on.');
            chat.takesAgain();
            final went = await chat.wentIn(2);

            expect(went, ['Too small', 'Go on.']);
          },
        );

        test(
          'when you send "Go on." and note "Too small", and hc takes what it\'s asked to type again, '
          'then the message goes in first, and then the note, each once.',
          () async {
            await chat.sends('Go on.');
            await chat.notes('Too small');
            chat.takesAgain();
            final went = await chat.wentIn(2);

            expect(went, ['Go on.', 'Too small']);
          },
        );

        test(
          'when you note "Too small", then "And darker", and send "Go on.", and hc takes what it\'s asked to type again, '
          'then both notes go in first, and then the message, each once.',
          () async {
            await chat.notesRefused('Too small');
            await chat.notes('And darker');
            await chat.sends('Go on.');
            chat.takesAgain();
            final went = await chat.wentIn(3);

            expect(went, ['Too small', 'And darker', 'Go on.']);
          },
        );

        test(
          'when you note "Too small" and send "Go on.", the server restarts, and hc takes what it\'s asked to type again, '
          'then the note goes in first, and then the message, each once.',
          () async {
            await chat.notesRefused('Too small');
            await chat.sends('Go on.');
            await chat.serverRestarts();
            chat.takesAgain();
            final went = await chat.wentIn(2);

            expect(went, ['Too small', 'Go on.']);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
