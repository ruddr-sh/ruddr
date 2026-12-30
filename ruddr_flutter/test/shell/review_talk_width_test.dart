import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show ReviewTalkItem, conversationWidth;

import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/reviews.dart';

// On the desktop, a PR's Conversation keeps its column at the start of its
// place, whatever the phone's does (L724).

/// The first thing said in Conversation.
Finder get _said => inConversation(find.byType(ReviewTalkItem)).first;

/// The room on each side of what is said, in Conversation.
({double start, double end}) _roomBeside(WidgetTester tester) {
  final (said, place) = (tester.getRect(_said), tester.getRect(conversation));
  return (start: said.left - place.left, end: place.right - said.right);
}

void main() {
  group("Given PR #212's review on the desktop,", () {
    late FakeBackend backend;

    setUp(() => backend = PullReview.backend());

    testWidgets('when it is given a window 1600 wide, '
        'then what is said keeps its column, at the start of its place.', (
      tester,
    ) async {
      await startWithReview(tester, backend, size: const Size(1600, 900));

      await openReviewExpanded(tester);

      final room = _roomBeside(tester);
      expect(tester.getSize(_said).width, conversationWidth);
      expect(room.start, lessThan(room.end));
    });

    testWidgets(
      'when it is given a window 1280 wide, '
      'then what is said is no wider than its column, at the start of its place.',
      (tester) async {
        await startWithReview(tester, backend, size: const Size(1280, 800));

        await openReviewExpanded(tester);

        final room = _roomBeside(tester);
        expect(
          tester.getSize(_said).width,
          lessThanOrEqualTo(conversationWidth),
        );
        expect(room.start, lessThanOrEqualTo(room.end));
      },
    );
  });
}
