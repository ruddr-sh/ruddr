import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;

import '../phone/review_phone_test.dart' show phoneThreads;
import '../support/app.dart' show showChat;
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/same_threads.dart';
import '../support/system.dart';
import '../support/semantics.dart';
import 'page_settled_questions_test.dart' show p9Settled;
import 'page_threads_one_view_test.dart' show six;
import 'review_outdated_test.dart' show showThreads;

// Captures of a page's threads and a review's (A500), for the coordinator to
// hold the desktop's to the phone's: the margin and the sheet over the same
// page, and the review's Threads on each.

/// The review of the picker with a note on the review itself, answered, one
/// on lines 42 to 43, one on line 12, changed since, and one resolved.
FakeBackend review() => ReviewPage.backend(
  row: ReviewPage.row.copyWith(sentUpTo: 9),
  view: ReviewPage.viewOf([
    ReviewPage.itselfNote,
    ReviewPage.itselfReply,
    ReviewPage.removedNote,
    ReviewPage.changedNote,
    ReviewPage.line11Note,
    ReviewPage.line11Resolved,
  ]),
  review: ReviewPage.reviewOf(
    state: ReviewPage.stateOf(
      places: {'n1': (path: null, side: CodeSide.head)},
    ),
  ),
);

/// Shows the page's threads in the desktop's margin.
Future<void> showMargin(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(
    tester,
    pageWith(six, questions: [p9Settled, PagesPage.p10]),
    pageWebWith(six),
  );
  await openPageExpanded(tester);
  await openThreads(tester);
}

/// Shows the page's threads in the phone's sheet.
Future<void> showSheet(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startPhoneWithPage(
    tester,
    pageWith(six, questions: [p9Settled, PagesPage.p10]),
    pageWebWith(six),
  );
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await backToTheList(tester);
}

/// Shows the review's Threads beside its code on the desktop.
Future<void> showReviewList(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithReview(tester, review());
  await openReviewExpanded(tester);
  await showThreads(tester);
}

/// Shows the review's Threads on the phone, from its bar.
Future<void> showReviewOnPhone(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await openReviewOnPhone(tester, review());
  await tester.tap(phoneThreads);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given the decisions page's threads in the desktop's margin, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showMargin(tester, Brightness.light);

      final size = await captureWindow(tester, 'a500/page-desktop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the decisions page's threads in the desktop's margin, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showMargin(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a500/page-desktop.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the decisions page's threads in the phone's sheet, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showSheet(tester, Brightness.light);

      final size = await captureWindow(tester, 'a500/page-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the decisions page's threads in the phone's sheet, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showSheet(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a500/page-phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the review's Threads beside its code on the desktop, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showReviewList(tester, Brightness.light);

      final size = await captureWindow(tester, 'a500/review-desktop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review's Threads beside its code on the desktop, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showReviewList(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a500/review-desktop.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given the review's Threads on the phone, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await showReviewOnPhone(tester, Brightness.light);

    final size = await captureWindow(tester, 'a500/review-phone.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given the review's Threads on the phone, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await showReviewOnPhone(tester, Brightness.dark);

    final size = await captureWindow(tester, 'a500/review-phone.dark');

    expect(size, phoneDrawing);
  });
}
