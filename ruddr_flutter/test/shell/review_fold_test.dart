import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/review_code.dart';

import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// The lines between two changes of a file stand folded, as how many; a
// click opens them in their place, read from the review's head (A101;
// S117's `reviews.lines`), numbered as the lines around them, growing open
// as a fold does (motion.md).

/// The fold between the picker's two changes.
Finder get theFold => inReviewCode(find.byType(ReviewFoldRow));

/// The picker's line 15, the first the fold holds, and its line 40, the
/// last.
String get line15 => ReviewPage.pickerAtHead[14];
String get line40 => ReviewPage.pickerAtHead[39];

void main() {
  group(
    'Given the review given a full-HD window, the picker shown, its 26 lines between its changes folded,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets(
        'when the fold is clicked, '
        "then the server is asked for the picker's lines 15 to 40 at its head.",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(theFold);
          await letPageSettle(tester);

          expect(backend.reviewLinesRead, ['${ReviewPage.picker} head 15–40']);
        },
      );

      testWidgets(
        'when the fold is clicked, '
        'then its lines stand in its place, numbered as the lines around them.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(theFold);
          await letPageSettle(tester);

          final shown = codeShown(tester);
          expect(shown.sublist(5, 8), [
            '14   }',
            '15 $line15',
            '16 ${ReviewPage.pickerAtHead[15]}',
          ]);
          expect(shown.sublist(31, 34), [
            '40 $line40',
            '41   void pick(Model model) {',
            '42 +     if (model == state) return;',
          ]);
          expect(theFold, findsNothing);
        },
      );

      testWidgets(
        'when the fold is clicked, '
        'then midway its lines are growing open, cut short of their height.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final before = tester.getTopLeft(
            codeLine('  void pick(Model model) {'),
          );

          await tester.tap(theFold);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(
            codeLine('  void pick(Model model) {'),
          );
          await letPageSettle(tester);
          final after = tester.getTopLeft(
            codeLine('  void pick(Model model) {'),
          );

          expect(midway.dy, inExclusiveRange(before.dy, after.dy));
        },
      );

      testWidgets('when the fold is clicked, '
          "then within motion.md's limit its lines stand open.", (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(theFold);
        await tester.pump();
        await tester.pump();
        await tester.pump(motionLimit);
        final within = tester.getTopLeft(
          codeLine('  void pick(Model model) {'),
        );
        await letPageSettle(tester);

        expect(
          within,
          tester.getTopLeft(codeLine('  void pick(Model model) {')),
        );
      });
    },
  );

  group(
    "Given the review given a full-HD window, the 26 lines between the picker's changes opened,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets('when the third commit lands, and the fold is clicked again, '
          'then its lines are read again, and stand in its place.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);
        await tester.tap(theFold);
        await letPageSettle(tester);

        backend.tellReview(ReviewPage.atThird());
        await letPageSettle(tester);
        await tester.tap(theFold);
        await letPageSettle(tester);

        expect(backend.reviewLinesRead, [
          '${ReviewPage.picker} head 15–40',
          '${ReviewPage.picker} head 15–40',
        ]);
        expect(inReviewCode(find.text(line15)), findsOneWidget);
      });
    },
  );

  testWidgets(
    'Given the review given a full-HD window, the picker shown, its 26 lines between its changes folded, and reduced motion, '
    'when the fold is clicked, '
    'then the frame its lines come in shows them whole, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await startWithReview(tester, ReviewPage.backend(), size: wideWindow);
      await openReviewExpanded(tester);

      await tester.tap(theFold);
      await tester.pump();
      await tester.pump();

      expect(
        (
          line15: inReviewCode(find.text(line15)).evaluate().length,
          moving: moving(tester),
        ),
        (line15: 1, moving: false),
      );
    },
  );

  group(
    "Given the review given a full-HD window, the picker shown, its 26 lines between its changes folded, and a server that gives its files' texts by their blobs,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend()..sendsTexts = true);

      testWidgets(
        'when the fold is clicked, '
        'then its lines stand open in its place, none of them read from the server.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(theFold);
          await letPageSettle(tester);

          expect(
            (
              read: backend.reviewLinesRead.length,
              line15: inReviewCode(find.text(line15)).evaluate().length,
              line40: inReviewCode(find.text(line40)).evaluate().length,
            ),
            (read: 0, line15: 1, line40: 1),
          );
        },
      );
    },
  );

  group(
    'Given the review given a full-HD window, the picker shown, its 26 lines between its changes folded, and a server slow to read them,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      /// Holds the server's reads of lines until it completes, made in the
      /// tester's zone, where it can come while the test runs.
      Completer<void> holdReads() {
        final read = Completer<void>();
        backend.reviewLinesHeld = read.future;
        addTearDown(() => read.isCompleted ? null : read.complete());
        return read;
      }

      testWidgets('when the fold is clicked and the wait holds, '
          'then the fold says it reads its 26 lines.', (tester) async {
        holdReads();
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(theFold);
        await tester.pump();
        await tester.pump(onItsWayAfter);

        expect(inReviewCode(find.text('Reading 26 lines…')), findsOneWidget);
      });

      testWidgets(
        'when the fold is clicked, clicked again while its lines are read, and they come, '
        'then they stand open in its place.',
        (tester) async {
          final read = holdReads();
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(theFold);
          await tester.pump();
          await tester.tap(theFold);
          await tester.pump();
          read.complete();
          await letPageSettle(tester);

          expect(inReviewCode(find.text(line15)), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given the review given a full-HD window, the picker shown, its 26 lines between its changes folded, and a server that doesn't answer their read in 20 s,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend()
          ..reviewLinesFailure = TimeoutException(
            'Not answered',
            const Duration(seconds: 20),
          ),
      );

      testWidgets('when the fold is clicked, '
          "then it says it couldn't read its 26 lines, and why.", (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(theFold);
        await letPageSettle(tester);

        expect(
          (
            failed: inReviewCode(
              find.text("Couldn't read 26 lines"),
            ).evaluate().length,
            why: inReviewCode(
              find.text("The server didn't answer in 20 s"),
            ).evaluate().length,
          ),
          (failed: 1, why: 1),
        );
      });

      testWidgets(
        "when the fold is clicked, the server then answers, and the line saying it couldn't read them is clicked, "
        'then its lines stand open in its place.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.tap(theFold);
          await letPageSettle(tester);
          backend.reviewLinesFailure = null;

          await tester.tap(inReviewCode(find.text("Couldn't read 26 lines")));
          await letPageSettle(tester);

          expect(inReviewCode(find.text(line15)), findsOneWidget);
        },
      );
    },
  );
}
