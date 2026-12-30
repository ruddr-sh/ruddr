import 'package:ruddr_client/review_notes.dart' show reviewItselfPath;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';
import 'support/written_chat.dart';

/// What you wrote an agent goes in in the order you wrote it, your messages and
/// your notes in one line, whatever the agent was doing meanwhile (S967; SPEC
/// §22): while it waits on your answer, while it's paused, before its first word,
/// or as hc refuses what's typed into it. Each goes in once. Notes that waited for
/// a Send stand where you sent them (S81), a review's on itself first in its own
/// Send alone (S206), and what another agent sent goes in
/// after all of yours, once it waited for your answer (S916). Codex's are
/// written_order_codex_test's, Grok's written_order_grok_test's, and what a full
/// disk holds up written_order_full_disk_test's.
void main() {
  withServerpod('What you wrote a Claude agent', (sessions, _) {
    late DecisionWorld world;

    setUp(() async {
      world = await DecisionWorld.start(sessions, typesNotes: true);
    });

    group(
      'Given a Claude chat with shell/p1 open, its agent waiting on your answer to a card,',
      () {
        late WrittenChat chat;

        setUp(() async {
          chat = await WrittenChat.atRest(sessions, world, AgentKind.claude);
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
      'Given a Claude chat with shell/p1 open, its agent paused,',
      () {
        late WrittenChat chat;

        setUp(() async {
          chat = await WrittenChat.atRest(sessions, world, AgentKind.claude);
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
      'Given a new Claude chat with shell/p1 open, its agent yet to give its first word,',
      () {
        late WrittenChat chat;

        setUp(() async {
          chat = await WrittenChat.starting(sessions, world, AgentKind.claude);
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
      'Given a Claude chat with shell/p1 open, its agent at rest, hc refusing what it\'s asked to type,',
      () {
        late WrittenChat chat;

        setUp(() async {
          chat = await WrittenChat.atRest(sessions, world, AgentKind.claude);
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

    group(
      'Given a Claude chat of project app with shell/p1 open, its agent waiting on your answer to a card,',
      () {
        late Teammate agent;
        late WrittenChat chat;

        setUp(() async {
          agent = await world.coordinatorOf('app');
          chat = await WrittenChat.on(sessions, world, agent);
          await chat.asksYou();
        });

        test(
          'when you note "Too small", send "Go on." and note "And darker", and you answer the card, with which it works on, '
          'then they go in as you wrote them, each once.',
          () async {
            await chat.notes('Too small');
            await chat.sends('Go on.');
            await chat.notes('And darker');
            chat.worksOn();
            final went = await chat.wentIn(3);

            expect(went, ['Too small', 'Go on.', 'And darker']);
          },
        );

        test(
          'when another agent sends "Build passed.", you note "Too small", and you answer the card, '
          'then the note goes in first, and then what that agent sent, each once.',
          () async {
            final other = await world.coordinatorBeside(agent);
            await world.chats.agents.sendToChat(
              agent.chatId,
              'Build passed.',
              caller: other.agent.id,
            );
            await chat.notes('Too small');
            chat.rests();
            final went = await chat.wentIn(2);

            expect(went, ['Too small', 'Build passed.']);
          },
        );
      },
    );

    group(
      'Given a Claude chat with shell/p1 and a page open, that page\'s notes going together, its agent waiting on your answer to a card,',
      () {
        late WrittenChat chat;
        late int page;

        /// Your note [words] on the page's rules, which waits for its Send.
        Future<void> drafts(String words) => world.pages.note(
          page,
          version: 1,
          path: '#rules',
          element: 'Rules',
          text: words,
        );

        setUp(() async {
          final repository = await gitRepository(name: 'app');
          final agent = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'design/index.html',
            '<section id="d" data-states="card"><p>Drawn</p></section>',
          );
          await world.pages.open(
            agent.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          page = (await world.pageRowsOf(agent)).single.id!;
          await world.pages.setNotes(page, PageNotes.together);
          chat = await WrittenChat.on(sessions, world, agent);
          await chat.asksYou();
        });

        test(
          'when you note "Fewer?" on the page, send "Go on.", then send the page\'s notes, and you answer the card, '
          'then the message goes in first, and then the note, each once.',
          () async {
            await drafts('Fewer?');
            await chat.sends('Go on.');
            await world.pages.sendNotes(page);
            chat.rests();
            final went = await chat.wentIn(2);

            expect(went, ['Go on.', 'Fewer?']);
          },
        );

        test(
          'when you note "Fewer?", then "Bigger?" on the page, note "Too small" on shell/p1, send the page\'s notes, then send "Go on.", and you answer the card, '
          'then "Too small" goes in first, then the page\'s two in the order you wrote them, and then the message, each once.',
          () async {
            await drafts('Fewer?');
            await drafts('Bigger?');
            await chat.notes('Too small');
            await world.pages.sendNotes(page);
            await chat.sends('Go on.');
            chat.rests();
            final went = await chat.wentIn(4);

            expect(went, ['Too small', 'Fewer?', 'Bigger?', 'Go on.']);
          },
        );
      },
    );

    group(
      'Given a Claude chat with shell/p1 and the review of the branch "picker" open, which adds lib/picker.dart\'s five lines, that review\'s notes going together, its agent waiting on your answer to a card,',
      () {
        late WrittenChat chat;
        late int review;

        /// Your note [words] on the review at [path], which waits for its Send.
        Future<void> drafts(String path, String words) => world.pages.note(
          review,
          version: 0,
          path: path,
          element: '',
          text: words,
        );

        setUp(() async {
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          final agent = await world.coordinatorInRepository(repository);
          review = (await world.reviews.openForChat(agent.chatId)).id!;
          await world.pages.setNotes(review, PageNotes.together);
          chat = await WrittenChat.on(sessions, world, agent);
          await chat.asksYou();
        });

        test(
          'when you note "Why two?" on a line and send the review\'s notes, note "Too small" on shell/p1, note "Is that all?" on the review itself and send its notes again, then send "Go on.", and you answer the card, '
          'then each goes in as you sent it, "Is that all?" after "Too small", each once.',
          () async {
            await drafts('lib/picker.dart:2-2', 'Why two?');
            await world.pages.sendNotes(review);
            await chat.notes('Too small');
            await drafts(reviewItselfPath, 'Is that all?');
            await world.pages.sendNotes(review);
            await chat.sends('Go on.');
            chat.rests();
            final went = await chat.wentIn(4);

            expect(went, ['Why two?', 'Too small', 'Is that all?', 'Go on.']);
          },
        );

        test(
          'when you note "Too small" on shell/p1, note "Why two?" on a line and "Is that all?" on the review itself, send the review\'s notes and then "Go on.", and you answer the card, '
          'then "Too small" goes in first, then the one on the review itself, the one on its line, and the message, each once.',
          () async {
            await chat.notes('Too small');
            await drafts('lib/picker.dart:2-2', 'Why two?');
            await drafts(reviewItselfPath, 'Is that all?');
            await world.pages.sendNotes(review);
            await chat.sends('Go on.');
            chat.rests();
            final went = await chat.wentIn(4);

            expect(went, ['Too small', 'Is that all?', 'Why two?', 'Go on.']);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
