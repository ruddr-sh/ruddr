import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePhoneBar;

import '../shell/review_opens_on_github_test.dart'
    show numberInHead, openedOnGitHub;
import '../support/keys.dart' show findTip;
import '../support/links.dart';
import '../support/pull_requests.dart' show rowMenu, tapInRowMenu;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/pages.dart' show letPageSettle;

// A PR's review opens it on GitHub from the phone too (L753): from its bar's
// ⋮, and from the PR's number in Conversation's head.

/// ⋮ at the end of the review's bar.
Finder get moreInBar => find.descendant(
  of: inReview(find.byType(PagePhoneBar)),
  matching: findTip('More'),
);

void main() {
  testWidgets("Given PR #212's review on the phone, "
      "when ⋮ in its bar is tapped, and Open on GitHub in its menu, "
      'then its menu goes and the PR opens on GitHub, in the browser.', (
    tester,
  ) async {
    final links = OpenedLinks();
    await openReviewOnPhone(
      tester,
      PullReview.backend(),
      overrides: [links.override],
    );

    await tester.tap(moreInBar);
    await letPageSettle(tester);
    await tapInRowMenu(tester, 'Open on GitHub');

    expect(rowMenu, findsNothing);
    expect(links.opened, openedOnGitHub);
  });

  testWidgets("Given PR #212's review on the phone, on its Conversation, "
      "when its number in Conversation's head is tapped, "
      'then the PR opens on GitHub, in the browser.', (tester) async {
    final links = OpenedLinks();
    await openReviewOnPhone(
      tester,
      PullReview.backend(),
      overrides: [links.override],
    );
    await openConversation(tester);

    await tester.tap(numberInHead);
    await letPageSettle(tester);

    expect(links.opened, openedOnGitHub);
  });

  testWidgets("Given a branch's review, of no PR, "
      'when it opens on the phone, '
      'then its bar has no ⋮.', (tester) async {
    await openReviewOnPhone(tester, ReviewPage.backend());

    expect(
      (
        inReview(find.byType(PagePhoneBar)).evaluate().length,
        moreInBar.evaluate().length,
      ),
      (1, 0),
    );
  });
}
