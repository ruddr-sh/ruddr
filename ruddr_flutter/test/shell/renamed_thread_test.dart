import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show GitHubThreadCard, NoteCard;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show ThreadLink;

import '../support/pages.dart' show letPageSettle;
import '../support/pull_reviews.dart';
import '../support/renamed_thread.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_github_threads_test.dart' show gitHubCard, talkCard;
import 'review_notes_test.dart' show addedLine12, removedLine, standsBetween;
import 'review_outdated_test.dart' show clickRowInThreads;

// GitHub's thread on a removed line of a renamed file stands on that line,
// though GitHub calls its file by its new name on both sides (A730;
// review.md, *A GitHub thread*). The phone's is in
// test/phone/renamed_thread_test.dart.

void main() {
  readsSemantics();

  group(
    "Given PR #212's review given the window, the picker renamed in it from old_picker.dart, and tvaldez's thread on GitHub on its removed line 12, which GitHub names by picker.dart,",
    () {
      late FakeBackend backend;

      setUp(() => backend = renamedPull());

      testWidgets(
        'when the picker is opened from its list, '
        'then the thread stands under the removed line, over the one put in its place (A730).',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewOnFile(tester, 'picker.dart');

          expect(
            standsBetween(
              tester,
              gitHubCard,
              above: removedLine,
              below: addedLine12,
            ),
            isTrue,
          );
        },
      );

      testWidgets(
        'when Threads is clicked in its list, and its row there, line 12 of picker.dart, '
        'then the code opens on it, under the removed line (A730).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await clickRowInThreads(tester, 'Line 12  picker.dart');

          expect(
            standsBetween(
              tester,
              gitHubCard,
              above: removedLine,
              below: addedLine12,
            ),
            isTrue,
          );
        },
      );

      testWidgets(
        "when its link in Conversation is clicked, under tvaldez's review, "
        'then the code opens on it, under the removed line (A730).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openConversation(tester);

          await tester.tap(find.byType(ThreadLink));
          await letPageSettle(tester);

          expect(
            standsBetween(
              tester,
              gitHubCard,
              above: removedLine,
              below: addedLine12,
            ),
            isTrue,
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, the picker renamed in it from old_picker.dart, and your comment posted on its removed line 12, which GitHub has read back by picker.dart, "
    'when the picker is opened from its list, '
    "then the comment stands in one card of GitHub's, your note to its agent under it (A730).",
    (tester) async {
      final at = DateTime(2026, 11, 23, 11);
      final backend = renamedPull(
        thread: [
          PageEntry(
            kind: PageEntryKind.note,
            at: at,
            id: 'n1',
            note: 'n1',
            words: 'Is it still used?',
            path: '${ReviewPage.oldPicker}:12',
            address: ReviewPage.base,
          ),
          PageEntry(
            kind: PageEntryKind.draft,
            at: at,
            id: 'n2',
            note: 'n1',
            words: 'Why not keep this one?',
            byYou: true,
          ),
          PageEntry(
            kind: PageEntryKind.posted,
            at: at,
            note: 'n1',
            sent: 'n2',
            github: 501,
            url: 'https://github.com/acme/rocket-sled/pull/212#discussion_r501',
          ),
        ],
      );
      await startWithReview(tester, backend);

      await openReviewOnFile(tester, 'picker.dart');

      expect(
        (
          talks: [
            for (final card in tester.widgetList<NoteCard>(talkCard))
              card.thread.note?.id,
          ].join(),
          github: [
            for (final card in tester.widgetList<GitHubThreadCard>(gitHubCard))
              card.thread.note?.id,
          ].join(),
        ),
        (talks: 'n1', github: 'n1'),
      );
    },
  );
}
