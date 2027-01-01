import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart' show Radii;

import '../support/captures.dart' show PaintedWindow, paintWindow, pixelsApart;
import '../support/check_jobs.dart';
import '../support/check_logs.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_checks.dart';
import '../support/reviews.dart';
import 'review_pull_test.dart' show postAtFoot;

// Post review at the foot of a review's list on the phone, faded with nothing
// to post, stands over the list on a ground of its own (review.md, *Post
// review*; L773).

/// Post review's pixels in [window], inside its round corners.
List<Color> _postIn(WidgetTester tester, PaintedWindow window) {
  final face = tester.getRect(postAtFoot);
  return window.within(face.deflate(Radii.control(face.height)));
}

void main() {
  testWidgets(
    "Given PR #212's review on the phone, nothing to post, and a job of 68 checks open in its list, longer than the screen, "
    'when the list is scrolled under Post review, '
    'then Post review looks as it did.',
    (tester) async {
      await openReviewOnPhone(tester, CheckLogs.backend(ManyChecks.still));
      await openChecks(tester);
      await pressOn(tester, checkLine('Bootstrap tests'));
      final row = checkLine('Bootstrap tests');
      final stood = tester.getRect(row).top;
      final before = _postIn(tester, await paintWindow(tester));

      await tester.drag(row, const Offset(0, -40));
      await letPageSettle(tester);
      final after = _postIn(tester, await paintWindow(tester));

      expect(
        (tester.getRect(row).top < stood, pixelsApart(before, after)),
        (true, 0),
      );
    },
  );
}
