import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../support/calls.dart' show containerOf;
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/focus.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart' show PullReview;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/work_fixtures.dart';
import 'project_code_test.dart' show openCode, workRow;
import 'review_beside_test.dart' show testRow;
import 'review_outdated_test.dart' show card;
import 'review_waiting_file_test.dart'
    show cardsOpen, notesIn, replyOf, viewWith;
import 'review_waits_test.dart' show startOnChats;
import '../support/keys.dart' show findTip;

// A review that waits on you opens at the reply that waits (A230; the
// owner, 2026-12-05: "I need to hunt the reply to view it"): from Not
// blocking's entry in its chat's card, from Work's Waiting on you, or from
// its card in the chat, it opens at the first thread with an answer you
// haven't read, in the review's order, its file shown at its lines and its
// card open, as its file's row under Waiting on you opens it (A215).
// Reading it is what clears the entry. One its agent asked you to check,
// with no note waiting, opens as it did.

/// Design pages' review of its branch, waiting on you since 15:41 for
/// [waits], its thread [thread], the replies in the threads of [unread]
/// unread, the picker under Waiting on you.
FakeBackend waitingReview({
  required WorkWaits waits,
  required List<PageEntry> thread,
  required Set<String> unread,
}) => ReviewPage.backend(
  row: ReviewPage.row.copyWith(
    waitsOnYou: () => waits,
    waitsOnYouSince: () => DateTime(2026, 11, 19, 15, 41),
  ),
  view: viewWith(thread, unread),
  review: ReviewPage.reviewOf(
    state: ReviewPage.stateOf(pickerGroup: ReviewGroup.waitingOnYou),
  ),
);

/// Your note n1 on the picker test's line 2, written at 13:40, before the
/// note on the picker's line 20.
final testNote = PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 6, 13, 40),
  id: 'n1',
  note: 'n1',
  words: 'Name the model in the test?',
  path: '${ReviewPage.pickerTest}:2',
  text: "  test('Given a model picked, …', () {});",
  address: ReviewPage.second,
);

/// The first of n1's lines, the picker's line 42.
const n1Line = '    if (model == state) return;';

/// The notes whose cards stand open, whether n1's first line stands in the
/// code's view, and whether the open card does, as `n1 · line in view ·
/// card in view`.
String openAt(WidgetTester tester) {
  final code = tester.getRect(reviewCode);
  final cards = card.evaluate().length == 1;
  return [
    cardsOpen(tester),
    if (code.contains(tester.getCenter(codeLine(n1Line)))) 'line in view',
    if (cards && code.overlaps(tester.getRect(card))) 'card in view',
  ].join(' · ');
}

