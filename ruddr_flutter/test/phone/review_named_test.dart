import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePhoneBar;

import '../support/app.dart' show showChat;
import '../support/card_comes.dart' show openDesignPagesOnPhone;
import '../support/motion.dart' show settle;
import '../support/pages.dart';
import '../support/review_named.dart';

// A review says which it is on the phone, as on the desktop
// (test/shell/review_named_test.dart; L752): its card, its repository and
// number whole however narrow it is, and its own bar.

/// The texts of the open review's bar.
Finder _onBar(String words) =>
    find.descendant(of: find.byType(PagePhoneBar), matching: find.text(words));

void main() {
  group(
    'Given Design pages holding the reviews of harbor#481 and harbor_docs#73, both of the branch docs/safari-wasm and titled "docs: `wasm` in Safari", on the phone,',
    () {
      late FakeBackend backend;

      setUp(() => backend = TwinReviews.both());

      testWidgets(
        'when Design pages opens, '
        'then each card begins with its repository and number, over its title.',
        (tester) async {
          await openDesignPagesOnPhone(tester, backend);

          expect(reviewCardsRead(tester), [
            ('harbor#481 · 74271bd · 1 commit', 'docs: wasm in Safari'),
            ('harbor_docs#73 · d97c006 · 1 commit', 'docs: wasm in Safari'),
          ]);
        },
      );

      testWidgets("when harbor_docs#73's Open review is tapped, "
          'then its bar says harbor_docs#73 before its project.', (
        tester,
      ) async {
        await openDesignPagesOnPhone(tester, backend);

        await tester.tap(openReviewOf('harbor_docs#73'));
        await letPageOpen(tester);

        expect(_onBar('harbor_docs#73 · kestrel'), findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given a review of kestrel#73, in the project kestrel, on the phone, "
    'when it opens, '
    'then its bar says kestrel#73 alone, its project named once.',
    (tester) async {
      await openDesignPagesOnPhone(
        tester,
        TwinReviews.backend({
          TwinReviews.rowOf(
            TwinReviews.docs,
            topic: 'pr-kestrel-73',
            repository: 'kestrel',
            pull: 73,
          ): TwinReviews.docsReview,
        }),
      );

      await tester.tap(find.text('Open review'));
      await letPageOpen(tester);

      expect(_onBar('kestrel#73'), findsOneWidget);
    },
  );

  testWidgets(
    'Given a review of background_location_for_every_harbor#1073 on a phone 300 px wide, '
    'when its chat opens, '
    "then its card's head holds the repository's name and the number whole.",
    (tester) async {
      const name = 'background_location_for_every_harbor';
      await startPhoneWithPage(
        tester,
        TwinReviews.backend({
          TwinReviews.rowOf(
            TwinReviews.docs,
            topic: 'pr-background-location-for-every-harbor-1073',
            repository: name,
            pull: 1073,
          ): TwinReviews.docsReview,
        }),
        FakePageWeb(),
        size: const Size(300, 915),
      );

      await showChat(tester, TwinReviews.chat.id);
      await settle(tester);

      expect(nameWhole(tester, '$name#1073'), isTrue);
    },
  );
}
