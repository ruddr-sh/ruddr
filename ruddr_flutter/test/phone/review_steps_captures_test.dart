import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import '../support/review_steps.dart';
import '../support/system.dart';

// A PR's review as it comes, on the phone, captured (A662; design page 138's
// `#phone`): its steps in the review's list, its files in with its packages
// going over the foot, and those that wait for your word, with their line's
// tip (A744; design page 147).

/// harbor's PRs on the phone, in [theme], PR #5602's row tapped, its
/// conversation in and git at 1,240 of 2,918 objects after three seconds.
Future<ComingReview> _talking(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
  final review = ComingReview();
  await startOnHarborPhone(tester, review.backend);
  await openComing(tester);
  await comeAsDrawn(tester, review);
  return review;
}

void main() {
  testWidgets(
    "Given harbor's PRs on the phone in the light theme, "
    "when PR #5602's conversation comes while its code is fetched and the window is captured, "
    'then the capture is the size of a phone drawing (A662).',
    (tester) async {
      await _talking(tester, Brightness.light);

      final size = await captureWindow(tester, 'review-steps-phone-talk.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone in the dark theme, "
    "when PR #5602's conversation comes while its code is fetched and the window is captured, "
    'then the capture is the size of a phone drawing (A662).',
    (tester) async {
      await _talking(tester, Brightness.dark);

      final size = await captureWindow(tester, 'review-steps-phone-talk.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone in the light theme, "
    "when PR #5602's files come with three of its packages prepared and the window is captured, "
    'then the capture is the size of a phone drawing (A662).',
    (tester) async {
      final review = await _talking(tester, Brightness.light);
      review
        ..tells(coming: packagesAt(3))
        ..comes();
      await waitOutMotion(tester);
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'review-steps-phone-code.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone in the dark theme, "
    "when PR #5602's files come with three of its packages prepared and the window is captured, "
    'then the capture is the size of a phone drawing (A662).',
    (tester) async {
      final review = await _talking(tester, Brightness.dark);
      review
        ..tells(coming: packagesAt(3))
        ..comes();
      await waitOutMotion(tester);
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'review-steps-phone-code.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone in the light theme, "
    "when PR #5602's files come, its packages wait for your word, their line is tapped and the window is captured, "
    'then the capture is the size of a phone drawing (A744).',
    (tester) async {
      final review = await _talking(tester, Brightness.light);
      review
        ..tells(coming: packagesWait)
        ..comes();
      await waitOutMotion(tester);
      await waitOutMotion(tester);
      await tester.tap(find.text('Code navigation is off'));
      await waitOutMotion(tester);

      final size = await captureWindow(
        tester,
        'review-not-prepared-phone.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone in the dark theme, "
    "when PR #5602's files come, its packages wait for your word, their line is tapped and the window is captured, "
    'then the capture is the size of a phone drawing (A744).',
    (tester) async {
      final review = await _talking(tester, Brightness.dark);
      review
        ..tells(coming: packagesWait)
        ..comes();
      await waitOutMotion(tester);
      await waitOutMotion(tester);
      await tester.tap(find.text('Code navigation is off'));
      await waitOutMotion(tester);

      final size = await captureWindow(
        tester,
        'review-not-prepared-phone.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone in the light theme, "
    "when PR #5602's files come, one of its packages couldn't be prepared, their line is tapped and the window is captured, "
    'then the capture is the size of a phone drawing (L768).',
    (tester) async {
      final review = await _talking(tester, Brightness.light);
      review
        ..tells(
          coming: packagesFailed(const {
            'packages/harbor_cli': 'No version of rope fits.',
          }),
        )
        ..comes();
      await waitOutMotion(tester);
      await waitOutMotion(tester);
      await tester.tap(find.text('Code navigation is partial'));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'review-partial-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone in the dark theme, "
    "when PR #5602's files come, one of its packages couldn't be prepared, their line is tapped and the window is captured, "
    'then the capture is the size of a phone drawing (L768).',
    (tester) async {
      final review = await _talking(tester, Brightness.dark);
      review
        ..tells(
          coming: packagesFailed(const {
            'packages/harbor_cli': 'No version of rope fits.',
          }),
        )
        ..comes();
      await waitOutMotion(tester);
      await waitOutMotion(tester);
      await tester.tap(find.text('Code navigation is partial'));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'review-partial-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
