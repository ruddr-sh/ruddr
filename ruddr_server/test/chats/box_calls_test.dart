import 'package:ruddr_server/src/chats/place_drafts.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../files/support/files_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../reviews/support/review_repos.dart' show commitChanges;
import '../state/support/state_world.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/box_world.dart';
import 'support/chat_world.dart';

/// Every call that takes a box's words empties that box (S748; chat.md,
/// *Your draft follows you*), each by its own `box`: a question's and a
/// page's here, a file's, a state's and a project's note's. A thread's, a new
/// thread's, and a note on a question and on a page are box_sends_test's; a
/// review's and an issue's are review_boxes_test's and issue_boxes_test's.
void main() {
  withServerpod(
    'A box, by the call its words go in',
    (builder, endpoints) {
      group(
        'Given a coordinator\'s question "Which layout?" and its page "design", their notes sent together, your note "Compact?" waiting on each,',
        () {
          late PlaceDrafts drafts;
          late int questionId;
          late int pageId;

          setUp(() async {
            final world = await DecisionWorld.start(builder);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            drafts = await boxesOver(world.chats);
            final repository = await gitRepository(name: 'app');
            final coordinator = await world.coordinatorInRepository(
              repository,
            );
            await writeIn(
              repository,
              'design/index.html',
              '<section id="d" data-states="card"><p>Drawn</p></section>',
            );
            await world.pages.open(
              coordinator.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            pageId = (await world.pageRowsOf(coordinator)).single.id!;
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which layout?\n## A. Compact\n## B. Wide',
              pageAt: '#d-card',
            );
            questionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.note(
              questionId,
              version: 1,
              pin: 'q',
              text: 'Compact?',
            );
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Compact?',
            );
          });

          test(
            'when you answer the question with the words of its box, "Compact, and wider", '
            'then the box is empty.',
            () async {
              final box = decisionBox(questionId);
              await drafts.set(box, 'Compact, and wider');

              await endpoints.decisions.answer(
                asOwner(builder),
                questionId,
                1,
                ['A'],
                'Compact, and wider',
                box: box,
                sendId: 'answers',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when you edit your note on the question to the words of its edit\'s box, "Wide?", '
            'then the box is empty.',
            () async {
              final box = DraftPlace(
                kind: DraftPlaceKind.decision,
                id: questionId,
                key: 'edit n1',
              );
              await drafts.set(box, 'Wide?');

              await endpoints.decisions.edit(
                asOwner(builder),
                questionId,
                'n1',
                'Wide?',
                box: box,
                sendId: 'edits-a-question\'s',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when you write the words of its thread\'s box, "Much wider", in your note\'s thread on the page, '
            'then the box is empty.',
            () async {
              final box = pageBox(pageId, reply: 'n1');
              await drafts.set(box, 'Much wider');

              await endpoints.pages.write(
                asOwner(builder),
                pageId,
                'n1',
                'Much wider',
                box: box,
                sendId: 'writes',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when you edit your note on the page to the words of its edit\'s box, "Wide?", '
            'then the box is empty.',
            () async {
              final box = pageBox(pageId, reply: 'edit n1');
              await drafts.set(box, 'Wide?');

              await endpoints.pages.edit(
                asOwner(builder),
                pageId,
                'n1',
                'Wide?',
                box: box,
                sendId: 'edits-a-page\'s',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );
        },
      );

      test(
        'Given a chat in the repository "app", and "Why slow here?" in the box of a new note on lib/sled.dart, '
        'when you note lines 4 to 5 of it with those words, '
        'then the box is empty.',
        () async {
          final world = await FilesWorld.start(builder);
          RuddrServices.files = world.files;
          addTearDown(() => RuddrServices.files = null);
          final drafts = await boxesOver(world.chats);
          final app = await gitRepository(name: 'app');
          await commitChanges(
            app,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'lib/sled.dart': '1\n2\n3\n4\n5\n'},
          );
          final chat = await world.chatIn(app);
          final box = appBox('$app lib/sled.dart');
          await drafts.set(box, 'Why slow here?');

          await endpoints.files.note(
            asOwner(builder),
            world.projectOf(chat),
            app,
            'lib/sled.dart',
            4,
            5,
            'Why slow here?',
            chatId: chat.chatId,
            box: box,
            sendId: 'notes-a-file',
          );
          final held = await wordsIn(drafts, box);

          expect(held, isNull);
        },
      );

      test(
        'Given a coordinator whose state has the block s24, and "How far is the review?" in its box, '
        'when you ask it that, '
        'then the box is empty.',
        () async {
          final world = await StateWorld.start(
            builder,
            clock: DateTime(2026, 11, 9, 17, 30),
          );
          RuddrServices.state = world.state;
          addTearDown(() => RuddrServices.state = null);
          final drafts = await boxesOver(world.chats);
          final coordinator = await world.coordinatorOf('app');
          await world.state.set(
            coordinator.token,
            's24',
            title: 'S24 · Pause one agent',
            markdown: 'Review round 3',
          );
          final box = DraftPlace(
            kind: DraftPlaceKind.chat,
            id: coordinator.chatId,
            key: 'state s24',
          );
          await drafts.set(box, 'How far is the review?');

          await endpoints.state.ask(
            asOwner(builder),
            coordinator.chatId,
            's24',
            'How far is the review?',
            box: box,
            sendId: 'asks',
          );
          final held = await wordsIn(drafts, box);

          expect(held, isNull);
        },
      );

      test(
        'Given the project tide, and "Fit a new belt" in the box of its new note, '
        'when the note is saved with those words, '
        'then the box is empty.',
        () async {
          final chats = await ChatWorld.start(builder);
          final projects = ProjectService(withSession: chats.withSession);
          await projects.start();
          RuddrServices.projects = projects;
          addTearDown(() => RuddrServices.projects = null);
          final drafts = await boxesOver(chats);
          final tide = (await projects.projectFor(
            await scratchFolder('tide'),
          ))!;
          final box = DraftPlace(
            kind: DraftPlaceKind.project,
            id: tide,
            key: 'note',
          );
          await drafts.set(box, 'Fit a new belt');

          await endpoints.notes.save(
            asOwner(builder),
            NoteView(
              id: '2a9c8d3e-4f50-4a61-8b7c-9d0e1f2a3b01',
              projectId: tide,
              title: '',
              text: 'Fit a new belt',
              images: const [],
            ),
            box: box,
          );
          final held = await wordsIn(drafts, box);

          expect(held, isNull);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
