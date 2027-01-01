import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/app.dart' show deliver, mouseIn;
import '../support/check_jobs.dart';
import '../support/check_logs.dart';
import '../support/descendant.dart';
import '../support/motion.dart' show midMotion, settle;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_checks.dart';
import '../support/review_steps.dart' show tipSays;
import '../support/reviews.dart';
import '../support/semantics.dart';

// A pull request's checks in its review's list say how far they are, then each job,
// a square for each of its runs (A814; github.md, *The Checks list says how far they
// are, then each job*; checks-list/p1 A; design page 163). The phone's are in
// test/phone/checks_list_test.dart.

/// A window with room for every row of a list with few of them.
const _tall = Size(1480, 1500);

/// The eight runs of a job by their names, one for each way one stands but for two
/// that go, and Lint, made before it, which passed.
final _tides = {
  'atlas': ranFor(3, 'Tide tables (atlas)', number: 20),
  'basalt': ranFor(
    6,
    'Tide tables (basalt)',
    number: 21,
    state: ReviewChecksState.failed,
    step: 'Read the stations',
  ),
  'cairn': goesFor(2, 'Tide tables (cairn)', number: 22),
  'delta': goesFor(5, 'Tide tables (delta)', number: 23),
  'ember': waitsFor('Tide tables (ember)', number: 24),
  'fjord': ranFor(
    4,
    'Tide tables (fjord)',
    number: 25,
    state: ReviewChecksState.cancelled,
  ),
  'grove': skippedRun('Tide tables (grove)', number: 26),
  'heron': ranFor(7, 'Tide tables (heron)', number: 27),
};
final _lint = ranFor(1, 'Lint', number: 10);

/// Those of [_tides] with [now] in the place of their namesakes, and Lint.
ReviewChecks _tidesWith([Map<String, ReviewChecksRow> now = const {}]) =>
    MadeChecks.of([
      _lint,
      ...{..._tides, ...now}.values,
    ]);

/// A job of [runs] whose ones go, each a minute longer than the next.
ReviewChecks _going(int runs) => MadeChecks.of([
  for (var run = 1; run <= runs; run++)
    goesFor(20 - run, 'Tide tables ($run of $runs)', number: run),
]);

