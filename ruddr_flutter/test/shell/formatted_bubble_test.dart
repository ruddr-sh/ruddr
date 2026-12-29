import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/links.dart';
import '../support/moment.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/system.dart';

/// The coordinator's reply, its words [text].
AgentMessage answer(String text) => AgentMessage(
  id: 'answer',
  at: DateTime(2026, 11, 6, 14, 29),
  messageId: 'answer',
  text: text,
);

/// A backend whose Search thread is [thread].
FakeBackend searchWith(List<ThreadItem> thread) => FakeBackend(
  chats: ChatState.atRest,
  threads: {ChatState.search.id: thread},
);

/// The paragraph of the open chat's thread whose words hold [text].
Finder wordsOf(String text) => find.descendant(
  of: find.byType(ThreadView),
  matching: find.textContaining(text),
);

/// The words [text] where the open chat's thread draws them, or [within]
/// draws them, as a page's margin or a decision's thread.
FinderBase<TextRangeContext> rangeOf(String text, {Finder? within}) => find
    .textRange
    .ofSubstring(text, descendentOf: within ?? find.byType(ThreadView));

/// The style the open chat's thread draws [text] in: that of the run of
/// words that holds it.
TextStyle styleOf(WidgetTester tester, String text) {
  final paragraphs = find.descendant(
    of: find.byType(ThreadView),
    matching: find.byType(RichText),
  );
  for (final paragraph in tester.widgetList<RichText>(paragraphs)) {
    TextStyle? found;
    void visit(InlineSpan span, TextStyle? outer) {
      final style = outer?.merge(span.style) ?? span.style;
      if (span is! TextSpan) return;
      if (found == null && (span.text?.contains(text) ?? false)) found = style;
      for (final child in span.children ?? const <InlineSpan>[]) {
        visit(child, style);
      }
    }

    visit(paragraph.text, null);
    if (found case final style?) return style;
  }
  throw StateError('The thread draws no "$text".');
}

/// The scroll view that holds [text] in the open chat's thread.
Finder scrollerOf(String text) => find.ancestor(
  of: wordsOf(text),
  matching: find.byType(SingleChildScrollView),
);

/// The ground of the block of the open chat's thread whose words hold
/// [text]: the nearest around them.
Finder groundOf(String text) =>
    find.ancestor(of: wordsOf(text), matching: find.byType(DecoratedBox)).first;

/// Puts a mouse on [where] and lets the frame after it come.
Future<void> restMouseOn(WidgetTester tester, Offset where) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: where);
  await tester.pump();
}

/// Where the open chat's thread draws the words [text], at their middle.
Offset middleOf(String text) {
  final words = rangeOf(text).evaluate().single;
  final boxes = words.renderObject.getBoxesForSelection(
    TextSelection(
      baseOffset: words.textRange.start,
      extentOffset: words.textRange.end,
    ),
  );
  return words.renderObject.localToGlobal(boxes.first.toRect().center);
}

/// Where the open chat's thread draws the words [text], or [within] draws
/// them: a box for each line they take.
List<Rect> linesOf(String text, {Finder? within}) {
  final words = rangeOf(text, within: within).evaluate().single;
  return [
    for (final box in words.renderObject.getBoxesForSelection(
      TextSelection(
        baseOffset: words.textRange.start,
        extentOffset: words.textRange.end,
      ),
    ))
      MatrixUtils.transformRect(
        words.renderObject.getTransformTo(null),
        box.toRect(),
      ),
  ];
}

/// The block of the open chat's thread whose words hold [text]: the
/// renderer's own edges, inside which its lines are drawn.
Rect blockOf(WidgetTester tester, String text) => tester.getRect(
  find
      .ancestor(
        of: find.textContaining(text, findRichText: true),
        matching: find.byType(MessageText),
      )
      .first,
);

/// The cursor the mouse shows.
MouseCursor? get mouseCursor =>
    RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);

/// The code block's line in the formatted state's answer.
const codeLine = 'flutter test test/search/empty_state_test.dart';

