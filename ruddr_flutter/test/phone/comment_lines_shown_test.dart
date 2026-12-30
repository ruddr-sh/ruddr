import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/github_lines.dart' show nearAChange;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show BoxSwitch;
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;

import '../shell/review_github_comment_test.dart' show switchedIn;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_note_card_test.dart' show inSheetNote;

// The phone's new note takes the lines GitHub does, as the desktop's
// (A723; test/shell/comment_lines_shown_test.dart).

void main() {
  readsSemantics();

  testWidgets(
    "Given PR #212's review open on the phone, picker.dart shown whole, whose changes GitHub shows on lines 10 to 14 and 41 to 45, "
    "when line 20 is long-pressed and Comment tapped on the new note's head, "
    'then the note stays a note, and Comment says GitHub takes comments only near a change (A723).',
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(github: PullReview.githubOf(threads: const [])),
      );
      await openOnPhone(tester, 'picker.dart');
      await tester.tap(wholeFileButton);
      await letPageSettle(tester);
      final line = phoneText(ReviewPage.pickerAtHead[19].trimLeft());
      await tester.ensureVisible(line);
      await letPageSettle(tester);

      await tester.longPress(line);
      await letPageSettle(tester);
      await tester.tap(inSheetNote(find.text(BoxSwitch.commentLabel)));
      await letPageSettle(tester);

      expect(
        (
          box: switchedIn(tester, reviewSheet),
          tip: inSheetNote(
            find.descendant(
              of: find.byType(BoxSwitch),
              matching: find.byWidgetPredicate(
                (widget) => widget is Tip && widget.tip == nearAChange,
              ),
            ),
          ).evaluate().length,
        ),
        (box: ReviewBox.note, tip: 1),
      );
    },
  );
}
