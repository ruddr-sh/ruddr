import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/selection.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'pages_test.dart' show drawPage, firstRule, thirdRule;

// Captures of the window's half of words that take a note or a thread
// (design page 73), at its drawings' size: a page's new note on words in
// the margin, its head quoting them (#words-c); and in a chat, the
// selection's menu with Start a thread (#chat-b), and the new thread on
// the words, under New, the words marked in the message (#chat-c). The
// page's own half, the chip and the marks, is page_words_test's.

/// The size of page 73's drawings of the window.
const wordsDrawing = Size(1280, 772);

/// The words the chat's captures select, in the coordinator's "On it".
const levels = "a chat's threads and a page's levels";

/// Where "the App tab" stands in the page's still, in the Try it rule.
final appTabRect = Rect.fromLTWH(300, thirdRule.top, 80, thirdRule.height);

/// The decisions page, v1 with your notes n1 and n4, given the window in
/// [brightness], Threads beside it, as page 73 draws them, and the page
/// telling a note on "the App tab" in the Try it rule.
Future<void> drawNotingWords(WidgetTester tester, Brightness brightness) async {
  final web = await drawPage(
    tester,
    brightness,
    window: wordsDrawing,
    backend: PagesPage.backend(
      row: PagesPage.page.copyWith(seenVersion: 1),
      view: PagesPage.v1TwoNotes,
    ),
    threads: true,
    notePlaces: {'n1': thirdRule, 'n4': firstRule},
  );
  web.shown.tell(
    PageNoteClick(
      path: PagesPage.rulePath,
      tag: 'li',
      text: PagesPage.ruleText,
      rect: appTabRect,
      viewport: web.shown.sizes.last,
      address: '#d-card',
      name: 'From the card',
      words: QuotedWords(
        text: 'the App tab',
        start: 'Try it opens that option in '.length,
      ),
    ),
  );
  await letPageSettle(tester);
}

/// Design pages with its threads in [brightness], at page 73's size, its
/// Threads beside it, with "[levels]" selected in the coordinator's "On
/// it" and its menu open.
Future<void> drawMenuOnWords(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startThreaded(tester, Threaded.backend(), size: wordsDrawing);
  await goThrough(tester, PanelKind.threads);
  await selectThenRightClick(tester, messageOf(Threaded.onIt.text), levels);
}

/// The chat and its side panel, as page 73's chat drawings hold them: the
/// window from the chat's start.
Rect chatAndPanel(WidgetTester tester) => Rect.fromLTRB(
  tester.getRect(find.byType(ChatArea)).left,
  0,
  wordsDrawing.width,
  wordsDrawing.height,
);

void main() {
  testWidgets(
    'Given the decisions page given the window in the light theme, the page telling a note on "the App tab", '
    'when the window is captured, '
    "then the capture is the size of page 73's drawing.",
    (tester) async {
      await drawNotingWords(tester, Brightness.light);

      final size = await captureWindow(tester, 'a270/words-c-window.light');

      expect(size, wordsDrawing);
    },
  );

  testWidgets(
    'Given the decisions page given the window in the dark theme, the page telling a note on "the App tab", '
    'when the window is captured, '
    "then the capture is the size of page 73's drawing.",
    (tester) async {
      await drawNotingWords(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a270/words-c-window.dark');

      expect(size, wordsDrawing);
    },
  );

  testWidgets(
    'Given Design pages with its threads in the light theme, its Threads beside it, "$levels" selected and right-clicked, '
    'when the chat and its panel are captured, '
    "then the capture is as tall as page 73's drawing.",
    (tester) async {
      await drawMenuOnWords(tester, Brightness.light);

      final size = await captureArea(
        tester,
        chatAndPanel(tester),
        'a270/chat-b.light',
      );

      expect(size.height, wordsDrawing.height);
    },
  );

  testWidgets(
    'Given Design pages with its threads in the dark theme, its Threads beside it, "$levels" selected and right-clicked, '
    'when the chat and its panel are captured, '
    "then the capture is as tall as page 73's drawing.",
    (tester) async {
      await drawMenuOnWords(tester, Brightness.dark);

      final size = await captureArea(
        tester,
        chatAndPanel(tester),
        'a270/chat-b.dark',
      );

      expect(size.height, wordsDrawing.height);
    },
  );

  testWidgets(
    'Given Design pages with its threads in the light theme, its Threads beside it, "$levels" selected and its Start a thread clicked, '
    'when the chat and its panel are captured, '
    "then the capture is as tall as page 73's drawing.",
    (tester) async {
      await drawMenuOnWords(tester, Brightness.light);
      await tester.tap(inMenu('Start a thread'));
      await settle(tester);

      final size = await captureArea(
        tester,
        chatAndPanel(tester),
        'a270/chat-c.light',
      );

      expect(size.height, wordsDrawing.height);
    },
  );

  testWidgets(
    'Given Design pages with its threads in the dark theme, its Threads beside it, "$levels" selected and its Start a thread clicked, '
    'when the chat and its panel are captured, '
    "then the capture is as tall as page 73's drawing.",
    (tester) async {
      await drawMenuOnWords(tester, Brightness.dark);
      await tester.tap(inMenu('Start a thread'));
      await settle(tester);

      final size = await captureArea(
        tester,
        chatAndPanel(tester),
        'a270/chat-c.dark',
      );

      expect(size.height, wordsDrawing.height);
    },
  );
}
