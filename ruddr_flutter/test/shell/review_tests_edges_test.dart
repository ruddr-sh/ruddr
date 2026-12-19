import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/highlight.dart' show CodeKind;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/review_tests.dart';
import 'package:ruddr_flutter/src/theme/highlight.dart' show codeColorOf;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_tests_fixtures.dart';
import '../support/review_tests_view.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/threads.dart' show restOn;
import 'review_unit_scope_test.dart' show clickInList;
import 'team_review_test.dart' show openTeamReview;

// The review's tests as sentences at their edges (A364's round 1): a team's
// review scoped to a unit, and a unit's patch made again; tests a removed
// group or label held, each a row of its own; a test moved out of its
// group; a group reviewed whole; lines read slowly; files that all fit;
// and a test's lines in their file's colours.

/// S128's test, in the team's review, before its patch is made again and
/// after.
const _ticks = 'when time passes, then the clock ticks.';
const _rings = 'when time passes, then the alarm rings.';

/// The team's review's tests: S128's one test, titled [title], new.
ReviewTests _teamTests(String title) => ReviewTests(
  head: TeamReview.landed,
  files: [
    ReviewTestFile(
      path: 'S128/test/clock_test.dart',
      added: 1,
      calls: [
        ReviewTestCall(
          key: 'test $title',
          kind: ReviewTestKind.test,
          status: ReviewTestStatus.added,
          title: title,
          sentence: title,
          line: 1,
          end: 1,
          parts: const ['t2'],
        ),
      ],
    ),
  ],
);

/// [review] with S128's patch made again at [head], the team's head where
/// it stood.
Review _s128At(Review review, String head) => TeamReview.reviewOf(
  files: review.files,
  commits: review.commits,
  units: review.units,
  folders: [
    for (final folder in review.folders)
      if (folder.key == 'S128')
        ReviewFolder(
          key: folder.key,
          name: folder.name,
          branch: folder.branch,
          base: folder.base,
          head: head,
        )
      else
        folder,
  ],
);

