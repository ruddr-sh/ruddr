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
import 'review_phone_test.dart' show phoneThreads, listSendNotes;
import '../support/keys.dart' show findTip;

// Note on the phone (review.md, round 4's *Note*; A159): its review's app
// bar has Note, its icon with its tip, which opens a note on the review
// itself first in its list's Threads, the one list of them (A500), as on
// the desktop.

/// Note, in the review's app bar.
Finder get phoneNote => inReview(findTip('Note'));

/// The new note's box in the review's list.
Finder get boxInList =>
    inReviewList(find.bySemanticsLabel(RegExp('^A new note')));

/// The review's list's own scroll, the first, around the fields' own in its
/// box.
ScrollPosition listScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: inReviewList(find.byType(CustomScrollView)),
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

/// Taps Threads in the review's app bar and scrolls its list to its foot,
/// and waits out what that moves.
Future<void> scrollThreadsToFoot(WidgetTester tester) async {
  await tester.tap(phoneThreads);
  await letPageSettle(tester);
  final scroll = listScroll(tester);
  scroll.jumpTo(scroll.maxScrollExtent);
  await letPageSettle(tester);
}

/// Every text of the review's list's threads, in its order, from their
/// first heading: a file's mark left out.
List<String> threadTexts(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(inReviewList(find.byType(Text))))
    text.data ?? text.textSpan!.toPlainText(includePlaceholders: false),
].skipWhile((text) => text != 'WAITING ON YOU').toList();

/// A frame, as a screen draws sixty a second.
const _frame = Duration(milliseconds: 16);

void main() {
  readsSemantics();

  testWidgets(
    'Given Design pages open on the phone, twenty notes on the review itself, its list on Threads scrolled to their foot, '
    'when Note is tapped and the motion limit passes, '
    "then the new note's box shows at the list's top, taking what you type.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(view: ReviewPage.viewOf(notesOnTheReview(20))),
      );
      await scrollThreadsToFoot(tester);
      final foot = listScroll(tester).pixels;

      await tester.tap(phoneNote);
      await tester.pump();
      for (var at = Duration.zero; at < motionLimit; at += _frame) {
        await tester.pump(_frame);
      }

      final field = find.descendant(
        of: boxInList,
        matching: find.byType(EditableText),
      );
      expect(
        (
          scrolled: foot > Motion.landingGlide,
          top: listScroll(tester).pixels,
          shows: field.hitTestable().evaluate().length,
          focused: tester.widget<EditableText>(field).focusNode.hasPrimaryFocus,
        ),
        (scrolled: true, top: 0, shows: 1, focused: true),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, twenty notes on the review itself, its list on Threads scrolled to their foot, '
    'when Note is tapped, '
    "then the list glides to its top, within the motion limit.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(view: ReviewPage.viewOf(notesOnTheReview(20))),
      );
      await scrollThreadsToFoot(tester);
      final foot = listScroll(tester).pixels;

      await tester.tap(phoneNote);
      await tester.pump();
      await tester.pump(midMotion);
      final midway = listScroll(tester).pixels;
      await tester.pump(motionLimit - midMotion);
      final atLimit = listScroll(tester).pixels;

      expect(
        (midway: 0 < midway && midway < foot, atLimit: atLimit),
        (midway: true, atLimit: 0),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone under reduced motion, twenty notes on the review itself, its list on Threads scrolled to their foot, '
    'when Note is tapped, '
    "then in the next frame the list is at its top, the new note's box shown there.",
    (tester) async {
      setReducedMotion(tester);
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(view: ReviewPage.viewOf(notesOnTheReview(20))),
      );
      await scrollThreadsToFoot(tester);
      final foot = listScroll(tester).pixels;

      await tester.tap(phoneNote);
      await tester.pump();

      expect(
        (
          scrolled: foot > 0,
          top: listScroll(tester).pixels,
          box: boxInList.hitTestable().evaluate().length,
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
        'then its list stands on Threads, a new note on the review first in it, above your note on lines 42 to 43.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(phoneNote);
          await letPageSettle(tester);

          expect(
            (
              on: find
                  .descendant(
                    of: boxInList,
                    matching: find.text('On “the review”'),
                  )
                  .evaluate()
                  .length,
              above:
                  tester.getBottomLeft(boxInList).dy <=
                  tester
                      .getTopLeft(
                        inReviewList(
                          find.text(ReviewPage.note.words!, findRichText: true),
                        ),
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
            find.descendant(of: boxInList, matching: find.byType(EditableText)),
            'Split it in two?',
          );
          await tester.pump();
          await tester.tap(
            find.descendant(of: boxInList, matching: find.text('Add note')),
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
            find.descendant(of: boxInList, matching: find.byType(EditableText)),
            'Split it in two?',
          );
          await tester.pump();
          await tester.tap(
            find.descendant(of: boxInList, matching: find.text('Add note')),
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
      await tester.tap(
        inReviewList(
          find.text(ReviewPage.itselfNote.words!, findRichText: true),
        ),
      );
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
      final row = inReviewList(
        find.text(ReviewPage.note.words!, findRichText: true),
      );
      double gap() =>
          tester.getTopLeft(row).dy - tester.getTopLeft(listSendNotes).dy;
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
    'then its list has the review waiting on you, then line 12 answered.',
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

      expect(threadTexts(tester), [
        'WAITING ON YOU',
        '1',
        'The review',
        '${ReviewPage.itselfNote.words} ${ReviewPage.itselfReply.words}',
        '1 reply',
        'ANSWERED',
        '1',
        'Line 12  picker.dart',
        ReviewPage.removedNote.words,
      ]);
    },
  );
}
