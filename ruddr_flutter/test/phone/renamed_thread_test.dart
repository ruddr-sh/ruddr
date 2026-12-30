import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show ThreadLink;

import '../shell/review_notes_test.dart' show removedLine;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_reviews.dart' show openConversation;
import '../support/renamed_thread.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_github_threads_test.dart' show sheetGitHubThread;

// The phone opens GitHub's thread on a removed line of a renamed file on that
// line, as the desktop does (A730; test/shell/renamed_thread_test.dart).

void main() {
  readsSemantics();

  group(
    "Given PR #212's review open on the phone, the picker renamed in it from old_picker.dart, and tvaldez's thread on GitHub on its removed line 12, which GitHub names by picker.dart,",
    () {
      testWidgets('when the picker and its removed line are tapped, '
          'then the sheet comes up on the thread (A730).', (tester) async {
        await openReviewOnPhone(tester, renamedPull());
        await openOnPhone(tester, 'picker.dart');

        await tester.tap(phoneLine(removedLine.trimLeft()));
        await letPageSettle(tester);

        expect(sheetGitHubThread, findsOneWidget);
      });

      testWidgets(
        "when its list's Threads and the thread's row there, line 12 of picker.dart, are tapped, "
        'then the sheet comes up on the thread, over the code at its line (A730).',
        (tester) async {
          await openReviewOnPhone(tester, renamedPull());

          await tester.tap(threadsKey);
          await letPageSettle(tester);
          await tester.tap(inReviewList(findWords('Line 12  picker.dart')));
          await letPageSettle(tester);

          expect(
            (
              sheet: sheetGitHubThread.evaluate().length,
              line: phoneLine(removedLine.trimLeft()).evaluate().length,
            ),
            (sheet: 1, line: 1),
          );
        },
      );

      testWidgets(
        "when Conversation is tapped, and the thread's link in it, "
        'then the sheet comes up on the thread, over the code at its line (A730).',
        (tester) async {
          await openReviewOnPhone(tester, renamedPull());
          await openConversation(tester);

          await tester.tap(find.byType(ThreadLink));
          await letPageSettle(tester);

          expect(
            (
              sheet: sheetGitHubThread.evaluate().length,
              line: phoneLine(removedLine.trimLeft()).evaluate().length,
            ),
            (sheet: 1, line: 1),
          );
        },
      );
    },
  );
}
