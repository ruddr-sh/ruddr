import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/shell/review_pane.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/builds.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'review_code_test.dart' show pickFirst;
import 'review_fold_test.dart' show theFold;
import 'review_language_test.dart' show line42, openPicker;
import 'review_notes_test.dart' show n1Card, noteBackend;

// The review's code builds for a change, never for a frame of its motion
// (A133; the review's speed page, causes 3, 7 and 8): a fold growing open,
// a definition growing under its line and a reviewed change folding into
// its divider move their own rows' heights alone, and a scroll builds
// nothing that stands.

void main() {
  testWidgets(
    'Given the review given a full-HD window, the picker shown, its 26 lines between its changes folded, '
    'when the fold is clicked and its lines come, '
    'then the review builds for none of the frames its lines grow open in.',
    (tester) async {
      await startWithReview(tester, ReviewPage.backend(), size: wideWindow);
      await openReviewExpanded(tester);

      await tester.tap(theFold);
      await tester.pump();
      await tester.pump();
      final builds = await buildsOf<ReviewPane>(() => letPageSettle(tester));

      expect(builds, 0);
    },
  );

  testWidgets(
    'Given the review given the window, the picker picked, its code read by its language, '
    'when model on line 42 is clicked with Ctrl held, '
    'then the review builds once as its definition opens, and for none of the frames it grows in.',
    (tester) async {
      await openPicker(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf().withCode(
            ReviewPage.picker,
            ReviewPage.pickerCode,
          ),
        ),
      );

      final builds = await buildsOf<ReviewPane>(
        () => ctrlClickWord(tester, line42, 'model'),
      );

      expect(builds, 1);
    },
  );

  testWidgets('Given the review given the window, nothing marked yet, '
      "when the first change's box is clicked and its mark comes, "
      'then the review builds for none of the frames its change folds in.', (
    tester,
  ) async {
    await startWithReview(tester, ReviewPage.backend());
    await openReviewExpanded(tester);

    await tester.tap(boxOn(pickFirst));
    await tester.pump();
    final builds = await buildsOf<ReviewPane>(() => letPageSettle(tester));

    expect(builds, 0);
  });

  testWidgets(
    'Given the review given a full-HD window, the picker picked, its two changes not marked yet, and your note on its lines 42 to 43 in the margin, '
    'when Mark file reviewed is clicked and a frame of its two changes folding passes, '
    "then the code's places move once in it, not once for each change.",
    (tester) async {
      await startWithReview(tester, noteBackend(), size: wideWindow);
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('picker.dart')));
      await letPageSettle(tester);
      final cards = n1Card.evaluate().length;
      await tester.tap(find.widgetWithText(Button, 'Mark file reviewed'));
      await tester.pump();
      await tester.pump();
      final moved = tester.widget<ReviewCode>(reviewCode).layout.moved;
      var moves = 0;
      void onMoved() => moves++;
      moved.addListener(onMoved);

      await tester.pump(const Duration(milliseconds: 16));
      moved.removeListener(onMoved);
      await letPageSettle(tester);

      expect((cards: cards, moves: moves), (cards: 1, moves: 1));
    },
  );

  group(
    'Given the review given a window 500 high, the picker shown, the 26 lines between its changes opened, and your note on its lines 42 to 43 in the margin,',
    () {
      late FakeBackend backend;

      setUp(() => backend = noteBackend());

      /// The review open on it, its fold opened, and the code's scroll.
      Future<ScrollPosition> openItsFold(WidgetTester tester) async {
        await startWithReview(tester, backend, size: const Size(1280, 500));
        await openReviewExpanded(tester);
        await tester.tap(theFold);
        await letPageSettle(tester);
        return tester
            .state<ScrollableState>(
              find
                  .descendant(of: reviewCode, matching: find.byType(Scrollable))
                  .first,
            )
            .position;
      }

      testWidgets('when the code scrolls twenty notches down, '
          'then neither the review nor its code builds for any of them.', (
        tester,
      ) async {
        final scroll = await openItsFold(tester);

        late int code;
        final review = await buildsOf<ReviewPane>(() async {
          code = await buildsOf<ReviewCode>(
            () => scrollNotches(tester, tester.getCenter(reviewCode), 20),
          );
        });

        expect(
          (scrolled: scroll.pixels > 0, review: review, code: code),
          (scrolled: true, review: 0, code: 0),
        );
      });

      testWidgets('when the code scrolls twenty notches down, '
          "then the note's card stands level with line 42.", (tester) async {
        final scroll = await openItsFold(tester);

        await scrollNotches(tester, tester.getCenter(reviewCode), 20);

        expect(
          (scrolled: scroll.pixels > 0, level: tester.getTopLeft(n1Card).dy),
          (scrolled: true, level: tester.getTopLeft(codeLine(line42)).dy),
        );
      });
    },
  );
}

/// Scrolls the wheel [count] notches down at [at], a frame apart, and
/// waits out the glide.
Future<void> scrollNotches(WidgetTester tester, Offset at, int count) async {
  for (var notch = 0; notch < count; notch++) {
    tester.binding.handlePointerEvent(
      PointerScrollEvent(position: at, scrollDelta: const Offset(0, 21)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  await letPageSettle(tester);
}
