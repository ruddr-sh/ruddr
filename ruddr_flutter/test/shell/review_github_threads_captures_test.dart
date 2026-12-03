import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import '../support/captures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_github_threads_test.dart' show gitHubFold;

// Captures of a PR's thread on GitHub inline (A197), for the coordinator to
// hold to round 4's `.th-card` and `.th-draft`, and to round 2's `.acts
// .chip2`: tvaldez's thread on the picker's lines 42 to 43 open, your
// question and its agent's answer here only under its comment, the reply
// its agent drafted, and Draft comment under its box. The phone's are in
// test/phone/review_github_threads_captures_test.dart.

/// PR #212's review, your question in tvaldez's thread, its agent's answer
/// and the reply it drafted there.
FakeBackend talkedOver() => PullReview.backend(
  thread: [
    PageEntry(
      kind: PageEntryKind.note,
      at: DateTime(2026, 11, 23, 11),
      id: 'n4',
      note: 'n4',
      words: 'Why return before keeping it?',
      path: '${ReviewPage.picker}:42-43',
      github: 501,
    ),
    PageEntry(
      kind: PageEntryKind.reply,
      at: DateTime(2026, 11, 23, 11, 2),
      id: 'n5',
      note: 'n4',
      words:
          'So that a second pick of the same model keeps nothing: `_keep` '
          'writes the settings file each time.',
    ),
    PageEntry(
      kind: PageEntryKind.draft,
      at: DateTime(2026, 11, 23, 11, 4),
      id: 'n6',
      note: 'n4',
      words:
          'It returns so that a second pick of the same model keeps '
          'nothing, as the settings file is written on each keep.',
    ),
  ],
);

void main() {
  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub open with your talk and a draft, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, talkedOver());
      await openReviewExpanded(tester);
      await tester.tap(gitHubFold);
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-github-thread.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub open with your talk and a draft, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, talkedOver());
      await openReviewExpanded(tester);
      await tester.tap(gitHubFold);
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-github-thread.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub with a draft, folded, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, talkedOver());
      await openReviewExpanded(tester);

      final size = await captureWindow(tester, 'review-github-fold.light');

      expect(size, desktopDrawing);
    },
  );
}
