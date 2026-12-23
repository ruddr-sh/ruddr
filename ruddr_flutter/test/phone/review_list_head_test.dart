import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart';

import '../support/big_review.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// The phone's review's list keeps its head in sight as the desktop's does
// (L520; review.md, *The list's head stays too*), and turned sideways, too
// short for it, its keys alone.

/// What stays over the list, and whether each shows.
Map<String, bool> headShown(WidgetTester tester) => {
  for (final (name, head) in [
    ('what is left', find.byType(ReviewProgress)),
    ('Tests', find.text('Tests')),
    ('the keys', find.text('Commits')),
    ('In the review', find.text('In the review')),
    ('its folder', find.byType(ReviewKeptFolder)),
  ])
    name: inReviewList(head).hitTestable().evaluate().isNotEmpty,
};

void main() {
  readsSemantics();

  group(
    'Given a review of 5,052 files open on the phone, its list on Files,',
    () {
      late FakeBackend backend;

      setUp(() => backend = BigReview.backend());

      testWidgets(
        'when the phone stands upright and its list scrolls to its middle, '
        'then its whole head shows, and the folder of its first file in sight.',
        (tester) async {
          await openBigReviewOnPhone(tester, backend);

          await scrollToMiddle(tester);

          expect(headShown(tester), {
            'what is left': true,
            'Tests': true,
            'the keys': true,
            'In the review': true,
            'its folder': true,
          });
          final first = firstFileUnder(tester, headFoot(tester));
          expect(keptPath(tester), first.substring(0, first.lastIndexOf('/')));
        },
      );

      testWidgets(
        'when the phone lies on its side and its list scrolls to its middle, '
        'then its keys alone show over its files.',
        (tester) async {
          await openBigReviewOnPhone(
            tester,
            backend,
            size: const Size(915, 412),
          );

          await scrollToMiddle(tester);

          expect(headShown(tester), {
            'what is left': false,
            'Tests': false,
            'the keys': true,
            'In the review': false,
            'its folder': false,
          });
        },
      );
    },
  );
}
