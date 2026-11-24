import 'package:flutter_test/flutter_test.dart';

import '../support/review_details.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';

// The review's changed words on the phone (A136), as on the desktop: a
// changed line's changed words on a stronger ground.

void main() {
  testWidgets(
    "Given Design pages open on the phone, the picker's review in its chat, none of its changes marked, "
    "when its card's Open review and the picker's row are tapped, "
    "then the line the first change adds after the one it removes shows ', picked: picked' changed.",
    (tester) async {
      await openReviewOnPhone(tester, ReviewPage.backend());

      await openOnPhone(tester, 'picker.dart');

      expect(
        phoneWordsMarkedOn(
          tester,
          'return ModelList(models, picked: picked);',
        ).join('|'),
        ', picked: picked',
      );
    },
  );
}
