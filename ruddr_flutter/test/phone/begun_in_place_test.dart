import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show NewNoteCard, onLineOf, noteTitleOf;
import 'package:ruddr_flutter/src/shell/thread_row.dart' show ThreadRow;

import '../shell/begun_in_place_test.dart'
    show headingClicked, ruleClickedAt, why;
import '../shell/begun_stays_test.dart' show ruleStands;
import '../shell/page_pane_test.dart' show pageWords, ruleClicked;
import '../shell/review_notes_test.dart' show line42, line44;
import '../support/app.dart';
import '../support/begun.dart' show heldIn;
import '../support/begun_in_review.dart' show saidOn;
import '../support/begun_rows.dart';
import '../support/code_read.dart';
import '../support/files_fixtures.dart' show newNoteCard;
import '../support/issue_threads.dart' show backendOn;
import '../support/keys.dart' show findTip;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_issues.dart'
    show
        goBack,
        noteOnPhone,
        openLocalDatabaseOnPhone,
        sheetWords,
        threadsSheet;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/threads.dart' show tapThenSettle;
import 'code_hold_test.dart' show dragOnTo, holdOn, lift;
import 'file_note_lines_test.dart' show beginNote, openMooring100;
import 'files_test.dart' show fileScreen, inFileScreen, inFileSheet;
import 'review_phone_test.dart' show phoneThreads;

// On the phone too, a note you begin stays on what you began it on (A704;
// design page 142): its lines ringed, a tap on them opening its box in the
// sheet, and its row in the sheet's threads.

/// The rows of threads that stand in [place], each by what it's on and where it
/// stands.
List<String> rowsIn(WidgetTester tester, Finder place) => [
  for (final row in tester.widgetList<ThreadRow>(
    find.descendant(of: place, matching: find.byType(ThreadRow)),
  ))
    '${row.text} · ${row.on}',
];

