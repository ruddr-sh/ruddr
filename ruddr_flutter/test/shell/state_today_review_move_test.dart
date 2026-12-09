import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';

import '../support/state_page_fixtures.dart';

/// A unit whose review moved to another reviewer (S395; state.md, *Today
/// and Next*), as the server sends it, its move's step naming the
/// reviewers: its builder's bar goes on past the move, and each review is
/// on the lane of the reviewer of its time.
void main() {
  group(
    'Given S79, as the server sends it, given round 1\'s findings at 09:50 by reviewer, its review moved to reviewer-2 at 10:00 while implementer fixes it,',
    () {
      late List<wire.UnitStep> fixing;

      setUpAll(() {
        fixing = [
          _step(wire.UnitStepKind.started, 9, 0, 'implementer', round: 0),
          _step(wire.UnitStepKind.done, 9, 30, 'implementer'),
          _step(wire.UnitStepKind.findings, 9, 50, 'reviewer'),
          _step(
            wire.UnitStepKind.moved,
            10,
            0,
            'coordinator',
            text: 'its review from reviewer to reviewer-2',
          ),
        ];
      });

      group('when Today and Next reads it, still fixing,', () {
        late TodayTeam today;

        setUpAll(() {
          today = TodayTeam.of(
            StateView(units: [_unitOf(wire.UnitStatus.fixing, fixing)]),
          );
        });

        test(
          'then its fix goes on from its findings on implementer\'s lane, open.',
          () {
            expect(
              [
                for (final span in today.byLane.values.expand((spans) => spans))
                  if (span.work == TodayWork.fix)
                    (span.lane, span.from, span.to),
              ],
              [('implementer', StatePage.at(9, 50), null)],
            );
          },
        );

        test('then implementer has it in hand.', () {
          expect(
            [
              for (final unit
                  in today.inHand['implementer'] ?? const <StateUnit>[])
                unit.name,
            ],
            ['S79'],
          );
        });
      });

      group(
        'when Today and Next reads it, handed in at 10:10 and passed at 10:30 by reviewer-2,',
        () {
          late TodayTeam today;

          setUpAll(() {
            today = TodayTeam.of(
              StateView(
                units: [
                  _unitOf(wire.UnitStatus.passed, [
                    ...fixing,
                    _step(
                      wire.UnitStepKind.done,
                      10,
                      10,
                      'implementer',
                      round: 2,
                    ),
                    _step(
                      wire.UnitStepKind.passed,
                      10,
                      30,
                      'reviewer-2',
                      round: 2,
                    ),
                  ]),
                ],
              ),
            );
          });

          test(
            'then each review is on the lane of the reviewer who gave it.',
            () {
              expect(
                [
                  for (final span in today.byLane.values.expand(
                    (spans) => spans,
                  ))
                    if (span.work == TodayWork.review) (span.round, span.lane),
                ],
                [(1, 'reviewer'), (2, 'reviewer-2')],
              );
            },
          );

          test('then its fix runs from its findings to its next hand-in.', () {
            expect(
              [
                for (final span in today.byLane.values.expand((spans) => spans))
                  if (span.work == TodayWork.fix) (span.from, span.to),
              ],
              [(StatePage.at(9, 50), StatePage.at(10, 10))],
            );
          });
        },
      );
    },
  );

  test(
    'Given S79, as the server sends it, handed in at 09:30 and its review moved from reviewer to reviewer-2 at 10:00 as it waited, never taken by reviewer, '
    'when Today and Next reads it, '
    'then its review is on reviewer-2\'s lane alone, from the move, open.',
    () {
      final today = TodayTeam.of(
        StateView(
          units: [
            _unitOf(wire.UnitStatus.review, [
              _step(wire.UnitStepKind.started, 9, 0, 'implementer', round: 0),
              _step(wire.UnitStepKind.done, 9, 30, 'implementer'),
              _step(
                wire.UnitStepKind.moved,
                10,
                0,
                'coordinator',
                text: 'its review from reviewer to reviewer-2',
              ),
            ]),
          ],
        ),
      );

      expect(
        [
          for (final span in today.byLane.values.expand((spans) => spans))
            if (span.work == TodayWork.review) (span.lane, span.from, span.to),
        ],
        [('reviewer-2', StatePage.at(10, 0), null)],
      );
    },
  );
}

/// A step of S79's as the server sends it, at [hour]:[minute] of the
/// state page's day, by [by] (mechanics only).
wire.UnitStep _step(
  wire.UnitStepKind kind,
  int hour,
  int minute,
  String by, {
  int round = 1,
  String? text,
}) => wire.UnitStep(
  unitId: 79,
  at: StatePage.at(hour, minute),
  kind: kind,
  by: by,
  round: round,
  text: text,
);

/// S79, built by implementer and reviewed by reviewer-2 now, at [status],
/// with [steps], as the app maps it from the server's (mechanics only).
StateUnit _unitOf(wire.UnitStatus status, List<wire.UnitStep> steps) =>
    stateUnitOf(
      wire.StateUnit(
        name: 'S79',
        title: 'Reviewed',
        kind: wire.StateItemKind.feature,
        member: 'implementer',
        reviewer: 'reviewer-2',
        status: status,
        place: 1,
        steps: steps,
      ),
    );
