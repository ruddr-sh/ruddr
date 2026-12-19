import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show SheetThread;
import 'package:ruddr_flutter/src/theme/motion.dart' show Motion;

import '../support/motion.dart' show midMotion, motionLimit;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import 'review_phone_test.dart' show phoneThreads, sheetSendNotes;
import '../support/keys.dart' show findTip;

// Note on the phone (review.md, round 4's *Note*; A159): its review's app
// bar has Note, its icon with its tip, which opens a note on the review
// itself at the top of the sheet's threads; and the sheet lists a
// review's threads in their groups, Waiting on you, then Answered, as its
// list's Threads does.

/// Note, in the review's app bar.
Finder get phoneNote => inReview(findTip('Note'));

/// The new note's box in the review's sheet.
Finder get boxInSheet =>
    inReviewSheet(find.bySemanticsLabel(RegExp('^A new note')));

/// The review's sheet's own scroll: its list's, the first, around the
/// fields' own in its rows and its box.
ScrollPosition sheetScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: inReviewSheet(find.byType(CustomScrollView)),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

/// [count] notes on the review itself, the first at 13:01, each a minute
/// after the one before, their words "Question 1 about the review." on.
List<PageEntry> notesOnTheReview(int count) => [
  for (var number = 1; number <= count; number++)
    PageEntry(
      kind: PageEntryKind.note,
      at: DateTime(2026, 11, 6, 13, number),
      id: 'q$number',
      note: 'q$number',
      words: 'Question $number about the review.',
      path: 'review',
    ),
];

/// Taps Threads in the review's app bar and scrolls its sheet to its
/// foot, and waits out what that moves.
Future<void> scrollThreadsToFoot(WidgetTester tester) async {
  await tester.tap(phoneThreads);
  await letPageSettle(tester);
  final scroll = sheetScroll(tester);
  scroll.jumpTo(scroll.maxScrollExtent);
  await letPageSettle(tester);
}

/// Every text of the review's sheet, in its order.
List<String> sheetTexts(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(inReviewSheet(find.byType(Text))))
    text.data ?? text.textSpan!.toPlainText(),
];

