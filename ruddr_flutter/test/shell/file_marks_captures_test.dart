import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of Seti's marks as A276 builds them (review.md, *File icons*;
// design page 72's #icons-b): the review's tree of eleven of this
// repository's files, each led by its language's mark, and the path bar
// over code_path.dart's code; in the light theme and the dark.

/// The review of #icons-b's files, each added, sixty lines long.
FakeBackend iconsReview() => ReviewPage.backend(
  review: ReviewPage.reviewOf(
    files: [
      for (final path in const [
        'design/brand/icons.py',
        'design/shell/app.css',
        'design/shell/index.html',
        'docs/features/review.md',
        'ruddr_flutter/android/app/build.gradle.kts',
        'ruddr_flutter/lib/src/shell/code_path.dart',
        'ruddr_flutter/pubspec.yaml',
        'ruddr_server/migrations/migration.json',
        'ruddr_server/migrations/migration.sql',
        'design/landing/shots.sh',
        'AGENTS.md',
      ])
        ReviewPage.sixtyLines(path),
    ],
  ),
);

/// [backend]'s review given the window, code_path.dart's code shown.
Future<void> showCodePath(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text('code_path.dart')));
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    "Given the review of #icons-b's files given the window, code_path.dart's code shown, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showCodePath(tester, iconsReview());

      final size = await captureWindow(tester, 'file-marks.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review of #icons-b's files given the window, code_path.dart's code shown, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showCodePath(tester, iconsReview());

      final size = await captureWindow(tester, 'file-marks.dark');

      expect(size, desktopDrawing);
    },
  );
}
