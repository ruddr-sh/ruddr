import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/web_page_pane.dart';

import '../support/code_cursor.dart';
import '../support/images.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_markdown_rows_test.dart';

// Ctrl+C in a page's Markdown view (L424; docs.md, *Read, Edit,
// Markdown*): a drag in the code keeps the field under it focused, the
// code and the field one tap region, so each copy takes what the drag
// selected; a press outside the code still lets the field go.

const _line = 'Alpha orchard bravo meadow charlie river delta.';

/// Design pages' Markdown page in Markdown, its line 3 reading [_line],
/// clicked on its word Alpha.
Future<void> _markdownWithTheLine(WidgetTester tester) => clickInMarkdown(
  tester,
  lines: ['# Example', '', _line, '', 'The end.'],
  clicked: _line,
  word: 'Alpha',
);

/// Drags over line 3 from the middle of [word] to the middle of [toWord],
/// then presses Ctrl+C.
Future<void> _dragAndCopy(
  WidgetTester tester, {
  required String word,
  required String toWord,
}) async {
  await dragWords(
    tester,
    markdownCode,
    text: _line,
    word: word,
    toText: _line,
    toWord: toWord,
  );
  await pressKeys(tester, [
    LogicalKeyboardKey.keyC,
  ], held: LogicalKeyboardKey.controlLeft);
}

void main() {
  readsSemantics();

  testWidgets(
    'Given Design pages\' Markdown page in Markdown, its line 3 reading "Alpha orchard bravo meadow charlie river delta.", line 3 clicked on Alpha, the clipboard holding "earlier", '
    "when line 3 is dragged over from Alpha's middle to bravo's, from charlie's to delta's and from orchard's to meadow's, each drag followed by Ctrl+C, "
    "then the clipboard holds each drag's range in turn.",
    (tester) async {
      await _markdownWithTheLine(tester);
      final clipboard = fakeClipboard(tester)..text = 'earlier';
      final copied = <String>[];

      await _dragAndCopy(tester, word: 'Alpha', toWord: 'bravo');
      copied.add(clipboard.text);
      await _dragAndCopy(tester, word: 'charlie', toWord: 'delta');
      copied.add(clipboard.text);
      await _dragAndCopy(tester, word: 'orchard', toWord: 'meadow');
      copied.add(clipboard.text);

      expect(copied, ['ha orchard bra', 'lie river del', 'ard bravo mea']);
    },
  );

  testWidgets(
    'Given Design pages\' Markdown page in Markdown, its line 3 reading "Alpha orchard bravo meadow charlie river delta.", line 3 clicked on Alpha and dragged over from Alpha\'s middle to bravo\'s and copied, the view switched to Read and back to Markdown, '
    "when line 3 is dragged over from charlie's middle to delta's and Ctrl+C pressed, "
    'then the clipboard holds "lie river del".',
    (tester) async {
      await _markdownWithTheLine(tester);
      final clipboard = fakeClipboard(tester);
      await _dragAndCopy(tester, word: 'Alpha', toWord: 'bravo');
      await tester.tap(inLiveHead(find.text('Read')));
      await letPageSettle(tester);
      await tester.tap(inLiveHead(find.text('Markdown')));
      await letPageSettle(tester);

      await _dragAndCopy(tester, word: 'charlie', toWord: 'delta');

      expect(clipboard.text, 'lie river del');
    },
  );

  testWidgets(
    'Given Design pages\' Markdown page in Markdown, its line 3 reading "Alpha orchard bravo meadow charlie river delta.", its Threads open in the margin beside it, line 3 clicked on Alpha, '
    "when the page's margin is clicked, "
    'then the field under the code no longer has the keys.',
    (tester) async {
      await _markdownWithTheLine(tester);
      await tester.tap(threadsButton);
      await letPageSettle(tester);
      await clickWord(tester, markdownCode, _line, 'Alpha');

      await tester.tapAt(
        tester.getCenter(theMargin),
        kind: PointerDeviceKind.mouse,
      );
      await letPageSettle(tester);

      expect(markdownField(tester).focusNode.hasFocus, isFalse);
    },
  );

  testWidgets(
    'Given Design pages\' Markdown page in Markdown, its line 3 reading "Alpha orchard bravo meadow charlie river delta.", line 3 clicked on Alpha, '
    "when the page's bar is clicked at its start, "
    'then the field under the code no longer has the keys.',
    (tester) async {
      await _markdownWithTheLine(tester);

      await tester.tapAt(
        tester.getTopLeft(find.byType(LiveHead)) + const Offset(2, 2),
        kind: PointerDeviceKind.mouse,
      );
      await letPageSettle(tester);

      expect(markdownField(tester).focusNode.hasFocus, isFalse);
    },
  );
}
