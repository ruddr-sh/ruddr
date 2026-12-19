import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/theme/motion.dart' show Motion;

import '../support/captures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_folded_test.dart' show benchReview, linesOf;

// Captures of show diff opening a reviewed deletion of 1,000 lines back in
// place (A163; motion.md, *The review*), at its early, middle and late
// frames: its lines too thin to read drawn as their ground, the band's
// tint, as one row each few of them, beside the lines thick enough to
// read; to set beside the same frames before A163, every line a row.

/// The review of the branch "bench" holding bench/results.txt, removed
/// whole, its 1,000 lines reviewed.
FakeBackend thousandRemoved() => benchReview(
  [
    ReviewFile(
      path: 'bench/results.txt',
      status: ReviewFileStatus.removed,
      changes: [
        ReviewChange(
          id: 'removal',
          oldStart: 1,
          oldCount: 1000,
          commits: const [ReviewPage.second],
          lines: linesOf(ReviewLineKind.removed, [
            for (var line = 1; line <= 1000; line++) 'removed line $line',
          ]),
        ),
      ],
    ),
  ],
  marked: {'removal'},
);

/// Starts the app on [backend]'s review given the window, and clicks its
/// show diff, its motion's first frame drawn.
Future<void> showDiffIn(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
  await tester.pump();
}

void main() {
  readsSemantics();

  group(
    'Given the review of the branch "bench" given the window, its one file bench/results.txt removed whole, its 1,000 lines reviewed,',
    () {
      late FakeBackend backend;

      setUp(() => backend = thousandRemoved());

      testWidgets(
        'when show diff is clicked, a frame of its motion passes and the window is captured, '
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          await showDiffIn(tester, backend);
          await tester.pump(Motion.full.short ~/ 10);

          final size = await captureWindow(
            tester,
            'review-long-show-diff-early',
          );

          expect(size, desktopDrawing);
        },
      );

      testWidgets(
        'when show diff is clicked, half its motion passes and the window is captured, '
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          await showDiffIn(tester, backend);
          await tester.pump(Motion.full.medium ~/ 2);

          final size = await captureWindow(
            tester,
            'review-long-show-diff-middle',
          );

          expect(size, desktopDrawing);
        },
      );

      testWidgets(
        'when show diff is clicked, all but a frame of its motion passes and the window is captured, '
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          await showDiffIn(tester, backend);
          await tester.pump(Motion.full.medium - Motion.full.short ~/ 10);

          final size = await captureWindow(
            tester,
            'review-long-show-diff-late',
          );

          expect(size, desktopDrawing);
        },
      );
    },
  );
}