void main() {
  readsSemantics();

  group(
    "Given PR #212's review, 497 of its 506 checks done, five of its bootstrap tests and four of its integration tests going,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CheckLogs.backend(ManyChecks.still));

      testWidgets(
        'when Checks is clicked, '
        'then its list says how many are done of how many, about how long is left and how long it has been, in the ring of them.',
        (tester) async {
          await openChecksOn(tester, backend);

          final (:ring, :inIt, :says) = progressRead(tester);
          expect(ring?.passed, greaterThan(480));
          expect(ring?.failed, 0);
          expect(inIt, '98%');
          expect(says, ['497 of 506 done', 'About 4 min left · 14 min so far']);
        },
      );

      testWidgets(
        'when Checks is clicked, '
        'then the two jobs that go come first, then the rest as they were made, each with how many are done.',
        (tester) async {
          await openChecksOn(tester, backend, window: const Size(1480, 1900));

          expect(checksRead(tester).where((row) => !row.startsWith('◌')), [
            'Bootstrap tests | 63 of 68',
            'Integration tests | 86 of 90',
            'Unit tests | 148',
            'Migration tests | 64',
            'CLI end to end | 48',
            'Templates | 36',
            'Release build | 24',
            'Analyze | 15',
            'Docs | 6',
            'Publish dry run | 5 skipped of 6',
            '✓ | Format | 21 s',
          ]);
        },
      );

      testWidgets(
        'when Checks is clicked, '
        'then the bootstrap tests have a square for each run, by its name, and the five that go under them, the longest first.',
        (tester) async {
          await openChecksOn(tester, backend);

          final squares = squaresRead(tester, 'Bootstrap tests');
          expect(squares, hasLength(68));
          expect(
            [
              for (final (at, looks) in squares.indexed)
                if (looks != 'passed') (at, looks),
            ],
            [
              for (final at in const [19, 24, 31, 60, 63]) (at, 'running'),
            ],
          );
          expect(checksRead(tester).sublist(1, 6), [
            '◌ | 3.47.3, ubuntu-latest, 8 | 6 min',
            '◌ | 3.47.3, windows-latest, 1 | 6 min',
            '◌ | 3.47.3, windows-latest, 8 | 5 min',
            '◌ | 3.50.0, windows-latest, 1 | 5 min',
            '◌ | 3.50.0, windows-latest, 4 | 4 min',
          ]);
        },
      );

      testWidgets('when Checks is clicked, '
          'then the 148 unit tests are one thing drawn.', (tester) async {
        await openChecksOn(tester, backend, window: _tall);

        expect(squaresRead(tester, 'Unit tests'), hasLength(148));
        expect(
          descendant(
            of: squaresOf('Unit tests'),
            matching: find.byType(CustomPaint),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when Checks is clicked, '
        'then an integration test too long for its row is cut before what tells it from the others, which stays.',
        (tester) async {
          await openChecksOn(tester, backend);

          expect(
            checksRead(tester).where((row) => row.contains('macos-latest')),
            everyElement(
              matches(
                r'^◌ \| embedded.*….*\([1-4]/4\), macos-latest \| \d min$',
              ),
            ),
          );
        },
      );

      testWidgets(
        'when 60 of the unit tests\' machine is typed in Find a check, '
        'then the one run that has it stands under its job.',
        (tester) async {
          await openChecksOn(tester, backend);

          await tester.enterText(
            inReviewList(find.byType(EditableText)),
            '60 of 148',
          );
          await letPageSettle(tester);

          expect(checksRead(tester), [
            'Unit tests',
            startsWith('✓ | 60 of 148 | '),
          ]);
        },
      );

      testWidgets('when Checks is clicked and all but one of them have ended, '
          'then the ring says 99%, never all of them.', (tester) async {
        await openChecksOn(tester, backend);

        backend.tellReview(
          MadeChecks.reviewOf(
            MadeChecks.of([
              ...ManyChecks.ended.rows.skip(1),
              goesFor(3, ManyChecks.ended.rows.first.name, number: 0),
            ]),
          ),
        );
        await letPageSettle(tester);

        final (ring: _, :inIt, :says) = progressRead(tester);
        expect((inIt, says.first), ('99%', '505 of 506 done'));
      });

      testWidgets(
        'when Checks is clicked and all of them have ended well, '
        'then ✓ stands in the ring, with how many passed, how many were skipped and how long they took.',
        (tester) async {
          await openChecksOn(tester, backend);

          backend.tellReview(MadeChecks.reviewOf(ManyChecks.ended));
          await letPageSettle(tester);

          final (:ring, :inIt, :says) = progressRead(tester);
          expect(ring, (passed: 506, failed: 0, toGo: 0));
          expect(inIt, '✓');
          expect(says, ['501 passed, 5 skipped', 'In 18 min']);
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review, 497 of its 506 checks done and one of them failed, "
    'when Checks is clicked, '
    'then how many failed comes first, and so does its job, the run and the step it failed at before those that go.',
    (tester) async {
      await openChecksOn(tester, CheckLogs.backend(ManyChecks.failed));

      expect(progressRead(tester).says, [
        '1 failed, 497 of 506 done',
        'About 4 min left · 14 min so far',
      ]);
      expect(checksRead(tester).take(4), [
        'Integration tests | 1 failed · 86 of 90',
        matches(r'^✕ \| embed.*….*\(2/4\), ubuntu-latest \| 10 min$'),
        ManyChecks.failedStep,
        matches(r'^◌ \| embedded.*….*\(1/4\), macos-latest \| 8 min$'),
      ]);
    },
  );

  testWidgets(
    "Given PR #212's review, its 506 checks begun 2 min ago, most waiting for a machine and none of its bootstrap tests ended, "
    'when Checks is clicked, '
    'then it says how long it has been and not how long is left, and those that wait are faint squares and no rows.',
    (tester) async {
      await openChecksOn(tester, CheckLogs.backend(ManyChecks.begun));

      expect(progressRead(tester).says, ['20 of 506 done', '2 min so far']);
      expect(squaresRead(tester, 'Bootstrap tests'), [
        for (var run = 0; run < 6; run++) 'running',
        for (var run = 6; run < 68; run++) 'waiting',
      ]);
      expect(checksRead(tester).sublist(1, 6), [
        for (var part = 1; part <= 4; part++)
          '◌ | 3.47.3, macos-latest, $part | 1 min',
        '2 more running',
      ]);
    },
  );

  testWidgets(
    "Given PR #212's review of fourteen checks, one alone that goes and a job of three, two of them going, "
    'when Checks is clicked, '
    'then the one alone is a row, the job lists its three with no squares, and how long is left is not said, as the one alone has none to go by.',
    (tester) async {
      await openChecksOn(tester, CheckLogs.backend(fewChecks));

      expect(checksRead(tester).take(6), [
        '◌ | Preview | 4 min',
        'Integration tests | 1 of 3',
        '◌ | macos-latest | 9 min',
        '◌ | windows-latest | 9 min',
        '✓ | ubuntu-latest | 9 min',
        '✓ | Format | 1 min',
      ]);
      expect(squaresOf('Integration tests'), findsNothing);
      expect(progressRead(tester).says, ['11 of 14 done', '10 min so far']);
    },
  );

  group(
    "Given PR #212's review on its checks, a job of eight runs, one failed, one cancelled, two going and one waiting, and Lint, which passed,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CheckLogs.backend(_tidesWith()));

      Future<void> open(WidgetTester tester) =>
          openChecksOn(tester, backend, window: _tall);

      Future<void> tell(
        WidgetTester tester,
        Map<String, ReviewChecksRow> now,
      ) async {
        backend.tellReview(MadeChecks.reviewOf(_tidesWith(now)));
        await deliver(tester);
      }

      testWidgets(
        'when it opens, '
        'then each square says how its run stands, in the order of their names.',
        (tester) async {
          await open(tester);

          expect(squaresRead(tester, 'Tide tables'), [
            'passed',
            'failed',
            'running',
            'running',
            'waiting',
            'cancelled',
            'skipped',
            'passed',
          ]);
        },
      );

      testWidgets(
        'when it opens, '
        'then what failed and what was cancelled is listed under the squares, then what goes, the longest first, and not the one that waits.',
        (tester) async {
          await open(tester);

          expect(checksRead(tester), [
            'Tide tables | 1 failed · 5 of 8',
            '✕ | basalt | 6 min',
            'Read the stations',
            '✕ | fjord | 4 min',
            '◌ | delta | 5 min',
            '◌ | cairn | 2 min',
            '✓ | Lint | 1 min',
          ]);
        },
      );

      testWidgets(
        "when the job's name is clicked, "
        'then every run of it is listed, the one that waits after those that go, then the slowest first and the skipped one last.',
        (tester) async {
          await open(tester);

          await pressOn(tester, checkLine('Tide tables'));

          expect(checksRead(tester).sublist(4), [
            '◌ | delta | 5 min',
            '◌ | cairn | 2 min',
            '○ | ember',
            '✓ | heron | 7 min',
            '✓ | atlas | 3 min',
            '– | grove',
            '✓ | Lint | 1 min',
          ]);
        },
      );

      testWidgets("when the job's name is clicked twice, "
          'then only what failed and what goes is listed again.', (
        tester,
      ) async {
        await open(tester);

        await pressOn(tester, checkLine('Tide tables'));
        await pressOn(tester, checkLine('Tide tables'));

        expect(checksRead(tester), hasLength(7));
      });

      testWidgets('when the pointer rests on the square of one that goes, '
          'then its tip says its whole name and for how long it has gone.', (
        tester,
      ) async {
        await open(tester);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(squareAt(tester, 'Tide tables', 2));
        await settle(tester);

        expect(tipSays(tester), ['Tide tables (cairn) · running for 2 min']);
      });

      testWidgets(
        'when the pointer rests on the square of one that goes and it passes, '
        'then its square turns where it stands, and its tip says how long it took.',
        (tester) async {
          await open(tester);
          final mouse = await mouseIn(tester);
          final before = squareAt(tester, 'Tide tables', 2);
          await mouse.moveTo(before);
          await settle(tester);

          await tell(tester, {
            'cairn': ranFor(2, 'Tide tables (cairn)', number: 22, ago: 2),
          });
          await tester.pump(midMotion);
          final midway = squaresRead(tester, 'Tide tables')[2];
          await letPageSettle(tester);

          expect(
            [midway, squaresRead(tester, 'Tide tables')[2]],
            ['turning', 'passed'],
          );
          expect(squareAt(tester, 'Tide tables', 2), before);
          expect(tipSays(tester), ['Tide tables (cairn) · passed in 2 min']);
        },
      );

      testWidgets(
        'when the pointer rests on the square of the one that was cancelled and it is asked again, '
        'then its tip goes on saying that one, which waits.',
        (tester) async {
          await open(tester);
          final mouse = await mouseIn(tester);
          await mouse.moveTo(squareAt(tester, 'Tide tables', 5));
          await settle(tester);
          final before = tipSays(tester);

          await tell(tester, {
            'fjord': waitsFor('Tide tables (fjord)', number: 90),
          });
          await letPageSettle(tester);

          expect(
            [before, tipSays(tester)],
            [
              ['Tide tables (fjord) · cancelled after 4 min'],
              ['Tide tables (fjord) · waits its turn'],
            ],
          );
        },
      );

      testWidgets('when the square of the one that passed last is clicked, '
          'then its log opens, and it is listed under its job, lit.', (
        tester,
      ) async {
        await open(tester);

        await tester.tapAt(squareAt(tester, 'Tide tables', 7));
        await letPageSettle(tester);

        expect(reviewRowsLit(tester), ['Tide tables (heron), passed, 7 min']);
        expect(checksRead(tester)[6], '✓ | heron | 7 min');
        expect(checksView, findsOneWidget);
      });

      testWidgets(
        'when one that goes passes and the row of the other that goes is clicked, '
        "then that one's log opens and it alone is lit.",
        (tester) async {
          await open(tester);

          await tell(tester, {
            'delta': ranFor(5, 'Tide tables (delta)', number: 23, ago: 5),
          });
          await letPageSettle(tester);
          await tester.tap(checkLine('Tide tables (cairn)'));
          await letPageSettle(tester);

          expect(reviewRowsLit(tester), [
            'Tide tables (cairn), running, 2 min so far',
          ]);
          expect(checksView, findsOneWidget);
        },
      );

      testWidgets(
        'when one that goes passes while the pointer is on the list, '
        'then its row stays where it is, now passed, and so does every other; and it goes as the pointer leaves.',
        (tester) async {
          await open(tester);
          final mouse = await mouseIn(tester);
          await mouse.moveTo(
            tester.getCenter(checkLine('Tide tables (cairn)')),
          );
          await letPageSettle(tester);
          final cairn = checkLine('Tide tables (cairn)');
          final lint = checkLine('Lint');
          final before = [tester.getRect(cairn), tester.getRect(lint)];

          await tell(tester, {
            'delta': ranFor(5, 'Tide tables (delta)', number: 23, ago: 5),
          });
          await letPageSettle(tester);
          final held = checksRead(tester);
          final after = [tester.getRect(cairn), tester.getRect(lint)];
          await mouse.moveTo(Offset.zero);
          await letPageSettle(tester);

          expect(after, before);
          expect(held.sublist(4, 6), [
            '✓ | delta | 5 min',
            '◌ | cairn | 2 min',
          ]);
          expect(checksRead(tester).sublist(4), [
            '◌ | cairn | 2 min',
            '✓ | Lint | 1 min',
          ]);
        },
      );

      testWidgets(
        'when the pointer rests on one that goes and the one over it fails at a step, '
        'then the row under the pointer stays where it is, and the step is told as the pointer leaves.',
        (tester) async {
          await open(tester);
          final mouse = await mouseIn(tester);
          final cairn = checkLine('Tide tables (cairn)');
          await mouse.moveTo(tester.getCenter(cairn));
          await letPageSettle(tester);
          final before = tester.getRect(cairn);

          await tell(tester, {
            'delta': ranFor(
              5,
              'Tide tables (delta)',
              number: 23,
              ago: 5,
              state: ReviewChecksState.failed,
              step: 'Count the tides',
            ),
          });
          await letPageSettle(tester);
          final held = checksRead(tester);
          final after = tester.getRect(cairn);
          await mouse.moveTo(Offset.zero);
          await letPageSettle(tester);

          expect(after, before);
          expect(held.sublist(4, 6), [
            '✕ | delta | 5 min',
            '◌ | cairn | 2 min',
          ]);
          expect(checksRead(tester), contains('Count the tides'));
        },
      );

      testWidgets(
        'when the pointer rests on one that goes and the one that failed is asked again, '
        'then the row under the pointer stays where it is.',
        (tester) async {
          await open(tester);
          final mouse = await mouseIn(tester);
          final cairn = checkLine('Tide tables (cairn)');
          await mouse.moveTo(tester.getCenter(cairn));
          await letPageSettle(tester);
          final before = tester.getRect(cairn);

          await tell(tester, {
            'basalt': waitsFor('Tide tables (basalt)', number: 90),
          });
          await letPageSettle(tester);

          expect(tester.getRect(cairn), before);
          expect(checksRead(tester), isNot(contains('Read the stations')));
        },
      );

      testWidgets(
        'when Files is clicked, one that goes fails and Checks is clicked, the pointer on the list all along, '
        'then the one that failed is listed with what failed.',
        (tester) async {
          await open(tester);
          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(reviewKey('Files')));
          await pressReviewKey(tester, 'Files');

          await tell(tester, {
            'cairn': ranFor(
              2,
              'Tide tables (cairn)',
              number: 22,
              ago: 2,
              state: ReviewChecksState.failed,
            ),
          });
          await pressReviewKey(tester, 'Checks');

          expect(checksRead(tester).take(4), [
            'Tide tables | 2 failed · 6 of 8',
            '✕ | basalt | 6 min',
            'Read the stations',
            '✕ | cairn | 2 min',
          ]);
        },
      );

      testWidgets(
        'when one fails and, while its square turns, another does, '
        'then the first goes on turning from where it was, and both end failed.',
        (tester) async {
          await open(tester);
          final cairn = ranFor(
            2,
            'Tide tables (cairn)',
            number: 22,
            ago: 2,
            state: ReviewChecksState.failed,
          );
          final delta = ranFor(
            5,
            'Tide tables (delta)',
            number: 23,
            ago: 5,
            state: ReviewChecksState.failed,
          );

          await tell(tester, {'cairn': cairn});
          await tester.pump(midMotion);
          await tell(tester, {'cairn': cairn, 'delta': delta});
          final asTheSecondBegins = squaresRead(
            tester,
            'Tide tables',
          ).sublist(2, 4);
          await letPageSettle(tester);

          expect(asTheSecondBegins, ['turning', 'running']);
          expect(squaresRead(tester, 'Tide tables').sublist(2, 4), [
            'failed',
            'failed',
          ]);
        },
      );

      testWidgets(
        'when the one that failed is asked again, and comes under a new number, '
        'then its square goes on in its place, waiting.',
        (tester) async {
          await open(tester);
          final before = squareAt(tester, 'Tide tables', 1);

          await tell(tester, {
            'basalt': waitsFor('Tide tables (basalt)', number: 90),
          });
          await letPageSettle(tester);

          expect(squaresRead(tester, 'Tide tables')[1], 'waiting');
          expect(squareAt(tester, 'Tide tables', 1), before);
        },
      );

      testWidgets(
        'when its last runs end well but for the one that failed, '
        'then its count says how many failed of how many, and what goes is listed no more.',
        (tester) async {
          await open(tester);

          await tell(tester, {
            'cairn': ranFor(2, 'Tide tables (cairn)', number: 22, ago: 2),
            'delta': ranFor(5, 'Tide tables (delta)', number: 23, ago: 5),
            'ember': ranFor(1, 'Tide tables (ember)', number: 24, ago: 1),
          });
          await letPageSettle(tester);

          expect(checksRead(tester), [
            'Tide tables | 1 failed of 8',
            '✕ | basalt | 6 min',
            'Read the stations',
            '✕ | fjord | 4 min',
            '✓ | Lint | 1 min',
          ]);
          final (ring: _, :inIt, :says) = progressRead(tester);
          expect(inIt, '✕');
          expect(says.first, startsWith('1 failed, 1 cancelled'));
        },
      );

      testWidgets(
        'when the keyboard comes to its squares, goes two on by the arrows and Enter is pressed, '
        'then the log of the run two after the one that failed opens.',
        (tester) async {
          await open(tester);
          _focusOn(tester, squaresOf('Tide tables'));
          await tester.pump();

          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(reviewRowsLit(tester), [
            startsWith('Tide tables (delta), running, 5 min'),
          ]);
        },
      );

      testWidgets(
        'when the arrows go to the one that was cancelled, it is asked again and Enter is pressed, '
        'then the log of the one asked again opens.',
        (tester) async {
          await open(tester);
          _focusOn(tester, squaresOf('Tide tables'));
          await tester.pump();
          for (var on = 0; on < 4; on++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          }

          await tell(tester, {
            'fjord': waitsFor('Tide tables (fjord)', number: 90),
          });
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(reviewRowsLit(tester), [
            startsWith('Tide tables (fjord), waits its turn'),
          ]);
        },
      );

      testWidgets(
        'when it is read aloud, '
        'then the job is heard with how many are done, failed, cancelled and skipped, and its squares by the one that failed, the next after it.',
        (tester) async {
          await open(tester);

          expect(
            screenReaderLabels(),
            containsOnce(
              'Tide tables, 5 of 8 done, 1 failed, 1 cancelled, 1 skipped',
            ),
          );
          final squares = heardNamed('Tide tables, each run');
          expect(
            (squares.value, squares.increasedValue, squares.decreasedValue),
            (
              'Tide tables (basalt) · failed after 6 min',
              'Tide tables (cairn) · running for 2 min',
              'Tide tables (atlas) · passed in 3 min',
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review on its checks, a job of seven that all go, "
    'when its 3 more running is clicked, '
    'then all seven are listed.',
    (tester) async {
      await openChecksOn(tester, CheckLogs.backend(_going(7)));
      final before = checksRead(tester);

      await pressOn(tester, inChecks(find.text('3 more running')));

      expect(before.last, '3 more running');
      expect(checksRead(tester), [
        'Tide tables | 0 of 7',
        for (var run = 1; run <= 7; run++) '◌ | $run of 7 | ${20 - run} min',
      ]);
    },
  );

  testWidgets(
    "Given PR #212's review on its checks, a job of six that goes on after Lint, which passed, "
    'when its last run ends while the pointer is on the list, and the pointer leaves, '
    'then it stays first until the pointer leaves, and goes after Lint then.',
    (tester) async {
      ReviewChecks checks({required bool ended}) => MadeChecks.of([
        _lint,
        for (var run = 1; run <= 5; run++)
          ranFor(3, 'Tide tables ($run of 6)', number: 20 + run),
        ended
            ? ranFor(4, 'Tide tables (6 of 6)', number: 26, ago: 4)
            : goesFor(4, 'Tide tables (6 of 6)', number: 26),
      ]);
      final backend = CheckLogs.backend(checks(ended: false));
      await openChecksOn(tester, backend);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(checkLine('Lint')));
      await letPageSettle(tester);

      backend.tellReview(MadeChecks.reviewOf(checks(ended: true)));
      await letPageSettle(tester);
      final held = checksRead(tester);
      await mouse.moveTo(Offset.zero);
      await letPageSettle(tester);

      expect(held, [
        'Tide tables | 6',
        '✓ | 6 of 6 | 4 min',
        '✓ | Lint | 1 min',
      ]);
      expect(checksRead(tester), ['✓ | Lint | 1 min', 'Tide tables | 6']);
    },
  );
}

/// Gives the keyboard to what [finder] finds, as Tab does.
void _focusOn(WidgetTester tester, Finder finder) {
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  addTearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );
  Focus.of(
    tester.element(descendant(of: finder, matching: find.byType(CustomPaint))),
  ).requestFocus();
}
