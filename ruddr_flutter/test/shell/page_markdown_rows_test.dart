import 'dart:convert';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_markdown.dart';

import '../support/code_cursor.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';

// The whole Markdown's ↑ and ↓ by the rows drawn (L390; docs.md, *Read,
// Edit, Markdown*): a long line's rows, as the code wraps it, each a row
// the caret goes through, at the column it keeps, as a text box's does;
// Shift with them selecting; lines that don't wrap moved through by lines.

/// The whole Markdown, as the code draws it.
final markdownCode = find.byType(PageMarkdown);

/// The field under the code, which holds its text and its selection.
EditableText markdownField(WidgetTester tester) => tester.widget<EditableText>(
  find.descendant(of: markdownCode, matching: find.byType(EditableText)),
);

/// Design pages' Markdown page at v1, its text [lines], shown in Markdown
/// given the window, and [word] of the line reading [clicked] clicked.
Future<void> clickInMarkdown(
  WidgetTester tester, {
  required List<String> lines,
  required String clicked,
  required String word,
}) async {
  final backend =
      PagesPage.backend(row: MarkdownPage.page, view: MarkdownPage.v1)
        ..setPageFile(
          PagesPage.id,
          1,
          MarkdownPage.file,
          utf8.encode('${lines.join('\n')}\n'),
        );
  await startWithPage(tester, backend, FakePageWeb());
  await openPageExpanded(tester);
  await tester.tap(inLiveHead(find.text('Markdown')));
  await letPageSettle(tester);
  await clickWord(tester, markdownCode, clicked, word);
}

void main() {
  group(
    "Given Design pages' Markdown page in Markdown, its paragraph on line 3 wrapping into three rows, the cursor clicked on its word decision,",
    () {
      final paragraph =
          "A decision opens from its chat's card, "
          "${List.filled(10, 'and its row in Needs you reads it too,').join(' ')} "
          'at last.';
      final lines = ['# Decisions', '', paragraph, '', 'The end.'];

      Future<Rect> clickDecision(WidgetTester tester) async {
        await clickInMarkdown(
          tester,
          lines: lines,
          clicked: paragraph,
          word: 'decision',
        );
        return caretBoxIn(tester, markdownCode);
      }

      testWidgets(
        'when ↓ is pressed, '
        "then the caret stands on the paragraph's second row, in the column it was clicked in.",
        (tester) async {
          final clicked = await clickDecision(tester);

          await pressKeys(tester, [LogicalKeyboardKey.arrowDown]);

          final caret = caretBoxIn(tester, markdownCode);
          expect(caretIn(tester, markdownCode)!.line, paragraph);
          expect(
            caret.top,
            moreOrLessEquals(rowTopsOf(tester, markdownCode, paragraph)[1]),
          );
          expect((caret.left - clicked.left).abs(), lessThan(clicked.width));
        },
      );

      testWidgets(
        'when ↓ is pressed twice, '
        "then the caret stands on the paragraph's third row, in the column it was clicked in.",
        (tester) async {
          final clicked = await clickDecision(tester);

          await pressKeys(tester, [
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.arrowDown,
          ]);

          final caret = caretBoxIn(tester, markdownCode);
          expect(caretIn(tester, markdownCode)!.line, paragraph);
          expect(
            caret.top,
            moreOrLessEquals(rowTopsOf(tester, markdownCode, paragraph)[2]),
          );
          expect((caret.left - clicked.left).abs(), lessThan(clicked.width));
        },
      );

      testWidgets(
        'when ↓ is pressed twice and ↑ once, '
        "then the caret stands on the paragraph's second row, in the column it was clicked in.",
        (tester) async {
          final clicked = await clickDecision(tester);

          await pressKeys(tester, [
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.arrowUp,
          ]);

          final caret = caretBoxIn(tester, markdownCode);
          expect(caretIn(tester, markdownCode)!.line, paragraph);
          expect(
            caret.top,
            moreOrLessEquals(rowTopsOf(tester, markdownCode, paragraph)[1]),
          );
          expect((caret.left - clicked.left).abs(), lessThan(clicked.width));
        },
      );

      testWidgets('when ↓ is pressed twice and ↑ twice, '
          'then the caret stands where it was clicked.', (tester) async {
        await clickDecision(tester);
        final clicked = caretIn(tester, markdownCode);

        await pressKeys(tester, [
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.arrowUp,
          LogicalKeyboardKey.arrowUp,
        ]);

        expect(caretIn(tester, markdownCode), clicked);
      });

      testWidgets(
        'when Shift and ↓ are pressed, '
        "then the field selects from where it was clicked to the caret on the paragraph's second row, as the code draws it.",
        (tester) async {
          await clickDecision(tester);
          final clicked = caretIn(tester, markdownCode)!.offset;

          await pressKeys(tester, [
            LogicalKeyboardKey.arrowDown,
          ], held: LogicalKeyboardKey.shiftLeft);

          final caret = caretIn(tester, markdownCode)!;
          final field = markdownField(tester).controller;
          final start = field.text.indexOf(paragraph);
          expect(
            caretBoxIn(tester, markdownCode).top,
            moreOrLessEquals(rowTopsOf(tester, markdownCode, paragraph)[1]),
          );
          expect(
            (
              field: field.selection.textInside(field.text),
              drawn: selectedIn(tester, markdownCode),
            ),
            (
              field: paragraph.substring(clicked, caret.offset),
              drawn: paragraph.substring(clicked, caret.offset),
            ),
          );
          expect(field.selection.baseOffset, start + clicked);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' Markdown page in Markdown, its lines too short to wrap, the cursor clicked on line 3's word opens, "
    'when ↓ is pressed twice, '
    "then the caret stands on line 5, in opens' column.",
    (tester) async {
      await clickInMarkdown(
        tester,
        lines: MarkdownPage.v1Lines,
        clicked: MarkdownPage.v1Lines[2],
        word: 'opens',
      );
      final clicked = caretIn(tester, markdownCode)!.offset;

      await pressKeys(tester, [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowDown,
      ]);

      expect(caretIn(tester, markdownCode), (
        line: MarkdownPage.v1Lines[4],
        offset: clicked,
      ));
    },
  );
}