void main() {
  readsSemantics();

  group('Given a team review whose tests S128 alone changes,', () {
    late FakeBackend backend;

    setUp(
      () =>
          backend = TeamReview.backend(review: TwoUnits.review())
            ..reviewTestsGiven[TeamReview.id] = _teamTests(_ticks),
    );

    testWidgets(
      'when it opens and A110 is clicked in its list, '
      'then the list has no Tests row, A110 changing no test (review.md, A unit scopes the review).',
      (tester) async {
        await openTeamReview(tester, backend);

        await clickInList(tester, 'A110 A card opens around your pointer');

        expect(testsListRow, findsNothing);
      },
    );

    testWidgets(
      'when it opens, Tests is clicked, and S128 makes its patch again, rewording its test, the team\'s head where it stood, '
      'then the Tests view reads the test\'s new title.',
      (tester) async {
        await openTeamReview(tester, backend);
        await tester.tap(testsListRow);
        await letPageSettle(tester);

        backend
          ..reviewTestsGiven[TeamReview.id] = _teamTests(_rings)
          ..tellReview(
            _s128At(
              TwoUnits.review(),
              'd4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4',
            ),
          );
        await letPageSettle(tester);

        expect(
          (
            now: testRow(_rings).evaluate().length,
            was: testRow(_ticks).evaluate().length,
          ),
          (now: 1, was: 0),
        );
      },
    );
  });

  group(
    'Given a review whose tests remove "Given a closed picker," with its two tests and the label "Picker integration" with its one, given the window,',
    () {
      late FakeBackend backend;

      setUp(() => backend = RemovedTests.backend());

      testWidgets(
        'when Tests is clicked, '
        'then each removed test stands struck as a row of its own, under the removed Given, or where the label stood.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          expect(testsShown(tester), [
            TestsPage.pickerTest,
            '− ${RemovedTests.closed}',
            '  − ${RemovedTests.saysSo}',
            '  − ${RemovedTests.keptNothing}',
            '− ${RemovedTests.passes}',
          ]);
        },
      );

      testWidgets(
        "when Tests is clicked and the pointer rests on the label's removed test, "
        'then its row offers its ↗.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          await restOn(tester, testRow(RemovedTests.passes));

          expect(openAtOf(RemovedTests.passes), findsOneWidget);
        },
      );

      testWidgets(
        "when Tests is clicked, the label's removed test's ↗ is clicked under the pointer, and what it moves settles, "
        "then the review's code shows the test's first line, at the base, in sight.",
        (tester) async {
          await openTestsExpanded(tester, backend);
          await restOn(tester, testRow(RemovedTests.passes));

          await tester.tap(openAtOf(RemovedTests.passes));
          await letPageSettle(tester);

          expect(
            tester
                .getRect(reviewCode)
                .contains(
                  tester.getCenter(
                    codeLine("    test('${RemovedTests.passes}', () {"),
                  ),
                ),
            isTrue,
          );
        },
      );

      testWidgets('when Tests and then the removed Given\'s row are clicked, '
          'then its own lines open under it, its tests\' lines left out.', (
        tester,
      ) async {
        await openTestsExpanded(tester, backend);

        await tester.tap(testRow(RemovedTests.closed));
        await letPageSettle(tester);

        expect(codeShownIn(tester, testsCode), [
          '9 − ${RemovedTests.closedLine}',
          '10 −     final picker = Picker.closed();',
          '17 −   });',
        ]);
      });

      testWidgets(
        'when Tests is clicked and j is pressed twice, '
        "then the label's removed test stands selected, each removed test a stop of its own.",
        (tester) async {
          await openTestsExpanded(tester, backend);

          await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
          await letPageSettle(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
          await letPageSettle(tester);

          expect(testsSelected(tester), [RemovedTests.passes]);
        },
      );

      testWidgets(
        "when Tests and then the label's removed test's mark are clicked, "
        'then that test alone is marked reviewed.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          await tester.tap(markOf(RemovedTests.passes));
          await letPageSettle(tester);

          expect(
            [for (final mark in backend.reviewTestMarks) ...mark.calls],
            ['removed test ${RemovedTests.integration}/${RemovedTests.passes}'],
          );
        },
      );
    },
  );

  group(
    'Given a review whose tests move "when one is picked, then it is kept." out of "Given a picker," and change its setup, given the window,',
    () {
      late FakeBackend backend;

      setUp(() => backend = MovedTests.backend());

      testWidgets(
        'when Tests is clicked, '
        'then "Given a picker," stands with its setup on All, no test under it changed (page 94, rule 7).',
        (tester) async {
          await openTestsExpanded(tester, backend);

          expect(setupsShown(tester), ['${MovedTests.picker} setup +1 −1']);
        },
      );

      testWidgets(
        'when Tests and then "Given a picker,"\'s row are clicked, '
        'then its own lines open under it, the moved test\'s old lines left out.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          await tester.tap(testRow(MovedTests.picker));
          await letPageSettle(tester);

          expect(codeShownIn(tester, testsCode), [
            "4   group('${MovedTests.picker}', () {",
            '5 −     final picker = Picker();',
            '5 +     final picker = Picker(models: [atlas]);',
            '6   });',
          ]);
        },
      );
    },
  );

  group('Given a review whose tests add six and reword one, given the window,', () {
    late FakeBackend backend;

    setUp(() => backend = TestsPage.backend());

    testWidgets(
      'when Tests is clicked, the mark of the group with nothing picked, and then its fold, 2 tests reviewed, '
      'then the group\'s two tests stand under it.',
      (tester) async {
        await openTestsExpanded(tester, backend);
        await tester.tap(markOf(TestsPage.nothingPicked));
        await letPageSettle(tester);

        await tester.tap(testRow('2 tests reviewed'));
        await letPageSettle(tester);

        expect(
          (
            one: testRow(TestsPage.keptOne).evaluate().length,
            once: testRow(TestsPage.keptOnce).evaluate().length,
          ),
          (one: 1, once: 1),
        );
      },
    );

    testWidgets(
      "when Tests and the reworded test's row are clicked, its lines read only once the motion would have ended, and the motion is midway after, "
      'then the row after it has moved down part of the way its lines take it.',
      (tester) async {
        await openTestsExpanded(tester, backend);
        final read = Completer<void>();
        backend.reviewChangesWait.add(read.future);
        final below = testRow(TestsPage.another);

        await tester.tap(testRow(TestsPage.pickedAgain));
        await tester.pump();
        await tester.pump(motionLimit);
        final before = tester.getTopLeft(below).dy;
        read.complete();
        // The frame the lines land in, then the motion's first.
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getTopLeft(below).dy;
        await letPageSettle(tester);
        final after = tester.getTopLeft(below).dy;

        expect(
          (down: midway > before, partway: midway < after),
          (down: true, partway: true),
        );
      },
    );

    testWidgets(
      "when Tests and then the code's head's next file are clicked, every row in sight, "
      "then the code's head reads models_test.dart (page 94, rule 2).",
      (tester) async {
        await openTestsExpanded(tester, backend);

        await tester.tap(inReview(find.bySemanticsLabel('Next file')));
        await letPageSettle(tester);

        expect(
          inReview(
            findWords('Reading models_test.dart · 2 of 2'),
          ).evaluate().length,
          1,
        );
      },
    );

    testWidgets(
      "when picker_test.dart is clicked in the list, and then Tests and the reworded test's row, "
      'then its first line\'s title takes in the Tests view the colour it takes in the file.',
      (tester) async {
        const line = "      test('${TestsPage.pickedAgain}', () {";
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await clickInList(tester, 'picker_test.dart');
        final inFile = colourOf(tester, codeTextOf(line), 'nothing');
        await tester.tap(testsListRow);
        await letPageSettle(tester);

        await tester.tap(testRow(TestsPage.pickedAgain));
        await letPageSettle(tester);

        expect(
          colourOf(
            tester,
            find.descendant(of: testsCode, matching: lineTextReading(line)),
            'nothing',
          ),
          inFile,
        );
      },
    );
  });

  group(
    "Given a review whose test's title alone changed, its other lines read around it with their language's tokens, given the window,",
    () {
      late FakeBackend backend;

      setUp(() => backend = AroundTests.backend());

      testWidgets(
        "when Tests and then the test's row are clicked, "
        "then a line read around its change takes the colour its language's server gives it.",
        (tester) async {
          await openTestsExpanded(tester, backend);

          await tester.tap(testRow(AroundTests.now));
          await letPageSettle(tester);

          expect(
            colourOf(
              tester,
              find.descendant(
                of: testsCode,
                matching: lineTextReading(AroundTests.aroundLine),
              ),
              AroundTests.named,
            ),
            codeColorOf(CodeKind.method, Palette.of(tester.element(testsCode))),
          );
        },
      );
    },
  );
}