void main() {
  readsSemantics();

  group(
    'Given "$why" begun on the picker\'s line 42 in the review on the phone, its sheet put away,',
    () {
      Finder field() => inReviewSheet(find.byType(EditableText));

      Future<void> begin(WidgetTester tester) async {
        await openReviewOnPhone(tester, ReviewPage.backend());
        await openOnPhone(tester, 'picker.dart');
        await lift(tester, await holdOn(tester, phoneText(line42.trim())));
        await tester.enterText(field(), why);
        await tester.pump(draftPause);
        await deliver(tester);
        await goBack(tester);
      }

      testWidgets('when line 42 is tapped, '
          'then its box is in the sheet, as you left it.', (tester) async {
        await begin(tester);

        await tester.tap(phoneText(line42.trim()));
        await letPageSettle(tester);

        expect(
          (on: saidOn(tester, reviewSheet), words: heldIn(tester, field())),
          (on: 'picker.dart 42', words: why),
        );
      });

      testWidgets('when a finger is held on line 44 and lifted, '
          'then its box is empty, a line over it saying where the other is.', (
        tester,
      ) async {
        await begin(tester);

        await lift(tester, await holdOn(tester, phoneText(line44.trim())));

        expect(
          (
            words: heldIn(tester, field()),
            over: begunElsewhereIn(tester, reviewSheet),
          ),
          (words: '', over: 'Begun on line 42: $why'),
        );
      });

      testWidgets(
        'when a finger held on line 42 is dragged down to line 44 and lifted, '
        'then the box on those lines has the words, and nothing is said.',
        (tester) async {
          await begin(tester);

          final finger = await holdOn(tester, phoneText(line42.trim()));
          await dragOnTo(tester, finger, phoneText(line44.trim()));
          await lift(tester, finger);

          expect(
            (
              on: saidOn(tester, reviewSheet),
              words: heldIn(tester, field()),
              over: begunElsewhereIn(tester, reviewSheet),
            ),
            (on: 'picker.dart 42–44', words: why, over: null),
          );
        },
      );

      testWidgets(
        'when a finger is held on line 44 and lifted, and Bring here tapped, '
        'then the words are in its box, and no line over it.',
        (tester) async {
          await begin(tester);
          await lift(tester, await holdOn(tester, phoneText(line44.trim())));

          await bringHere(tester, reviewSheet);

          expect(
            (
              words: heldIn(tester, field()),
              over: begunElsewhereIn(tester, reviewSheet),
            ),
            (words: why, over: null),
          );
        },
      );

      testWidgets('when Threads is tapped, '
          'then its row stands first in the list, Begun.', (tester) async {
        await begin(tester);

        await tester.tap(phoneThreads);
        await letPageSettle(tester);

        expect(
          rowsIn(tester, reviewList).first,
          '$why · Line 42, picker.dart, Begun',
        );
      });

      testWidgets('when its row in the list is tapped, '
          'then its box is in the sheet, as you left it.', (tester) async {
        await begin(tester);
        await tester.tap(phoneThreads);
        await letPageSettle(tester);

        await tester.tap(inReviewList(find.byType(ThreadRow)).first);
        await letPageSettle(tester);

        expect(heldIn(tester, field()), why);
      });
    },
  );

  group(
    "Given \"Too hard?\" begun on the decisions page's rule on the phone, its sheet put away,",
    () {
      late FakePageWeb web;

      setUp(() => web = FakePageWeb());

      final rule = noteTitleOf(PagesPage.ruleText, PagesPage.rulePath, null);

      Future<void> begin(WidgetTester tester) async {
        await startPhoneWithPage(tester, PagesPage.backend(), web);
        await showChat(tester, PagesPage.chat.id);
        await openPageIn(tester);
        web.shown.tell(ruleClicked());
        await letPageSettle(tester);
        await tester.enterText(pageWords, 'Too hard?');
        await tester.pump(draftPause);
        await deliver(tester);
        await goBack(tester);
      }

      testWidgets("when the page's threads are opened, "
          "then its row stands among them, saying what it's on.", (
        tester,
      ) async {
        await begin(tester);

        await openThreads(tester);

        expect(
          rowsIn(tester, theSheet),
          contains('Too hard? · ${onLineOf(rule, '')}'),
        );
      });

      testWidgets("when the page's threads are opened and its row tapped, "
          'then its box is in the sheet, as you left it.', (tester) async {
        await begin(tester);
        await openThreads(tester);

        await tester.tap(
          find.descendant(of: theSheet, matching: find.text('Too hard?')),
        );
        await letPageSettle(tester);
        ruleStands(web);
        await letPageSettle(tester);

        expect(heldIn(tester, pageWords), 'Too hard?');
      });

      testWidgets(
        "when its row in the page's threads is tapped, and the sheet put away before the page says where the rule stands, "
        'then its box stays closed.',
        (tester) async {
          await begin(tester);
          await openThreads(tester);
          web.shown.holdsPlaces = true;
          await tester.tap(
            find.descendant(of: theSheet, matching: find.text('Too hard?')),
          );
          await letPageSettle(tester);

          await goBack(tester);
          web.shown
            ..holdsPlaces = false
            ..tellPlaces();
          await letPageSettle(tester);
          ruleStands(web);
          await letPageSettle(tester);

          expect(find.byType(NewNoteCard), findsNothing);
        },
      );

      testWidgets('when the heading over the rules is long-pressed, '
          'then its box is empty, a line over it saying where the other is.', (
        tester,
      ) async {
        await begin(tester);

        web.shown.tell(headingClicked());
        await letPageSettle(tester);

        expect(
          (
            words: heldIn(tester, pageWords),
            over: begunElsewhereIn(tester, find.byType(NewNoteCard)),
          ),
          (words: '', over: 'Begun on “$rule”: Too hard?'),
        );
      });
    },
  );

  testWidgets(
    'Given "Too hard?" begun on the phone on the rule in The code at Today, a drawing of a page made from the kit, its sheet put away, '
    "when Reading a change is picked in The code, then The path's own Today, and its row in the page's threads is tapped, "
    'then The code is at Today again, and its box is in the sheet, as you left it.',
    (tester) async {
      final web = FakePageWeb()..drawsTwo();
      await startPhoneWithPage(tester, PagesPage.backend(), web);
      await showChat(tester, PagesPage.chat.id);
      await openPageIn(tester);
      web.shown.tell(
        ruleClickedAt('#code-a', name: 'Today', takesIn: const []),
      );
      await letPageSettle(tester);
      await tester.enterText(pageWords, 'Too hard?');
      await tester.pump(draftPause);
      await deliver(tester);
      await goBack(tester);

      web.shown
        ..picks('#code-b', name: 'Reading a change')
        ..picks('#path-a', name: 'Today');
      await letPageSettle(tester);
      await openThreads(tester);
      await tester.tap(
        find.descendant(of: theSheet, matching: find.text('Too hard?')),
      );
      await letPageSettle(tester);
      ruleStands(web);
      await letPageSettle(tester);

      expect(
        (
          state: web.shown.stateOf(PagesPage.rulePath),
          words: heldIn(tester, pageWords),
        ),
        (state: '#code-a', words: 'Too hard?'),
      );
    },
  );

  testWidgets(
    'Given "Too hard?" begun on the phone on the heading over the rules of a page made from the kit, in none of its drawings, its sheet put away, '
    "when Reading a change is picked in The code, and the note's row in the page's threads is tapped, "
    "then its box is in the sheet, as you left it, and the page isn't loaded again.",
    (tester) async {
      final web = FakePageWeb()..drawsTwo();
      await startPhoneWithPage(tester, PagesPage.backend(), web);
      await showChat(tester, PagesPage.chat.id);
      await openPageIn(tester);
      web.shown.tell(headingClicked(inNoDrawing: true));
      await letPageSettle(tester);
      await tester.enterText(pageWords, 'Too hard?');
      await tester.pump(draftPause);
      await deliver(tester);
      await goBack(tester);
      final loads = web.shown.loads.length;

      web.shown.picks('#code-b', name: 'Reading a change');
      await letPageSettle(tester);
      await openThreads(tester);
      await tester.tap(
        find.descendant(of: theSheet, matching: find.text('Too hard?')),
      );
      await letPageSettle(tester);
      ruleStands(web);
      await letPageSettle(tester);

      expect(
        (
          words: heldIn(tester, pageWords),
          loadsMore: web.shown.loads.length - loads,
        ),
        (words: 'Too hard?', loadsMore: 0),
      );
    },
  );

  group(
    'Given "Still in use?" begun on mooring 100 of moorings.dart on the phone, its sheet put away,',
    () {
      late FakeBackend backend;

      setUp(() => backend = mooringsOnDisk(from: 60));

      Finder words() => inFileSheet(find.byType(EditableText)).last;

      Future<void> begin(WidgetTester tester) async {
        await openMooring100(tester, backend);
        await beginNote(tester, 'Still in use?');
        await goBack(tester);
      }

      testWidgets('when mooring 100 is tapped, '
          'then its box is in the sheet, as you left it.', (tester) async {
        await begin(tester);

        await tester.tap(inFileScreen(lineTextReading(mooring(100))));
        await letPageSettle(tester);

        expect(heldIn(tester, words()), 'Still in use?');
      });

      testWidgets('when mooring 101 is long-pressed, '
          'then its box is empty, a line over it saying where the other is.', (
        tester,
      ) async {
        await begin(tester);

        await tester.longPress(inFileScreen(lineTextReading(mooring(101))));
        await letPageSettle(tester);

        expect(
          (
            words: heldIn(tester, words()),
            over: begunElsewhereIn(tester, newNoteCard),
          ),
          (words: '', over: 'Begun on line 100: Still in use?'),
        );
      });

      testWidgets(
        'when a finger held on mooring 100 is dragged down to mooring 101 and lifted, '
        'then the box on both has the words, and nothing is said.',
        (tester) async {
          await begin(tester);

          final finger = await holdOn(
            tester,
            inFileScreen(lineTextReading(mooring(100))),
          );
          await dragOnTo(
            tester,
            finger,
            inFileScreen(lineTextReading(mooring(101))),
          );
          await lift(tester, finger);

          expect(
            (
              words: heldIn(tester, words()),
              over: begunElsewhereIn(tester, newNoteCard),
            ),
            (words: 'Still in use?', over: null),
          );
        },
      );

      testWidgets("when the file's threads are opened, "
          'then its row stands among them.', (tester) async {
        await begin(tester);

        await tapThenSettle(tester, inFileScreen(findTip('Threads')));

        expect(rowsIn(tester, fileScreen), [
          'Still in use? · ${onLineOf('moorings.dart 100', '')}',
        ]);
      });
    },
  );

  group(
    'Given "Which build?" begun on "socket path" in issue #6150 on the phone, its sheet put away,',
    () {
      Future<void> begin(WidgetTester tester) async {
        await openLocalDatabaseOnPhone(
          tester,
          backendOn(chat: HarborAsk.releaseNotes.id),
        );
        await noteOnPhone(tester, 'socket path');
        await tester.enterText(sheetWords, 'Which build?');
        await tester.pump(draftPause);
        await deliver(tester);
        await goBack(tester);
      }

      testWidgets('when "Windows" is held and Note tapped, '
          'then its box is empty, a line over it saying where the other is.', (
        tester,
      ) async {
        await begin(tester);

        await noteOnPhone(tester, 'Windows');

        expect(
          (
            words: heldIn(tester, sheetWords),
            over: begunElsewhereIn(tester, threadsSheet),
          ),
          (words: '', over: 'Begun on “socket path”: Which build?'),
        );
      });

      testWidgets('when "Windows" is held, Note tapped and Bring here tapped, '
          'then its box holds the words, and nothing is said.', (tester) async {
        await begin(tester);
        await noteOnPhone(tester, 'Windows');

        await bringHere(tester, threadsSheet);

        expect(
          (
            words: heldIn(tester, sheetWords),
            over: begunElsewhereIn(tester, threadsSheet),
          ),
          (words: 'Which build?', over: null),
        );
      });

      testWidgets('when "The socket path is too long" is held and Note tapped, '
          'then its box has the words, and nothing is said.', (tester) async {
        await begin(tester);

        await noteOnPhone(tester, 'The socket path is too long');

        expect(
          (
            words: heldIn(tester, sheetWords),
            over: begunElsewhereIn(tester, threadsSheet),
          ),
          (words: 'Which build?', over: null),
        );
      });
    },
  );
}
