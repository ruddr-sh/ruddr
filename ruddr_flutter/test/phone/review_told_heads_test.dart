import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewFileRow;

import '../shell/review_told_heads_test.dart'
    show committed, rowsShown, writtenBy;
import '../support/app.dart' show deliver;
import '../support/big_review.dart';
import '../support/builds.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/semantics.dart';

// A new head on the phone's review, told by what moved (A475; S665): its list
// is the desktop's, so what you were reading stays where it was there too.

void main() {
  readsSemantics();

  group(
    'Given a review of 5,052 files open on the phone, its list at desk 25,',
    () {
      final cases = '${BigReview.deskOf(25)}/calls';
      final case9 = '$cases/${BigReview.caseOf(9)}';

      testWidgets("when a commit of desk 25's case 9 lands, "
          "then its row alone builds among the files'.", (tester) async {
        final review = BigReview.reviewOf();
        final backend = ReviewPage.backend(review: review);
        await openBigReviewOnPhone(tester, backend);
        await putRowAt(tester, case9, 400);

        final built = await builtOf<ReviewFileRow>(() async {
          backend.tellReview(
            committed(review, [
              for (final file in review.files)
                file.path == case9 ? writtenBy(case9, 'case 9 again') : file,
            ]),
          );
          await deliver(tester);
          await letPageSettle(tester);
        });

        expect({for (final row in built) row.path}, {case9});
      });

      testWidgets('when a commit adds a file to desk 1, '
          'then every row in sight stands where it stood.', (tester) async {
        final review = BigReview.reviewOf();
        final backend = ReviewPage.backend(review: review);
        await openBigReviewOnPhone(tester, backend);
        await putRowAt(tester, case9, 400);
        final stood = rowsShown(tester);

        backend.tellReview(
          committed(review, [
            writtenBy('${BigReview.deskOf(1)}/answers/again.json', 'again'),
            ...review.files,
          ]),
        );
        await deliver(tester);
        await letPageSettle(tester);

        expect(stood, isNotEmpty);
        expect(rowsShown(tester), stood);
      });

      testWidgets('when a commit adds 40 files to desk 1, '
          'then every row in sight stands where it stood.', (tester) async {
        final review = BigReview.reviewOf();
        final backend = ReviewPage.backend(review: review);
        await openBigReviewOnPhone(tester, backend);
        await putRowAt(tester, case9, 400);
        final stood = rowsShown(tester);

        backend.tellReview(
          committed(review, [
            for (var n = 10; n < 50; n++)
              writtenBy('${BigReview.deskOf(1)}/answers/again_$n.json', '$n'),
            ...review.files,
          ]),
        );
        await deliver(tester);
        await letPageSettle(tester);

        expect(stood, isNotEmpty);
        expect(rowsShown(tester), stood);
      });

      testWidgets("when a commit removes desk 1's first 40 files, "
          'then every row in sight stands where it stood.', (tester) async {
        final review = BigReview.reviewOf();
        final backend = ReviewPage.backend(review: review);
        await openBigReviewOnPhone(tester, backend);
        await putRowAt(tester, case9, 400);
        final stood = rowsShown(tester);

        backend.tellReview(committed(review, [...review.files.skip(40)]));
        await deliver(tester);
        await letPageSettle(tester);

        expect(stood, isNotEmpty);
        expect(rowsShown(tester), stood);
      });
    },
  );
}
