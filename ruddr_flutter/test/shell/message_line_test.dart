import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart';

import '../support/marks.dart';

/// The paragraph the one [MessageLine] shown lays out.
RenderParagraph paragraphOf(WidgetTester tester) => tester.renderObject(
  find.descendant(
    of: find.byType(MessageLine),
    matching: find.byType(RichText),
  ),
);

void main() {
  testWidgets(
    'Given words that open with bold, code and a link, a list and a code block after them, '
    'when they are drawn on one line, '
    'then the line draws their first words with their marks, the link as its words.',
    (tester) async {
      await showLine(tester, const MessageLine(markedWords, maxLines: 1));

      expect(drawnMarks(tester, find.byType(MessageLine)), [
        '<b>Bold</b> words, <code>code</code> and a link',
      ]);
    },
  );

  testWidgets(
    'Given words that open with a list whose first item is italic and struck through, '
    'when they are drawn on one line, '
    "then the line draws the first item's words with their marks and no disc.",
    (tester) async {
      await showLine(
        tester,
        const MessageLine('- *Soon* ~~gone~~ item\n- two', maxLines: 1),
      );

      expect(drawnMarks(tester, find.byType(MessageLine)), [
        '<i>Soon</i> <s>gone</s> item',
      ]);
    },
  );

  testWidgets('Given words that open with a code block, '
      'when they are drawn on one line, '
      "then the line draws the code's first line as code.", (tester) async {
    await showLine(
      tester,
      const MessageLine(
        '```\nflutter test test/shell\nflutter analyze\n```',
        maxLines: 1,
      ),
    );

    expect(drawnMarks(tester, find.byType(MessageLine)), [
      '<code>flutter test test/shell</code>',
    ]);
  });

  testWidgets('Given words that open with a heading, '
      'when they are drawn on one line, '
      "then the line draws the heading's words without its marks.", (
    tester,
  ) async {
    await showLine(
      tester,
      const MessageLine('## **Round** 2\n\nS24 is in review.', maxLines: 1),
    );

    expect(drawnMarks(tester, find.byType(MessageLine)), ['<b>Round</b> 2']);
  });

  testWidgets('Given bold words written across two lines, '
      'when they are drawn on one line, '
      'then the line ends at the line break, its words still bold.', (
    tester,
  ) async {
    await showLine(
      tester,
      const MessageLine('**A24 is\napproved**', maxLines: 1),
    );

    expect(drawnMarks(tester, find.byType(MessageLine)), ['<b>A24 is</b>']);
  });

  testWidgets(
    'Given words that open with bold, code and a link, a list and a code block after them, '
    'when they are drawn where the type around holds one line, '
    'then the line draws their first words alone.',
    (tester) async {
      await showLine(
        tester,
        const DefaultTextStyle(
          style: TextStyle(),
          maxLines: 1,
          child: MessageLine(markedWords),
        ),
      );

      expect(drawnMarks(tester, find.byType(MessageLine)), [
        '<b>Bold</b> words, <code>code</code> and a link',
      ]);
    },
  );

  testWidgets(
    'Given words that open with bold, code and a link, a list and a code block after them, in a room narrower than their first line, '
    'when they are drawn on one line with an ellipsis, '
    'then the line runs out on its one line, ending in the ellipsis.',
    (tester) async {
      await showLine(
        tester,
        const SizedBox(
          width: 80,
          child: MessageLine(
            markedWords,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );

      final line = paragraphOf(tester);
      expect(
        (line.maxLines, line.didExceedMaxLines, line.overflow),
        (1, true, TextOverflow.ellipsis),
      );
    },
  );

  testWidgets(
    'Given words that open with bold, code and a link, a list and a code block after them, in a room narrower than their first line, '
    'when they are drawn where the type around holds one line with an ellipsis, '
    'then the line runs out on its one line, ending in the ellipsis.',
    (tester) async {
      await showLine(
        tester,
        const SizedBox(
          width: 80,
          child: DefaultTextStyle(
            style: TextStyle(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            child: MessageLine(markedWords),
          ),
        ),
      );

      final line = paragraphOf(tester);
      expect(
        (line.maxLines, line.didExceedMaxLines, line.overflow),
        (1, true, TextOverflow.ellipsis),
      );
    },
  );

  testWidgets(
    'Given words that open with bold, code and a link, a list and a code block after them, '
    'when they are drawn with lines to spare, '
    'then each block draws on lines of its own, the list item after a disc and the code as code.',
    (tester) async {
      await showLine(tester, const MessageLine(markedWords));

      expect(drawnMarks(tester, find.byType(MessageLine)), [
        '<b>Bold</b> words, <code>code</code> and a link\n'
            '• a listed item\n'
            '<code>a code line</code>',
      ]);
    },
  );

  testWidgets('Given a numbered list that starts at 3, '
      'when it is drawn with lines to spare, '
      'then each item draws on its line after its number.', (tester) async {
    await showLine(tester, const MessageLine('3. three\n4. **four**'));

    expect(drawnMarks(tester, find.byType(MessageLine)), [
      '3. three\n4. <b>four</b>',
    ]);
  });

  testWidgets('Given words that are a rule alone, '
      'when they are drawn on one line, '
      'then the line draws them as written.', (tester) async {
    await showLine(tester, const MessageLine('---', maxLines: 1));

    expect(drawnMarks(tester, find.byType(MessageLine)), ['---']);
  });
}
