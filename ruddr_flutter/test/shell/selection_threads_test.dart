import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';

import '../phone/page_screen_test.dart' show n4OnPhone;
import '../support/app.dart' show FakeFrame, showChat;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';
import '../support/selection.dart' show inMenu, longPressAt;
import '../support/semantics.dart';
import 'copy_test.dart' show pressCopy;
import 'formatted_bubble_test.dart' show linesOf;
import 'page_docked_test.dart' show n4Row;
import 'page_margin_test.dart' show n4Card, webWith;
import 'selection_drag_test.dart' show desktop, openOnDesktop;
import 'selection_scroll_test.dart'
    show dragOver, endOfWords, openScrolledUp, startOfWords, tableScroll;
import 'team_lines_test.dart' show clipboardOf;
import 'thread_foot_test.dart' show scrollToFoot, talkIn;

// A drag over a thread's words takes them from the line under the pointer,
// in every thread the window draws 10% bigger, and the phone 7%, however
// far its own scroll went (A265): a page's note's card, level with its
// element as the page scrolls, or its sheet on the phone, a decision's
// thread, and a chat's, as A226 made it.

/// v1 with your note n4 alone, on the page's first rule, and its agent's
/// reply of thirty paragraphs in it.
final n4LongReplyAlone = AgentPageView(
  page: PagesPage.id,
  version: 1,
  file: PagesPage.file,
  thread: [PagesPage.n4, PagesPage.n4LongReply],
);

/// P8's v2 with its thread, and twenty replies more of Design pages', a
/// minute apart from 15:01, each a paragraph.
final p8LongThread = DecisionsPage.p8Thread.copyWith(
  thread: [
    ...DecisionsPage.p8Thread.thread,
    for (var n = 1; n <= 20; n++)
      DecisionEntry(
        id: 'r$n',
        kind: DecisionEntryKind.reply,
        at: DateTime(2026, 11, 6, 15, n),
        text: 'Reply $n: Expand keeps the panel docked until you collapse it.',
      ),
  ],
);

/// Search's agent's afternoon in words alone: forty answers a minute apart
/// from 14:00, each a step of the filters, its cap on a line of its own and
/// a line after.
final wordsAfternoon = <ThreadItem>[
  for (var n = 0; n < 40; n++)
    AgentMessage(
      id: 'step-$n',
      at: DateTime(2026, 11, 6, 14, n),
      messageId: 'step-$n',
      text:
          'Filters step $n is in: the kind and the date stay under the '
          'field while you type.\n\n'
          'It still reads the old cap $n.\n\n'
          'That keeps the field above the keyboard.',
    ),
];

/// Search's agent's answer of the command that tests the filters, in a code
/// block whose one line runs past the bubble.
final commandAnswer = <ThreadItem>[
  AgentMessage(
    id: 'command',
    at: DateTime(2026, 11, 6, 14),
    messageId: 'command',
    text:
        'Run it with:\n\n'
        '```\n'
        'flutter test test/search/filters_kind_date_range_and_clear_test.dart '
        '--plain-name "Given the filters under the field, when you type, then '
        'the filters stay under the field while the results come"\n'
        '```\n\n'
        'It takes a minute.',
  ),
];

/// Search's agent's answer of the command that formats the example, on a
/// line of its own in a code block, between two paragraphs.
final formatAnswer = <ThreadItem>[
  AgentMessage(
    id: 'format',
    at: DateTime(2026, 11, 6, 14),
    messageId: 'format',
    text:
        'Format the example first.\n\n'
        '```text\ndart format lib/example.dart\n```\n\n'
        'The example is ready to read.',
  ),
];

/// The page's margin, beside it.
Finder get pageMargin => inPage(find.byType(PageMargin));

/// The panel decision's thread.
Finder get decisionThread => inPanel(find.byType(DecisionThread));

/// The scroll the panel decision's thread scrolls in.
ScrollPosition decisionScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .ancestor(of: decisionThread, matching: find.byType(Scrollable))
          .first,
    )
    .position;

/// Long-presses the number of the label [label] begins with, as
/// `Reply 18:`, where [within] draws it, drags the touch to the label's
/// start, lets go and copies from the menu, waiting out what each moves.
Future<void> pressNumberThenDragToStart(
  WidgetTester tester,
  String label, {
  required Finder within,
}) async {
  final line = linesOf(label, within: within).first;
  final touch = await longPressAt(
    tester,
    line.centerRight - const Offset(11, 0),
  );
  await touch.moveTo(line.centerLeft + const Offset(1, 0));
  await tester.pump();
  await touch.up();
  await settle(tester);
  await tester.tap(inMenu('Copy'));
  await tester.pump();
}

