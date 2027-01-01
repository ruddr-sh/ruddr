import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';

import '../support/one_unit_review.dart';
import '../support/reviews.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import 'state_today_test.dart' show openToday;
import 'team_review_test.dart' show openTeamReview;

// A finished unit that waits to land with others (S1031; the owner, 2026-12-30,
// on one whose card read Held: "How did this finished and still show as
// 'held'?"): its card, and its row in its team's review, say it passed and
// what it goes in with, and its bar ends where its work did.

void main() {
  group(
    'Given Sync v2 with Retry uploads worked on from 17:00, held at 17:30 and passed at 18:30 to go in with the seventh part, its state open,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: StatePage.today.copyWith(
            units: [
              StatePage.unit(
                'A1',
                'Retry uploads',
                status: UnitStatus.passed,
                goesInWith: 'the seventh part',
                place: 1,
                steps: [
                  StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
                  StatePage.step(UnitStepKind.held, 17, 30, 'coordinator'),
                  StatePage.step(UnitStepKind.passed, 18, 30, 'reviewer'),
                ],
              ),
            ],
          ),
        ),
      );

      testWidgets(
        'when the mouse rests on its bar, '
        'then its card says it passed and goes in with the seventh part, in no order.',
        (tester) async {
          await openToday(tester, backend);

          await restMouseOn(tester, barOf('Retry uploads', TodayWork.build));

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

      testWidgets('when it shows, '
          'then its bar ends at 17:30, where its work did.', (tester) async {
        await openToday(tester, backend);

        expect(
          tester
              .widget<TodayBar>(barOf('Retry uploads', TodayWork.build))
              .span
              .to,
          StatePage.at(17, 30),
        );
      });

      testWidgets('when it shows, '
          "then it waits in no one's Next.", (tester) async {
        await openToday(tester, backend);

        expect([
          ...nextOn(tester, 'reviewer'),
          ...nextOn(tester, 'implementer'),
        ], isEmpty);
      });
    },
  );

  group(
    'Given Sync v2 with Retry uploads worked on from 17:00, waiting on your answer from 17:30 and passed at 18:30, not answered, to go in with the seventh part,',
    () {
      late StateView state;

      setUp(
        () => state = StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'A1',
              'Retry uploads',
              status: UnitStatus.passed,
              goesInWith: 'the seventh part',
              place: 1,
              steps: [
                StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
                StatePage.step(UnitStepKind.blocked, 17, 30, 'implementer'),
                StatePage.step(UnitStepKind.passed, 18, 30, 'reviewer'),
              ],
            ),
          ],
        ),
      );

      testWidgets(
        'when its state opens, '
        'then its wait on you ends at 18:30, where it passed, and nothing says that it waits on you.',
        (tester) async {
          await openToday(tester, StatePage.backend(state: state));

          expect(
            (
              to: tester
                  .widget<TodayBar>(barOf('Retry uploads', TodayWork.wait))
                  .span
                  .to,
              says: inToday(find.text('waits on you')).evaluate().length,
            ),
            (to: StatePage.at(18, 30), says: 0),
          );
        },
      );

      test('when Today and Next reads it, '
          'then no unit waits on you.', () {
        final today = TodayTeam.of(state);

        expect(today.waitOnYou, isEmpty);
      });
    },
  );

  test(
    'Given a unit worked on from 17:00 and passed at 18:00 to go in with the seventh part, never held, '
    'when Today and Next reads it, '
    "then its work ended at 18:00, and the implementer has nothing in hand.",
    () {
      final state = StateView(
        units: [
          StatePage.unit(
            'A1',
            'Retry uploads',
            status: UnitStatus.passed,
            goesInWith: 'the seventh part',
            place: 1,
            steps: [
              StatePage.step(UnitStepKind.started, 17, 0, 'implementer'),
              StatePage.step(UnitStepKind.passed, 18, 0, 'reviewer'),
            ],
          ),
        ],
      );

      final today = TodayTeam.of(state);

      expect(
        [for (final span in today.byLane['implementer']!) span.to],
        [StatePage.at(18, 0)],
      );
      expect(today.inHand['implementer'] ?? const <StateUnit>[], isEmpty);
    },
  );

  testWidgets(
    'Given Sync v2 with Retry uploads, never handed in, passed at 18:00 to go in with the seventh part and given back at 18:30, its state open, '
    'when the mouse rests on its fix, '
    'then its card says it is fixing its findings.',
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(
          units: [
            StatePage.unit(
              'A1',
              'Retry uploads',
              status: UnitStatus.fixing,
              place: 1,
              steps: [
                StatePage.step(
                  UnitStepKind.started,
                  17,
                  0,
                  'implementer',
                  round: 0,
                ),
                StatePage.step(
                  UnitStepKind.passed,
                  18,
                  0,
                  'reviewer',
                  round: 0,
                ),
                StatePage.step(
                  UnitStepKind.findings,
                  18,
                  30,
                  'coordinator',
                  round: 0,
                ),
              ],
            ),
          ],
        ),
      );
      await openToday(tester, backend);

      await restMouseOn(tester, barOf('Retry uploads', TodayWork.fix));

      expect(
        onCard(find.text('Fixing its findings · a feature')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Sync v2's team's review with Retry uploads passed in round 2 to go in with the seventh part, "
    'when its review opens given the window, '
    'then its row says it passed and goes in with the seventh part.',
    (tester) async {
      final backend = withOneUnit(
        StatePage.unit(
          'A1',
          'Retry uploads',
          status: UnitStatus.passed,
          goesInWith: 'the seventh part',
          place: 1,
        ),
        const ReviewUnit(
          key: 'A1',
          name: 'A1',
          title: 'Retry uploads',
          member: 'implementer',
          reviewer: 'reviewer',
          status: UnitStatus.passed,
          goesInWith: 'the seventh part',
          round: 2,
        ),
      );

      await openTeamReview(tester, backend);

      expect(
        reviewListed(tester),
        contains(
          'implementer · passed · goes in with the seventh part · 1 file',
        ),
      );
    },
  );
}
