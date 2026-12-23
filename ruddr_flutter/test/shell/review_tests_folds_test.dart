import 'dart:async';

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_tests_fixtures.dart';
import '../support/review_tests_view.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// What the Tests view's rows hold as they open and fold away (A416): each
// row once on every frame, a fold's and an open test's lines with it; on the
// phone, what a test says whatever its lines do, and its words clear of the
// pill.

/// How many rows read the title of each of file [file]'s [stops] tests.
List<int> _rowsPerTest(int file, {required int stops}) => [
  for (var stop = 1; stop <= stops; stop++)
    testRow(StopsTests.title(file, stop)).evaluate().length,
];

/// The words of the row that reads [title] that [cover] stands over, any of
/// each.
List<String> _wordsUnder(WidgetTester tester, String title, Rect cover) {
  final text = testWordsOf(tester, title);
  final paragraph = tester.renderObject<RenderParagraph>(text);
  final toWindow = paragraph.getTransformTo(null);
  return [
    for (final word in RegExp(r'\S+').allMatches(paragraph.text.toPlainText()))
      if (paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: word.start, extentOffset: word.end),
          )
          .any(
            (box) => MatrixUtils.transformRect(
              toWindow,
              box.toRect(),
            ).overlaps(cover),
          ))
        word.group(0)!,
  ];
}

