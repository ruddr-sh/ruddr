import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart' show mouseIn, turnWheel;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_tests_fixtures.dart';
import '../support/review_tests_view.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// Where the Tests view stands as you open and close what it holds, and
// which test it highlights (A416): the row you click stays under your
// pointer, however near the view's end, and lets go of its ground as you
// close it.

/// The last test of the last of two files of eight tests, and one in the
/// middle of the first.
final _last = StopsTests.title(2, 8);
final _middle = StopsTests.title(1, 4);

/// Opens the Tests view on [backend], given the window.
Future<void> _openTests(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend, size: const Size(1280, 640));
  await openReviewExpanded(tester);
  await tester.tap(testsListRow);
  await letPageSettle(tester);
}

/// Clicks the row of the test titled [title], or taps it, and waits out what
/// that opens.
Future<void> _openTest(WidgetTester tester, String title) async {
  await tester.tap(testRow(title));
  await letPageSettle(tester);
}

/// Takes the Tests view as far down as it goes, and waits out what that
/// moves.
Future<void> _toItsEnd(WidgetTester tester) async {
  final scroll = codeScrollIn(tester, testsCode);
  scroll.jumpTo(scroll.maxScrollExtent);
  await letPageSettle(tester);
}

/// The place the pill says the test in front of you has among those left.
String _pillSays(WidgetTester tester) => [
  for (final text in tester.widgetList<RichText>(
    find.descendant(of: reviewPill, matching: find.byType(RichText)),
  ))
    text.text.toPlainText(),
].firstWhere((text) => text.contains(' of '));

