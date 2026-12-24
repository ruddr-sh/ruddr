import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/team.dart' show teamNameOf;

import '../shell/projects_rail_test.dart' show projectView, viewLink;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/overview.dart';
import '../support/phone.dart';
import 'projects_test.dart' show tapAndSettle;

/// Opens the Overview of [backend]'s one project from Projects on the phone,
/// at the drawing's time.
Future<void> openOverview(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(ProjectState.drawnAt),
  );
  await tapAndSettle(tester, viewLink('Projects'));
  await tapAndSettle(tester, projectView('Overview'));
}

/// Whether [text] in the Overview's row of [name] is cut short.
bool isCut(WidgetTester tester, String name, String text) => tester
    .renderObject<RenderParagraph>(
      find.descendant(
        of: treeRow(name),
        matching: find.text(text, findRichText: true),
      ),
    )
    .didExceedMaxLines;

/// A project's Overview on the phone (shell.md, *A project's Overview*):
/// each row its name and what it's on, or why it stopped.
void main() {
  group(
    "Given Contagens, its headline \"The project's Overview, and a chat's menu, from your notes\", and its team of 26 at 14:31, "
    'and server-implementer on S600, app-implementer-7 at rest on S606, and server-reviewer-claude reviewing S596, '
    "and navigator out of Main's week until Saturday at 20:55, and app-reviewer, with one login alone, out of its limit until then,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = teamOf26();
      });

      testWidgets("when you open its project's Overview, "
          'then each row is its name and what it is on, or why it stopped and when it goes on.', (
        tester,
      ) async {
        await openOverview(tester, backend);

        expect(
          [
            rowTexts(tester, 'Contagens'),
            rowTexts(tester, 'server-implementer'),
            rowTexts(tester, 'app-implementer-7'),
            rowTexts(tester, 'server-reviewer-claude'),
            rowTexts(tester, 'navigator'),
            rowTexts(tester, 'app-reviewer'),
          ],
          [
            [
              'Contagens',
              "The project's Overview, and a chat's menu, from your notes",
            ],
            [
              'server-implementer',
              'S600  A moved chat reads what was said, and going back goes on where it left',
            ],
            [
              'app-implementer-7',
              'S606  A moved chat reads what was said, and going back goes on where it left',
            ],
            [
              'server-reviewer-claude',
              'S596  Reviews: The window you set for Claude holds in running chats',
            ],
            ['navigator', "Waits for Main's week · goes on Sat 20:55"],
            ['app-reviewer', "Codex's usage limit ran out · resumes Sat 20:55"],
          ],
        );
      });

      testWidgets("when you open its project's Overview, "
          "then each agent's name stands whole.", (tester) async {
        await openOverview(tester, backend);

        final names = [
          for (final row in tester.widgetList<TreeRow>(find.byType(TreeRow)))
            switch (row.coordinator) {
              final coordinator? => teamNameOf(row.chat, coordinator),
              null => row.chat.name,
            },
        ];
        expect([
          for (final name in names)
            if (isCut(tester, name, name)) name,
        ], isEmpty);
      });

      testWidgets(
        "when S600 lands as its project's Overview shows, server-implementer's last words \"S600 is in.\", "
        'then its row is its name and those words.',
        (tester) async {
          await openOverview(tester, backend);

          backend.chats = [
            for (final chat in backend.chats)
              chat.memberName == 'server-implementer'
                  ? chat.copyWith(unit: null, latest: 'S600 is in.')
                  : chat,
          ];
          await deliver(tester);

          expect(rowTexts(tester, 'server-implementer'), [
            'server-implementer',
            'S600 is in.',
          ]);
        },
      );
    },
  );

  testWidgets(
    'Given a project whose one chat, with no team and no headline, is named "The picker, its keys and its tip, once more from the start", its last words "Ready for you to look at.", '
    "when you open its project's Overview on the phone, "
    'then its name gives way to its last words.',
    (tester) async {
      const name = 'The picker, its keys and its tip, once more from the start';

      await openOverview(
        tester,
        FakeBackend(
          projects: const [Projects.fieldNotebook],
          chats: [
            ChatState.contagens.copyWith(
              name: name,
              latest: 'Ready for you to look at.',
            ),
          ],
        ),
      );

      expect(
        [...rowTexts(tester, name), isCut(tester, name, name)],
        [name, 'Ready for you to look at.', true],
      );
    },
  );
}
