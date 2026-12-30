import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_field.dart' show PageField;
import 'package:ruddr_flutter/src/shell/page_markdown.dart';

import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/read_page.dart';
import '../support/system.dart' show setSystemBrightness;
import '../support/type_in_page.dart';
import 'page_edit_test.dart'
    show changeFirstItem, markedLines, savedToast, yourItem, yourItemReads;

// Captures of a Markdown page edited where you read it (A268, A758), for the
// coordinator to hold beside design page 73's #doc-b, #doc-c and #doc-d, as its As
// built stands beside one-card.page-latest: the page given the window, its threads
// beside it, or in the panel; typed in, with a change counted; that change shown in it;
// its whole Markdown with a changed line; and saved as v2 with its toast. The app draws
// the page itself.

/// Design pages' Markdown page with your note, given the window with its
/// threads, on [web].
Future<FakeBackend> openWithThreads(
  WidgetTester tester,
  FakePageWeb web,
) async {
  final backend = MarkdownPage.backend(view: MarkdownPage.v1WithNote);
  await startWithPage(tester, backend, web);
  await openPageExpanded(tester);
  await openThreads(tester);
  return backend;
}

/// The list's first item changed in Edit, the caret after your words.
Future<void> changedInEdit(WidgetTester tester) async {
  await tester.tap(inLiveHead(find.text('Edit')));
  await letPageSettle(tester);
  await changeFirstItem(tester);
}

/// Its paragraph written again too, and your changes shown in the page.
Future<void> changesShown(WidgetTester tester) async {
  await changedInEdit(tester);
  await retypeRead(
    tester,
    "A decision opens from its chat's card.",
    'A decision opens from its card, in its chat.',
  );
  await tester.tap(inLiveHead(find.text('2 changes')));
  await letPageSettle(tester);
}

