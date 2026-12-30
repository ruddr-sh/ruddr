import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show shortSha;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show SheetThread;
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPhoneCode;
import 'package:ruddr_flutter/src/shell/thread_row.dart' show ThreadRow;

import '../support/decision_panel.dart' show wordsIn;
import '../support/keys.dart' show findTip;
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart' show inConversation, openConversation;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_itself_test.dart' show phoneNote;
import 'review_phone_test.dart' show line42, phoneThreads;

// A review has one list of its threads on the phone (A500; review.md, *The
// phone*): its bar's Threads, and ‹ Threads on a thread in the sheet, show
// its list on Threads, over the code where that shows, which Back brings
// back as you left it; the sheet holds the thread you open.

/// The thread the sheet shows, by its note's number.
String threadInSheet(WidgetTester tester) => [
  for (final each in tester.widgetList<SheetThread>(
    inReviewSheet(find.byType(SheetThread)),
  ))
    each.note,
].join(', ');

/// How many of the review's list stand in sight.
int listsShown() => reviewList.hitTestable().evaluate().length;

/// How far down the review's code stands.
double codeAt(WidgetTester tester) =>
    tester.widget<ReviewPhoneCode>(phoneCode).scroll.offset;

/// What the rows of the review's list's threads say, from its top down.
List<String> rowsOf(WidgetTester tester) => [
  for (final element in inReviewList(find.byType(ThreadRow)).evaluate())
    wordsIn(
      tester,
      find.byElementPredicate((each) => each == element),
    ).join(' / '),
];

/// Taps ‹ Threads at the head of the thread in the sheet, and waits out what
/// that moves.
Future<void> tapThreadsInSheet(WidgetTester tester) async {
  await tester.tap(inReviewSheet(find.bySemanticsLabel('Back to the threads')));
  await letPageSettle(tester);
}