void main() {
  readsSemantics();

  group(
    "Given a review's sixteen tests in two files, the last test open near the view's end, given the window,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StopsTests.backend(files: 2, stops: 8));

      testWidgets(
        'when its row is clicked, '
        'then it stands where it was on every frame as its lines fold away.',
        (tester) async {
          await _openTests(tester, backend);
          await _toItsEnd(tester);
          await _openTest(tester, _last);
          await putTestRowAt(tester, _last, down: 60);
          final stood = tester.getRect(testRow(_last)).top;

          await tester.tap(testRow(_last));
          final frames = await framesAsItMoves(
            tester,
            testRow(_last),
            held: testsLine(StopsTests.titleLine(2, 8)),
          );

          expect(frames, foldsUnderARowAt(stood));
        },
      );

      testWidgets(
        'when its row is clicked under reduced motion, '
        'then it stands where it was on every frame, its lines gone from the first.',
        (tester) async {
          setReducedMotion(tester);
          await _openTests(tester, backend);
          await _toItsEnd(tester);
          await _openTest(tester, _last);
          await putTestRowAt(tester, _last, down: 60);
          final stood = tester.getRect(testRow(_last)).top;

          await tester.tap(testRow(_last));
          final frames = await framesAsItMoves(
            tester,
            testRow(_last),
            held: testsLine(StopsTests.titleLine(2, 8)),
          );

          expect(frames, foldsUnderARowAt(stood, atOnce: true));
        },
      );

      testWidgets(
        'when its row is clicked, the wheel goes up past the room that leaves under it and then down again, '
        "then the view ends at its last row, over its foot's room.",
        (tester) async {
          await _openTests(tester, backend);
          await _toItsEnd(tester);
          final ends = tester.getRect(testRow(_last)).top;
          await _openTest(tester, _last);
          await putTestRowAt(tester, _last, down: 60);
          await tester.tap(testRow(_last));
          await letPageSettle(tester);

          await turnWheel(tester, tester.getCenter(testsCode), -600);
          await letPageSettle(tester);
          await turnWheel(tester, tester.getCenter(testsCode), 1200);
          await letPageSettle(tester);

          expect(tester.getRect(testRow(_last)).top, moreOrLessEquals(ends));
        },
      );

      testWidgets(
        'when its mark is clicked, '
        'then the row over it stands where it was on every frame as it folds into its line.',
        (tester) async {
          final over = StopsTests.title(2, 7);
          await _openTests(tester, backend);
          await _toItsEnd(tester);
          await _openTest(tester, _last);
          await putTestRowAt(tester, _last, down: 60);
          final stood = tester.getRect(testRow(over)).top;

          await tester.tap(markOf(_last));
          final frames = await framesAsItMoves(
            tester,
            testRow(over),
            held: testRow(_last),
          );

          expect(frames, foldsUnderARowAt(stood));
        },
      );
    },
  );

  testWidgets(
    "Given a review's sixteen tests in two files, one in the middle of the view open, given the window, "
    'when its row is clicked, '
    'then it stands where it was on every frame as its lines fold away.',
    (tester) async {
      await _openTests(tester, StopsTests.backend(files: 2, stops: 8));
      await _openTest(tester, _middle);
      final stood = tester.getRect(testRow(_middle)).top;

      await tester.tap(testRow(_middle));
      final frames = await framesAsItMoves(
        tester,
        testRow(_middle),
        held: testsLine(StopsTests.titleLine(1, 4)),
      );

      expect(frames, foldsUnderARowAt(stood));
    },
  );

  group(
    "Given a review's sixteen tests in two files, the last file's last five reviewed and their line open at the view's end, given the window,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StopsTests.backend(
          files: 2,
          stops: 8,
          reviewed: [(2, 4), (2, 5), (2, 6), (2, 7), (2, 8)],
        ),
      );

      testWidgets(
        'when the line is clicked, '
        'then it stands where it was on every frame as its tests fold away.',
        (tester) async {
          await _openTests(tester, backend);
          await _toItsEnd(tester);
          await tester.tap(testRow('5 tests reviewed'));
          await letPageSettle(tester);
          await _toItsEnd(tester);
          final stood = tester.getRect(testRow('5 tests reviewed')).top;

          await tester.tap(testRow('5 tests reviewed'));
          final frames = await framesAsItMoves(
            tester,
            testRow('5 tests reviewed'),
            held: testRow(StopsTests.title(2, 5)),
          );

          expect(frames, foldsUnderARowAt(stood));
        },
      );

      testWidgets(
        'when the line is clicked under reduced motion, '
        'then it stands where it was on every frame, its tests gone from the first.',
        (tester) async {
          setReducedMotion(tester);
          await _openTests(tester, backend);
          await _toItsEnd(tester);
          await tester.tap(testRow('5 tests reviewed'));
          await letPageSettle(tester);
          await _toItsEnd(tester);
          final stood = tester.getRect(testRow('5 tests reviewed')).top;

          await tester.tap(testRow('5 tests reviewed'));
          final frames = await framesAsItMoves(
            tester,
            testRow('5 tests reviewed'),
            held: testRow(StopsTests.title(2, 5)),
          );

          expect(frames, foldsUnderARowAt(stood, atOnce: true));
        },
      );
    },
  );

  testWidgets(
    "Given a review's sixteen tests in two files, three in the middle of the view reviewed and their line open, given the window, "
    'when the line is clicked, '
    'then it stands where it was on every frame as its tests fold away.',
    (tester) async {
      await _openTests(
        tester,
        StopsTests.backend(
          files: 2,
          stops: 8,
          reviewed: [(1, 3), (1, 4), (1, 5)],
        ),
      );
      await tester.tap(testRow('3 tests reviewed'));
      await letPageSettle(tester);
      final stood = tester.getRect(testRow('3 tests reviewed')).top;

      await tester.tap(testRow('3 tests reviewed'));
      final frames = await framesAsItMoves(
        tester,
        testRow('3 tests reviewed'),
        held: testRow(StopsTests.title(1, 4)),
      );

      expect(frames, foldsUnderARowAt(stood));
    },
  );

  group(
    "Given a review's sixteen tests in two files, the view at its end, given the window,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StopsTests.backend(files: 2, stops: 8));

      testWidgets(
        "when the last file's head is clicked, "
        'then it stands where it was on every frame as its tests fold away.',
        (tester) async {
          final head = testRow(StopsTests.path(2));
          await _openTests(tester, backend);
          await _toItsEnd(tester);
          final stood = tester.getRect(head).top;

          await tester.tap(head);
          final frames = await framesAsItMoves(
            tester,
            head,
            held: testRow(StopsTests.title(2, 1)),
          );

          expect(frames, foldsUnderARowAt(stood));
        },
      );

      testWidgets(
        "when the last file's head is clicked under reduced motion, "
        'then it stands where it was on every frame, its tests gone from the first.',
        (tester) async {
          final head = testRow(StopsTests.path(2));
          setReducedMotion(tester);
          await _openTests(tester, backend);
          await _toItsEnd(tester);
          final stood = tester.getRect(head).top;

          await tester.tap(head);
          final frames = await framesAsItMoves(
            tester,
            head,
            held: testRow(StopsTests.title(2, 1)),
          );

          expect(frames, foldsUnderARowAt(stood, atOnce: true));
        },
      );
    },
  );

  testWidgets(
    "Given a review's eighteen tests in three files, the second file's head in the middle of the view, given the window, "
    'when that head is clicked, '
    'then it stands where it was on every frame as its tests fold away.',
    (tester) async {
      final head = testRow(StopsTests.path(2));
      await _openTests(tester, StopsTests.backend(files: 3, stops: 6));
      await putTestRowAt(tester, StopsTests.path(2), down: 200);
      final stood = tester.getRect(head).top;

      await tester.tap(head);
      final frames = await framesAsItMoves(
        tester,
        head,
        held: testRow(StopsTests.title(2, 1)),
      );

      expect(frames, foldsUnderARowAt(stood));
    },
  );

  group(
    "Given a review's sixteen tests in two files, the last file's last five reviewed and folded into their line at the view's end, given the window,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StopsTests.backend(
          files: 2,
          stops: 8,
          reviewed: [(2, 4), (2, 5), (2, 6), (2, 7), (2, 8)],
        ),
      );

      testWidgets('when the line is clicked, '
          'then it stands where it was on every frame as its tests open.', (
        tester,
      ) async {
        final line = testRow('5 tests reviewed');
        await _openTests(tester, backend);
        await _toItsEnd(tester);
        final stood = tester.getRect(line).top;

        await tester.tap(line);
        final frames = await framesAsItMoves(
          tester,
          line,
          held: testRow(StopsTests.title(2, 4)),
        );

        expect(frames, opensUnderARowAt(stood));
      });

      testWidgets(
        'when the line is clicked under reduced motion, '
        'then it stands where it was on every frame, its tests open from the first.',
        (tester) async {
          final line = testRow('5 tests reviewed');
          setReducedMotion(tester);
          await _openTests(tester, backend);
          await _toItsEnd(tester);
          final stood = tester.getRect(line).top;

          await tester.tap(line);
          final frames = await framesAsItMoves(
            tester,
            line,
            held: testRow(StopsTests.title(2, 4)),
          );

          expect(frames, opensUnderARowAt(stood, atOnce: true));
        },
      );
    },
  );

  testWidgets(
    "Given a review's sixteen tests in two files, three in the middle of the view reviewed and folded into their line, given the window, "
    'when the line is clicked, '
    'then it stands where it was on every frame as its tests open.',
    (tester) async {
      final line = testRow('3 tests reviewed');
      await _openTests(
        tester,
        StopsTests.backend(
          files: 2,
          stops: 8,
          reviewed: [(1, 3), (1, 4), (1, 5)],
        ),
      );
      final stood = tester.getRect(line).top;

      await tester.tap(line);
      final frames = await framesAsItMoves(
        tester,
        line,
        held: testRow(StopsTests.title(1, 3)),
      );

      expect(frames, opensUnderARowAt(stood));
    },
  );

  group(
    "Given a review's sixteen tests in two files, the last folded into its head, the view at its end, given the window,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StopsTests.backend(files: 2, stops: 8));

      testWidgets('when that head is clicked, '
          'then it stands where it was on every frame as its tests open.', (
        tester,
      ) async {
        final head = testRow(StopsTests.path(2));
        await _openTests(tester, backend);
        await _toItsEnd(tester);
        await _openTest(tester, StopsTests.path(2));
        await _toItsEnd(tester);
        final stood = tester.getRect(head).top;

        await tester.tap(head);
        final frames = await framesAsItMoves(
          tester,
          head,
          held: testRow(StopsTests.title(2, 1)),
        );

        expect(frames, opensUnderARowAt(stood));
      });

      testWidgets(
        'when that head is clicked under reduced motion, '
        'then it stands where it was on every frame, its tests open from the first.',
        (tester) async {
          final head = testRow(StopsTests.path(2));
          setReducedMotion(tester);
          await _openTests(tester, backend);
          await _toItsEnd(tester);
          await _openTest(tester, StopsTests.path(2));
          await _toItsEnd(tester);
          final stood = tester.getRect(head).top;

          await tester.tap(head);
          final frames = await framesAsItMoves(
            tester,
            head,
            held: testRow(StopsTests.title(2, 1)),
          );

          expect(frames, opensUnderARowAt(stood, atOnce: true));
        },
      );
    },
  );

  testWidgets(
    "Given a review's eighteen tests in three files, the second folded into its head in the middle of the view, given the window, "
    'when that head is clicked, '
    'then it stands where it was on every frame as its tests open.',
    (tester) async {
      final head = testRow(StopsTests.path(2));
      await _openTests(tester, StopsTests.backend(files: 3, stops: 6));
      await putTestRowAt(tester, StopsTests.path(2), down: 200);
      await _openTest(tester, StopsTests.path(2));
      final stood = tester.getRect(head).top;

      await tester.tap(head);
      final frames = await framesAsItMoves(
        tester,
        head,
        held: testRow(StopsTests.title(2, 1)),
      );

      expect(frames, opensUnderARowAt(stood));
    },
  );

  group("Given a review's thirty-two tests in two files, on the phone,", () {
    late FakeBackend backend;

    setUp(() => backend = StopsTests.backend(files: 2, stops: 16));

    testWidgets(
      "when the last test but one, open near the view's end, is tapped, "
      'then it stands where it was on every frame as its lines fold away.',
      (tester) async {
        final lastButOne = StopsTests.title(2, 15);
        await openTestsOnPhone(tester, backend);
        await _toItsEnd(tester);
        await _openTest(tester, lastButOne);
        await putTestRowAt(tester, lastButOne, down: 60);
        final stood = tester.getRect(testRow(lastButOne)).top;

        await tester.tap(testRow(lastButOne));
        final frames = await framesAsItMoves(
          tester,
          testRow(lastButOne),
          held: testsLine(StopsTests.titleLine(2, 15)),
        );

        expect(frames, foldsUnderARowAt(stood));
      },
    );

    testWidgets('when a test open in the middle of the view is tapped, '
        'then it stands where it was on every frame as its lines fold away.', (
      tester,
    ) async {
      await openTestsOnPhone(tester, backend);
      await _openTest(tester, _middle);
      final stood = tester.getRect(testRow(_middle)).top;

      await tester.tap(testRow(_middle));
      final frames = await framesAsItMoves(
        tester,
        testRow(_middle),
        held: testsLine(StopsTests.titleLine(1, 4)),
      );

      expect(frames, foldsUnderARowAt(stood));
    });

    testWidgets("when the first file's head is tapped, "
        'then it stands where it was on every frame as its tests fold away.', (
      tester,
    ) async {
      final head = testRow(StopsTests.path(1));
      await openTestsOnPhone(tester, backend);
      final stood = tester.getRect(head).top;

      await tester.tap(head);
      final frames = await framesAsItMoves(
        tester,
        head,
        held: testRow(StopsTests.title(1, 1)),
      );

      expect(frames, foldsUnderARowAt(stood));
    });

    testWidgets(
      "when the last test but one, open near the view's end, is tapped under reduced motion, "
      'then it stands where it was on every frame, its lines gone from the first.',
      (tester) async {
        final lastButOne = StopsTests.title(2, 15);
        setReducedMotion(tester);
        await openTestsOnPhone(tester, backend);
        await _toItsEnd(tester);
        await _openTest(tester, lastButOne);
        await putTestRowAt(tester, lastButOne, down: 60);
        final stood = tester.getRect(testRow(lastButOne)).top;

        await tester.tap(testRow(lastButOne));
        final frames = await framesAsItMoves(
          tester,
          testRow(lastButOne),
          held: testsLine(StopsTests.titleLine(2, 15)),
        );

        expect(frames, foldsUnderARowAt(stood, atOnce: true));
      },
    );

    testWidgets(
      "when the first file's head is tapped under reduced motion, "
      'then it stands where it was on every frame, its tests gone from the first.',
      (tester) async {
        final head = testRow(StopsTests.path(1));
        setReducedMotion(tester);
        await openTestsOnPhone(tester, backend);
        final stood = tester.getRect(head).top;

        await tester.tap(head);
        final frames = await framesAsItMoves(
          tester,
          head,
          held: testRow(StopsTests.title(1, 1)),
        );

        expect(frames, foldsUnderARowAt(stood, atOnce: true));
      },
    );

    testWidgets(
      "when the first file's head is tapped, and once its tests have folded tapped again, "
      'then it stands where it was on every frame as they open.',
      (tester) async {
        final head = testRow(StopsTests.path(1));
        await openTestsOnPhone(tester, backend);
        final stood = tester.getRect(head).top;
        await _openTest(tester, StopsTests.path(1));

        await tester.tap(head);
        final frames = await framesAsItMoves(
          tester,
          head,
          held: testRow(StopsTests.title(1, 1)),
        );

        expect(frames, opensUnderARowAt(stood));
      },
    );
  });

  testWidgets(
    "Given a review's sixteen tests in two files, the view at its end, on the phone, "
    "when the last file's head is tapped, "
    'then it stands where it was on every frame as its tests fold away.',
    (tester) async {
      final head = testRow(StopsTests.path(2));
      await openTestsOnPhone(tester, StopsTests.backend(files: 2, stops: 8));
      await _toItsEnd(tester);
      final stood = tester.getRect(head).top;

      await tester.tap(head);
      final frames = await framesAsItMoves(
        tester,
        head,
        held: testRow(StopsTests.title(2, 1)),
      );

      expect(frames, foldsUnderARowAt(stood));
    },
  );

  group(
    "Given a review's thirty-two tests in two files, the five before the last one and three in the middle reviewed, on the phone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StopsTests.backend(
          files: 2,
          stops: 16,
          reviewed: [
            (1, 3), (1, 4), (1, 5), //
            (2, 11), (2, 12), (2, 13), (2, 14), (2, 15),
          ],
        ),
      );

      testWidgets(
        "when the five's line, open at the view's end, is tapped, "
        'then it stands where it was on every frame as its tests fold away.',
        (tester) async {
          await openTestsOnPhone(tester, backend);
          await _toItsEnd(tester);
          await tester.tap(testRow('5 tests reviewed'));
          await letPageSettle(tester);
          await _toItsEnd(tester);
          final stood = tester.getRect(testRow('5 tests reviewed')).top;

          await tester.tap(testRow('5 tests reviewed'));
          final frames = await framesAsItMoves(
            tester,
            testRow('5 tests reviewed'),
            held: testRow(StopsTests.title(2, 12)),
          );

          expect(frames, foldsUnderARowAt(stood));
        },
      );

      testWidgets(
        "when the middle three's line, open, is tapped, "
        'then it stands where it was on every frame as its tests fold away.',
        (tester) async {
          await openTestsOnPhone(tester, backend);
          await tester.tap(testRow('3 tests reviewed'));
          await letPageSettle(tester);
          final stood = tester.getRect(testRow('3 tests reviewed')).top;

          await tester.tap(testRow('3 tests reviewed'));
          final frames = await framesAsItMoves(
            tester,
            testRow('3 tests reviewed'),
            held: testRow(StopsTests.title(1, 4)),
          );

          expect(frames, foldsUnderARowAt(stood));
        },
      );

      testWidgets("when the middle three's line is tapped, "
          'then it stands where it was on every frame as its tests open.', (
        tester,
      ) async {
        final line = testRow('3 tests reviewed');
        await openTestsOnPhone(tester, backend);
        final stood = tester.getRect(line).top;

        await tester.tap(line);
        final frames = await framesAsItMoves(
          tester,
          line,
          held: testRow(StopsTests.title(1, 3)),
        );

        expect(frames, opensUnderARowAt(stood));
      });

      testWidgets(
        "when the middle three's line, open, is tapped under reduced motion, "
        'then it stands where it was on every frame, its tests gone from the first.',
        (tester) async {
          final line = testRow('3 tests reviewed');
          setReducedMotion(tester);
          await openTestsOnPhone(tester, backend);
          await tester.tap(line);
          await letPageSettle(tester);
          final stood = tester.getRect(line).top;

          await tester.tap(line);
          final frames = await framesAsItMoves(
            tester,
            line,
            held: testRow(StopsTests.title(1, 4)),
          );

          expect(frames, foldsUnderARowAt(stood, atOnce: true));
        },
      );
    },
  );

  group("Given a review's sixteen tests in two files, given the window,", () {
    late FakeBackend backend;

    setUp(() => backend = StopsTests.backend(files: 2, stops: 8));

    testWidgets('when Tests opens, '
        'then no row stands on the ground of the one in front of you.', (
      tester,
    ) async {
      await _openTests(tester, backend);

      expect(testsSelected(tester), isEmpty);
    });

    testWidgets('when a test is clicked and the pointer leaves it, '
        "then its row keeps the pointer's ground while its lines are open.", (
      tester,
    ) async {
      await _openTests(tester, backend);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(testRow(_middle)));
      await letPageSettle(tester);
      final pointed = testRowGround(tester, _middle);

      await tester.tap(testRow(_middle));
      await letPageSettle(tester);
      await mouse.moveTo(Offset.zero);
      await letPageSettle(tester);

      expect(
        (
          selected: testsSelected(tester).join(' | '),
          ground: testRowGround(tester, _middle),
        ),
        (selected: _middle, ground: pointed),
      );
    });

    testWidgets('when an open test is clicked and the pointer leaves it, '
        'then its row stands on no ground once its lines have folded.', (
      tester,
    ) async {
      await _openTests(tester, backend);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(testRow(_middle)));
      await letPageSettle(tester);
      await _openTest(tester, _middle);

      await tester.tap(testRow(_middle));
      await tester.pump();
      await mouse.moveTo(Offset.zero);
      await letPageSettle(tester);

      expect(
        (
          selected: testsSelected(tester).join(' | '),
          ground: testRowGround(tester, _middle),
        ),
        (selected: '', ground: 0.0),
      );
    });

    testWidgets(
      'when an open test is clicked, no pointer on it, and the motion is midway, '
      'then its ground is part of the way gone as its lines fold.',
      (tester) async {
        await _openTests(tester, backend);
        await _openTest(tester, _middle);
        final open = testRowGround(tester, _middle);

        await tester.tap(testRow(_middle));
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          testRowGround(tester, _middle),
          allOf(greaterThan(0), lessThan(open)),
        );
      },
    );

    testWidgets('when a test is opened and closed, '
        'then the pill still counts from it.', (tester) async {
      await _openTests(tester, backend);
      await _openTest(tester, _middle);

      await tester.tap(testRow(_middle));
      await letPageSettle(tester);

      expect(_pillSays(tester), '4 of 16');
    });

    testWidgets(
      'when a test is opened and closed and Space is pressed, '
      'then that test is marked reviewed and the next one takes the ground.',
      (tester) async {
        await _openTests(tester, backend);
        await _openTest(tester, _middle);
        await tester.tap(testRow(_middle));
        await letPageSettle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await letPageSettle(tester);

        expect(
          (
            marked: backend.reviewTestMarks.single.calls.single,
            selected: testsSelected(tester).join(' | '),
          ),
          (
            marked: 'test ${StopsTests.given(1)}/$_middle',
            selected: StopsTests.title(1, 5),
          ),
        );
      },
    );

    testWidgets("when the pill's › is clicked, "
        'then the test it goes to stands on the ground, its lines folded.', (
      tester,
    ) async {
      await _openTests(tester, backend);

      await tester.tap(inReview(find.bySemanticsLabel('The change after')));
      await letPageSettle(tester);

      expect(testsSelected(tester), [StopsTests.title(1, 2)]);
    });

    testWidgets('when j is pressed twice and then k, '
        'then the second test stands on the ground.', (tester) async {
      await _openTests(tester, backend);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await letPageSettle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await letPageSettle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await letPageSettle(tester);

      expect(testsSelected(tester), [StopsTests.title(1, 2)]);
    });

    testWidgets(
      'when j goes to a test and a click opens it and another closes it, '
      'then no row stands on the ground.',
      (tester) async {
        final second = StopsTests.title(1, 2);
        await _openTests(tester, backend);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
        await letPageSettle(tester);

        await _openTest(tester, second);
        await tester.tap(testRow(second));
        await letPageSettle(tester);

        expect(testsSelected(tester), isEmpty);
      },
    );
  });
}
