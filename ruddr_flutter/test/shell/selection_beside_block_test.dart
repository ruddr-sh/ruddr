import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../support/app.dart' show FakeFrame;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show showDecision;
import '../support/fixtures.dart' show Projects;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart'
    show cardOf, lineOf, startThreaded, tapThenSettle;
import 'copy_test.dart' show pressCopy;
import 'formatted_bubble_test.dart' show scrollerOf;
import 'page_margin_test.dart' show n4Card, webWith;
import 'selection_drag_test.dart' show desktop, openOnDesktop;
import 'selection_scroll_test.dart' show dragOver, endOfWords, startOfWords;
import 'selection_threads_test.dart'
    show decisionScroll, decisionThread, formatAnswer, pageMargin;
import 'team_lines_test.dart' show clipboardOf;

// A drag pressed beside a scroll view in a message, as a code block's or a
// table's, takes the scroll view's place by the rows first, then the
// columns, as a text's selection takes a point beside it (A266): one below
// the block and left of it comes after the block, never before it, in
// every thread the app draws (checks.md, *A rule for every place is
// checked in each*): a chat's, a thread of it, a page's note's and a
// decision's.

/// An agent's words that format the example: a command on a line of its
/// own in a code block, between two paragraphs.
const formatWords =
    'Format the example first.\n\n'
    '```text\ndart format lib/example.dart\n```\n\n'
    'The example is ready to read.';

/// Where a press stands just left of the scroll view in [thread] that
/// holds [block], a code block's or a table's, and of the start of the
/// words [under] on their row below it.
Offset leftOfBlock(
  WidgetTester tester, {
  required Finder thread,
  required String block,
  required String under,
}) {
  final scroller = find
      .ancestor(
        of: find.descendant(
          of: thread,
          matching: find.textContaining(block, findRichText: true),
        ),
        matching: find.byType(SingleChildScrollView),
      )
      .first;
  final row = startOfWords(under, within: thread);
  return Offset(math.min(tester.getRect(scroller).left, row.dx) - 2, row.dy);
}

