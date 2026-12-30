import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show ReviewClose, ReviewSource;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageBar;
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart' show FakeFrame;
import '../support/key_stops.dart' show pressOn, tabTo;
import '../support/keys.dart' show findTip;
import '../support/links.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_checks.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';

// A PR's review opens it on GitHub (L753; the owner, 2026-12-29: "no way to
// open the PR on GitHub"): from GitHub's door in its bar, whatever it shows,
// and from the PR's number in Conversation's head.

/// GitHub's door in the review's bar.
Finder get doorInBar => find.descendant(
  of: inReview(find.byType(PageBar)),
  matching: findTip('Open on GitHub'),
);

/// PR #212's number in Conversation's head.
Finder get numberInHead => inReview(find.text('#212 on GitHub'));

/// PR #212 opened once on GitHub, in the browser.
final openedOnGitHub = [
  (Uri.parse(PullReview.url), LaunchMode.externalApplication),
];

/// Clicks the mouse's middle button on what [finder] finds, and waits out
/// what that moves.
Future<void> middleClick(WidgetTester tester, Finder finder) async {
  await tester.tap(
    finder,
    buttons: kMiddleMouseButton,
    kind: PointerDeviceKind.mouse,
  );
  await letPageSettle(tester);
}

void main() {
  group("Given PR #212's review given the window, on its Conversation,", () {
    late OpenedLinks links;

    setUp(() => links = OpenedLinks());

    Future<void> showConversation(WidgetTester tester) async {
      await startWithReview(
        tester,
        PullReview.backend(),
        overrides: [links.override],
      );
      await openReviewExpanded(tester);
      await openConversation(tester);
    }

    testWidgets("when GitHub's door in its bar is clicked, "
        'then the PR opens on GitHub, in the browser.', (tester) async {
      await showConversation(tester);

      await tester.tap(doorInBar);
      await letPageSettle(tester);

      expect(links.opened, openedOnGitHub);
    });

    testWidgets("when the mouse's middle button is clicked on GitHub's door, "
        'then the PR opens on GitHub, in the browser.', (tester) async {
      await showConversation(tester);

      await middleClick(tester, doorInBar);

      expect(links.opened, openedOnGitHub);
    });

    testWidgets("when Tab comes on GitHub's door and Enter is pressed, "
        'then the PR opens on GitHub, in the browser.', (tester) async {
      await showConversation(tester);

      await tabTo(tester, doorInBar);
      await pressOn(tester, LogicalKeyboardKey.enter);

      expect(links.opened, openedOnGitHub);
    });

    testWidgets("when its number in Conversation's head is clicked, "
        'then the PR opens on GitHub, in the browser.', (tester) async {
      await showConversation(tester);

      await tester.tap(numberInHead);
      await letPageSettle(tester);

      expect(links.opened, openedOnGitHub);
    });

    testWidgets("when the mouse's middle button is clicked on its number, "
        'then the PR opens on GitHub, in the browser.', (tester) async {
      await showConversation(tester);

      await middleClick(tester, numberInHead);

      expect(links.opened, openedOnGitHub);
    });

    testWidgets('when Tab comes on its number and Enter is pressed, '
        'then the PR opens on GitHub, in the browser.', (tester) async {
      await showConversation(tester);

      await tabTo(tester, numberInHead);
      await pressOn(tester, LogicalKeyboardKey.enter);

      expect(links.opened, openedOnGitHub);
    });
  });

  testWidgets("Given PR #212's review given the window, "
      'when a file is clicked in its list, '
      "then its bar still holds GitHub's door, before Note.", (tester) async {
    await startWithReview(tester, PullReview.backend());

    await openReviewOnFile(tester, 'picker.dart');

    expect(
      tester.getRect(doorInBar).right,
      lessThan(
        tester
            .getRect(
              find.descendant(
                of: inReview(find.byType(PageBar)),
                matching: find.text('Note'),
              ),
            )
            .left,
      ),
    );
  });

  testWidgets("Given PR #212's review given the window, "
      'when its Checks are opened, '
      "then its bar still holds GitHub's door.", (tester) async {
    await startWithReview(tester, PullChecks.backend(PullChecks.drawn));
    await openReviewExpanded(tester);

    await openChecks(tester);

    expect(doorInBar, findsOneWidget);
  });

  testWidgets("Given PR #212's review beside its chat, in the narrowest panel, "
      "when GitHub's door in its bar is clicked, "
      'then the PR opens on GitHub, in the browser.', (tester) async {
    final links = OpenedLinks();
    await startWithReview(
      tester,
      PullReview.backend(),
      frame: FakeFrame(
        sideWidths: const SideWidths(panel: SideWidths.panelLeast),
      ),
      overrides: [links.override],
    );
    await openReviewDocked(tester);

    await tester.tap(doorInBar);
    await letPageSettle(tester);

    expect(links.opened, openedOnGitHub);
  });

  testWidgets(
    "Given PR #212's review beside its chat, in the narrowest panel, a commit pushed since your review, "
    'when ⋯ in its bar is clicked, and Open on GitHub in its menu, '
    'then the PR opens on GitHub, in the browser.',
    (tester) async {
      final links = OpenedLinks();
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            source: ReviewSource.pr,
            url: PullReview.url,
            title: PullReview.title,
            github: PullReview.githubOf(),
            state: ReviewPage.stateOf(
              seenHead: ReviewPage.first,
              since: [ReviewPage.second],
            ),
          ),
        ),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
        overrides: [links.override],
      );
      await openReviewDocked(tester);

      await tester.tap(
        find.descendant(
          of: inReview(find.byType(PageBar)),
          matching: findTip('More'),
        ),
      );
      await letPageSettle(tester);
      await tester.tap(find.text('Open on GitHub'));
      await letPageSettle(tester);

      expect(links.opened, openedOnGitHub);
    },
  );

  testWidgets(
    "Given PR #212's review, closed as the PR merged, given the window, "
    "when GitHub's door in its bar is clicked, "
    'then the PR opens on GitHub, in the browser.',
    (tester) async {
      final links = OpenedLinks();
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: PullReview.closedReview(),
          view: ReviewPage.viewOf([
            ReviewPage.note,
            PullReview.closeAs(ReviewClose.merged),
          ]),
        ),
        overrides: [links.override],
      );
      await openReviewExpanded(tester);

      await tester.tap(doorInBar);
      await letPageSettle(tester);

      expect(links.opened, openedOnGitHub);
    },
  );

  testWidgets("Given a branch's review, of no PR, "
      'when it opens given the window, '
      'then its bar holds no door to GitHub.', (tester) async {
    await startWithReview(tester, ReviewPage.backend());

    await openReviewExpanded(tester);

    expect(
      (
        inReview(find.byType(PageBar)).evaluate().length,
        doorInBar.evaluate().length,
      ),
      (1, 0),
    );
  });
}
