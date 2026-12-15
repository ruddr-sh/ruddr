import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewUnit;
import 'package:ruddr_flutter/src/model/state.dart' show UnitStatus;

import '../support/captures.dart';
import '../support/pages.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_outdated_test.dart' show showThreads;
import 'review_thread_places_test.dart'
    show findingOf, resolveOf, teamReviewWith;
import 'team_review_test.dart' show openTeamReview;

// Captures for design page 72's #threads-b (review.md, *Round 5*'s
// *Threads*), for the coordinator to hold to it: a team's work given the
// window, its list on Threads, Resolved open, newest first, and a resolved
// finding whose file left the review alone in the code's place, its file's
// path over it, no longer in this review, and the line that says why its
// lines stand as written. Every unit, path and word is made up.

/// Sync v2's team's work with six resolved findings of units that landed,
/// S121's on its server checks' line 234 among them.
FakeBackend _resolvedBackend() => teamReviewWith(
  [
    for (final (number, unit, path, line, words) in [
      (
        5,
        'S118',
        'lib/sync/upload_queue.dart',
        88,
        'nit: the doc says a queue, the code a list',
      ),
      (
        6,
        'S119',
        'lib/sync/retry.dart',
        412,
        'fix: a held upload starts on a release',
      ),
      (
        7,
        'S120',
        'lib/sync/chat_list.dart',
        1302,
        'blocker: a bounded read moves the cursor',
      ),
      (
        8,
        'S121',
        'lib/sync/server_checks.dart',
        183,
        "fix: the reconstruction reads the check's id once",
      ),
      (
        9,
        'S121',
        'lib/sync/server_checks.dart',
        234,
        "fix: a check's owner is lost on a restart once its id clears, so its settled answer is owed again",
      ),
      (
        10,
        'S122',
        'lib/sync/auto_resume.dart',
        645,
        "blocker: a limit's try is lost on a restart",
      ),
    ]) ...[
      findingOf(
        number,
        '$unit/$path:$line',
        1,
        words,
        text: '  final _serverChecks = <int>{};',
      ),
      resolveOf(number),
    ],
  ],
  landed: [
    for (final unit in ['S118', 'S119', 'S120', 'S121', 'S122'])
      ReviewUnit(
        key: unit,
        name: unit,
        title: 'A landed unit',
        member: 'implementer',
        reviewer: 'reviewer',
        status: UnitStatus.landed,
        round: 1,
      ),
  ],
);

/// The team's work given the window, its list on Threads, Resolved open,
/// and S121's finding on line 234 open alone in the code's place.
Future<void> _openAlone(WidgetTester tester) async {
  await openTeamReview(tester, _resolvedBackend());
  await showThreads(tester);
  await tester.tap(inReviewList(find.text('RESOLVED')));
  await letPageSettle(tester);
  await tester.tap(inReviewList(findWords('Line 234  server_checks.dart')));
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    "Given Sync v2's team's work given the window, its list on Threads, Resolved open, and S121's resolved finding on line 234, whose file left the review, open alone in the code's place, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _openAlone(tester);

      final size = await captureWindow(tester, 'review-thread-alone.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's team's work given the window, its list on Threads, Resolved open, and S121's resolved finding on line 234, whose file left the review, open alone in the code's place, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _openAlone(tester);

      final size = await captureWindow(tester, 'review-thread-alone.dark');

      expect(size, desktopDrawing);
    },
  );
}