/// Rests the mouse on Design pages' row, clicks the review's entry in its
/// card, which says [why] it waits, and waits out what that opens.
Future<void> openFromItsEntry(WidgetTester tester, String why) async {
  await restOnRow(tester, 'Design pages');
  await tester.tap(inRowsCard(find.text(why)));
  await letPageSettle(tester);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given Design pages' review, waiting on you since 15:41 for its agent's answer to your note n1 on the picker's lines 42 to 43, which you haven't read,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = waitingReview(
          waits: WorkWaits.answer,
          thread: [
            ReviewPage.note,
            replyOf('n1', 'n2', 'Yes: it returns first now.'),
          ],
          unread: {'n1'},
        ),
      );

      testWidgets(
        "when the mouse rests on Design pages' row and the review's entry in its card is clicked, "
        "then the review opens at n1's lines, its card open in the code's view.",
        (tester) async {
          await startOnChats(tester, backend);

          await openFromItsEntry(tester, 'Answered your note');

          expect(openAt(tester), 'n1 · line in view · card in view');
        },
      );

      testWidgets(
        "when the mouse rests on Design pages' row and the review's entry in its card is clicked, "
        "then the app tells the server you read n1's answer, and nothing else.",
        (tester) async {
          await startOnChats(tester, backend);

          await openFromItsEntry(tester, 'Answered your note');

          expect(backend.pageReads, [(ReviewPage.id, 'n1')]);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' review, waiting on you for its agent's answers to your note n1 on the picker test's line 2 and, written after it, n3 on the picker's line 20, neither read, "
    "when the mouse rests on Design pages' row and the review's entry in its card is clicked, "
    "then n3's card opens, the picker coming first in the review, and n1's answer stays unread.",
    (tester) async {
      final backend = waitingReview(
        waits: WorkWaits.answer,
        thread: [
          testNote,
          replyOf('n1', 'n2', 'Yes: it names it now.'),
          ReviewPage.foldedNote,
          replyOf('n3', 'n4', 'Yes: the list reads it.'),
        ],
        unread: {'n1', 'n3'},
      );
      await startOnChats(tester, backend);

      await openFromItsEntry(tester, 'Answered your note');

      expect(
        (
          open: cardsOpen(tester),
          n1Read: backend.pageReads.contains((ReviewPage.id, 'n1')),
        ),
        (open: 'n3', n1Read: false),
      );
    },
  );

  testWidgets(
    "Given Design pages' review, waiting on you since 15:41 as its agent asked you to check it, with no note, "
    "when the mouse rests on Design pages' row and the review's entry in its card is clicked, "
    'then the review opens beside the chat as it did, no card open.',
    (tester) async {
      final backend = waitingReview(
        waits: WorkWaits.ask,
        thread: const [],
        unread: const {},
      );
      await startOnChats(tester, backend);

      await openFromItsEntry(tester, 'Asks you to check its work');

      final panel = containerOf(tester).read(sidePanelProvider);
      expect(
        (review: panel.code.review, open: cardsOpen(tester)),
        (review: ReviewPage.id, open: ''),
      );
    },
  );

  testWidgets(
    "Given Design pages' review card in its chat, the review waiting on you since 15:41 for its agent's answer to your note n1 on the picker's lines 42 to 43, which you haven't read, "
    "when the card's Open review is clicked, "
    "then the review opens at n1's lines, its card open in the code's view.",
    (tester) async {
      final backend = waitingReview(
        waits: WorkWaits.answer,
        thread: [
          ReviewPage.note,
          replyOf('n1', 'n2', 'Yes: it returns first now.'),
        ],
        unread: {'n1'},
      );
      await startWithReview(tester, backend);

      await tester.tap(find.text('Open review'));
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(openAt(tester), 'n1 · line in view · card in view');
    },
  );

  testWidgets(
    "Given PR #212's review card in Design pages' chat, the review waiting on you since 15:41 for its agent's answer to your note n1 on the picker's lines 42 to 43, which you haven't read, "
    "when the card's Open review is clicked, "
    "then the review opens at n1's lines, its card open in the code's view, not on its Conversation.",
    (tester) async {
      final backend = ReviewPage.backend(
        row: ReviewPage.row.copyWith(
          waitsOnYou: () => WorkWaits.answer,
          waitsOnYouSince: () => DateTime(2026, 11, 19, 15, 41),
        ),
        view: viewWith(
          [ReviewPage.note, replyOf('n1', 'n2', 'Yes: it returns first now.')],
          {'n1'},
        ),
        review: PullReview.reviewOf(),
      );
      await startWithReview(tester, backend);

      await tester.tap(find.text('Open review'));
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(openAt(tester), 'n1 · line in view · card in view');
    },
  );

  testWidgets(
    "Given kestrel's Code, Design pages' work under Waiting on you, its review waiting for its agent's answer to your note n1 on the picker's lines 42 to 43, which you haven't read, "
    "when Design pages' row is clicked in Code, "
    "then the review opens at n1's lines, its card open in the code's view.",
    (tester) async {
      final backend = CodeWork.backend(
        work: [
          WorkRow(
            key: CodeWork.teamWork.key,
            kind: WorkKind.team,
            chat: CodeWork.designPages.id,
            page: ReviewPage.id,
            faces: CodeWork.teamWork.faces,
            folders: CodeWork.teamWork.folders,
            units: CodeWork.teamWork.units,
            at: CodeWork.teamWork.at,
            group: ReviewGroup.waitingOnYou,
            waits: WorkWaits.answer,
          ),
        ],
      );
      backend.tellPage(
        ReviewPage.id,
        viewWith(
          [ReviewPage.note, replyOf('n1', 'n2', 'Yes: it returns first now.')],
          {'n1'},
        ),
      );
      await startOnKestrel(tester, backend);
      await openCode(tester);

      await tester.tap(workRow('Design pages'));
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(openAt(tester), 'n1 · line in view · card in view');
    },
  );

  testWidgets(
    "Given Design pages' review, your notes n1 on the picker's lines 42 to 43 and n3 on its line 20, last shown at the picker test, its panel then closed, and its agent's answers to both then come, neither read, which put it waiting on you, "
    "when the review's card's Open review is clicked, "
    "then n3's card opens, coming first in the picker.",
    (tester) async {
      final thread = [
        ReviewPage.note,
        replyOf('n1', 'n2', 'Yes: it returns first now.'),
        ReviewPage.foldedNote,
        replyOf('n3', 'n4', 'Yes: the list reads it.'),
      ];
      final backend = waitingReview(
        waits: WorkWaits.answer,
        thread: notesIn(thread),
        unread: const {},
      );
      setReducedMotion(tester);
      await startWithReview(tester, backend);
      await chooseInChatMenu(tester, 'Review its work');
      await letPageSettle(tester);
      await showReviewList(tester);
      await tester.tap(testRow);
      await letPageSettle(tester);
      await tester.tap(findTip('Close the panel'));
      await letPageSettle(tester);
      backend.tellPage(ReviewPage.id, viewWith(thread, {'n1', 'n3'}));
      await letPageSettle(tester);

      await tester.tap(find.text('Open review'));
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(cardsOpen(tester), 'n3');
    },
  );

  testWidgets(
    "Given Design pages' review, your notes n1 on the picker's lines 42 to 43 and n3 on its line 20, last shown at the picker test, its agent's answers to both come while it shows, neither read, which put it waiting on you, its panel then closed, nothing changing since, "
    "when the review's card's Open review is clicked, "
    "then n3's card opens, coming first in the picker (S527).",
    (tester) async {
      final thread = [
        ReviewPage.note,
        replyOf('n1', 'n2', 'Yes: it returns first now.'),
        ReviewPage.foldedNote,
        replyOf('n3', 'n4', 'Yes: the list reads it.'),
      ];
      final backend = waitingReview(
        waits: WorkWaits.answer,
        thread: notesIn(thread),
        unread: const {},
      );
      setReducedMotion(tester);
      await startWithReview(tester, backend);
      await chooseInChatMenu(tester, 'Review its work');
      await letPageSettle(tester);
      await showReviewList(tester);
      await tester.tap(testRow);
      await letPageSettle(tester);
      backend.tellPage(ReviewPage.id, viewWith(thread, {'n1', 'n3'}));
      await letPageSettle(tester);
      await tester.tap(findTip('Close the panel'));
      await letPageSettle(tester);

      await tester.tap(find.text('Open review'));
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(cardsOpen(tester), 'n3');
    },
  );

  testWidgets(
    "Given Design pages' review on the phone, waiting on you for its agent's answers to your notes n1 on the picker's lines 42 to 43 and n3 on its line 20, neither read, "
    "when the review's card's Open review is tapped in its chat, "
    "then n3's answer shows in the review's sheet, coming first in the picker, and n1's stays unread.",
    (tester) async {
      final backend = waitingReview(
        waits: WorkWaits.answer,
        thread: [
          ReviewPage.note,
          replyOf('n1', 'n2', 'Yes: it returns first now.'),
          ReviewPage.foldedNote,
          replyOf('n3', 'n4', 'Yes: the list reads it.'),
        ],
        unread: {'n1', 'n3'},
      );

      await openReviewOnPhone(tester, backend);
      await letPageSettle(tester);

      expect(
        (
          n3: inReviewSheet(
            find.text('Yes: the list reads it.'),
          ).evaluate().length,
          reads: backend.pageReads.join(' '),
        ),
        (n3: 1, reads: '(${ReviewPage.id}, n3)'),
      );
    },
  );
}
