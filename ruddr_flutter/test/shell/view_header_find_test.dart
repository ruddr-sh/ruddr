import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_pages.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';

// The header of a project's Decisions, Pages and Notes (L155's review):
// its name, Find and Pages' style button. Find is its own width while the
// name keeps half of their room, and half of it in a narrower window; there
// its count gives way, then its ×, and nothing runs past the header's end.

/// The × of [field], the Find it is in.
Finder clearIn(Finder field) => find.descendant(
  of: field,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is IconButtonGhost && widget.label == FindField.clearLabel,
  ),
);

/// Where you type in [field], the Find it is in.
Finder wordsIn(Finder field) =>
    find.descendant(of: field, matching: find.byType(EditableText));

/// Opens kestrel's [page] in a desktop window [width] wide, with the window's
/// own buttons at the end of its header.
Future<void> openViewIn(
  WidgetTester tester,
  ProjectPage page, {
  required double width,
}) async {
  await startWithPage(
    tester,
    KestrelPages.backend(),
    FakePageWeb(),
    size: Size(width, 800),
    frame: FakeFrame(),
  );
  await showProject(tester, Projects.kestrel.id, page: page);
  await letPageSettle(tester);
}

void main() {
  testWidgets("Given kestrel's Pages view in a desktop window 1280 px wide, "
      'when it opens, '
      "then its Find is Find's own width.", (tester) async {
    await openViewIn(tester, ProjectPage.pages, width: 1280);

    expect(tester.getSize(find.byType(PagesFind)).width, FindField.width);
  });

  group(
    "Given kestrel's Pages view in a desktop window 700 px wide, the window's own buttons at its header's end,",
    () {
      testWidgets(
        'when it opens, '
        'then its Find stands before its style button, and nothing runs past the header.',
        (tester) async {
          await openViewIn(tester, ProjectPage.pages, width: 700);

          expect(tester.takeException(), isNull);
          expect(
            tester.getRect(find.byType(PagesFind)).right,
            lessThan(tester.getRect(find.byType(PagesStyleButton)).left),
          );
        },
      );

      testWidgets('when you type state in its Find, '
          'then its × shows, and nothing runs past the header.', (
        tester,
      ) async {
        await openViewIn(tester, ProjectPage.pages, width: 700);

        await tester.enterText(wordsIn(find.byType(PagesFind)), 'state');
        await letPageSettle(tester);

        expect(tester.takeException(), isNull);
        expect(clearIn(find.byType(PagesFind)), findsOneWidget);
      });
    },
  );

  group(
    "Given kestrel's Pages view in a desktop window 670 px wide, where its Find shows × in its glass's place once it holds words,",
    () {
      testWidgets('when you type s in its Find, '
          'then Find keeps the keys for the letters after it.', (tester) async {
        await openViewIn(tester, ProjectPage.pages, width: 670);
        final words = wordsIn(find.byType(PagesFind));

        await tester.enterText(words, 's');
        await letPageSettle(tester);

        expect(tester.widget<EditableText>(words).focusNode.hasFocus, isTrue);
      });

      testWidgets('when you type s in its Find and press Escape, '
          'then Find is empty again.', (tester) async {
        await openViewIn(tester, ProjectPage.pages, width: 670);
        final words = wordsIn(find.byType(PagesFind));

        await tester.enterText(words, 's');
        await letPageSettle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(tester.widget<EditableText>(words).controller.text, isEmpty);
      });
    },
  );

  testWidgets(
    "Given kestrel's Pages view in a desktop window 600 px wide, the narrowest the desktop takes, "
    'when you type state in its Find, '
    'then nothing runs past the header.',
    (tester) async {
      await openViewIn(tester, ProjectPage.pages, width: 600);

      await tester.enterText(wordsIn(find.byType(PagesFind)), 'state');
      await letPageSettle(tester);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    "Given kestrel's Notes view in a desktop window 700 px wide, the window's own buttons at its header's end, "
    'when it opens, '
    'then nothing runs past the header.',
    (tester) async {
      await openViewIn(tester, ProjectPage.notes, width: 700);

      expect(tester.takeException(), isNull);
      expect(find.byType(NotesFind), findsOneWidget);
    },
  );

  testWidgets(
    "Given kestrel's Decisions view in a desktop window 700 px wide, the window's own buttons at its header's end, "
    'when it opens, '
    'then nothing runs past the header.',
    (tester) async {
      await openViewIn(tester, ProjectPage.decisions, width: 700);

      expect(tester.takeException(), isNull);
      expect(find.byType(DecisionsFind), findsOneWidget);
    },
  );
}
