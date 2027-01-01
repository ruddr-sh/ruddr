import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';

import '../support/one_unit_review.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/reviews.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import 'state_today_test.dart' show openTodayOnPhone;

// A finished unit that waits to land with others, on the phone (S1031): its
// sheet and its row in its team's review say what the desktop's card and row
// do.

void main() {
  group(
    "Given Sync v2 on the phone with Retry uploads built from 17:00 to 17:30 and passed at 18:30 to go in with the seventh part, and its team's review holding its patch,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = withOneUnit(
          StatePage.unit(
            'A1',
            'Retry uploads',
            status: UnitStatus.passed,
            goesInWith: 'the seventh part',
            place: 1,
            steps: [
              StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
              StatePage.step(UnitStepKind.done, 17, 30, 'implementer'),
              StatePage.step(UnitStepKind.passed, 18, 30, 'reviewer'),
            ],
          ),
          const ReviewUnit(
            key: 'A1',
            name: 'A1',
            title: 'Retry uploads',
            member: 'implementer',
            reviewer: 'reviewer',
            status: UnitStatus.passed,
            goesInWith: 'the seventh part',
            round: 1,
          ),
        ),
      );

      testWidgets(
        'when you tap its bar, '
        'then its sheet says it passed and goes in with the seventh part, in no order.',
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tapAndLetEnd(tester, barOf('Retry uploads', TodayWork.build));

          expect(
            (
              says: onCard(
                find.text('Passed · goes in with the seventh part · a feature'),
              ).evaluate().length,
              order: onCard(find.textContaining('order')).evaluate().length,
            ),
            (says: 1, order: 0),
          );
        },
      );

      testWidgets("when you tap Open review on its team's review's card, "
          'then its row says it passed and goes in with the seventh part.', (
        tester,
      ) async {
        await openTodayOnPhone(tester, backend);

        await tester.tap(find.text('Open review'));
        await letPageSettle(tester);

        expect(
          reviewListed(tester),
          contains(
            'implementer · passed · goes in with the seventh part · 1 file',
          ),
        );
      });
    },
  );
}
