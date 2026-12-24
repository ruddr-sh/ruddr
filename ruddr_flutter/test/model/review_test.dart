import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart' show UnitStatus;

import '../support/review_fixtures.dart';

void main() {
  group(
    "Given a team's review of S128's timing_test.dart and clock_test.dart, neither's lines read, narrowed to S128,",
    () {
      const timing = 'S128/test/timing_test.dart';
      const clock = 'S128/test/clock_test.dart';
      late Review review;
      late Review narrowed;

      setUp(() {
        review = TeamReview.reviewOf(
          folders: const [
            ReviewFolder(
              key: 'S128',
              name: 'S128',
              branch: 'sync-v2',
              base: TeamReview.landed,
              head: TeamReview.s128,
            ),
          ],
          units: const [
            ReviewUnit(
              key: 'S128',
              name: 'S128',
              title: "The server's timing tests hold",
              member: 'implementer',
              reviewer: 'reviewer',
              status: UnitStatus.fixing,
              round: 1,
            ),
          ],
          files: [
            for (final (id, path) in const [('t1', timing), ('t2', clock)])
              ReviewFile(
                path: path,
                folderKey: 'S128',
                folderPath: path.substring('S128/'.length),
                changes: [
                  ReviewChange(
                    id: id,
                    oldStart: 0,
                    oldCount: 0,
                    newStart: 1,
                    newCount: 1,
                    lines: const [],
                    added: 1,
                  ),
                ],
                linesIn: false,
              ),
          ],
          commits: const [],
        );
        narrowed = review.scopedTo('S128');
      });

      group("when timing_test.dart's lines are read,", () {
        late Review read;

        setUp(() {
          read = review
              .withChangesOf((
                base: TeamReview.landed,
                head: TeamReview.s128,
                path: timing,
                changes: [
                  FoldersReview.added('t1', [
                    'clock.elapse(minute);',
                  ], TeamReview.s128),
                ],
              ))
              .scopedTo('S128');
        });

        test('then its file holds them.', () {
          expect(
            read.fileAt(timing)!.changes.single.lines.single.text,
            'clock.elapse(minute);',
          );
        });

        test(
          "then the unit's files as listed are the very list they were.",
          () {
            expect(read.listed, same(narrowed.listed));
          },
        );

        test("then the unit's state is the very one it was.", () {
          expect(read.state, same(narrowed.state));
        });
      });
    },
  );
}