void main() {
  readsSemantics();

  testWidgets(
    "Given v1 given the window on the desktop, its threads beside it, your note n4 holding its agent's reply of thirty paragraphs, n4's element 400 points down the page, "
    "and the page scrolled 300 down, n4's card clicked open at its thread's foot, "
    'when you drag from the start of paragraph 28 to its end and copy, '
    "then the clipboard holds paragraph 28's words.",
    (tester) async {
      const paragraph =
          'Paragraph 28: it could, on its line, say who opened it.';
      final web = FakePageWeb()
        ..notePlaces['n4'] = const Rect.fromLTWH(98, 400, 592, 22);
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
          view: n4LongReplyAlone,
        ),
        web,
        frame: FakeFrame(),
      );
      await openPageExpanded(tester);
      await openThreads(tester);
      web.surfaces.last.scrollBy(300);
      await letPageSettle(tester);
      await tester.tap(n4Card);
      await letPageSettle(tester);
      final copied = clipboardOf(tester);

      await dragOver(
        tester,
        startOfWords(paragraph, within: pageMargin),
        endOfWords(paragraph, within: pageMargin),
      );
      await pressCopy(tester);

      expect(copied, [paragraph]);
    },
    variant: desktop,
  );

  testWidgets(
    "Given P8 in the side panel on the desktop, its thread holding your note, its patch and twenty-one replies of Design pages', "
    'and the decision scrolled to its foot, '
    'when you drag from the start of reply 18 to its end and copy, '
    "then the clipboard holds reply 18's words.",
    (tester) async {
      const reply =
          'Reply 18: Expand keeps the panel docked until you collapse it.';
      await showDecision(
        tester,
        DecisionsPage.backend(views: {DecisionsPage.p8.id: p8LongThread}),
        DecisionsPage.p8.id,
        frame: FakeFrame(),
      );
      final scroll = decisionScroll(tester);
      scroll.jumpTo(scroll.maxScrollExtent);
      await settle(tester);
      final copied = clipboardOf(tester);

      await dragOver(
        tester,
        startOfWords(reply, within: decisionThread),
        endOfWords(reply, within: decisionThread),
      );
      await pressCopy(tester);

      expect(copied, [reply]);
    },
    variant: desktop,
  );

  testWidgets(
    'Given Search on the desktop, scrolled 2,000 px up its afternoon of forty answers in words alone, '
    "when you drag from the start of step 17's cap line to its end and copy, "
    "then the clipboard holds that line's words.",
    (tester) async {
      await openScrolledUp(tester, wordsAfternoon, up: 2000);
      final copied = clipboardOf(tester);

      await dragOver(
        tester,
        startOfWords('It still reads the old cap 17.'),
        endOfWords('It still reads the old cap 17.'),
      );
      await pressCopy(tester);

      expect(copied, ['It still reads the old cap 17.']);
    },
    variant: desktop,
  );

  testWidgets(
    "Given Search on the desktop, its answer a command in a code block whose line runs past the bubble, "
    'and the block scrolled sideways to its end, '
    'when you drag from the start of "while the results come" to its end and copy, '
    'then the clipboard holds those words.',
    (tester) async {
      await openOnDesktop(tester, commandAnswer);
      final scroll = tableScroll(tester, 'while the results come');
      scroll.jumpTo(scroll.maxScrollExtent);
      await settle(tester);
      final copied = clipboardOf(tester);

      await dragOver(
        tester,
        startOfWords('while the results come'),
        endOfWords('while the results come'),
      );
      await pressCopy(tester);

      expect(copied, ['while the results come']);
    },
    variant: desktop,
  );

  testWidgets(
    'Given Search on the desktop, its answer a one-line command in a code block between two paragraphs, '
    'when you drag across the command and copy, '
    'then the clipboard holds the command alone, with no line break after it.',
    (tester) async {
      await openOnDesktop(tester, formatAnswer);
      final copied = clipboardOf(tester);

      await dragOver(
        tester,
        startOfWords('dart format lib/example.dart'),
        endOfWords('dart format lib/example.dart'),
      );
      await pressCopy(tester);

      expect(copied, ['dart format lib/example.dart']);
    },
    variant: desktop,
  );

  testWidgets(
    "Given v1 open on the phone, its sheet on your note n4 holding its agent's reply of thirty paragraphs, "
    'and the sheet scrolled to its foot, '
    "when you long-press paragraph 30's number, drag to the paragraph's start and copy, "
    'then the clipboard holds "Paragraph 30".',
    (tester) async {
      await startPhoneWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
          view: n4LongReplyAlone,
        ),
        webWith(n4: n4OnPhone),
      );
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);
      await openThreads(tester);
      await tester.tap(n4Row);
      await letPageSettle(tester);
      final scroll = tester.state<ScrollableState>(talkIn(theSheet)).position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await settle(tester);
      final copied = clipboardOf(tester);

      await pressNumberThenDragToStart(
        tester,
        'Paragraph 30:',
        within: theSheet,
      );

      expect(copied, ['Paragraph 30']);
    },
  );

  testWidgets(
    "Given P8 open on the phone, its thread holding your note, its patch and twenty-one replies of Design pages', "
    'and the decision scrolled to its foot, '
    "when you long-press reply 18's number, drag to the reply's start and copy, "
    'then the clipboard holds "Reply 18".',
    (tester) async {
      await showPhoneDecision(
        tester,
        DecisionsPage.backend(views: {DecisionsPage.p8.id: p8LongThread}),
        DecisionsPage.p8.id,
      );
      await scrollToFoot(tester, find.byType(DecisionScreen));
      final copied = clipboardOf(tester);

      await pressNumberThenDragToStart(
        tester,
        'Reply 18:',
        within: find.descendant(
          of: find.byType(DecisionScreen),
          matching: find.byType(DecisionThread),
        ),
      );

      expect(copied, ['Reply 18']);
    },
  );
}
