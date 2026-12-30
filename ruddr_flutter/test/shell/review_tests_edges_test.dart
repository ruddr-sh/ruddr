import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/highlight.dart' show CodeKind;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/review_tests.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show CodeFoldAt;
import 'package:ruddr_flutter/src/theme/highlight.dart' show codeColorOf;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/motion.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/review_tests_fixtures.dart';
import '../support/review_tests_view.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/threads.dart' show restOn;
import 'review_unit_scope_test.dart' show clickInList;
import 'review_fold_test.dart' show buttonOf, foldAt;
import 'review_closed_test.dart' show reopenOnHead;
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
      'when it opens, and A110 and then Files are clicked in its list, '
      'then the list has no Tests row, A110 changing no test (review.md, A unit scopes the review).',
      (tester) async {
        await openTeamReview(tester, backend);

        await clickInList(tester, 'A110 A card opens around your pointer');
        await pressReviewKey(tester, 'Files');

        expect(
          (key: reviewKeyChosen(tester), tests: testsListRow.evaluate().length),
          (key: 'Files', tests: 0),
        );
      },
    );

    testWidgets(
      'when it opens, Files and then Tests are clicked, and S128 makes its patch again, rewording its test, the team\'s head where it stood, '
      'then the Tests view reads the test\'s new title.',
      (tester) async {
        await openTeamReview(tester, backend);
        await pressReviewKey(tester, 'Files');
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

  group(
    "Given a review whose tests add six and reword one, each file's lines sent once it shows, as the server sends them (S224), given the window,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TestsPage.backend()..sendsStaged = true);

      testWidgets(
        "when Tests and the reworded test's row are clicked, and then picker_test.dart in the list, "
        'then each line the test removed, added and kept draws in Tests in the colours the code draws it in (A388).',
        (tester) async {
          await openTestsExpanded(tester, backend);
          await tester.tap(testRow(TestsPage.pickedAgain));
          await letPageSettle(tester);
          final inTests = inksByLineIn(tester, testsCode);
          await clickInList(tester, 'picker_test.dart');
          final inCode = inksByLineIn(tester, reviewCode);
          const lines = ['9 −', '10 −', '22 +', '23 +', '24 +', '25'];

          expect(
            [for (final at in lines) inTests[at] ?? 'not in Tests'],
            [for (final at in lines) inCode[at] ?? 'not in the code'],
          );
        },
      );

      testWidgets(
        "when Tests and the reworded test's row are clicked, and then picker_test.dart in the list, "
        "then picker_test.dart's changes were read once (A388).",
        (tester) async {
          await openTestsExpanded(tester, backend);
          await tester.tap(testRow(TestsPage.pickedAgain));
          await letPageSettle(tester);

          await clickInList(tester, 'picker_test.dart');

          expect(
            backend.reviewChangesRead.where(
              (path) => path == TestsPage.pickerTest,
            ),
            hasLength(1),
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
          // The frames its lines take to land, as the review's stream
          // brings them, then the motion's first.
          await framesUntilFound(
            tester,
            testsLine("      test('${TestsPage.pickedAgain}', () {"),
          );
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
    },
  );

  group(
    "Given a review whose tests add six and reword one, each file's lines sent once it shows, as the server sends them (S224), the first read of picker_test.dart's failing, given the window,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TestsPage.backend()
          ..sendsStaged = true
          ..reviewChangesFailures[TestsPage.pickerTest] = StateError(
            'Unreachable',
          ),
      );

      testWidgets(
        "when Tests and the reworded test's row are clicked, the server reads again, and the row is clicked twice more, "
        'then its lines open under it (A388).',
        (tester) async {
          await openTestsExpanded(tester, backend);
          await tester.tap(testRow(TestsPage.pickedAgain));
          await letPageSettle(tester);
          backend.reviewChangesFailures.clear();
          await tester.tap(testRow(TestsPage.pickedAgain));
          await letPageSettle(tester);
          await tester.tap(testRow(TestsPage.pickedAgain));
          await letPageSettle(tester);

          expect(
            testsLine("      test('${TestsPage.pickedAgain}', () {"),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given a review whose tests add six and reword one, each file's lines sent once it shows, as the server sends them (S224), on the phone,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TestsPage.backend()..sendsStaged = true);

      testWidgets(
        "when Tests, the reworded test's row and then its ↗ are tapped, "
        'then each line the test removed, added and kept draws in Tests in the colours the code draws it in (A388).',
        (tester) async {
          await openTestsOnPhone(tester, backend);
          await tester.tap(testRow(TestsPage.pickedAgain));
          await letPageSettle(tester);
          final inTests = inksByLineIn(tester, testsCode);
          await tester.tap(openAtOf(TestsPage.pickedAgain));
          await letPageSettle(tester);
          final inCode = inksByLineIn(tester, phoneCode);
          const lines = ['9 −', '10 −', '22 +', '23 +', '24 +', '25'];

          expect(
            [for (final at in lines) inTests[at] ?? 'not in Tests'],
            [for (final at in lines) inCode[at] ?? 'not in the code'],
          );
        },
      );
    },
  );

  group(
    'Given a review whose tests add six and reword one, picker_test.dart folded as too long to show whole (S202), given the window,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TestsPage.backend(
          review: TestsPage.reviewOf(pickerFolded: true),
        ),
      );

      testWidgets(
        "when Tests and the reworded test's row are clicked, and then picker_test.dart in the list and its fold, "
        "then each line the test removed, added and kept draws in Tests in the colours the fold's lines draw in the code (A388).",
        (tester) async {
          await openTestsExpanded(tester, backend);
          await tester.tap(testRow(TestsPage.pickedAgain));
          await letPageSettle(tester);
          final inTests = inksByLineIn(tester, testsCode);
          await clickInList(tester, 'picker_test.dart');
          await tester.tap(_pickerTestFold);
          await letPageSettle(tester);
          final inCode = inksByLineIn(tester, reviewCode);
          const lines = ['9 −', '10 −', '22 +', '23 +', '24 +', '25'];

          expect(
            [for (final at in lines) inTests[at] ?? 'not in Tests'],
            [for (final at in lines) inCode[at] ?? 'not in the code'],
          );
        },
      );

      testWidgets(
        "when Tests and the reworded test's row are clicked, and then picker_test.dart in the list and its fold, "
        "then picker_test.dart's changes were read once (A388).",
        (tester) async {
          await openTestsExpanded(tester, backend);
          await tester.tap(testRow(TestsPage.pickedAgain));
          await letPageSettle(tester);

          await clickInList(tester, 'picker_test.dart');
          await tester.tap(_pickerTestFold);
          await letPageSettle(tester);

          expect(
            backend.reviewChangesRead.where(
              (path) => path == TestsPage.pickerTest,
            ),
            hasLength(1),
          );
        },
      );

      testWidgets(
        "when Tests and the reworded test's row are clicked, the review is closed and reopened, and Tests and the row are clicked again, "
        "then its lines open again, picker_test.dart's changes read anew (review/p7 A).",
        (tester) async {
          final review = TestsPage.reviewOf(pickerFolded: true);
          await openTestsExpanded(tester, backend);
          await tester.tap(testRow(TestsPage.pickedAgain));
          await letPageSettle(tester);
          backend
            ..reopensAs[ReviewPage.id] = review
            ..tellPage(
              ReviewPage.id,
              backend
                  .pageViewOf(ReviewPage.id)!
                  .gained(PullReview.closeAs(ReviewClose.closed)),
            )
            ..tellReview(review.closedAs(ReviewClose.closed));
          await letPageSettle(tester);
          await tester.tap(reopenOnHead);
          await letPageSettle(tester);
          await tester.tap(testsListRow);
          await letPageSettle(tester);
          await tester.tap(testRow(TestsPage.pickedAgain));
          await letPageSettle(tester);

          expect(
            [
              testsLine(
                "      test('${TestsPage.pickedAgain}', () {",
              ).evaluate().length,
              backend.reviewChangesRead
                  .where((path) => path == TestsPage.pickerTest)
                  .length,
            ],
            [1, 2],
          );
        },
      );
    },
  );

  group(
    'Given a review whose tests add six and reword one, picker_test.dart and models_test.dart folded as too long to show whole (S202), given the window,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TestsPage.backend(
          review: TestsPage.reviewOf(pickerFolded: true, modelsFolded: true),
        ),
      );

      testWidgets(
        "when Tests, the reworded test's row and a models test's row are clicked, their files' changes still on their way, "
        "and a new head changes picker_test.dart's change before models_test.dart's changes come, "
        "then the models test's lines open (A388).",
        (tester) async {
          final pickerChanges = Completer<void>();
          final modelsChanges = Completer<void>();
          backend.reviewChangesWait.addAll([
            pickerChanges.future,
            modelsChanges.future,
          ]);
          await openTestsExpanded(tester, backend);
          await tester.tap(testRow(TestsPage.pickedAgain));
          await tester.pump();
          await tester.tap(testRow(TestsPage.read));
          await tester.pump();

          backend.tellReview(
            TestsPage.reviewOf(
              picker: TestsPage.pickerChangeExpecting(
                TestsPage.throwsExpect,
                id: 'c6',
              ),
              pickerFolded: true,
              modelsFolded: true,
            ),
          );
          await tester.pump();
          modelsChanges.complete();
          pickerChanges.complete();
          await letPageSettle(tester);

          expect(
            testsLine("    test('${TestsPage.read}', () {"),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given a review whose test's title alone changed, each file's lines sent once it shows, as the server sends them, its texts not (S224, S117), given the window,",
    () {
      late FakeBackend backend;

      setUp(() => backend = AroundTests.backend()..sendsStaged = true);

      testWidgets(
        "when Tests and the test's row are clicked, and then picker_test.dart in the list and Whole file, "
        'then the lines from line 5 under its change are read once (A388).',
        (tester) async {
          await openTestsExpanded(tester, backend);
          await tester.tap(testRow(AroundTests.now));
          await letPageSettle(tester);
          await clickInList(tester, 'picker_test.dart');
          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          expect(
            backend.reviewLinesRead.where(
              (read) => read.startsWith('${TestsPage.pickerTest} head 5–'),
            ),
            hasLength(1),
          );
        },
      );

      testWidgets(
        "when Tests and the test's row are clicked, and, its lines still on their way, picker_test.dart in the list and Whole file, "
        'then the lines from line 5 under its change are read once (A388).',
        (tester) async {
          final lines = Completer<void>();
          addTearDown(() {
            if (!lines.isCompleted) lines.complete();
          });
          backend.reviewLinesHeld = lines.future;
          await openTestsExpanded(tester, backend);
          await tester.tap(testRow(AroundTests.now));
          await letPageSettle(tester);

          await clickInList(tester, 'picker_test.dart');
          await tester.tap(wholeFileButton);
          await tester.pump();
          lines.complete();
          await letPageSettle(tester);

          expect(
            backend.reviewLinesRead.where(
              (read) => read.startsWith('${TestsPage.pickerTest} head 5–'),
            ),
            hasLength(1),
          );
        },
      );
    },
  );

  group(
    "Given a review whose test's title alone changed, picker_test.dart folded as too long to show whole, "
    "and each file's lines and texts sent once it shows, as the server sends them, a folded one's text never (S224, S172, S202), given the window,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            TestsPage.backend(
                review: TestsPage.reviewOf(
                  picker: AroundTests.change,
                  pickerFolded: true,
                ),
                tests: const ReviewTests(
                  head: ReviewPage.second,
                  files: [AroundTests.file],
                ),
                atHead: AroundTests.atHead,
                tokens: AroundTests.tokens,
              )
              ..sendsStaged = true
              ..sendsTexts = true,
      );

      testWidgets(
        "when Tests and the test's row are clicked, the review is closed and reopened at the same head, and Tests and the row are clicked again, "
        'then the lines from line 5 under its change are read again, live (review/p7 A).',
        (tester) async {
          final review = TestsPage.reviewOf(
            picker: AroundTests.change,
            pickerFolded: true,
          );
          await openTestsExpanded(tester, backend);
          await tester.tap(testRow(AroundTests.now));
          await letPageSettle(tester);
          backend
            ..reopensAs[ReviewPage.id] = review
            ..tellPage(
              ReviewPage.id,
              backend
                  .pageViewOf(ReviewPage.id)!
                  .gained(PullReview.closeAs(ReviewClose.closed)),
            )
            ..tellReview(review.closedAs(ReviewClose.closed));
          await letPageSettle(tester);
          await tester.tap(reopenOnHead);
          await letPageSettle(tester);
          await tester.tap(testsListRow);
          await letPageSettle(tester);
          await tester.tap(testRow(AroundTests.now));
          await letPageSettle(tester);

          expect(
            [
              testsLine(AroundTests.aroundLine).evaluate().length,
              backend.reviewLinesRead
                  .where(
                    (read) =>
                        read.startsWith('${TestsPage.pickerTest} head 5–'),
                  )
                  .length,
            ],
            [1, 2],
          );
        },
      );
    },
  );

  group(
    "Given a review whose test's title alone changed, each file's lines and texts sent once it shows, as the server sends them (S224, S172), given the window,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = AroundTests.backend()
          ..sendsStaged = true
          ..sendsTexts = true,
      );

      testWidgets(
        "when Tests and the test's row are clicked, and then picker_test.dart in the list and the 4 lines under its change, "
        "then each of the test's lines, its change's and those read around it, draws in Tests in the colours the code draws it in, under its change too (A388).",
        (tester) async {
          await openTestsExpanded(tester, backend);
          await tester.tap(testRow(AroundTests.now));
          await letPageSettle(tester);
          final inTests = inksByLineIn(tester, testsCode);
          await clickInList(tester, 'picker_test.dart');
          await tester.tap(buttonOf(foldAt(CodeFoldAt.below), '4 lines, down'));
          await letPageSettle(tester);
          final inCode = inksByLineIn(tester, reviewCode);
          const lines = ['4 −', '4 +', '5', '6', '7'];

          expect(
            [for (final at in lines) inTests[at] ?? 'not in Tests'],
            [for (final at in lines) inCode[at] ?? 'not in the code'],
          );
        },
      );
    },
  );
}

/// The fold of picker_test.dart, folded whole as too long to show (S202),
/// in the review's code.
Finder get _pickerTestFold => inReviewCode(
  find.bySemanticsLabel('26 lines added, 3 removed, too many to show at once'),
);
