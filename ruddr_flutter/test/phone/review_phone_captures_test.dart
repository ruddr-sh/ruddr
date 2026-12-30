import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/captures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/review_find.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_find_test.dart' show pickerBackend;

// Captures of the review on the phone beside round 2's states (A103): its
// pcontents, the review's list in its groups, and its pthread, your note's
// thread in the sheet over the picker's code.

/// The review as round 2's phone draws it: the picker waiting on you for
/// your note on lines 42 to 43, its agent's reply in it, and its test to
/// review.
FakeBackend phoneBackend() => ReviewPage.backend(
  review: ReviewPage.reviewOf(
    state: ReviewPage.stateOf(pickerGroup: ReviewGroup.waitingOnYou),
  ),
  view: ReviewPage.viewOf([ReviewPage.note, ReviewPage.reply]),
);

/// The review's list on the phone, as the pcontents state draws it.
Future<void> showContents(WidgetTester tester) =>
    openReviewOnPhone(tester, phoneBackend());

/// Your note's thread in the sheet over the picker's code, as the pthread
/// state draws it.
Future<void> showThread(WidgetTester tester) async {
  await openReviewOnPhone(tester, phoneBackend());
  await openOnPhone(tester, 'picker.dart');
  await tester.tap(phoneText('if (model == state) return;'));
  await letPageSettle(tester);
}

/// The review's list on the phone with pick typed in its Find, as the typed
/// state of design page 134 draws it.
Future<void> showFound(WidgetTester tester) async {
  await openReviewOnPhone(tester, pickerBackend());
  await typeInReviewFind(tester, 'pick');
}

/// The peek of ModelPicker in the sheet, which Find found in a file the
/// review doesn't change.
Future<void> showFoundOutside(WidgetTester tester) async {
  await openReviewOnPhone(tester, pickerBackend());
  await typeInReviewFind(tester, 'ModelPicker');
  await tapFound(tester, 'ModelPicker');
}

void main() {
  testWidgets(
    'Given the review on the phone as the pcontents state draws it, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showContents(tester);

      final size = await captureWindow(tester, 'review-phone-contents.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the review on the phone as the pcontents state draws it, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showContents(tester);

      final size = await captureWindow(tester, 'review-phone-contents.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the review on the phone as the pthread state draws it, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showThread(tester);

      final size = await captureWindow(tester, 'review-phone-thread.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the review on the phone as the pthread state draws it, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showThread(tester);

      final size = await captureWindow(tester, 'review-phone-thread.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the review's list on the phone, pick typed in its Find, as page 134's typed state draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFound(tester);

      final size = await captureWindow(tester, 'review-phone-find.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given what the review's Find on the phone found in a file the review doesn't change, tapped, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFoundOutside(tester);

      final size = await captureWindow(tester, 'review-phone-find-peek.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the review's list on the phone, pick typed in its Find, as page 134's typed state draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFound(tester);

      final size = await captureWindow(tester, 'review-phone-find.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given what the review's Find on the phone found in a file the review doesn't change, tapped, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFoundOutside(tester);

      final size = await captureWindow(tester, 'review-phone-find-peek.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the review's list on the phone on Commits, as page 4 draws its commits, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showCommits(tester);

      final size = await captureWindow(tester, 'review-phone-commits.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the review's list on the phone on Commits, as page 4 draws its commits, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showCommits(tester);

      final size = await captureWindow(tester, 'review-phone-commits.dark');

      expect(size, phoneDrawing);
    },
  );
}

/// The review's list on the phone on Commits (A135): its progress, History
/// and All changes, and each commit on two lines.
Future<void> showCommits(WidgetTester tester) async {
  await openReviewOnPhone(tester, phoneBackend());
  await tester.tap(inReviewList(find.text('Commits')));
  await letPageSettle(tester);
}
