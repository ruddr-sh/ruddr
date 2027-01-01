import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/widgets/checks_ring.dart';

import 'descendant.dart';
import 'painted_ring.dart';
import 'pull_checks.dart';
import 'pull_review_fixtures.dart';
import 'review_fixtures.dart';
import 'reviews.dart' show reviewKey;
import 'tabs.dart' show tabRectOf;

// The key of a pull request's checks over its review's list while they run (A809).

/// PR #212's checks by their counts alone, [checks] in all: [running] still to go,
/// [failed] and [cancelled] of the rest.
ReviewChecks counted(
  int checks, {
  int running = 0,
  int failed = 0,
  int cancelled = 0,
}) => ReviewChecks(
  head: ReviewPage.second,
  checks: checks,
  runningChecks: running,
  failedChecks: failed,
  cancelledChecks: cancelled,
);

/// PR #212's review of 4,495 files with [checks], whose keys are short of room in a
/// narrow list, so that each is as wide as what it holds.
Review wideReview(ReviewChecks checks) => ReviewPage.reviewOf(
  source: ReviewSource.pr,
  url: PullReview.url,
  title: PullReview.title,
  files: _files,
).withChecks(checks);
final _files = [
  for (var n = 1; n <= 4495; n++)
    ReviewFile(path: 'lib/part_$n.dart', changes: const []),
];

/// What the ring on the key paints of the checks; null where it paints nothing.
PaintedRing? keyRing(WidgetTester tester) => paintedRing(
  tester,
  descendant(of: checksKey, matching: find.byType(ChecksRing)),
);

/// Where each key over the review's list stands, from the first.
List<Rect> reviewKeysAt(WidgetTester tester) => [
  for (final key in ['Files', 'Threads', 'Commits', 'Checks'])
    tabRectOf(tester, reviewKey(key)),
];

/// How many the key says, as much of it as is drawn: whole, its number alone; else
/// that it's cut, as `100 cut`, where its words need more room than they have, or
/// stand past the key's side or what clips them there.
String keyCountDrawn(WidgetTester tester) {
  final count = descendant(of: checksKey, matching: find.byType(RichText));
  final words = tester.renderObject<RenderParagraph>(count);
  final at = tester.getRect(count);
  var drawn = at.intersect(tabRectOf(tester, checksKey));
  final key = tester.renderObject(checksKey);
  for (
    RenderObject? over = words.parent;
    over != null && over != key;
    over = over.parent
  ) {
    if (over is RenderClipRect) {
      drawn = drawn.intersect(
        MatrixUtils.transformRect(
          over.getTransformTo(null),
          Offset.zero & over.size,
        ),
      );
    }
  }
  final needs = words.getMaxIntrinsicWidth(double.infinity);
  final whole =
      drawn.width >= needs - precisionErrorTolerance && drawn.height > 0;
  return [words.text.toPlainText(), if (!whole) 'cut'].join(' ');
}
