import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageQuestionShows;
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/decision_panel.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_margin_test.dart' show newNoteCard;
import 'page_pane_test.dart' show sendNote, threadOn;

// A note on any element starts its own thread, a question's element
// included (the owner, 2026-11-25; decisions.md): it is the page's note,
// in the margin, and the question's thread takes only what you write on
// the question itself.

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
);

void main() {
  readsSemantics();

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

      Future<void> click(WidgetTester tester) async {
        await startWithPage(tester, backend, web);
        await openPageIn(tester);
        web.shown
          ..tell(const PageAt(address: '#d-tryit', name: 'Try it'))
          ..tell(decisionsViewRowClicked);
        await letPageSettle(tester);
      }

      testWidgets('when it is clicked, '
          "then the new note's card names no question it goes to.", (
        tester,
      ) async {
        await click(tester);

        expect(
          find.descendant(
            of: newNoteCard,
            matching: find.textContaining('P10'),
          ),
          findsNothing,
        );
      });

      testWidgets(
        'when words are sent, '
        "then the note is the page's, on the row: its path, its words, the page's address and v2, the version you saw.",
        (tester) async {
          await click(tester);

          await sendNote(tester, 'What opens when clicking here?');

          final (page, entry) = backend.pageNotes.single;
          expect(
            (
              page,
              entry.kind,
              entry.path,
              entry.text,
              entry.address,
              entry.version,
              entry.words,
            ),
            (
              PagesPage.id,
              PageEntryKind.note,
              '#built > li:nth-child(3)',
              'Decisions view',
              '#d-tryit',
              2,
              'What opens when clicking here?',
            ),
          );
        },
      );

      testWidgets('when words are sent, '
          "then P10's thread doesn't gain them.", (tester) async {
        await click(tester);

        await sendNote(tester, 'What opens when clicking here?');

        expect(backend.decided, isEmpty);
      });

      testWidgets(
        'when words are sent, '
        "then the margin shows the note's own thread on the row, and no question's.",
        (tester) async {
          await click(tester);

          await sendNote(tester, 'What opens when clicking here?');

          expect(
            (
              note: threadOn('Decisions view').evaluate().length,
              question: find.byType(DecisionThread).evaluate().length,
            ),
            (note: 1, question: 0),
          );
        },
      );
    },
  );

  testWidgets("Given the page's v2 seen, P10 open beside it in the margin, "
      'when What does it hold? is written in its field and Send clicked, '
      "then it goes to P10's thread, as a note on its question.", (
    tester,
  ) async {
    final backend = PagesPage.backend(
      row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
      view: PagesPage.v2,
      questions: [PagesPage.p10],
    );
    await startWithPage(tester, backend, FakePageWeb());
    await openPageIn(tester, shows: PageQuestionShows(PagesPage.p10.id));

    await writeInDecision(tester, 'What does it hold?');
    await clickFoot(tester, 'Send');

    final (decision, entry) = backend.decided.single;
    expect(
      (decision, entry.kind, entry.pin, entry.text),
      (PagesPage.p10.id, DecisionEntryKind.note, 'q', 'What does it hold?'),
    );
  });
}
