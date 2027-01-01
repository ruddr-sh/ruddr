import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/app.dart' show deliver;
import '../support/check_jobs.dart';
import '../support/check_logs.dart';
import '../support/motion.dart' show midMotion;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_checks.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// The list of a pull request's checks on the phone says how far they are, then each
// job, as the desktop's does (A814; design page 163, *On the phone*;
// test/shell/checks_list_test.dart).

/// A job of six runs, the third failed and the last two going, with [now] in the
/// place of the last.
ReviewChecks _tides({ReviewChecksRow? now}) => MadeChecks.of([
  ranFor(3, 'Tide tables (atlas)', number: 20),
  ranFor(7, 'Tide tables (basalt)', number: 21),
  ranFor(
    6,
    'Tide tables (cairn)',
    number: 22,
    state: ReviewChecksState.failed,
    step: 'Read the stations',
  ),
  ranFor(4, 'Tide tables (delta)', number: 23),
  goesFor(5, 'Tide tables (ember)', number: 24),
  now ?? goesFor(2, 'Tide tables (fjord)', number: 25),
]);

void main() {
  readsSemantics();

  testWidgets(
    "Given PR #212's review on the phone, 497 of its 506 checks done and one of them failed, "
    'when Checks is tapped, '
    'then its list says how many failed and are done, about how long is left, and the job that failed first, its squares and what failed and goes under it.',
    (tester) async {
      await openReviewOnPhone(tester, CheckLogs.backend(ManyChecks.failed));

      await openChecks(tester);

      expect(progressRead(tester).says, [
        '1 failed, 497 of 506 done',
        'About 4 min left · 14 min so far',
      ]);
      expect(squaresRead(tester, 'Integration tests'), hasLength(90));
      expect(checksRead(tester).take(4), [
        'Integration tests | 1 failed · 86 of 90',
        matches(r'^✕ \| embedded.*….*\(2/4\), ubuntu-latest \| 10 min$'),
        ManyChecks.failedStep,
        matches(r'^◌ \| embedded.*….*\(1/4\), macos-latest \| 8 min$'),
      ]);
    },
  );

  group(
    "Given PR #212's review on the phone on its checks, a job of six runs, one failed and two going,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CheckLogs.backend(_tides()));

      Future<void> open(WidgetTester tester) async {
        await openReviewOnPhone(tester, backend);
        await openChecks(tester);
      }

      testWidgets('when one of its squares is tapped, '
          'then every run of the job is listed, and no log opens.', (
        tester,
      ) async {
        await open(tester);

        await tester.tapAt(squareAt(tester, 'Tide tables', 1));
        await letPageSettle(tester);

        expect(checksRead(tester), [
          'Tide tables | 1 failed · 4 of 6',
          '✕ | cairn | 6 min',
          'Read the stations',
          '◌ | ember | 5 min',
          '◌ | fjord | 2 min',
          '✓ | basalt | 7 min',
          '✓ | delta | 4 min',
          '✓ | atlas | 3 min',
        ]);
        expect(checkLog, findsNothing);
      });

      testWidgets('when the row of the one that failed is tapped, '
          'then its log opens on its own screen.', (tester) async {
        await open(tester);

        await pressOn(tester, checkLine('Tide tables (cairn)'));

        expect(checkLog, findsOneWidget);
      });

      testWidgets(
        'when one that goes fails, '
        'then its square turns where it stands, and it is listed before those that go.',
        (tester) async {
          await open(tester);

          backend.tellReview(
            MadeChecks.reviewOf(
              _tides(
                now: ranFor(
                  2,
                  'Tide tables (fjord)',
                  number: 25,
                  ago: 2,
                  state: ReviewChecksState.failed,
                ),
              ),
            ),
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = squaresRead(tester, 'Tide tables').last;
          await letPageSettle(tester);

          expect(
            [midway, squaresRead(tester, 'Tide tables').last],
            ['turning', 'failed'],
          );
          expect(checksRead(tester), [
            'Tide tables | 2 failed · 5 of 6',
            '✕ | cairn | 6 min',
            'Read the stations',
            '✕ | fjord | 2 min',
            '◌ | ember | 5 min',
          ]);
        },
      );

      testWidgets(
        'when it is read aloud, '
        'then its squares are heard by the one that failed, and the next as it goes on.',
        (tester) async {
          await open(tester);

          final squares = heardNamed('Tide tables, each run');

          expect(
            (squares.value, squares.increasedValue),
            (
              'Tide tables (cairn) · failed after 6 min',
              'Tide tables (delta) · passed in 4 min',
            ),
          );
        },
      );
    },
  );
}
