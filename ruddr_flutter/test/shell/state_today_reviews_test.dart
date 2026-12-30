import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';

import '../support/state_page_fixtures.dart';

// A reviewer's day (state.md, *Today and Next*): it takes one review at a
// time, the one that came first of those waiting, however its team's state
// lists them (A691).

void main() {
  test(
    'Given three units listed last to first, handed in at 09:00, 09:10 and 09:20 and passed at 10:00, 10:30 and 10:50, '
    'when Today and Next reads them, '
    'then each review starts as the one before it ends, in the order they came.',
    () {
      final state = StateView(
        units: [
          _unit('R3', UnitStatus.passed, [
            _done(9, 20),
            StatePage.step(UnitStepKind.passed, 10, 50, 'reviewer'),
          ]),
          _unit('R2', UnitStatus.passed, [
            _done(9, 10),
            StatePage.step(UnitStepKind.passed, 10, 30, 'reviewer'),
          ]),
          _unit('R1', UnitStatus.passed, [
            _done(9, 0),
            StatePage.step(UnitStepKind.passed, 10, 0, 'reviewer'),
          ]),
        ],
      );

      final today = TodayTeam.of(state);

      expect(_reviewsIn(today), [
        ('R1', StatePage.at(9, 0), StatePage.at(10, 0)),
        ('R2', StatePage.at(10, 0), StatePage.at(10, 30)),
        ('R3', StatePage.at(10, 30), StatePage.at(10, 50)),
      ]);
    },
  );

  test(
    'Given a unit in review from 09:00 to 10:00, and one handed in at 09:10 and held at 09:50, '
    'when Today and Next reads them, '
    'then the one held before its turn shows no review.',
    () {
      final state = StateView(
        units: [
          _unit('R1', UnitStatus.passed, [
            _done(9, 0),
            StatePage.step(UnitStepKind.passed, 10, 0, 'reviewer'),
          ]),
          _unit('R2', UnitStatus.held, [
            _done(9, 10),
            StatePage.step(UnitStepKind.held, 9, 50, 'coordinator'),
          ]),
        ],
      );

      final today = TodayTeam.of(state);

      expect(_reviewsIn(today), [
        ('R1', StatePage.at(9, 0), StatePage.at(10, 0)),
      ]);
    },
  );

  test(
    'Given a review that ended at 10:00, and two units handed in at 11:00 and 11:10, neither reviewed yet, '
    'when Today and Next reads them, '
    "then the first of the two is under review, and the second waits in the reviewer's Next.",
    () {
      final state = StateView(
        units: [
          _unit('R3', UnitStatus.review, [_done(11, 10)]),
          _unit('R2', UnitStatus.review, [_done(11, 0)]),
          _unit('R1', UnitStatus.passed, [
            _done(9, 0),
            StatePage.step(UnitStepKind.passed, 10, 0, 'reviewer'),
          ]),
        ],
      );

      final today = TodayTeam.of(state);

      expect(_reviewsIn(today), [
        ('R1', StatePage.at(9, 0), StatePage.at(10, 0)),
        ('R2', StatePage.at(11, 0), null),
      ]);
      expect([for (final unit in today.next['reviewer']!) unit.name], ['R3']);
    },
  );
}

/// [today]'s reviews on the reviewer's lane, in the order it took them.
List<(String, DateTime, DateTime?)> _reviewsIn(TodayTeam today) => [
  for (final span in today.byLane['reviewer'] ?? const <TodaySpan>[])
    if (span.work == TodayWork.review) (span.unit.name, span.from, span.to),
];

/// Unit [name] of the state page's team, at [status], as its [steps] went.
StateUnit _unit(String name, UnitStatus status, List<UnitStep> steps) =>
    StatePage.unit(name, name, status: status, place: 1, steps: steps);

/// Handed to its reviewer at [hour]:[minute].
UnitStep _done(int hour, int minute) =>
    StatePage.step(UnitStepKind.done, hour, minute, 'implementer');