void main() {
  testWidgets(
    'Given the formatted state\'s answer ending Search\'s thread, '
    'when the chat opens, '
    'then the labels of its list are drawn bold and the rest of each item is not.',
    (tester) async {
      await pumpApp(tester, backend: searchWith([FormattedState.answer]));

      await showChat(tester, ChatState.search.id);

      expect(
        [
          styleOf(tester, 'Empty state:').fontWeight,
          styleOf(tester, 'three suggestions').fontWeight,
        ],
        [FontWeight.w600, FontWeight.w400],
      );
    },
  );

  testWidgets('Given the formatted state\'s answer ending Search\'s thread, '
      'when the chat opens, '
      'then each item of its list has a bullet before it.', (tester) async {
    await pumpApp(tester, backend: searchWith([FormattedState.answer]));

    await showChat(tester, ChatState.search.id);

    expect(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.byType(ListDisc),
      ),
      findsNWidgets(2),
    );
  });

  testWidgets('Given an answer with a numbered list ending Search\'s thread, '
      'when the chat opens, '
      'then its items are numbered 1. and 2.', (tester) async {
    await pumpApp(
      tester,
      backend: searchWith([answer('1. Capture A.\n2. Capture B.')]),
    );

    await showChat(tester, ChatState.search.id);

    expect(
      find.descendant(of: find.byType(ThreadView), matching: find.text('1.')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byType(ThreadView), matching: find.text('2.')),
      findsOneWidget,
    );
  });

  testWidgets('Given an answer with a heading ending Search\'s thread, '
      'when the chat opens, '
      'then the heading is drawn bold, as big as the words under it.', (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: searchWith([
        answer('## What changed in B\n\nThe field stays under the thumb.'),
      ]),
    );

    await showChat(tester, ChatState.search.id);

    final heading = styleOf(tester, 'What changed in B');
    expect(
      (heading.fontWeight, heading.fontSize),
      (FontWeight.w600, styleOf(tester, 'The field stays').fontSize),
    );
  });

  testWidgets(
    'Given an answer quoting your words ending Search\'s thread in the light theme, '
    'when the chat opens, '
    'then the quote is drawn in the theme\'s second ink.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: searchWith([
          answer('> Keep the field under the thumb.\n\nIt stays there.'),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      expect(
        styleOf(tester, 'Keep the field under the thumb.').color,
        Palette.light.ink2,
      );
    },
  );

  testWidgets('Given the formatted state\'s answer ending Search\'s thread, '
      'when the chat opens, '
      'then its code span is drawn in code\'s type.', (tester) async {
    await pumpApp(tester, backend: searchWith([FormattedState.answer]));

    await showChat(tester, ChatState.search.id);

    expect(styleOf(tester, 'SearchBar.bottom').fontFamily, Fonts.code);
  });

  testWidgets(
    'Given the formatted state\'s question of yours in Search\'s thread, '
    'when the chat opens, '
    'then your bubble draws its code span in code\'s type too.',
    (tester) async {
      await pumpApp(tester, backend: searchWith([FormattedState.question]));

      await showChat(tester, ChatState.search.id);

      expect(styleOf(tester, 'no-history').fontFamily, Fonts.code);
    },
  );

  testWidgets(
    'Given the formatted state\'s answer ending Search\'s thread, '
    'when the chat opens, '
    'then the ground of its table, shorter than its code block\'s line, is narrower than the block\'s.',
    (tester) async {
      await pumpApp(tester, backend: searchWith([FormattedState.answer]));

      await showChat(tester, ChatState.search.id);

      expect(
        tester.getSize(groundOf('Taps to search')).width,
        lessThan(tester.getSize(groundOf(codeLine)).width),
      );
    },
  );

  testWidgets(
    'Given an answer with a short code block over a long one, ending Search\'s thread, '
    'when the chat opens, '
    'then the short block\'s ground is narrower than the long one\'s.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            'Check the branch:\n'
            '\n'
            '```\n'
            'git status\n'
            '```\n'
            '\n'
            'Then run the test:\n'
            '\n'
            '```\n'
            "$codeLine --plain-name 'no history'\n"
            '```',
          ),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      expect(
        tester.getSize(groundOf('git status')).width,
        lessThan(tester.getSize(groundOf(codeLine)).width),
      );
    },
  );

  testWidgets(
    'Given the formatted state\'s answer ending Search\'s thread on the phone, '
    'when the chat opens, '
    'then its code block keeps its line whole, wider than the block.',
    (tester) async {
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: searchWith([FormattedState.answer]));

      await showChat(tester, ChatState.search.id);

      expect(
        tester.getSize(wordsOf(codeLine)).width,
        greaterThan(tester.getSize(scrollerOf(codeLine)).width),
      );
    },
  );

  testWidgets(
    'Given the formatted state\'s answer open in Search\'s chat on the phone, '
    'when its code block is dragged sideways, '
    'then the block shows more of its line.',
    (tester) async {
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: searchWith([FormattedState.answer]));
      await showChat(tester, ChatState.search.id);
      final before = tester.getTopLeft(wordsOf(codeLine)).dx;

      await tester.drag(wordsOf(codeLine), const Offset(-120, 0));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(tester.getTopLeft(wordsOf(codeLine)).dx, lessThan(before));
    },
  );

  testWidgets(
    'Given an answer whose table is wider than its bubble, open in Search\'s chat on the phone, '
    'when the table is dragged sideways, '
    'then the table shows more of its rows.',
    (tester) async {
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            '| Layout | Taps on the phone | Taps on the desktop | Field |\n'
            '| --- | --- | --- | --- |\n'
            '| Suggestions first | 2 | 1 | Under the thumb with no history |\n'
            '| Recent searches first | 1 | 1 | Always under the thumb |',
          ),
        ]),
      );
      await showChat(tester, ChatState.search.id);
      final before = tester.getTopLeft(wordsOf('Always under the thumb')).dx;

      await tester.drag(
        wordsOf('Recent searches first'),
        const Offset(-120, 0),
      );
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        tester.getTopLeft(wordsOf('Always under the thumb')).dx,
        lessThan(before),
      );
    },
  );

  testWidgets(
    'Given an answer linking the review page, open in Search\'s chat on the desktop, '
    'when you tap the link, '
    'then the review page loads in the side panel, not the browser.',
    (tester) async {
      final links = OpenedLinks();
      final web = FakePageWeb();
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            'The captures are on [the review page](https://example.com/review).',
          ),
        ]),
        overrides: [links.override, pageWebProvider.overrideWithValue(web)],
      );
      await showChat(tester, ChatState.search.id);

      await tester.tapOnText(rangeOf('the review page'));
      await tester.pump();

      expect(web.shownSite.loads, [Uri.parse('https://example.com/review')]);
      expect(links.opened, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'Given an answer linking the review page, open in Search\'s chat on the phone, '
    'when you tap the link, '
    'then the review page loads in the app, as a live page, not in a Custom Tab.',
    (tester) async {
      final links = OpenedLinks();
      final web = FakePageWeb();
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            'The captures are on [the review page](https://example.com/review).',
          ),
        ]),
        overrides: [links.override, pageWebProvider.overrideWithValue(web)],
      );
      await showChat(tester, ChatState.search.id);

      await tester.tapOnText(rangeOf('the review page'));
      await tester.pump();

      expect(web.shownSite.loads, [Uri.parse('https://example.com/review')]);
      expect(links.opened, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('Given an answer linking the review page, open in Search\'s chat, '
      'when the mouse rests on the link, '
      'then the mouse shows the click cursor.', (tester) async {
    await pumpApp(
      tester,
      backend: searchWith([
        answer(
          'The captures are on [the review page](https://example.com/review).',
        ),
      ]),
    );
    await showChat(tester, ChatState.search.id);

    await restMouseOn(tester, middleOf('the review page'));

    expect(mouseCursor, SystemMouseCursors.click);
  });

  testWidgets(
    'Given an answer with a bare web address, open in Search\'s chat, '
    'when you tap the address, '
    'then its page opens.',
    (tester) async {
      final web = FakePageWeb();
      await pumpApp(
        tester,
        backend: searchWith([
          answer('The captures are at https://example.com/review now.'),
        ]),
        overrides: [pageWebProvider.overrideWithValue(web)],
      );
      await showChat(tester, ChatState.search.id);

      await tester.tapOnText(rangeOf('https://example.com/review'));
      await tester.pump();

      expect(web.shownSite.loads, [Uri.parse('https://example.com/review')]);
    },
  );

  testWidgets(
    'Given an answer with localhost\'s address written bare, open in Search\'s chat, '
    'when you tap the address, '
    'then its page opens.',
    (tester) async {
      final web = FakePageWeb();
      await pumpApp(
        tester,
        backend: searchWith([
          answer('It runs at http://localhost:18990/tide now.'),
        ]),
        overrides: [pageWebProvider.overrideWithValue(web)],
      );
      await showChat(tester, ChatState.search.id);

      await tester.tapOnText(rangeOf('http://localhost:18990/tide'));
      await tester.pump();

      expect(web.shownSite.loads, [Uri.parse('http://localhost:18990/tide')]);
    },
  );

  testWidgets(
    'Given an answer whose list item names a call in a code span wider than its line, '
    'when Search\'s chat opens, '
    'then the code takes two lines, clear of the words after it.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([answer(LongCodeState.listItem)]),
      );

      await showChat(tester, ChatState.search.id);

      final code = linesOf(LongCodeState.call);
      final after = linesOf(LongCodeState.wordsAfter);
      expect(
        [code.length, code.any((line) => after.any(line.overlaps))],
        [greaterThan(1), false],
      );
    },
  );

  testWidgets(
    'Given an answer whose list item names a call in a code span wider than its line, '
    'when Search\'s chat opens, '
    'then the code starts on the line of the word before it, right after it.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([answer(LongCodeState.listItem)]),
      );

      await showChat(tester, ChatState.search.id);

      final before = linesOf(LongCodeState.wordsBefore).last;
      final code = linesOf(LongCodeState.call).first;
      final onItsLine = code.top < before.bottom && before.top < code.bottom;
      expect(
        [code.left, onItsLine],
        [greaterThanOrEqualTo(before.right), true],
      );
    },
  );

  testWidgets(
    'Given your message naming a path wider than its bubble in a code span, '
    'when Search\'s chat opens, '
    'then the path breaks within it, every line inside the bubble\'s edge.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([
          YourMessage(
            id: 'path',
            at: DateTime(2026, 11, 6, 14, 29),
            text: 'Is it in `${LongCodeState.path}` now?',
          ),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      final edge = blockOf(tester, 'now?').right;
      final lines = linesOf(LongCodeState.path);
      expect(
        [lines.length, lines.map((line) => line.right)],
        [greaterThan(1), everyElement(lessThanOrEqualTo(edge))],
      );
    },
  );

  testWidgets(
    'Given your message naming a path wider than its bubble in a code span, '
    'when Search\'s chat opens, '
    'then the words after the path are clear of it.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([
          YourMessage(
            id: 'path',
            at: DateTime(2026, 11, 6, 14, 29),
            text: 'Is it in `${LongCodeState.path}` now?',
          ),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      final after = linesOf('now?');
      expect(
        linesOf(LongCodeState.path).any((line) => after.any(line.overlaps)),
        isFalse,
      );
    },
  );

  testWidgets(
    'Given an answer whose code span links the test, open in Search\'s chat, '
    'when you tap the code, '
    'then the test opens.',
    (tester) async {
      final web = FakePageWeb();
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            'It is in [`empty_state_test.dart`](https://example.com/test).',
          ),
        ]),
        overrides: [pageWebProvider.overrideWithValue(web)],
      );
      await showChat(tester, ChatState.search.id);

      await tester.tapOnText(rangeOf('empty_state_test.dart'));
      await tester.pump();

      expect(web.shownSite.loads, [Uri.parse('https://example.com/test')]);
    },
  );

  testWidgets(
    'Given an answer whose code span links the test, open in Search\'s chat, '
    'when the mouse rests on the code, '
    'then the mouse shows the click cursor.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            'It is in [`empty_state_test.dart`](https://example.com/test).',
          ),
        ]),
      );
      await showChat(tester, ChatState.search.id);

      await restMouseOn(tester, middleOf('empty_state_test.dart'));

      expect(mouseCursor, SystemMouseCursors.click);
    },
  );

  testWidgets(
    'Given an answer linking an address to mail, open in Search\'s chat, '
    'when you tap the link\'s words, '
    'then nothing opens.',
    (tester) async {
      final links = OpenedLinks();
      await pumpApp(
        tester,
        backend: searchWith([
          answer('Ask [the reviewer](mailto:reviewer@example.com) for it.'),
        ]),
        overrides: [links.override],
      );
      await showChat(tester, ChatState.search.id);

      await tester.tapOnText(rangeOf('the reviewer'));

      expect(links.opened, isEmpty);
    },
  );

  testWidgets(
    'Given an answer linking an address to mail ending Search\'s thread, '
    'when the chat opens, '
    'then the link\'s words are drawn as the words around them are.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([
          answer('Ask [the reviewer](mailto:reviewer@example.com) for it.'),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      expect(styleOf(tester, 'the reviewer'), styleOf(tester, 'Ask '));
    },
  );

  testWidgets(
    'Given an answer linking the review page, open in Search\'s chat in the light theme, '
    'when the system turns dark, '
    'then the link is underlined in the dark theme\'s accent.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            'The captures are on [the review page](https://example.com/review).',
          ),
        ]),
      );
      await showChat(tester, ChatState.search.id);

      setSystemBrightness(tester, Brightness.dark);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        styleOf(tester, 'the review page').decorationColor,
        Palette.dark.accent,
      );
    },
  );

  testWidgets('Given an answer with an image ending Search\'s thread, '
      'when the chat opens, '
      'then the image\'s words stand in its place.', (tester) async {
    await pumpApp(
      tester,
      backend: searchWith([
        answer('Here is B: ![B with no history](https://example.com/b.png)'),
      ]),
    );

    await showChat(tester, ChatState.search.id);

    expect(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.text('Here is B: B with no history'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'Given an answer with an image described as The "Save" button ending Search\'s thread, '
    'when the chat opens, '
    'then its words stand in its place with their quotes.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([
          answer('![The "Save" button](https://example.com/save.png)'),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      expect(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.text('The "Save" button'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given an answer of one word of 65,000 letters ending Search\'s thread, '
    'when the chat opens, '
    'then the word is drawn whole, in a moment.',
    (tester) async {
      final word = 'a' * 65000;
      await pumpApp(tester, backend: searchWith([answer(word)]));
      final clock = Stopwatch()..start();

      await showChat(tester, ChatState.search.id);

      final took = clock.elapsed;
      expect((wordsOf(word).evaluate().length, took < aMoment), (1, true));
    },
  );

  testWidgets(
    'Given an answer with an escaped mark and an entity ending Search\'s thread, '
    'when the chat opens, '
    'then the bubble draws the characters they stand for.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([answer(r'Fish \*and\* chips &amp; more')]),
      );

      await showChat(tester, ChatState.search.id);

      expect(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.text('Fish *and* chips & more'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given an answer with a line break inside a paragraph ending Search\'s thread, '
    'when the chat opens, '
    'then its second line starts a line of its own.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([answer('Captured at both widths.\nB is ready.')]),
      );

      await showChat(tester, ChatState.search.id);

      expect(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.text('Captured at both widths.\nB is ready.'),
        ),
        findsOneWidget,
      );
    },
  );
}
