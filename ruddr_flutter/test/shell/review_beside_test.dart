import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/list_beside.dart'
    show codeBesideWidthOf;
import 'package:ruddr_flutter/src/shell/side_panel.dart'
    show SideLine, WindowBody;
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';

import '../support/app.dart' show FakeFrame;
import '../support/builds.dart' show rebuildsOf;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/side_lines.dart';
import 'panel_tabs_test.dart' show teamReviewWaiting;
import 'team_review_test.dart' show openTeamReview;

// Docked or given the window, a review's list stands in a column at its
// code's left whenever the room holds both: the list's column and the code
// at 80 columns of its type; narrower, it takes the code's place, as
// review_docked_test.dart has it (L278). A pick in the column keeps it, the
// list's button folds it, and a drag of the panel across that width folds
// it or opens it, the code gliding beside it (motion.md, *The rule*). The
// line between the list and the code takes a drag and a double click, as
// every line between two of the app's parts does, the list kept as wide as
// it's left for every review (review.md, *The code*; review-r5 v2).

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

/// The line between the list and the code, and where it is, halfway down
/// the list.
Finder get listLine =>
    find.descendant(of: theReview, matching: find.byType(SideLine));
Offset listLineOf(WidgetTester tester) {
  final list = tester.getRect(listColumn);
  return Offset(list.right, list.center.dy);
}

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
      late FakeFrame frame;

      setUp(() {
        backend = ReviewPage.backend();
        frame = FakeFrame();
      });

      /// Opens it docked and drags its panel as wide as it goes; how wide
      /// the review stood at the panel's drawn width.
      Future<double> openWide(WidgetTester tester) async {
        await startWithReview(tester, backend, frame: frame, size: wideWindow);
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

          expect(tester.getSize(listColumn).width, SideWidths.drawnReviewList);
        },
      );

      testWidgets(
        'when the line between the list and the code is dragged 60 px right, '
        'then the list ends 60 px further right.',
        (tester) async {
          await openWide(tester);
          final end = tester.getRect(listColumn).right;

          await dragMouse(tester, listLineOf(tester), 60);

          expect(
            tester.getRect(listColumn).right,
            moreOrLessEquals(end + 60, epsilon: 1e-6),
          );
        },
      );

      testWidgets(
        'when the line between the list and the code is dragged 60 px right, '
        "then the window's body, which stands the rail and the panel, builds nothing again.",
        (tester) async {
          await openWide(tester);

          final builds = await rebuildsOf<WindowBody>(
            () => dragMouse(tester, listLineOf(tester), 60),
          );

          expect(builds, 0);
        },
      );

      testWidgets(
        'when the line between the list and the code is dragged 60 px right, '
        'then the window keeps the list as wide as it was left, for every review.',
        (tester) async {
          await openWide(tester);

          await dragMouse(tester, listLineOf(tester), 60);

          expect(
            frame.sideWidths.reviewList,
            moreOrLessEquals(tester.getSize(listColumn).width),
          );
        },
      );

      testWidgets(
        'when the line between the list and the code is dragged 60 px right and double-clicked, '
        "then within motion.md's limit the list is as wide as drawn again.",
        (tester) async {
          await openWide(tester);

          await dragMouse(tester, listLineOf(tester), 60);
          await doubleClickAt(tester, listLineOf(tester));
          await letPageSettle(tester);

          expect(
            tester.getSize(listColumn).width,
            moreOrLessEquals(SideWidths.drawnReviewList),
          );
        },
      );

      testWidgets(
        'when the line between the list and the code is dragged 60 px right and double-clicked, and half a short motion passes, '
        'then the list is on its way back, narrower than it was left and wider than drawn.',
        (tester) async {
          await openWide(tester);
          await dragMouse(tester, listLineOf(tester), 60);
          final left = tester.getSize(listColumn).width;

          await doubleClickAt(tester, listLineOf(tester));
          await tester.pump(midMotion);

          expect(
            tester.getSize(listColumn).width,
            inExclusiveRange(SideWidths.drawnReviewList, left),
          );
        },
      );

      testWidgets(
        'when the line between the list and the code is dragged 300 px left, '
        'then the list stops at its least, the rail\'s.',
        (tester) async {
          await openWide(tester);

          await dragMouse(tester, listLineOf(tester), -300);

          expect(
            tester.getSize(listColumn).width,
            moreOrLessEquals(SideWidths.railLeast),
          );
        },
      );

      testWidgets(
        'when the line between the list and the code is dragged 300 px right, '
        "then the list stops at its most, the rail's.",
        (tester) async {
          await openWide(tester);

          await dragMouse(tester, listLineOf(tester), 300);

          expect(
            tester.getSize(listColumn).width,
            moreOrLessEquals(SideWidths.railMost),
          );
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
          inExclusiveRange(0, SideWidths.drawnReviewList),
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

  testWidgets(
    "Given the picker's review given a desktop window, its list's line dragged 60 px right, then the app closed, "
    "when the app starts again on the same window and the team's review of pebble_sync opens given it, "
    "then its list is as wide as the picker's was left, one width for every review.",
    (tester) async {
      final frame = FakeFrame();
      await startWithReview(tester, ReviewPage.backend(), frame: frame);
      await openReviewExpanded(tester);
      await dragMouse(tester, listLineOf(tester), 60);
      final left = tester.getSize(listColumn).width;
      await tester.pumpWidget(const SizedBox());

      await openTeamReview(tester, teamReviewWaiting(0), frame: frame);

      expect(tester.getSize(listColumn).width, moreOrLessEquals(left));
    },
  );

  testWidgets(
    "Given a team's review of pebble_sync's sync-v2 given a desktop window, 1,234 of its threads waiting on you, "
    'when the line between its list and its code is dragged 300 px left, '
    "then the list stops where its keys stand whole inside it, Commits' end too.",
    (tester) async {
      await openTeamReview(tester, teamReviewWaiting(1234));

      await dragMouse(tester, listLineOf(tester), -300);

      expect(
        tester.getRect(inReviewList(find.text('Commits'))).right,
        lessThanOrEqualTo(tester.getRect(listColumn).right),
      );
    },
  );

  testWidgets(
    "Given a desktop window keeping a review's list at the rail's least, "
    "when a team's review of pebble_sync's sync-v2, 1,234 of its threads waiting on you, opens given it, "
    "then its list stands wider, where its keys stand whole inside it, Commits' end too.",
    (tester) async {
      await openTeamReview(
        tester,
        teamReviewWaiting(1234),
        frame: FakeFrame(
          sideWidths: const SideWidths(reviewList: SideWidths.railLeast),
        ),
      );

      expect(
        tester.getRect(inReviewList(find.text('Commits'))).right,
        lessThanOrEqualTo(tester.getRect(listColumn).right),
      );
    },
  );

  testWidgets(
    "Given a team's review of pebble_sync's sync-v2 given a desktop window, 1,234 of its threads waiting on you, its list's line dragged 300 px left, "
    'when the line is dragged 20 px right, '
    'then the list ends 20 px further right than where it stopped.',
    (tester) async {
      await openTeamReview(tester, teamReviewWaiting(1234));
      await dragMouse(tester, listLineOf(tester), -300);
      final stopped = tester.getRect(listColumn).right;

      await dragMouse(tester, listLineOf(tester), 20);

      expect(
        tester.getRect(listColumn).right,
        moreOrLessEquals(stopped + 20, epsilon: 1e-6),
      );
    },
  );

  testWidgets(
    'Given the review docked in a 1920 window, its panel left 472 wide and dragged 500 px wider, its list beside its code, '
    'when the line between the list and the code is dragged 300 px right, '
    'then the list stops where it leaves the code its 80 columns beside it.',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.drawnPanel),
        ),
        size: wideWindow,
      );
      await openReviewDocked(tester);
      await dragPanel(tester, -500);

      await dragMouse(tester, listLineOf(tester), 300);

      expect(
        tester.getSize(listColumn).width,
        moreOrLessEquals(
          tester.getSize(theReview).width -
              codeBesideWidthOf(TextScaler.noScaling),
        ),
      );
    },
  );

  testWidgets(
    'Given the review given a desktop window, its list beside its code, '
    'when the mouse comes to rest 2 px right of the line between the list and the code, '
    'then the pointer is the column cursor, and the line paints nothing.',
    (tester) async {
      await startWithReview(tester, ReviewPage.backend(), frame: FakeFrame());
      await openReviewExpanded(tester);

      await restMouse(tester, listLineOf(tester) + const Offset(2, 0));

      expect(mouseCursor, SystemMouseCursors.resizeColumn);
      expect(tester.renderObject(listLine), paintsNothing);
    },
  );
}
