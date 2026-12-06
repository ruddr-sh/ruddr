import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/project_code_test.dart' show workRow;
import '../shell/review_opened_test.dart' show briefsReview;
import '../support/pages.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openBriefsCode;

// On the phone, a review's ask leaves as its screen shows it (A199), as
// the window's Code door does.

void main() {
  group(
    'Given the phone, and Brief, whose agent has asked you to check its work in its review of "projects" since 15:41,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = CodeWork.backend(
          pages: [briefsReview(since: DateTime(2026, 11, 19, 15, 41))],
        );
      });

      testWidgets(
        "when Brief opens, and its doors row's Code and then its work's row are tapped, "
        'then once its review shows, it waits on you for nothing.',
        (tester) async {
          await openBriefsCode(tester, backend);

          await tester.tap(workRow('Brief'));
          await letPageSettle(tester);

          final review = backend.agentPages.singleWhere(
            (page) => page.id == CodeWork.briefReview,
          );
          expect(review.waitsOnYou, isNull);
        },
      );
    },
  );
}