void main() {
  readsSemantics();

  testWidgets(
    'Given Design pages open on the phone, twenty notes on the review itself, its sheet on Threads scrolled to their foot, '
    'when Note is tapped and what it moves settles, '
    "then the new note's box shows at the sheet's top, taking what you type, within the motion limit.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(view: ReviewPage.viewOf(notesOnTheReview(20))),
      );
      await scrollThreadsToFoot(tester);
      final foot = sheetScroll(tester).pixels;
      final clock = tester.binding.clock;
      final tapped = clock.now();

      await tester.tap(phoneNote);
      await tester.pump();
      await tester.pumpAndSettle(const Duration(milliseconds: 16));
      final took = clock.now().difference(tapped);

      final field = find.descendant(
        of: boxInSheet,
        matching: find.byType(EditableText),
      );
      expect(
        (
          scrolled: foot > Motion.landingGlide,
          top: sheetScroll(tester).pixels,
          shows: field.hitTestable().evaluate().length,
          focused: tester.widget<EditableText>(field).focusNode.hasPrimaryFocus,
          withinLimit: took <= motionLimit,
        ),
        (scrolled: true, top: 0, shows: 1, focused: true, withinLimit: true),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, twenty notes on the review itself, its sheet on Threads scrolled to their foot, '
    'when Note is tapped, '
    "then the sheet glides to its top, within the motion limit.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(view: ReviewPage.viewOf(notesOnTheReview(20))),
      );
      await scrollThreadsToFoot(tester);
      final foot = sheetScroll(tester).pixels;

      await tester.tap(phoneNote);
      await tester.pump();
      await tester.pump(midMotion);
      final midway = sheetScroll(tester).pixels;
      await tester.pump(motionLimit - midMotion);
      final atLimit = sheetScroll(tester).pixels;

      expect(
        (midway: 0 < midway && midway < foot, atLimit: atLimit),
        (midway: true, atLimit: 0),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone under reduced motion, twenty notes on the review itself, its sheet on Threads scrolled to their foot, '
    'when Note is tapped, '
    "then in the next frame the sheet is at its top, the new note's box shown there.",
    (tester) async {
      setReducedMotion(tester);
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(view: ReviewPage.viewOf(notesOnTheReview(20))),
      );
      await scrollThreadsToFoot(tester);
      final foot = sheetScroll(tester).pixels;

      await tester.tap(phoneNote);
      await tester.pump();

      expect(
        (
          scrolled: foot > 0,
          top: sheetScroll(tester).pixels,
          box: boxInSheet.hitTestable().evaluate().length,
        ),
        (scrolled: true, top: 0, box: 1),
      );
    },
  );

  group(
    'Given Design pages open on the phone, your note on the review’s lines 42 to 43 waiting for Send notes,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note]),
        ),
      );

      testWidgets(
        'when Open review and Note are tapped, '
        'then the sheet comes up with a new note on the review at the top of its threads, above your note on lines 42 to 43.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(phoneNote);
          await letPageSettle(tester);

          expect(
            (
              on: find
                  .descendant(
                    of: boxInSheet,
                    matching: find.text('On “the review”'),
                  )
                  .evaluate()
                  .length,
              above:
                  tester.getBottomLeft(boxInSheet).dy <=
                  tester
                      .getTopLeft(
                        inReviewSheet(find.text(ReviewPage.note.words!)),
                      )
                      .dy,
            ),
            (on: 1, above: true),
          );
        },
      );

      testWidgets(
        'when Open review and Note are tapped, and a note is written and sent, '
        'then the server keeps it on the review itself, with no lines and no commit.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(phoneNote);
          await letPageSettle(tester);
          await tester.enterText(
            find.descendant(
              of: boxInSheet,
              matching: find.byType(EditableText),
            ),
            'Split it in two?',
          );
          await tester.pump();
          await tester.tap(
            find.descendant(
              of: boxInSheet,
              matching: find.bySemanticsLabel('Send'),
            ),
          );
          await letPageSettle(tester);

          expect(
            [
              for (final (page, entry) in backend.pageNotes)
                (page, entry.path, entry.address, entry.words),
            ],
            [(ReviewPage.id, 'review', null, 'Split it in two?')],
          );
        },
      );

      testWidgets(
        'when Open review and Note are tapped, and a note is written and sent, '
        'then the sheet shows its thread, with its words.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(phoneNote);
          await letPageSettle(tester);
          await tester.enterText(
            find.descendant(
              of: boxInSheet,
              matching: find.byType(EditableText),
            ),
            'Split it in two?',
          );
          await tester.pump();
          await tester.tap(
            find.descendant(
              of: boxInSheet,
              matching: find.bySemanticsLabel('Send'),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              threads: [
                for (final each in tester.widgetList<SheetThread>(
                  inReviewSheet(find.byType(SheetThread)),
                ))
                  each.note,
              ].join(', '),
              words: find
                  .descendant(
                    of: inReviewSheet(find.byType(SheetThread)),
                    matching: find.textContaining('Split it in two?'),
                  )
                  .evaluate()
                  .length,
            ),
            (threads: backend.pageNotes.single.$2.note!, words: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open on the phone, its review's notes all sent, your note on the review itself, "
    "when Open review, Threads and its row are tapped, "
    'then the sheet names its thread your note on the review.',
    (tester) async {
      final backend = ReviewPage.backend(
        row: ReviewPage.row.copyWith(sentUpTo: 9),
        view: ReviewPage.viewOf([ReviewPage.itselfNote]),
      );
      await openReviewOnPhone(tester, backend);

      await tester.tap(phoneThreads);
      await letPageSettle(tester);
      await tester.tap(inReviewSheet(find.text(ReviewPage.itselfNote.words!)));
      await letPageSettle(tester);

      expect(
        inReviewSheet(
          find.bySemanticsLabel(RegExp('^Your note on the review')),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, your note on the review’s lines 42 to 43 waiting for Send notes, '
    'when Open review and Threads are tapped, and then Note, '
    "then your note's row glides down from Send notes as the box opens in, within the motion limit.",
    (tester) async {
      final backend = ReviewPage.backend(
        view: ReviewPage.viewOf([ReviewPage.note]),
      );
      await openReviewOnPhone(tester, backend);
      await tester.tap(phoneThreads);
      await letPageSettle(tester);
      final row = inReviewSheet(find.text(ReviewPage.note.words!));
      double gap() =>
          tester.getTopLeft(row).dy - tester.getTopLeft(sheetSendNotes).dy;
      final before = gap();

      await tester.tap(phoneNote);
      await tester.pump();
      await tester.pump(midMotion);
      final midway = gap();
      await tester.pump(motionLimit - midMotion);
      final atLimit = gap();
      await letPageSettle(tester);
      final settled = gap();

      expect(
        (midway: before < midway && midway < settled, atLimit: atLimit),
        (midway: true, atLimit: settled),
      );
    },
  );

  testWidgets(
    "Given Design pages open on the phone, its review's notes all sent, your note on the review itself with its agent's reply, and your note on the removed line 12 with none, "
    'when Open review and Threads are tapped, '
    'then the sheet lists the review waiting on you, then line 12 answered.',
    (tester) async {
      final backend = ReviewPage.backend(
        row: ReviewPage.row.copyWith(sentUpTo: 9),
        view: ReviewPage.viewOf([
          ReviewPage.itselfNote,
          ReviewPage.itselfReply,
          ReviewPage.removedNote,
        ]),
      );
      await openReviewOnPhone(tester, backend);

      await tester.tap(phoneThreads);
      await letPageSettle(tester);

      expect(sheetTexts(tester), [
        'Threads  2',
        'WAITING ON YOU',
        '1',
        ReviewPage.itselfNote.words,
        '1 reply',
        'On “the review”',
        'ANSWERED',
        '1',
        ReviewPage.removedNote.words,
        'On “picker.dart 12”',
      ]);
    },
  );
}