/// Line 5 typed in the whole Markdown.
Future<void> typedInMarkdown(WidgetTester tester) async {
  await tester.tap(inLiveHead(find.text('Markdown')));
  await letPageSettle(tester);
  await tester.enterText(
    find.descendant(
      of: find.byType(PageMarkdown),
      matching: find.byType(EditableText),
    ),
    ([...MarkdownPage.v1Lines]..[4] = yourItem).join('\n'),
  );
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    "Given Design pages' Markdown page given the window, its threads beside it, its list's first item changed in Edit, in the light theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows the caret in the item with your words, and the head counting 1 change.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openWithThreads(tester, FakePageWeb());
      await changedInEdit(tester);

      final size = await captureWindow(tester, 'page-edit.doc-b.light');

      expect(size, desktopDrawing);
      expect(isCaretInRead(tester, yourItemReads), isTrue);
      expect(inLiveHead(find.text('1 change')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page given the window, its threads beside it, its paragraph and its list's first item changed in Edit, in the light theme, "
    'when 2 changes is clicked in its head and the window is captured, '
    "then the capture, a desktop drawing's size, shows both in the page, and no caret.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openWithThreads(tester, FakePageWeb());
      await changesShown(tester);

      final size = await captureWindow(tester, 'page-edit.changes.light');

      expect(size, desktopDrawing);
      expect(find.byKey(PageField.caret), findsNothing);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page in the panel, its list's first item changed in Edit, in the light theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows the caret in the item with your words.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithPage(tester, MarkdownPage.backend(), FakePageWeb());
      await openPageIn(tester);
      await changedInEdit(tester);

      final size = await captureWindow(tester, 'page-edit.panel.light');

      expect(size, desktopDrawing);
      expect(isCaretInRead(tester, yourItemReads), isTrue);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page in the panel, its paragraph and its list's first item changed in Edit, in the light theme, "
    'when 2 changes is clicked in its head and the window is captured, '
    "then the capture, a desktop drawing's size, shows both in the page, and no caret.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithPage(tester, MarkdownPage.backend(), FakePageWeb());
      await openPageIn(tester);
      await changesShown(tester);

      final size = await captureWindow(tester, 'page-edit.panel-changes.light');

      expect(size, desktopDrawing);
      expect(find.byKey(PageField.caret), findsNothing);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page given the window, its threads beside it, its list's first item changed in Edit, in the dark theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows the caret in the item with your words, and the head counting 1 change.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openWithThreads(tester, FakePageWeb());
      await changedInEdit(tester);

      final size = await captureWindow(tester, 'page-edit.doc-b.dark');

      expect(size, desktopDrawing);
      expect(isCaretInRead(tester, yourItemReads), isTrue);
      expect(inLiveHead(find.text('1 change')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page given the window, its threads beside it, its paragraph and its list's first item changed in Edit, in the dark theme, "
    'when 2 changes is clicked in its head and the window is captured, '
    "then the capture, a desktop drawing's size, shows both in the page, and no caret.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openWithThreads(tester, FakePageWeb());
      await changesShown(tester);

      final size = await captureWindow(tester, 'page-edit.changes.dark');

      expect(size, desktopDrawing);
      expect(find.byKey(PageField.caret), findsNothing);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page in the panel, its list's first item changed in Edit, in the dark theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows the caret in the item with your words.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithPage(tester, MarkdownPage.backend(), FakePageWeb());
      await openPageIn(tester);
      await changedInEdit(tester);

      final size = await captureWindow(tester, 'page-edit.panel.dark');

      expect(size, desktopDrawing);
      expect(isCaretInRead(tester, yourItemReads), isTrue);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page in the panel, its paragraph and its list's first item changed in Edit, in the dark theme, "
    'when 2 changes is clicked in its head and the window is captured, '
    "then the capture, a desktop drawing's size, shows both in the page, and no caret.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithPage(tester, MarkdownPage.backend(), FakePageWeb());
      await openPageIn(tester);
      await changesShown(tester);

      final size = await captureWindow(tester, 'page-edit.panel-changes.dark');

      expect(size, desktopDrawing);
      expect(find.byKey(PageField.caret), findsNothing);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page given the window, its threads beside it, line 5 typed in its whole Markdown, in the light theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows line 5 alone marked as changed.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openWithThreads(tester, FakePageWeb());
      await typedInMarkdown(tester);

      final size = await captureWindow(tester, 'page-edit.doc-c.light');

      expect(size, desktopDrawing);
      expect(markedLines(tester), [5]);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page given the window, its threads beside it, line 5 typed in its whole Markdown, in the dark theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows line 5 alone marked as changed.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openWithThreads(tester, FakePageWeb());
      await typedInMarkdown(tester);

      final size = await captureWindow(tester, 'page-edit.doc-c.dark');

      expect(size, desktopDrawing);
      expect(markedLines(tester), [5]);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page given the window, its threads beside it, its list's first item changed in Edit, in the light theme, "
    'when Save as v2 is pressed and the window is captured, '
    "then the capture, a desktop drawing's size, shows v2 with its first item outlined and the toast of the save.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openWithThreads(tester, FakePageWeb());
      await changedInEdit(tester);

      await tester.tap(inLiveHead(find.text('Save as v2')));
      await letPageSettle(tester);
      final size = await captureWindow(tester, 'page-edit.doc-d.light');

      expect(size, desktopDrawing);
      expect(changedOnRead(tester), yourItemReads);
      expect(savedToast, findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page given the window, its threads beside it, its list's first item changed in Edit, in the dark theme, "
    'when Save as v2 is pressed and the window is captured, '
    "then the capture, a desktop drawing's size, shows v2 with its first item outlined and the toast of the save.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openWithThreads(tester, FakePageWeb());
      await changedInEdit(tester);

      await tester.tap(inLiveHead(find.text('Save as v2')));
      await letPageSettle(tester);
      final size = await captureWindow(tester, 'page-edit.doc-d.dark');

      expect(size, desktopDrawing);
      expect(changedOnRead(tester), yourItemReads);
      expect(savedToast, findsOneWidget);
    },
  );
}
