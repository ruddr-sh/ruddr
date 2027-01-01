import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart' show TextField;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/app.dart';
import '../support/chat_menu.dart' show showAgentsPage;
import '../support/fixtures.dart';
import '../support/keys.dart' show pressKey;
import '../support/motion.dart';
import '../support/projects_away.dart';

// A project whose folder is gone (agents.md, *A project whose folder is gone
// says so*; design page 133's `#moved`; A631): the card over its chats, which
// offers the same repository where it stands, or asks where it is.

/// Opens field_notebook's Overview.
Future<void> showNotebook(WidgetTester tester, FakeBackend backend) async {
  await showAgentsPage(tester, backend);
  await showProject(tester, Projects.fieldNotebook.id);
}

void main() {
  group(
    'Given field_notebook, gone from ~/code/field_notebook, and the same repository found at ~/Books/field_notebook,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ProjectsAway.moved(
          const FolderGone(foundAt: '/home/you/Books/field_notebook'),
        ),
      );

      testWidgets(
        'when its Overview opens, '
        'then the card over its chats says where it is, and that a link stays.',
        (tester) async {
          await showNotebook(tester, backend);

          expect(
            (
              says: goneSays(tester),
              over:
                  tester.getBottomLeft(goneCard).dy <=
                  tester.getTopLeft(find.text('Observações').last).dy,
            ),
            (
              says:
                  'The same repository is at ~/Books/field_notebook. A link '
                  'stays at the old place.',
              over: true,
            ),
          );
        },
      );

      testWidgets('when Use it is clicked, '
          'then the project and its chats stand there, and the card goes.', (
        tester,
      ) async {
        await showNotebook(tester, backend);

        await tester.tap(goneButton('Use it'));
        await settle(tester);

        expect(
          {
            'pointed': backend.projectsPointed,
            'card': goneCard.evaluate().length,
            'chats': {
              for (final Chat(:folder, :projectId) in backend.chats)
                if (projectId == Projects.fieldNotebook.id) folder,
            },
          },
          {
            'pointed': [
              (
                Projects.fieldNotebook.id,
                '/home/you/Books/field_notebook',
                yes: null,
              ),
            ],
            'card': 0,
            'chats': {'/home/you/Books/field_notebook'},
          },
        );
      });

      testWidgets('when Use it is clicked and the server takes its time, '
          'then the card stays, neither of its buttons to press.', (
        tester,
      ) async {
        final answer = Completer<void>();
        addTearDown(answer.complete);
        backend.projectActsAfter = answer.future;
        await showNotebook(tester, backend);

        await tester.tap(goneButton('Use it'));
        await tester.pump();
        await tester.tap(goneButton('Another folder…'));
        await settle(tester);

        expect((useItOn(tester), goneField.evaluate().length), (false, 0));
      });

      testWidgets('when Use it is clicked and the server refuses it, '
          'then the card says why, and Use it can be clicked again.', (
        tester,
      ) async {
        backend.projectRefusals.add('Contagens is starting');
        await showNotebook(tester, backend);

        await tester.tap(goneButton('Use it'));
        await settle(tester);

        expect(
          (goneSays(tester), useItOn(tester)),
          ('Contagens is starting', true),
        );
      });

      testWidgets(
        'when Another folder… is clicked, '
        'then the card asks where it is now, its field having the keys and Use it waiting.',
        (tester) async {
          await showNotebook(tester, backend);

          await tester.tap(goneButton('Another folder…'));
          await settle(tester);
          tester.testTextInput.enterText('~/Boo');
          await settle(tester);

          expect(
            (
              says: goneSays(tester),
              typed: find
                  .descendant(of: goneCard, matching: find.text('~/Boo'))
                  .evaluate()
                  .length,
              use: useItOn(tester),
            ),
            (
              says:
                  'Nothing is at ~/code/field_notebook any more. Where is it now?',
              typed: 1,
              use: false,
            ),
          );
        },
      );

      testWidgets('when Another folder… is clicked and then Escape pressed, '
          'then the card offers the one found again.', (tester) async {
        await showNotebook(tester, backend);
        await tester.tap(goneButton('Another folder…'));
        await settle(tester);

        await pressKey(tester, LogicalKeyboardKey.escape);
        await settle(tester);

        expect(
          (goneField.evaluate().length, goneSays(tester)),
          (
            0,
            'The same repository is at ~/Books/field_notebook. A link stays '
                'at the old place.',
          ),
        );
      });

      testWidgets('when the folder is back in its place, '
          'then the card goes.', (tester) async {
        await showNotebook(tester, backend);

        backend.projects = Projects.all;
        await settle(tester);

        expect(goneCard.evaluate().length, 0);
      });
    },
  );

  group(
    'Given field_notebook, gone from ~/code/field_notebook, none found, and ~/Books/field_notebook on the machine,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ProjectsAway.moved(const FolderGone()));

      testWidgets(
        'when its Overview opens, '
        'then the card asks where it is now, leaving the keys where they were.',
        (tester) async {
          await showNotebook(tester, backend);

          expect(
            (goneSays(tester), tester.testTextInput.hasAnyClients),
            (
              'Nothing is at ~/code/field_notebook any more. Where is it now?',
              false,
            ),
          );
        },
      );

      testWidgets('when a part of a name is typed in its field, '
          'then Use it waits, and the folders that complete it show.', (
        tester,
      ) async {
        await showNotebook(tester, backend);

        await typeWhere(tester, '~/Books/fie');

        expect(
          (
            use: useItOn(tester),
            completes: find
                .descendant(
                  of: goneCard,
                  matching: find.text('~/Books/field_notebook'),
                )
                .evaluate()
                .length,
          ),
          (use: false, completes: 1),
        );
      });

      testWidgets(
        'when ~/Books/field, which no folder is named, is typed in its field, '
        'then no new folder is offered, as none is made for it.',
        (tester) async {
          await showNotebook(tester, backend);

          await typeWhere(tester, '~/Books/field');

          expect(
            (
              found: find
                  .descendant(
                    of: goneCard,
                    matching: find.text('~/Books/field_notebook'),
                  )
                  .evaluate()
                  .length,
              made: find
                  .descendant(
                    of: goneCard,
                    matching: find.textContaining(
                      'New folder',
                      findRichText: true,
                    ),
                  )
                  .evaluate()
                  .length,
            ),
            (found: 1, made: 0),
          );
        },
      );

      testWidgets(
        'when its folder is pasted as Windows names it, '
        "then the field has the server's own name for it, and Use it can be clicked.",
        (tester) async {
          const there = '/mnt/c/Users/you/field_notebook';
          backend
            ..windowsFolders[r'C:\Users\you\field_notebook'] = there
            ..folderFit[there] = const FolderFit();
          await showNotebook(tester, backend);

          await typeWhere(tester, r'"C:\Users\you\field_notebook"');

          expect(
            (
              typed: tester.widget<TextField>(goneField).controller!.text,
              use: useItOn(tester),
            ),
            (typed: there, use: true),
          );
        },
      );

      testWidgets(
        'when that part is typed, the folder taken with Enter and Use it clicked, '
        'then the project stands there.',
        (tester) async {
          await showNotebook(tester, backend);
          await typeWhere(tester, '~/Books/fie');

          await pressKey(tester, LogicalKeyboardKey.enter);
          await settle(tester);
          await tester.tap(goneButton('Use it'));
          await settle(tester);

          expect(
            {
              'pointed': backend.projectsPointed,
              'card': goneCard.evaluate().length,
            },
            {
              'pointed': [
                (
                  Projects.fieldNotebook.id,
                  '~/Books/field_notebook',
                  yes: null,
                ),
              ],
              'card': 0,
            },
          );
        },
      );

      testWidgets('when a folder that is there is typed whole, '
          'then the card says that a link stays at the old place.', (
        tester,
      ) async {
        await showNotebook(tester, backend);

        await typeWhere(tester, '~/Books/field_notebook');

        expect(
          (goneSays(tester), useItOn(tester)),
          ('A link stays at the old place.', true),
        );
      });

      testWidgets("when a folder of another project's is typed, "
          "then the card says why it can't be used, and Use it waits.", (
        tester,
      ) async {
        backend.folderFit['/home/you/code/kestrel'] = const FolderFit(
          refusal: "~/code/kestrel is kestrel's folder.",
        );
        await showNotebook(tester, backend);

        await typeWhere(tester, '~/code/kestrel');

        expect(
          (goneSays(tester), useItOn(tester)),
          ("~/code/kestrel is kestrel's folder.", false),
        );
      });
    },
  );

  group(
    "Given field_notebook, gone from ~/code/field_notebook, and lena/field_notebook, another repository, in ~/Books/field_notebook,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = ProjectsAway.moved(const FolderGone())
              ..folderFit['/home/you/Books/field_notebook'] = const FolderFit(
                asks:
                    '~/Books/field_notebook is lena/field_notebook, not '
                    'ana/field_notebook.',
                holds: 'github.com/lena/field_notebook',
              ),
      );

      testWidgets(
        'when that folder is typed in the card, '
        'then it says which repository is there, and Use it can be clicked.',
        (tester) async {
          await showNotebook(tester, backend);

          await typeWhere(tester, '~/Books/field_notebook');

          expect(
            (goneSays(tester), useItOn(tester)),
            (
              '~/Books/field_notebook is lena/field_notebook, not '
                  'ana/field_notebook. A link stays at the old place.',
              true,
            ),
          );
        },
      );

      testWidgets(
        'when that folder is typed and Use it clicked, '
        'then the click is your yes to that repository, and the project stands there.',
        (tester) async {
          await showNotebook(tester, backend);
          await typeWhere(tester, '~/Books/field_notebook');

          await tester.tap(goneButton('Use it'));
          await settle(tester);

          expect(
            {
              'pointed': backend.projectsPointed,
              'card': goneCard.evaluate().length,
            },
            {
              'pointed': [
                (
                  Projects.fieldNotebook.id,
                  '~/Books/field_notebook',
                  yes: 'github.com/lena/field_notebook',
                ),
              ],
              'card': 0,
            },
          );
        },
      );

      testWidgets(
        'when that folder is typed, its repository taken out, and Use it clicked, '
        'then the card asks about the folder as it is now, and Use it can be clicked again.',
        (tester) async {
          await showNotebook(tester, backend);
          await typeWhere(tester, '~/Books/field_notebook');

          backend.folderFit['/home/you/Books/field_notebook'] = const FolderFit(
            asks: '~/Books/field_notebook holds no repository.',
            holds: 'nothing',
          );
          await tester.tap(goneButton('Use it'));
          await settle(tester);

          expect(
            (goneSays(tester), useItOn(tester)),
            (
              '~/Books/field_notebook holds no repository. A link stays at '
                  'the old place.',
              true,
            ),
          );
        },
      );
    },
  );

  testWidgets('Given Basalt upkeep with no chats and its folder gone, '
      'when its Overview opens, '
      'then the card stands there still.', (tester) async {
    final backend = FakeBackend(
      chats: [
        for (final chat in ChatState.atRest)
          if (chat.projectId != Projects.basalt.id) chat,
      ],
      projects: [
        for (final project in Projects.all)
          project.id == Projects.basalt.id
              ? project.withGone(const FolderGone())
              : project,
      ],
    );
    await showAgentsPage(tester, backend);

    await showProject(tester, Projects.basalt.id);

    expect(
      goneSays(tester),
      'Nothing is at ~/code/basalt any more. Where is it now?',
    );
  });
}