void main() {
  readsSemantics();

  group(
    'Given Search on the desktop, its answer a one-line command in a code block between two paragraphs,',
    () {
      testWidgets(
        'when you press just left of the block, on the row of the paragraph under it, drag to the end of "The example" and copy, '
        'then the clipboard holds "The example".',
        (tester) async {
          await openOnDesktop(tester, formatAnswer);
          final copied = clipboardOf(tester);
          final press = Offset(
            tester.getRect(scrollerOf('dart format lib/example.dart')).left - 1,
            startOfWords('The example is ready to read.').dy,
          );

          await dragOver(tester, press, endOfWords('The example'));
          await pressCopy(tester);

          expect(copied, ['The example']);
        },
        variant: desktop,
      );

      testWidgets(
        "when you drag from the first paragraph's start to just left of the block, on the row of the paragraph under it, and copy, "
        'then the clipboard holds the first paragraph and the command.',
        (tester) async {
          await openOnDesktop(tester, formatAnswer);
          final copied = clipboardOf(tester);
          final end = Offset(
            tester.getRect(scrollerOf('dart format lib/example.dart')).left - 1,
            startOfWords('The example is ready to read.').dy,
          );

          await dragOver(
            tester,
            startOfWords('Format the example first.'),
            end,
          );
          await pressCopy(tester);

          expect(copied, [
            'Format the example first.\ndart format lib/example.dart',
          ]);
        },
        variant: desktop,
      );

      testWidgets(
        'when you press inside the command, at "lib", drag to its end and copy, '
        'then the clipboard holds "lib/example.dart".',
        (tester) async {
          await openOnDesktop(tester, formatAnswer);
          final copied = clipboardOf(tester);

          await dragOver(
            tester,
            startOfWords('lib/example.dart'),
            endOfWords('dart format lib/example.dart'),
          );
          await pressCopy(tester);

          expect(copied, ['lib/example.dart']);
        },
        variant: desktop,
      );
    },
  );

  testWidgets(
    'Given Search on the desktop, its answer a table between two paragraphs, '
    'when you press just left of the table, on the row of the paragraph under it, drag to the end of "Continue" and copy, '
    'then the clipboard holds "Continue".',
    (tester) async {
      await openOnDesktop(tester, [
        AgentMessage(
          id: 'table',
          messageId: 'table',
          at: DateTime(2026, 11, 6, 14),
          text:
              'See the table.\n\n'
              '| Command | Result |\n'
              '|---|---|\n'
              '| Check spacing | Ready |\n\n'
              'Continue from here.',
        ),
      ]);
      final copied = clipboardOf(tester);
      final press = leftOfBlock(
        tester,
        thread: find.byType(ThreadView),
        block: 'Check spacing',
        under: 'Continue from here.',
      );

      await dragOver(tester, press, endOfWords('Continue'));
      await pressCopy(tester);

      expect(copied, ['Continue']);
    },
    variant: desktop,
  );

  testWidgets(
    "Given Design pages on the desktop, its thread A context with no window open in the panel, its agent's last reply the command that formats the example in a code block between two paragraphs, "
    'when you press just left of the block, on the row of the paragraph under it, drag to the end of "The example" and copy, '
    'then the clipboard holds "The example".',
    (tester) async {
      await startThreaded(
        tester,
        FakeBackend(
          chats: [Threaded.chat],
          projects: Projects.all,
          threads: {Threaded.chat.id: Threaded.items},
          chatThreads: {Threaded.chat.id: Threaded.threads},
          threadItems: {
            ...Threaded.threadItems,
            Threaded.context.id: [
              ...Threaded.threadItems[Threaded.context.id]!,
              AgentMessage(
                id: 'thread:1:m3',
                at: Threaded.at(15, 22),
                text: formatWords,
              ),
            ],
          },
        ),
      );
      await tapThenSettle(tester, lineOf(Threaded.context));
      final card = cardOf(Threaded.context);
      final copied = clipboardOf(tester);
      final press = leftOfBlock(
        tester,
        thread: card,
        block: 'dart format lib/example.dart',
        under: 'The example is ready to read.',
      );

      await dragOver(tester, press, endOfWords('The example', within: card));
      await pressCopy(tester);

      expect(copied, ['The example']);
    },
    variant: desktop,
  );

  testWidgets(
    "Given v1 open on the desktop, given the window, its note n4's thread whole in the margin, its agent's reply the command that formats the example in a code block between two paragraphs, "
    'when you press just left of the block, on the row of the paragraph under it, drag to the end of "The example" and copy, '
    'then the clipboard holds "The example".',
    (tester) async {
      final web = webWith()
        ..notePlaces['n4'] = const Rect.fromLTWH(98, 400, 592, 22);
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
          view: AgentPageView(
            page: PagesPage.id,
            version: 1,
            file: PagesPage.file,
            thread: [
              PagesPage.n4,
              PageEntry(
                kind: PageEntryKind.reply,
                id: 'n5',
                note: 'n4',
                at: DateTime(2026, 11, 6, 16),
                words: formatWords,
              ),
            ],
          ),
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
      final press = leftOfBlock(
        tester,
        thread: pageMargin,
        block: 'dart format lib/example.dart',
        under: 'The example is ready to read.',
      );

      await dragOver(
        tester,
        press,
        endOfWords('The example', within: pageMargin),
      );
      await pressCopy(tester);

      expect(copied, ['The example']);
    },
    variant: desktop,
  );

  testWidgets(
    "Given P8 open in the panel on the desktop, scrolled to its thread's foot, its last reply the command that formats the example in a code block between two paragraphs, "
    'when you press just left of the block, on the row of the paragraph under it, drag to the end of "The example" and copy, '
    'then the clipboard holds "The example".',
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          views: {
            DecisionsPage.p8.id: DecisionsPage.p8Thread.copyWith(
              thread: [
                ...DecisionsPage.p8Thread.thread,
                DecisionEntry(
                  kind: DecisionEntryKind.reply,
                  id: 'r1',
                  at: DateTime(2026, 11, 6, 16),
                  text: formatWords,
                ),
              ],
            ),
          },
        ),
        DecisionsPage.p8.id,
        frame: FakeFrame(),
      );
      final scroll = decisionScroll(tester);
      scroll.jumpTo(scroll.maxScrollExtent);
      await settle(tester);
      final copied = clipboardOf(tester);
      final press = leftOfBlock(
        tester,
        thread: decisionThread,
        block: 'dart format lib/example.dart',
        under: 'The example is ready to read.',
      );

      await dragOver(
        tester,
        press,
        endOfWords('The example', within: decisionThread),
      );
      await pressCopy(tester);

      expect(copied, ['The example']);
    },
    variant: desktop,
  );
}
