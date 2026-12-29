import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewBox;

import '../support/captures.dart';
import '../support/cut_off.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/pull_review_fixtures.dart';
import '../support/quiet_fixtures.dart' show QuietPage;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/state_strip.dart' show letMotionEnd;
import '../support/system.dart';
import 'answer_lost_test.dart' show askAboutIt, openS25, sendInGitHubCard;
import 'review_github_threads_test.dart' show openGitHubThread;

// Captures of what waits for the server after a restart of the app (A517),
// for the coordinator: a question on a block of a chat's state, a Comment
// for GitHub, and an answer that waited over a day, back in its field.

/// Asks "Why not first?" about S25 with the server out of reach, closes the
/// app and starts it again, in [theme].
Future<void> _askedBefore(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
  final backend = QuietPage.backend(
    chats: QuietPage.alone(QuietPage.chatsAtRest),
  );
  final sends = SendsOnDevice();
  Future<void> open() =>
      openS25(tester, backend, overrides: cutOffStart(backend, sends: sends));
  await open();
  cutOff(backend);
  await askAboutIt(tester, 'Why not first?');
  await closeWindow(tester);
  await open();
  await letMotionEnd(tester);
}

/// Comments "It keeps nothing." in tvaldez's thread on PR #212 with the
/// server out of reach, closes the app and starts it again, in [theme].
Future<void> _commentedBefore(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
  final backend = PullReview.backend();
  await backend.setReviewBox(ReviewPage.id, ReviewBox.comment);
  final sends = SendsOnDevice();
  Future<void> open() async {
    await startWithReview(
      tester,
      backend,
      overrides: cutOffStart(backend, sends: sends),
    );
    await openReviewOnFile(tester, 'picker.dart');
    await openGitHubThread(tester);
  }

  await open();
  cutOff(backend);
  await sendInGitHubCard(tester, 'It keeps nothing.');
  await closeWindow(tester);
  await open();
}

/// Answers P8 with A and "As today." with the server out of reach, closes
/// the app, and starts it again over a day later, in [theme].
Future<void> _answeredADayAgo(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
  final backend = DecisionsPage.backend();
  final sends = SendsOnDevice();
  Future<void> open() => showDecision(
    tester,
    backend,
    DecisionsPage.p8.id,
    overrides: cutOffStart(backend, sends: sends),
  );
  await open();
  cutOff(backend);
  await tester.tap(inPanel(find.text('Docked, with Pop out')));
  await settle(tester);
  await writeInDecision(tester, 'As today.');
  await clickFoot(tester, 'Answer A');
  await closeWindow(tester);
  sends.waitADay();
  reachAgain(backend);
  await open();
  await settle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given a question on Round 2's S25 that waits for the server after a restart, in the light theme, "
    'when the window is captured, '
    'then the capture holds the window.',
    (tester) async {
      await _askedBefore(tester, Brightness.light);

      final size = await captureWindow(tester, 'a517/question.light');

      expect(size, tester.view.physicalSize);
    },
  );

  testWidgets(
    "Given a question on Round 2's S25 that waits for the server after a restart, in the dark theme, "
    'when the window is captured, '
    'then the capture holds the window.',
    (tester) async {
      await _askedBefore(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a517/question.dark');

      expect(size, tester.view.physicalSize);
    },
  );

  testWidgets(
    'Given a Comment on PR #212 that waits for the server after a restart, in the light theme, '
    'when the window is captured, '
    'then the capture holds the window.',
    (tester) async {
      await _commentedBefore(tester, Brightness.light);

      final size = await captureWindow(tester, 'a517/comment.light');

      expect(size, tester.view.physicalSize);
    },
  );

  testWidgets(
    'Given a Comment on PR #212 that waits for the server after a restart, in the dark theme, '
    'when the window is captured, '
    'then the capture holds the window.',
    (tester) async {
      await _commentedBefore(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a517/comment.dark');

      expect(size, tester.view.physicalSize);
    },
  );

  testWidgets(
    'Given an answer to P8 that waited over a day, in the light theme, '
    'when the window is captured, '
    'then the capture holds the window.',
    (tester) async {
      await _answeredADayAgo(tester, Brightness.light);

      final size = await captureWindow(tester, 'a517/day-old.light');

      expect(size, tester.view.physicalSize);
    },
  );

  testWidgets(
    'Given an answer to P8 that waited over a day, in the dark theme, '
    'when the window is captured, '
    'then the capture holds the window.',
    (tester) async {
      await _answeredADayAgo(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a517/day-old.dark');

      expect(size, tester.view.physicalSize);
    },
  );
}