void main() {
  readsSemantics();

  testWidgets(
    "Given a review's sixteen tests in two files, the first file's one test reviewed standing open under its line, given the window, "
    "when the second file's head is clicked, "
    'then its tests fold away into it and the first file stays as it was.',
    (tester) async {
      await openTestsExpanded(
        tester,
        StopsTests.backend(files: 2, stops: 8, reviewed: [(1, 1)]),
      );
      await tester.tap(testRow('1 test reviewed'));
      await letPageSettle(tester);

      await tester.tap(testRow(StopsTests.path(2)));
      await letPageSettle(tester);

      expect(
        [
          testRow(StopsTests.path(2)).evaluate().length,
          ..._rowsPerTest(1, stops: 8),
          ..._rowsPerTest(2, stops: 8),
        ],
        [1, ...List.filled(8, 1), ...List.filled(8, 0)],
      );
    },
  );

  group(
    "Given a review's sixteen tests in two files, the first file's three tests reviewed standing open under their line, given the window,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StopsTests.backend(
          files: 2,
          stops: 8,
          reviewed: [(1, 1), (1, 2), (1, 3)],
        ),
      );

      testWidgets(
        "when the second file's head is clicked, "
        'then each of its tests in sight still has its row on the first frame, as they start to fold.',
        (tester) async {
          await openTestsExpanded(tester, backend);
          await tester.tap(testRow('3 tests reviewed'));
          await letPageSettle(tester);
          final stood = _rowsPerTest(2, stops: 8);

          await tester.tap(testRow(StopsTests.path(2)));
          await tester.pump();

          expect(stood.first, 1);
          expect(_rowsPerTest(2, stops: 8), stood);
        },
      );

      testWidgets(
        "when the first file's head is clicked, "
        'then each of its tests has one row on the first frame, as they start to fold.',
        (tester) async {
          await openTestsExpanded(tester, backend);
          await tester.tap(testRow('3 tests reviewed'));
          await letPageSettle(tester);

          await tester.tap(testRow(StopsTests.path(1)));
          await tester.pump();

          expect(_rowsPerTest(1, stops: 8), List.filled(8, 1));
        },
      );

      testWidgets(
        "when their line is clicked and the first file's head is clicked as they open under it, "
        "then the second file's head glides up a step at each frame from where it stood.",
        (tester) async {
          final second = testRow(StopsTests.path(2));
          await openTestsExpanded(tester, backend);
          await tester.tap(testRow('3 tests reviewed'));
          await tester.pump();
          await tester.pump(midMotion);
          final stood = tester.getRect(second).top;

          await tester.tap(testRow(StopsTests.path(1)));
          await tester.pump();
          final tops = await eachFrame(
            tester,
            motionLimit,
            () => tester.getRect(second).top,
          );

          expect(tops.last, lessThan(stood));
          expect([stood, ...tops], stepsEachFrameTo(tops.last));
        },
      );
    },
  );

  group("Given a review's sixteen tests in two files, given the window,", () {
    late FakeBackend backend;

    setUp(() => backend = StopsTests.backend(files: 2, stops: 8));

    testWidgets(
      "when a test is opened and its file's head is clicked, "
      'then its lines still show on the first frame, as they start to fold with it.',
      (tester) async {
        await openTestsExpanded(tester, backend);
        await tester.tap(testRow(StopsTests.title(1, 1)));
        await letPageSettle(tester);

        await tester.tap(testRow(StopsTests.path(1)));
        await tester.pump();

        expect(testsLine(StopsTests.titleLine(1, 1)), findsOneWidget);
      },
    );

    testWidgets(
      "when the first file's head is clicked and clicked again as its tests fold, "
      'then each of its tests has one row as they open again.',
      (tester) async {
        await openTestsExpanded(tester, backend);
        await tester.tap(testRow(StopsTests.path(1)));
        await tester.pump();
        await tester.pump(midMotion);

        await tester.tap(testRow(StopsTests.path(1)));
        final rows = await eachFrame(
          tester,
          motionLimit,
          () => _rowsPerTest(1, stops: 1).single,
        );

        expect(rows, everyElement(1));
      },
    );

    testWidgets(
      "when the first file's head, its tests folded into it, is clicked, "
      "then the second file's head glides down a step at each frame as they open.",
      (tester) async {
        final second = testRow(StopsTests.path(2));
        await openTestsExpanded(tester, backend);
        await tester.tap(testRow(StopsTests.path(1)));
        await letPageSettle(tester);
        final folded = tester.getRect(second).top;

        await tester.tap(testRow(StopsTests.path(1)));
        await tester.pump();
        final tops = await eachFrame(
          tester,
          motionLimit,
          () => tester.getRect(second).top,
        );

        expect(tops.first, lessThan(tops.last));
        expect([folded, ...tops], stepsEachFrameTo(tops.last));
      },
    );

    testWidgets(
      "when a test is clicked and its file's head is clicked as its lines open, "
      "then the second file's head glides up a step at each frame from where it stood.",
      (tester) async {
        final second = testRow(StopsTests.path(2));
        await openTestsExpanded(tester, backend);
        await tester.tap(testRow(StopsTests.title(1, 1)));
        await tester.pump();
        await tester.pump(midMotion);
        final stood = tester.getRect(second).top;

        await tester.tap(testRow(StopsTests.path(1)));
        await tester.pump();
        final first = tester.getRect(second).top;
        final tops = await eachFrame(
          tester,
          motionLimit,
          () => tester.getRect(second).top,
        );

        expect(first, moreOrLessEquals(stood));
        expect(tops.last, lessThan(stood));
        expect([stood, ...tops], stepsEachFrameTo(tops.last));
      },
    );

    testWidgets(
      "when a test is clicked, its file's head is clicked as its lines open, and clicked again as they fold, "
      "then the second file's head glides down a step at each frame, to where the test's lines stand whole over it.",
      (tester) async {
        final second = testRow(StopsTests.path(2));
        await openTestsExpanded(tester, backend);
        await tester.tap(testRow(StopsTests.title(1, 1)));
        await letPageSettle(tester);
        final whole = tester.getRect(second).top;
        await tester.tap(testRow(StopsTests.title(1, 1)));
        await letPageSettle(tester);

        await tester.tap(testRow(StopsTests.title(1, 1)));
        await tester.pump();
        await tester.pump(midMotion);
        await tester.tap(testRow(StopsTests.path(1)));
        await tester.pump();
        await tester.pump(midMotion);
        final turned = tester.getRect(second).top;
        await tester.tap(testRow(StopsTests.path(1)));
        await tester.pump();
        final tops = await eachFrame(
          tester,
          motionLimit,
          () => tester.getRect(second).top,
        );

        expect(tops.last, moreOrLessEquals(whole));
        expect([turned, ...tops], stepsEachFrameTo(tops.last));
      },
    );

    testWidgets(
      "when a test is clicked, its file's head is clicked as its lines open, and clicked again once it's folded, "
      "then the test's lines stand whole under it.",
      (tester) async {
        final second = testRow(StopsTests.path(2));
        await openTestsExpanded(tester, backend);
        await tester.tap(testRow(StopsTests.title(1, 1)));
        await letPageSettle(tester);
        final whole = tester.getRect(second).top;
        await tester.tap(testRow(StopsTests.title(1, 1)));
        await letPageSettle(tester);

        await tester.tap(testRow(StopsTests.title(1, 1)));
        await tester.pump();
        await tester.pump(midMotion);
        await tester.tap(testRow(StopsTests.path(1)));
        await letPageSettle(tester);
        await tester.tap(testRow(StopsTests.path(1)));
        await letPageSettle(tester);

        expect(tester.getRect(second).top, moreOrLessEquals(whole));
        expect(testsLine(StopsTests.titleLine(1, 1)), findsOneWidget);
      },
    );
  });

  testWidgets(
    "Given a review's thirty-two tests in two files, the last saying more than a line, on the phone, "
    'when the Tests view is scrolled as far down as it goes, '
    'then the pill stands over none of its words.',
    (tester) async {
      const last =
          'when the last stop of line 2 is asked for as the last tram of the '
          'night leaves it and another tram is turning the corner, then the '
          'board still shows its name and direction.';
      await openTestsOnPhone(
        tester,
        StopsTests.backend(
          files: 2,
          stops: 16,
          title: (file, stop) =>
              (file, stop) == (2, 16) ? last : StopsTests.title(file, stop),
        ),
      );

      final scroll = codeScrollIn(tester, testsCode);
      scroll.jumpTo(scroll.maxScrollExtent);
      await letPageSettle(tester);

      expect(_wordsUnder(tester, last, tester.getRect(reviewPill)), isEmpty);
    },
  );

  testWidgets(
    "Given a review's four tests in two files whose lines the server sends once they show, on the phone, "
    "when a test is tapped, its file's head is tapped before its lines are read, and they're read as the file folds, "
    "then the second file's head glides up a step at each frame from where it stood.",
    (tester) async {
      final backend = StopsTests.backend(files: 2, stops: 2)
        ..sendsStaged = true;
      final second = testRow(StopsTests.path(2));
      await openTestsOnPhone(tester, backend);
      final read = Completer<void>();
      backend.reviewChangesWait.add(read.future);
      await tester.tap(testRow(StopsTests.title(1, 1)));
      await letPageSettle(tester);
      final stood = tester.getRect(second).top;

      await tester.tap(testRow(StopsTests.path(1)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final folding = tester.getRect(second).top;
      final linesBefore = testsLines(tester).length;
      read.complete();
      final tops = await eachFrame(
        tester,
        motionLimit,
        () => tester.getRect(second).top,
      );
      await tester.tap(testRow(StopsTests.path(1)));
      await letPageSettle(tester);

      expect(linesBefore, 0);
      expect([stood, folding, ...tops], stepsEachFrameTo(tops.last));
      expect(testsLine(StopsTests.titleLine(1, 1)), findsOneWidget);
    },
  );

  testWidgets(
    'Given a phone test whose code arrives after its details have opened, '
    'when you tap the test again as its code opens, '
    'then the row below only moves up from where it stood.',
    (tester) async {
      final backend = StopsTests.backend(files: 2, stops: 2)
        ..sendsStaged = true;
      final title = StopsTests.title(1, 1);
      final row = testRow(title);
      final below = testRow(StopsTests.title(1, 2));
      await openTestsOnPhone(tester, backend);
      final fetched = Completer<void>();
      backend.reviewChangesWait.add(fetched.future);
      await tester.tap(row);
      await letPageSettle(tester);
      final detailsOnly = tester.getTopLeft(below).dy;

      fetched.complete();
      await framesUntilFound(tester, testsLine(StopsTests.titleLine(1, 1)));
      await tester.pump(const Duration(milliseconds: 16));
      final opening = tester.getTopLeft(below).dy;
      await tester.tap(row);
      await tester.pump();
      final tops = await eachFrame(
        tester,
        motionLimit,
        () => tester.getTopLeft(below).dy,
      );

      expect(opening, greaterThan(detailsOnly));
      expect(tops.last, lessThan(detailsOnly));
      expect([opening, ...tops], stepsEachFrameTo(tops.last));
    },
  );

  group(
    "Given a review's eight tests in a file whose lines the server sends once it shows, on the phone,",
    () {
      late FakeBackend backend;
      final title = StopsTests.title(1, 1);

      setUp(
        () =>
            backend = StopsTests.backend(files: 1, stops: 8)
              ..sendsStaged = true,
      );

      testWidgets(
        "when a test is tapped and its file's read fails, "
        'then the line under it says its expects and its lines added and removed, with its ↗.',
        (tester) async {
          backend.reviewChangesFailures[StopsTests.path(1)] = StateError(
            'Unreachable',
          );
          await openTestsOnPhone(tester, backend);

          await tester.tap(testRow(title));
          await letPageSettle(tester);

          expect(
            (
              says: saidOn(tester, title).join(' | '),
              openAt: openAtOf(title).evaluate().length,
              lines: testsLines(tester).length,
            ),
            (says: '10 expects | +12 −0', openAt: 1, lines: 0),
          );
        },
      );

      testWidgets(
        "when a test is tapped and its lines come once what it says has opened, "
        'then the row after it glides down from under that as they open.',
        (tester) async {
          final below = testRow(StopsTests.title(1, 2));
          await openTestsOnPhone(tester, backend);
          final read = Completer<void>();
          backend.reviewChangesWait.add(read.future);
          await tester.tap(testRow(title));
          await letPageSettle(tester);
          final says = tester.getRect(below).top;

          read.complete();
          await framesUntilFound(tester, testsLine(StopsTests.titleLine(1, 1)));
          final first = tester.getRect(below).top;
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getRect(below).top;
          await letPageSettle(tester);
          final after = tester.getRect(below).top;

          expect(
            (
              from: first >= says - precisionErrorTolerance,
              down: midway > says,
              partway: midway < after,
            ),
            (from: true, down: true, partway: true),
          );
        },
      );
    },
  );
}