/// Takes the review's code on the phone 120 points down.
Future<void> scrollCode(WidgetTester tester) async {
  await tester.drag(phoneCode, const Offset(0, -120));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given Design pages open on the phone, your note on the review's lines 42 to 43, picker.dart's code open and scrolled,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          row: ReviewPage.row.copyWith(sentUpTo: 9),
          view: ReviewPage.viewOf([ReviewPage.note]),
        ),
      );

      /// Opens the review on [backend], picker.dart in it, and scrolls its
      /// code; answers how far.
      Future<double> openCode(WidgetTester tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'picker.dart');
        await scrollCode(tester);
        return codeAt(tester);
      }

      testWidgets('when Threads is tapped, '
          "then the review's list stands on its Threads, with no sheet.", (
        tester,
      ) async {
        await openCode(tester);

        await tester.tap(phoneThreads);
        await letPageSettle(tester);

        expect(
          (
            lists: listsShown(),
            rows: rowsOf(tester).length,
            sheet: inReviewSheet(find.byType(Text)).evaluate().length,
          ),
          (lists: 1, rows: 1, sheet: 0),
        );
      });

      testWidgets('when Threads is tapped, then Back, '
          'then the code stands where you left it, the list away.', (
        tester,
      ) async {
        final stood = await openCode(tester);
        await tester.tap(phoneThreads);
        await letPageSettle(tester);

        await tester.binding.handlePopRoute();
        await letPageSettle(tester);

        expect(
          (lists: listsShown(), at: codeAt(tester)),
          (lists: 0, at: stood),
        );
      });

      testWidgets(
        'when its lines are tapped, then ‹ Threads on its thread in the sheet, '
        "then the sheet goes, and the review's list stands on its Threads.",
        (tester) async {
          await openCode(tester);
          await tester.tap(phoneLine(line42.trimLeft()));
          await letPageSettle(tester);
          final opened = threadInSheet(tester);

          await tapThreadsInSheet(tester);

          expect(
            (
              opened: opened,
              thread: threadInSheet(tester),
              lists: listsShown(),
              rows: rowsOf(tester).length,
            ),
            (opened: 'n1', thread: '', lists: 1, rows: 1),
          );
        },
      );

      testWidgets(
        'when its lines are tapped, then ‹ Threads on its thread in the sheet, then Back, '
        'then the code stands where you left it.',
        (tester) async {
          await openCode(tester);
          await tester.tap(phoneLine(line42.trimLeft()));
          await letPageSettle(tester);
          final stood = codeAt(tester);
          await tapThreadsInSheet(tester);

          await tester.binding.handlePopRoute();
          await letPageSettle(tester);

          expect(
            (lists: listsShown(), at: codeAt(tester)),
            (lists: 0, at: stood),
          );
        },
      );

      testWidgets('when its lines are tapped, then Back, '
          "then the sheet goes, and the review's list stands on its Threads.", (
        tester,
      ) async {
        await openCode(tester);
        await tester.tap(phoneLine(line42.trimLeft()));
        await letPageSettle(tester);

        await tester.binding.handlePopRoute();
        await letPageSettle(tester);

        expect(
          (
            thread: threadInSheet(tester),
            lists: listsShown(),
            rows: rowsOf(tester).length,
          ),
          (thread: '', lists: 1, rows: 1),
        );
      });
    },
  );

  testWidgets(
    'Given Design pages open on the phone, its review with no note on it, '
    'when Open review and Threads are tapped, '
    'then the list says how to start one on a line of its code.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(view: ReviewPage.viewOf()),
      );

      await tester.tap(phoneThreads);
      await letPageSettle(tester);

      expect(
        inReviewList(
          find.text('Long-press a line of its code to pin a note to it.'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Design pages open on the phone, your note on the review itself answered, and one on the removed line 12 its agent hasn't answered, "
    'when Threads and the first are tapped, then › in the sheet, '
    'then the sheet shows the one after it in the list, the second of two.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(
          row: ReviewPage.row.copyWith(sentUpTo: 9),
          view: ReviewPage.viewOf([
            ReviewPage.removedNote,
            ReviewPage.itselfNote,
            ReviewPage.itselfReply,
          ]),
        ),
      );
      await tester.tap(phoneThreads);
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('The review')));
      await letPageSettle(tester);
      final first = threadInSheet(tester);

      await tester.tap(inReviewSheet(findTip('The thread after')));
      await letPageSettle(tester);

      expect(
        (
          first: first,
          then: threadInSheet(tester),
          at: inReviewSheet(find.text('2 of 2')).evaluate().length,
        ),
        (
          first: ReviewPage.itselfNote.id,
          then: ReviewPage.removedNote.id,
          at: 1,
        ),
      );
    },
  );

  testWidgets(
    "Given Design pages open on the phone, and your note on the picker's line 12, which a later commit changed, "
    'when Open review and Threads are tapped, '
    'then its row says since which commit it changed, before its words.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.placedBackend(ReviewPage.changedNote),
      );

      await tester.tap(phoneThreads);
      await letPageSettle(tester);

      expect(
        inReviewList(
          find.text(
            'changed since ${shortSha(ReviewPage.first)} · ${ReviewPage.changedNote.words}',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, its Conversation open, "
    'when Threads is tapped, then Note, '
    "then Conversation stands in the list's place, the new note's box in sight in it.",
    (tester) async {
      await openReviewOnPhone(tester, PullReview.backend());
      await openConversation(tester);

      await tester.tap(phoneThreads);
      await letPageSettle(tester);
      final listed = listsShown();
      await tester.tap(phoneNote);
      await letPageSettle(tester);

      expect(
        (
          listed: listed,
          lists: listsShown(),
          boxes: inConversation(
            find.byType(EditableText),
          ).hitTestable().evaluate().length,
        ),
        (listed: 1, lists: 0, boxes: 1),
      );
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, tvaldez's thread on GitHub open in the sheet, "
    'when Resolve here is tapped, the server silent past its wait, and Threads is tapped, '
    'then its row says On its way.',
    (tester) async {
      final backend = PullReview.backend()
        ..notedAfter = Completer<void>().future;
      await openReviewOnPhone(tester, backend);
      await tester.tap(phoneThreads);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
      await letPageSettle(tester);

      await tester.tap(inReviewSheet(find.bySemanticsLabel('Resolve here')));
      await letPageSettle(tester);
      await tester.pump(Acts.wait);
      await letPageSettle(tester);
      await tester.tap(phoneThreads);
      await letPageSettle(tester);

      expect(rowsOf(tester).single, endsWith('/ On its way'));
    },
  );
}
