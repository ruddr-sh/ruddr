import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart' show reviewListWidth;
import 'package:ruddr_flutter/src/widgets/fold.dart';

import '../support/app.dart' show FakeFrame;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/side_lines.dart';

// Docked or given the window, a review's list stands in a column at its
// code's left whenever the room holds both: the list's column and the code
// at 80 columns of its type; narrower, it takes the code's place, as
// review_docked_test.dart has it (L278). A pick in the column keeps it, the
// list's button folds it, and a drag of the panel across that width folds
// it or opens it, the code gliding beside it (motion.md, *The rule*).

/// A window wide enough for a panel dragged wide to hold both.
const wideWindow = Size(1920, 1080);

/// The picker's test's row in the list, the picker's first line and its
/// test's line.
Finder get testRow => inReviewList(find.text('picker_test.dart'));
const pickFirst = '  Widget build(BuildContext context, WidgetRef ref) {';
const testLine = "  test('Given a model picked, …', () {});";

/// The list's column beside the code, as it opens and folds.
Finder get listColumn =>
    find.ancestor(of: reviewList, matching: find.byType(Fold)).first;

/// Drags the line between the chat and the panel [by] across, and waits out
/// what that moves.
Future<void> dragPanel(WidgetTester tester, double by) async {
  await dragMouse(tester, panelLineOf(tester), by);
  await letPageSettle(tester);
}

void main() {
  group(
    'Given the review docked in a 1920 window, its panel dragged as wide as it goes,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      /// Opens it docked and drags its panel as wide as it goes; how wide
      /// the review stood at the panel's drawn width.
      Future<double> openWide(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          frame: FakeFrame(),
          size: wideWindow,
        );
        await openReviewDocked(tester);
        final drawn = tester.getRect(theReview).width;
        await dragPanel(tester, -wideWindow.width / 2);
        return drawn;
      }

      testWidgets(
        "when the picker's test is picked in the list, "
        "then the list stays beside the code, which shows the picker's test.",
        (tester) async {
          await openWide(tester);

          await tester.tap(testRow);
          await letPageSettle(tester);

          expect(
            (
              list: reviewList.evaluate().length,
              test: codeLine(testLine).evaluate().length,
            ),
            (list: 1, test: 1),
          );
        },
      );

      testWidgets(
        'when it opens, '
        "then the list's column stands at a review's list's width, round 4's.",
        (tester) async {
          await openWide(tester);

          expect(tester.getSize(listColumn).width, reviewListWidth);
        },
      );

      testWidgets("when the list's button is clicked, "
          "then the list folds, the picker's code taking the panel.", (
        tester,
      ) async {
        await openWide(tester);

        await tester.tap(listButton);
        await letPageSettle(tester);

        expect(
          (
            list: reviewList.evaluate().length,
            code: codeLine(pickFirst).evaluate().length,
          ),
          (list: 0, code: 1),
        );
      });

      testWidgets('when the panel is dragged back to its drawn width, '
          'then midway the list is folding across, narrower than its column.', (
        tester,
      ) async {
        final drawn = await openWide(tester);

        await dragMouse(
          tester,
          panelLineOf(tester),
          tester.getRect(theReview).width - drawn,
        );
        await tester.pump(midMotion);

        expect(
          tester.getSize(listColumn).width,
          inExclusiveRange(0, reviewListWidth),
        );
      });

      testWidgets('when the panel is dragged back to its drawn width, '
          "then the list folds into its button, the picker's code alone.", (
        tester,
      ) async {
        final drawn = await openWide(tester);

        await dragPanel(tester, tester.getRect(theReview).width - drawn);

        expect(
          (
            list: reviewList.evaluate().length,
            code: codeLine(pickFirst).evaluate().length,
          ),
          (list: 0, code: 1),
        );
      });
    },
  );

  testWidgets(
    'Given the review docked in a 1920 window at its drawn width, its list folded into its button, '
    'when the panel is dragged as wide as it goes, '
    "then the list opens in a column at the code's left, the code showing the picker's first file.",
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(),
        frame: FakeFrame(),
        size: wideWindow,
      );
      await openReviewDocked(tester);

      await dragPanel(tester, -wideWindow.width / 2);

      expect(
        (
          beside:
              tester.getRect(reviewList).right <=
              tester.getRect(reviewCode).left,
          code: codeLine(pickFirst).evaluate().length,
        ),
        (beside: true, code: 1),
      );
    },
  );
}
