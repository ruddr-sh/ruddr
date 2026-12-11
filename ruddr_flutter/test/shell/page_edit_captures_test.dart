import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_markdown.dart';

import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart' show setSystemBrightness;
import 'page_edit_test.dart'
    show changeFirstItem, markedLines, savedToast, yourItem;

// Captures of a Markdown page edited where you read it (A268), for the
// coordinator to hold beside design page 73's #doc-b, #doc-c and #doc-d,
// as its As built stands beside one-card.page-latest: the page given the
// window, its threads beside it; a block open in Edit with a change
// counted, the whole Markdown with a changed line, and the page saved as
// v2 with its toast. The page itself is the stand-in's, which draws none
// of it: fidelity/page_edit_body_test captures its body, the block open
// and v2's outline, as the page's own script draws them.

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

/// The page web of [openWithThreads], your note's element where it shows,
/// and v2 drawn with the words you write in the list's first item.
FakePageWeb noteWeb() =>
    FakePageWeb(
        rendered: {
          (PagesPage.id, 1, MarkdownPage.drawn): MarkdownPage.renderedWith(
            MarkdownPage.v1FirstItem,
          ),
          (PagesPage.id, 2, MarkdownPage.drawn): MarkdownPage.renderedWith(
            MarkdownPage.v2FirstItem,
          ),
        },
      )
      ..notePlaces['n1'] = MarkdownPage.notePlace
      ..blocks[5] = (first: 5, last: 5);

/// The list's first item changed in Edit and open again.
Future<void> changedAndOpen(WidgetTester tester, FakePageWeb web) async {
  await tester.tap(inLiveHead(find.text('Edit')));
  await letPageSettle(tester);
  await changeFirstItem(tester, web);
  web.shown.clickBlock(5, 5, item: true);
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
    "Given Design pages' Markdown page given the window, its threads beside it, its list's first item changed in Edit and open again, in the light theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows the item open with your words and the head counting 1 change.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final web = noteWeb();
      await openWithThreads(tester, web);
      await changedAndOpen(tester, web);

      final size = await captureWindow(tester, 'page-edit.doc-b.light');

      expect(size, desktopDrawing);
      expect(web.shown.open?.text, yourItem);
      expect(inLiveHead(find.text('1 change')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page given the window, its threads beside it, its list's first item changed in Edit and open again, in the dark theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows the item open with your words and the head counting 1 change.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final web = noteWeb();
      await openWithThreads(tester, web);
      await changedAndOpen(tester, web);

      final size = await captureWindow(tester, 'page-edit.doc-b.dark');

      expect(size, desktopDrawing);
      expect(web.shown.open?.text, yourItem);
      expect(inLiveHead(find.text('1 change')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page given the window, its threads beside it, line 5 typed in its whole Markdown, in the light theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows line 5 alone marked as changed.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openWithThreads(tester, noteWeb());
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
      await openWithThreads(tester, noteWeb());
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
      final web = noteWeb();
      await openWithThreads(tester, web);
      await tester.tap(inLiveHead(find.text('Edit')));
      await letPageSettle(tester);
      await changeFirstItem(tester, web);

      await tester.tap(inLiveHead(find.text('Save as v2')));
      await letPageSettle(tester);
      final size = await captureWindow(tester, 'page-edit.doc-d.light');

      expect(size, desktopDrawing);
      expect(web.shown.layers.last.changes, ['html>body:2>main:1>ul:3>li:1']);
      expect(savedToast, findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' Markdown page given the window, its threads beside it, its list's first item changed in Edit, in the dark theme, "
    'when Save as v2 is pressed and the window is captured, '
    "then the capture, a desktop drawing's size, shows v2 with its first item outlined and the toast of the save.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final web = noteWeb();
      await openWithThreads(tester, web);
      await tester.tap(inLiveHead(find.text('Edit')));
      await letPageSettle(tester);
      await changeFirstItem(tester, web);

      await tester.tap(inLiveHead(find.text('Save as v2')));
      await letPageSettle(tester);
      final size = await captureWindow(tester, 'page-edit.doc-d.dark');

      expect(size, desktopDrawing);
      expect(web.shown.layers.last.changes, ['html>body:2>main:1>ul:3>li:1']);
      expect(savedToast, findsOneWidget);
    },
  );
}
