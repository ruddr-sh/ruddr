import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'page_pane_test.dart' show sendNote;

// A note on a page's question keeps where you clicked in its element (A53),
// as a note on the page keeps its own.

/// The page telling the window you clicked the Decisions view row of its
/// built list to note it, at its Try it state: P10's element, the list,
/// holds the row.
const decisionsViewRowClicked = PageNoteClick(
  path: '#built > li:nth-child(3)',
  tag: 'li',
  text: 'Decisions view',
  rect: Rect.fromLTWH(160, 120, 600, 22),
  viewport: Size(904, 720),
  address: '#d-tryit',
  name: 'Try it',
  question: '209',
);

void main() {
  group(
    "Given the page's v2 seen, and the Decisions view row of P10's built list clicked to note at the page's Try it state,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p10],
        );
        web = FakePageWeb();
      });

      testWidgets(
        'when words are sent, '
        "then the note goes to P10's question with the row: its path, its words, the page's address and v2, the version you saw.",
        (tester) async {
          await startWithPage(tester, backend, web);
          await openPageIn(tester);
          web.shown
            ..tell(const PageAt(address: '#d-tryit', name: 'Try it'))
            ..tell(decisionsViewRowClicked);
          await letPageSettle(tester);

          await sendNote(tester, 'What opens when clicking here?');

          final (decision, entry) = backend.decided.single;
          expect(
            (
              decision,
              entry.pin,
              entry.path,
              entry.element,
              entry.address,
              entry.pageVersion,
            ),
            (
              PagesPage.p10.id,
              'q',
              '#built > li:nth-child(3)',
              'Decisions view',
              '#d-tryit',
              2,
            ),
          );
        },
      );

      testWidgets(
        'when words are sent and P10 is opened from Threads, '
        "then P10's thread shows your note on the row, as a note's card does.",
        (tester) async {
          await startWithPage(tester, backend, web);
          await openPageIn(tester);
          web.shown
            ..tell(const PageAt(address: '#d-tryit', name: 'Try it'))
            ..tell(decisionsViewRowClicked);
          await letPageSettle(tester);

          await sendNote(tester, 'What opens when clicking here?');
          await openThreads(tester);
          await tester.tap(inPage(find.text('P10 · ${PagesPage.p10Question}')));
          await letPageSettle(tester);

          expect(
            find.descendant(
              of: find.byType(DecisionThread),
              matching: find.text('On “Decisions view”'),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );
}
