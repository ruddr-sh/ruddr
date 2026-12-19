import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review_tests.dart' show ReviewTests;
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewLineRow;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_details.dart' show flashesAsFramesPass, flashesOnce;
import '../support/review_fixtures.dart';
import '../support/review_tests_fixtures.dart';
import '../support/review_tests_view.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/threads.dart' show restOn;

// The review's tests as sentences (A364; review.md, *Tests as sentences*;
// review-tests/p1 A; page 94's #tests-b to #tests-f): the list's Tests row
// above its keys, and the Tests view in the code's place, each test file's
// tests nested or whole under its head, a sign for what the review did to
// each, their code opening in place, and their marks.

/// The reworded test's first line, at the head.
const _pickedAgainLine = "      test('${TestsPage.pickedAgain}', () {";

/// The Tests view's line of code reading [text], given the window.
Finder _testsLine(String text) => find.descendant(
  of: testsCode,
  matching: find.byWidgetPredicate(
    (widget) => widget is ReviewLineRow && widget.row.line.text == text,
  ),
);

/// The reworded test's last line, which its rows' lines end on.
const _pickedAgainEnd = '      });';

void main() {
  readsSemantics();

  group(
    'Given a review whose tests add six and reword one, in picker_test.dart and models_test.dart, given the window,',
    () {
      late FakeBackend backend;

      setUp(() => backend = TestsPage.backend());

      testWidgets(
        'when it opens, '
        "then its list's Tests row stands above its keys, reading the 7 tests it adds and changes (review-tests/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          final listed = reviewListed(tester);
          expect(
            (
              count: listed[listed.indexOf('Tests') + 1],
              aboveKeys:
                  tester.getRect(testsListRow).bottom <=
                  tester.getRect(inReviewList(find.text('Files'))).top,
            ),
            (count: '7', aboveKeys: true),
          );
        },
      );

      testWidgets(
        "when its list's Tests row is clicked, "
        "then the Tests view stands in the code's place, the row selected, the code's head reading what the tests add and change and how many files they're in.",
        (tester) async {
          await openTestsExpanded(tester, backend);

          expect(
            (
              view: testsView.evaluate().length,
              selected: testsListRowSelected(tester),
              head: inReview(
                findWords('Tests  6 new · 1 reworded · 2 files'),
              ).evaluate().length,
            ),
            (view: 1, selected: true, head: 1),
          );
        },
      );

      testWidgets(
        'when Tests is clicked, '
        "then the code's head reads picker_test.dart, the first of the two files.",
        (tester) async {
          await openTestsExpanded(tester, backend);

          expect(
            inReview(
              findWords('Reading picker_test.dart · 1 of 2'),
            ).evaluate().length,
            1,
          );
        },
      );

      testWidgets(
        'when Tests is clicked, '
        "then the view reads each file under its head, its groups and tests nested as they nest, each with the sign of what the review did to it, an unchanged group's none (review-tests/p1 A).",
        (tester) async {
          await openTestsExpanded(tester, backend);

          expect(testsShown(tester), [
            TestsPage.pickerTest,
            TestsPage.twoModels,
            '  + ${TestsPage.nothingPicked}',
            '    + ${TestsPage.keptOne}',
            '    + ${TestsPage.keptOnce}',
            '  ${TestsPage.modelPicked}',
            '    ~ ${TestsPage.pickedAgain}',
            '    + ${TestsPage.another}',
            '+ ${TestsPage.noModels}',
            '  + ${TestsPage.throws}',
            TestsPage.modelsTest,
            '+ ${TestsPage.modelsList}',
            '  + ${TestsPage.read}',
            '  + ${TestsPage.promoted}',
          ]);
        },
      );

      testWidgets('when Tests and then Sentences are clicked, '
          "then the view reads each test whole, its groups' words before its own, under its file's head (review-tests/p1 A).", (
        tester,
      ) async {
        await openTestsExpanded(tester, backend);

        await tester.tap(inTests(find.text('Sentences')));
        await letPageSettle(tester);

        expect(testsShown(tester), [
          TestsPage.pickerTest,
          '+ ${TestsPage.twoModels} ${TestsPage.nothingPicked} ${TestsPage.keptOne}',
          '+ ${TestsPage.twoModels} ${TestsPage.nothingPicked} ${TestsPage.keptOnce}',
          '~ ${TestsPage.twoModels} ${TestsPage.modelPicked} ${TestsPage.pickedAgain}',
          '+ ${TestsPage.twoModels} ${TestsPage.modelPicked} ${TestsPage.another}',
          '+ ${TestsPage.noModels} ${TestsPage.throws}',
          TestsPage.modelsTest,
          '+ ${TestsPage.modelsList} ${TestsPage.read}',
          '+ ${TestsPage.modelsList} ${TestsPage.promoted}',
        ]);
      });

      testWidgets(
        'when Tests and then Reworded are clicked, '
        "then the view reads the reworded test alone, under its groups and its file's head.",
        (tester) async {
          await openTestsExpanded(tester, backend);

          await tester.tap(inTests(find.text('Reworded · 1')));
          await letPageSettle(tester);

          expect(testsShown(tester), [
            TestsPage.pickerTest,
            TestsPage.twoModels,
            '  ${TestsPage.modelPicked}',
            '    ~ ${TestsPage.pickedAgain}',
          ]);
        },
      );

      testWidgets(
        'when Tests is clicked, '
        "then the reworded test's row strikes its old words and marks its new ones.",
        (tester) async {
          await openTestsExpanded(tester, backend);

          expect(
            testRowDrawn(tester, TestsPage.pickedAgain),
            '~ when it is picked again, then ~it~ ~returns~ ~early.~ +nothing+ +changes.+',
          );
        },
      );

      testWidgets(
        'when Tests is clicked, '
        'then the red dot stands on the Given that sets nothing up, and on no other row.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          expect(dotsShown(tester), [TestsPage.noModels]);
        },
      );

      testWidgets(
        'when Tests is clicked, '
        'then the Given whose own lines changed says its setup, +2 −1, and no other group does.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          expect(setupsShown(tester), ['${TestsPage.twoModels} setup +2 −1']);
        },
      );

      testWidgets(
        "when Tests is clicked and the pointer rests on the reworded test's row, "
        'then it says its one expect and the lines it adds and removes, with its ↗.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          await restOn(tester, testRow(TestsPage.pickedAgain));

          expect(
            (
              said: saidOn(tester, TestsPage.pickedAgain).join(' | '),
              openAt: openAtOf(TestsPage.pickedAgain).evaluate().length,
            ),
            (said: '1 expect | +2 −2', openAt: 1),
          );
        },
      );

      testWidgets(
        "when Tests is clicked and the pointer rests on the reworded test's row, "
        'then its words stand where they stood, what it says kept its room.',
        (tester) async {
          await openTestsExpanded(tester, backend);
          final stood = tester.getRect(
            testWordsOf(tester, TestsPage.pickedAgain),
          );

          await restOn(tester, testRow(TestsPage.pickedAgain));

          expect(
            tester.getRect(testWordsOf(tester, TestsPage.pickedAgain)),
            stood,
          );
        },
      );

      testWidgets(
        "when Tests is clicked, the reworded test's ↗ is clicked under the pointer, and the frames pass as the code goes there, "
        "then the code stands in the Tests view's place, and the test's first line flashes once as the code lands on it, in sight.",
        (tester) async {
          await openTestsExpanded(tester, backend);
          await restOn(tester, testRow(TestsPage.pickedAgain));

          await tester.tap(openAtOf(TestsPage.pickedAgain));
          final flashes = await flashesAsFramesPass(
            tester,
            _pickedAgainLine,
            frames: 16,
            step: Motion.full.short ~/ 4,
          );

          expect(
            (
              tests: testsView.evaluate().length,
              once: flashesOnce(flashes),
              inSight: tester
                  .getRect(reviewCode)
                  .contains(tester.getCenter(codeLine(_pickedAgainLine))),
            ),
            (tests: 0, once: true, inSight: true),
          );
        },
      );

      testWidgets(
        "when Tests and then the reworded test's row are clicked, "
        'then its lines open under it, those it removed beside those it has.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          await tester.tap(testRow(TestsPage.pickedAgain));
          await letPageSettle(tester);

          expect(codeShownIn(tester, testsCode), [
            "9 −       test('${TestsPage.pickedAgainWas}', () {",
            '10 −         expect(picker.pick(atlas), isFalse);',
            "22 +       test('${TestsPage.pickedAgain}', () {",
            '23 +         picker.pick(atlas);',
            '24 +         expect(picker.picked, atlas);',
            '25       });',
          ]);
        },
      );

      testWidgets("when Tests and then the reworded test's row are clicked, "
          'then its lines stand between it and the row after it.', (
        tester,
      ) async {
        await openTestsExpanded(tester, backend);

        await tester.tap(testRow(TestsPage.pickedAgain));
        await letPageSettle(tester);

        final first = _testsLine(
          "      test('${TestsPage.pickedAgainWas}', () {",
        );
        final last = _testsLine(_pickedAgainEnd);
        expect(
          (
            underIt:
                tester.getRect(first).top >=
                tester.getRect(testRow(TestsPage.pickedAgain)).bottom,
            overTheNext:
                tester.getRect(last).bottom <=
                tester.getRect(testRow(TestsPage.another)).top,
          ),
          (underIt: true, overTheNext: true),
        );
      });

      testWidgets(
        'when Tests and then the Given over two models are clicked, '
        "then its own lines open under it, those it removed beside those it has, its groups' lines left out.",
        (tester) async {
          await openTestsExpanded(tester, backend);

          await tester.tap(testRow(TestsPage.twoModels));
          await letPageSettle(tester);

          expect(codeShownIn(tester, testsCode), [
            "4   group('${TestsPage.twoModels}', () {",
            '5     late Picker picker;',
            '6 −     setUp(() => picker = Picker([atlas, birch]));',
            '6 +     setUp(() {',
            '7 +       picker = Picker([atlas, birch]);',
            '8 +     });',
            '31   });',
          ]);
        },
      );

      testWidgets(
        'when Tests is clicked and the marks of the two tests with nothing picked are clicked, '
        'then the two fold into one line under their group, 2 tests reviewed.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          await tester.tap(markOf(TestsPage.keptOne));
          await letPageSettle(tester);
          await tester.tap(markOf(TestsPage.keptOnce));
          await letPageSettle(tester);

          expect(testsShown(tester), [
            TestsPage.pickerTest,
            TestsPage.twoModels,
            '  + ${TestsPage.nothingPicked}',
            '    2 tests reviewed',
            '  ${TestsPage.modelPicked}',
            '    ~ ${TestsPage.pickedAgain}',
            '    + ${TestsPage.another}',
            '+ ${TestsPage.noModels}',
            '  + ${TestsPage.throws}',
            TestsPage.modelsTest,
            '+ ${TestsPage.modelsList}',
            '  + ${TestsPage.read}',
            '  + ${TestsPage.promoted}',
          ]);
        },
      );

      testWidgets(
        'when Tests is clicked and the marks of the two tests with nothing picked are clicked, '
        'then their group and the Given over it are each marked partly reviewed, with a dash.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          await tester.tap(markOf(TestsPage.keptOne));
          await letPageSettle(tester);
          await tester.tap(markOf(TestsPage.keptOnce));
          await letPageSettle(tester);

          expect(
            (
              group: markSaid(tester, TestsPage.nothingPicked),
              given: markSaid(tester, TestsPage.twoModels),
            ),
            (group: 'Partly reviewed', given: 'Partly reviewed'),
          );
        },
      );

      testWidgets(
        'when Tests is clicked and the mark of the group with nothing picked is clicked, '
        'then the group and its two tests fold into one line, 2 tests reviewed.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          await tester.tap(markOf(TestsPage.nothingPicked));
          await letPageSettle(tester);

          expect(testsShown(tester), [
            TestsPage.pickerTest,
            TestsPage.twoModels,
            '  2 tests reviewed',
            '  ${TestsPage.modelPicked}',
            '    ~ ${TestsPage.pickedAgain}',
            '    + ${TestsPage.another}',
            '+ ${TestsPage.noModels}',
            '  + ${TestsPage.throws}',
            TestsPage.modelsTest,
            '+ ${TestsPage.modelsList}',
            '  + ${TestsPage.read}',
            '  + ${TestsPage.promoted}',
          ]);
        },
      );

      testWidgets(
        "when Tests and then the reworded test's row are clicked and the motion is midway, "
        'then the row after it has moved down part of the way its lines take it.',
        (tester) async {
          await openTestsExpanded(tester, backend);
          final before = tester.getRect(testRow(TestsPage.another)).top;

          await tester.tap(testRow(TestsPage.pickedAgain));
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getRect(testRow(TestsPage.another)).top;
          await settle(tester);
          final after = tester.getRect(testRow(TestsPage.another)).top;

          expect(
            (down: midway > before, partway: midway < after),
            (down: true, partway: true),
          );
        },
      );

      testWidgets("when Tests and then the reworded test's row are clicked, "
          'then its lines have opened whole within the motion limit.', (
        tester,
      ) async {
        await openTestsExpanded(tester, backend);

        await tester.tap(testRow(TestsPage.pickedAgain));
        await tester.pump();
        final moved = await settle(tester);

        expect(
          (
            inTime: moved <= motionLimit,
            under:
                tester.getRect(testRow(TestsPage.another)).top >=
                tester.getRect(_testsLine(_pickedAgainEnd)).bottom,
          ),
          (inTime: true, under: true),
        );
      });
    },
  );

  group(
    'Given a review whose tests add six and reword one, the second of them reviewed, given the window,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TestsPage.backend(
          review: TestsPage.reviewOf(
            parts: TestsPage.partsOf(TestsPage.keptOnce),
          ),
        ),
      );

      testWidgets(
        'when Tests is clicked and j is pressed, '
        'then the reworded test stands selected, the one reviewed passed by.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
          await letPageSettle(tester);

          expect(testsSelected(tester), [TestsPage.pickedAgain]);
        },
      );

      testWidgets(
        'when Tests and then the line of the one test reviewed are clicked, '
        'then the test opens under it, its mark reviewed.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          await tester.tap(testRow('1 test reviewed'));
          await letPageSettle(tester);

          expect(
            (
              shown: testsShown(tester).sublist(0, 6).join('\n'),
              mark: markSaid(tester, TestsPage.keptOnce),
            ),
            (
              shown: [
                TestsPage.pickerTest,
                TestsPage.twoModels,
                '  + ${TestsPage.nothingPicked}',
                '    + ${TestsPage.keptOne}',
                '    1 test reviewed',
                '    + ${TestsPage.keptOnce}',
              ].join('\n'),
              mark: 'Reviewed',
            ),
          );
        },
      );
    },
  );

  group(
    'Given a review whose tests add six and reword one, all of picker_test.dart reviewed but its first test, in a window too short for every row,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TestsPage.backend(
          review: TestsPage.reviewOf(
            parts: {
              ...TestsPage.partsOf(TestsPage.keptOnce),
              ...TestsPage.partsOf(TestsPage.pickedAgain),
              ...TestsPage.partsOf(TestsPage.another),
              ...TestsPage.partsOf(TestsPage.noModels),
              ...TestsPage.partsOf(TestsPage.throws),
            },
          ),
        ),
      );

      testWidgets("when it opens, Tests is clicked and then the pill's ›, "
          "then models_test.dart's first test stands selected and in sight.", (
        tester,
      ) async {
        await startWithReview(tester, backend, size: _short);
        await openReviewExpanded(tester);
        await tester.tap(testsListRow);
        await letPageSettle(tester);

        await tester.tap(inReview(find.bySemanticsLabel('The change after')));
        await letPageSettle(tester);

        expect(
          (
            selected: testsSelected(tester).join(' | '),
            inSight: tester
                .getRect(testsCode)
                .contains(tester.getCenter(testRow(TestsPage.read))),
          ),
          (selected: TestsPage.read, inSight: true),
        );
      });
    },
  );

  group(
    'Given a review whose tests add six and reword one, in a window too short for every row,',
    () {
      late FakeBackend backend;

      setUp(() => backend = TestsPage.backend());

      testWidgets(
        "when it opens, Tests is clicked and then the code's head's next file, "
        "then the code's head reads models_test.dart, its head in sight.",
        (tester) async {
          await startWithReview(tester, backend, size: _short);
          await openReviewExpanded(tester);
          await tester.tap(testsListRow);
          await letPageSettle(tester);

          await tester.tap(inReview(find.bySemanticsLabel('Next file')));
          await letPageSettle(tester);

          expect(
            (
              reading: inReview(
                findWords('Reading models_test.dart · 2 of 2'),
              ).evaluate().length,
              inSight: tester
                  .getRect(testsCode)
                  .contains(tester.getCenter(testRow(TestsPage.modelsTest))),
            ),
            (reading: 1, inSight: true),
          );
        },
      );
    },
  );

  group(
    'Given a review whose tests add six and reword one, under reduced motion, given the window,',
    () {
      late FakeBackend backend;

      setUp(() => backend = TestsPage.backend());

      testWidgets(
        "when Tests and then the reworded test's row are clicked and the frame its lines are read in passes, "
        'then its lines stand open whole, nothing moving.',
        (tester) async {
          setReducedMotion(tester);
          await openTestsExpanded(tester, backend);

          await tester.tap(testRow(TestsPage.pickedAgain));
          // The click's frame, which asks for its lines, then theirs.
          await tester.pump();
          await tester.pump();

          expect(
            (
              moving: moving(tester),
              under:
                  tester.getRect(testRow(TestsPage.another)).top >=
                  tester.getRect(_testsLine(_pickedAgainEnd)).bottom,
            ),
            (moving: false, under: true),
          );
        },
      );
    },
  );

  group(
    'Given a review whose tests add none and change none, given the window,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TestsPage.backend(
          tests: const ReviewTests(head: ReviewPage.second),
        ),
      );

      testWidgets('when it opens, '
          'then its list has no Tests row, its keys standing.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        expect(
          (
            tests: testsListRow.evaluate().length,
            keys: inReviewList(find.text('Files')).evaluate().length,
          ),
          (tests: 0, keys: 1),
        );
      });
    },
  );

  group('Given a review whose tests add six and reword one, on the phone,', () {
    late FakeBackend backend;

    setUp(() => backend = TestsPage.backend());

    testWidgets(
      "when its list's Tests row is tapped, "
      "then the Tests view stands in the code's place, reading each file's tests nested under its head.",
      (tester) async {
        await openTestsOnPhone(tester, backend);

        expect(testsShown(tester), [
          TestsPage.pickerTest,
          TestsPage.twoModels,
          '  + ${TestsPage.nothingPicked}',
          '    + ${TestsPage.keptOne}',
          '    + ${TestsPage.keptOnce}',
          '  ${TestsPage.modelPicked}',
          '    ~ ${TestsPage.pickedAgain}',
          '    + ${TestsPage.another}',
          '+ ${TestsPage.noModels}',
          '  + ${TestsPage.throws}',
          TestsPage.modelsTest,
          '+ ${TestsPage.modelsList}',
          '  + ${TestsPage.read}',
          '  + ${TestsPage.promoted}',
        ]);
      },
    );

    testWidgets("when Tests and then the reworded test's row are tapped, "
        'then its lines open between it and the row after it.', (tester) async {
      await openTestsOnPhone(tester, backend);

      await tester.tap(testRow(TestsPage.pickedAgain));
      await letPageSettle(tester);

      expect(
        (
          underIt:
              tester.getRect(phoneLine(_pickedAgainLine.trim())).top >=
              tester.getRect(testRow(TestsPage.pickedAgain)).bottom,
          overTheNext:
              tester.getRect(phoneLine('});')).bottom <=
              tester.getRect(testRow(TestsPage.another)).top,
        ),
        (underIt: true, overTheNext: true),
      );
    });

    testWidgets(
      "when Tests and then the reworded test's row are tapped, "
      'then it says its one expect and the lines it adds and removes, with its ↗, no pointer on it.',
      (tester) async {
        await openTestsOnPhone(tester, backend);

        await tester.tap(testRow(TestsPage.pickedAgain));
        await letPageSettle(tester);

        expect(
          (
            said: saidOn(tester, TestsPage.pickedAgain).join(' | '),
            openAt: openAtOf(TestsPage.pickedAgain).evaluate().length,
          ),
          (said: '1 expect | +2 −2', openAt: 1),
        );
      },
    );
  });
}

/// A window too short for the Tests view's every row, the drawing's width.
const _short = Size(1280, 440);
