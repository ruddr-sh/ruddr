import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show DecisionQuestion;
import 'package:ruddr_flutter/src/shell/issue_phone.dart' show IssueFoot;
import 'package:ruddr_flutter/src/shell/review_checks.dart' show CheckLine;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show ReviewTalkItem, TalkCard, YourReviewCard;

import '../support/across.dart';
import '../support/decision_fixtures.dart';
import '../support/issue_threads.dart' show backendOn;
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart';
import '../support/phone_decision.dart' show openPhoneDecision;
import '../support/phone_issues.dart';
import '../support/pull_checks.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'decision_history_test.dart' show historyScreen;
import 'menus_test.dart' show chooseInSheet, openDecisionMenu;
import 'tablet_test.dart' show startOnTablet, tablet;

// A PR's Conversation, an issue and a decision's history stand across the
// phone's frame as a chat's messages do: from side to side on a phone, upright
// or turned, and in one column in the middle of a tablet (A655's rule; L724).
// A PR's checks are rows of its review's list, which goes from side to side on
// each, as every list does (A655's rule; review-list/p1 A).

/// PR #212, its summary drafted, which waits at its Conversation's foot.
FakeBackend _drafted() => PullReview.backend(
  thread: [ReviewPage.note, PullReview.summaryAsked, PullReview.summaryDrafted],
);

/// Opens the review's Conversation on a screen [size] large, and takes it to
/// your review, at its foot.
Future<void> showTalkFoot(
  WidgetTester tester,
  FakeBackend backend,
  Size size,
) async {
  await openReviewOnPhone(tester, backend, size: size);
  await openConversation(tester);
  await tester.scrollUntilVisible(
    find.byType(YourReviewCard),
    100,
    scrollable: inConversation(find.byType(Scrollable)).first,
  );
  await letPageSettle(tester);
}

/// The last thing said in Conversation, over your review.
Finder get _lastSaid => inConversation(find.byType(ReviewTalkItem)).last;

/// Your review, at its foot.
Finder get _yours => find.byType(YourReviewCard);

void main() {
  readsSemantics();

  group("Given PR #212's review, your summary drafted,", () {
    late FakeBackend backend;

    setUp(() => backend = _drafted());

    testWidgets(
      'when its Conversation is read to its foot on a phone 412 wide, '
      'then what is said goes from side to side, your review in line with it (L724).',
      (tester) async {
        await showTalkFoot(tester, backend, const Size(412, 915));

        expect(
          (
            said: acrossOf(tester, _lastSaid),
            yours: inLine(tester, _yours, _lastSaid),
          ),
          (said: 'from side to side', yours: true),
        );
      },
    );

    testWidgets(
      'when its Conversation is read to its foot on a phone turned sideways, 915 wide, '
      'then what is said goes from side to side, your review in line with it (L724).',
      (tester) async {
        await showTalkFoot(tester, backend, phoneSideways);

        expect(
          (
            said: acrossOf(tester, _lastSaid),
            yours: inLine(tester, _yours, _lastSaid),
          ),
          (said: 'from side to side', yours: true),
        );
      },
    );

    testWidgets(
      'when its Conversation is read to its foot on a tablet held upright, 800 wide, '
      'then what is said goes from side to side, your review in line with it (L724).',
      (tester) async {
        await showTalkFoot(tester, backend, const Size(800, 1280));

        expect(
          (
            said: acrossOf(tester, _lastSaid),
            yours: inLine(tester, _yours, _lastSaid),
          ),
          (said: 'from side to side', yours: true),
        );
      },
    );

    testWidgets(
      'when its Conversation is read to its foot on a tablet on its side, 1280 wide, '
      'then what is said stands in the middle, your review in line with it (L724).',
      (tester) async {
        await showTalkFoot(tester, backend, tablet);

        expect(
          (
            said: acrossOf(tester, _lastSaid),
            yours: inLine(tester, _yours, _lastSaid),
          ),
          (said: 'in the middle', yours: true),
        );
      },
    );
  });

  group("Given PR #212's review, a check of its 14 failed,", () {
    late FakeBackend backend;

    setUp(() => backend = PullChecks.backend(PullChecks.drawn));

    testWidgets('when its Checks open on a phone turned sideways, '
        'then their lines go from side to side (review-list/p1 A).', (
      tester,
    ) async {
      await openReviewOnPhone(tester, backend, size: phoneSideways);

      await openChecks(tester);

      expect(
        acrossOf(tester, find.byType(CheckLine).first),
        'from side to side',
      );
    });

    testWidgets('when its Checks open on a tablet, '
        'then their lines go from side to side (review-list/p1 A).', (
      tester,
    ) async {
      await openReviewOnPhone(tester, backend, size: tablet);

      await openChecks(tester);

      expect(
        acrossOf(tester, find.byType(CheckLine).first),
        'from side to side',
      );
    });
  });

  testWidgets("Given harbor's #6150, "
      'when it is opened on a tablet, '
      'then its post and the box at its foot stand in the middle (L724).', (
    tester,
  ) async {
    await openLocalDatabaseOnPhone(tester, backendOn(), size: tablet);

    expect(
      (
        post: acrossOf(tester, find.byType(TalkCard).first),
        foot: acrossOf(
          tester,
          find
              .descendant(
                of: find.byType(IssueFoot),
                matching: find.byType(Row),
              )
              .first,
        ),
      ),
      (post: 'in the middle', foot: 'in the middle'),
    );
  });

  testWidgets("Given a decision open on a tablet, "
      'when History is chosen in its ⋮, '
      'then what it asks stands in the middle over its history (L724).', (
    tester,
  ) async {
    await startOnTablet(tester, DecisionsPage.backend());
    await openPhoneDecision(tester, DecisionsPage.p8.id);
    await openDecisionMenu(tester);

    await chooseInSheet(tester, 'History');

    expect(
      acrossOf(
        tester,
        find.descendant(
          of: historyScreen,
          matching: find.byType(DecisionQuestion),
        ),
      ),
      'in the middle',
    );
  });
}
