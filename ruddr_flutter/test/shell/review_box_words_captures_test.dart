import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_github_threads_test.dart' show openGitHubThread;
import 'review_notes_test.dart' show n1Card;

// Captures of what a review's box says of where its words go (L729): your
// note's thread, under a comment drafted for GitHub, its foot open with Add
// note, and GitHub's thread on Note, its box at rest.

/// PR #212's review with your note alone, holding a drafted comment.
FakeBackend get _drafted => PullReview.backend(
  thread: [ReviewPage.note, PullReview.lineDrafted],
  github: PullReview.githubOf(threads: const []),
);

/// Writes in the box of the thread in [card], which opens its foot.
Future<void> _write(WidgetTester tester, Finder card) async {
  await tester.enterText(
    find.descendant(of: card, matching: find.byType(EditableText)),
    'Say why, too.',
  );
  await letFootOpen(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given your note's thread holding the comment its agent drafted for GitHub, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, _drafted);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, n1Card);
      await _write(tester, n1Card);

      final size = await captureWindow(tester, 'review-box-your-note.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given tvaldez's thread on GitHub, its box on Note, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, PullReview.backend());
      await openReviewOnFile(tester, 'picker.dart');
      await openGitHubThread(tester);

      final size = await captureWindow(tester, 'review-box-github.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your note's thread holding the comment its agent drafted for GitHub, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, _drafted);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, n1Card);
      await _write(tester, n1Card);

      final size = await captureWindow(tester, 'review-box-your-note.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given tvaldez's thread on GitHub, its box on Note, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, PullReview.backend());
      await openReviewOnFile(tester, 'picker.dart');
      await openGitHubThread(tester);

      final size = await captureWindow(tester, 'review-box-github.dark');

      expect(size, desktopDrawing);
    },
  );
}
