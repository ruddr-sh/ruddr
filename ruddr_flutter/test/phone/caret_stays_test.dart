import 'package:flutter_test/flutter_test.dart';

import '../support/drafts_in_place.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_find_test.dart' show goBack;
import 'review_github_comment_test.dart' show openSheetOn;
import 'review_github_threads_test.dart' show sheetGitHubThread;

// An ask to put you in a box is answered once on the phone too (A716): its
// sheet, opened again, leaves the keyboard down. The desktop's:
// test/shell/caret_stays_test.dart.

const _lines = 'Lines 42–43  picker.dart';

void main() {
  readsSemantics();

  testWidgets(
    "Given PR #212's review on the phone, tvaldez's thread in its sheet, Edit tapped on the reply its agent drafted there, the keyboard up, "
    'when Back closes the sheet and the thread is opened again, '
    "then the draft's box is open still, and the keyboard down.",
    (tester) async {
      await openReviewOnPhone(tester, replyDraftedReading('It returns early.'));
      await openSheetOn(tester, _lines);
      await tester.tap(
        find.descendant(
          of: sheetGitHubThread,
          matching: find.bySemanticsLabel('Edit'),
        ),
      );
      await letPageSettle(tester);
      final before = tester.testTextInput.isVisible;

      await goBack(tester);
      await tester.tap(inReviewList(findWords(_lines)));
      await letPageSettle(tester);

      expect(
        (
          keyboardBefore: before,
          holds: draftHolds(tester, sheetGitHubThread),
          keyboard: tester.testTextInput.isVisible,
        ),
        (keyboardBefore: true, holds: 'It returns early.', keyboard: false),
      );
    },
  );
}
