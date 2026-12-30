import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/review_notes.dart' show reviewItselfPath;
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart'
    show pageEntryOf, reviewPageViewOf;
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId, Member;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewGroup;
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show CardOn;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show CardFoot, NoteCard, NoteFold, PendingReply;
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/unread_dot.dart';

import '../support/decision_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'review_beside_test.dart' show testRow;
import 'review_github_threads_test.dart' show inGitHubCard;
import 'review_notes_test.dart' show line42, line43, line44, standsBetween;
import 'review_waiting_file_test.dart' show cardsOpen, pickerRows;
import '../support/keys.dart' show findTip;
import '../support/semantics.dart';

// Its agent's own note on a review (S333; `ruddr note open`; A231), as the
// server sends it: the same thread as yours, standing open under the lines
// it's on as every thread not resolved does (review-threads/p1 A), with
// the face of the chat whose agent wrote it, its dot until you see it,
// which you answer and resolve from its card, but never edit, delete or
// send, as it is never yours.

/// Design pages' agent's own note n2 on the picker's lines 42 to 43, at the
/// review's head, as the server sends it.
wire.PageEntry onLines42To43() => wire.PageEntry(
  id: 'n2',
  kind: wire.PageEntryKind.agentNote,
  at: DateTime.utc(2026, 11, 6, 14, 2),
  path: '${ReviewPage.picker}:42-43',
  element: '$line42\n$line43',
  address: ReviewPage.second,
  text: 'A second pick of the same model keeps it again.',
  byChatId: ReviewPage.chat.id.value,
);

/// The thread inline, folded, and open, in the review's code.
Finder get folded => inReviewCode(find.byType(NoteFold));
Finder get card => inReviewCode(find.byType(NoteCard));

/// The faces [finder] draws, by their seeds, in order.
List<String> facesIn(WidgetTester tester, Finder finder) => [
  for (final avatar in tester.widgetList<Avatar>(
    find.descendant(of: finder, matching: find.byType(Avatar)),
  ))
    avatar.seed,
];

/// How many of what [matching] finds [finder] holds.
int countIn(Finder finder, Finder matching) =>
    find.descendant(of: finder, matching: matching).evaluate().length;

/// Clicks the head of the thread's card, which puts you in it, and waits
/// out what it moves.
Future<void> clickCard(WidgetTester tester) async {
  await tester.tap(find.descendant(of: card, matching: find.byType(CardOn)));
  await letPageSettle(tester);
}

/// Writes [words] in the open card's box, clicks Add note in the foot that
/// opens under them, and waits out what that moves.
Future<void> answerInCard(WidgetTester tester, String words) async {
  await tester.enterText(
    find.descendant(of: card, matching: find.byType(EditableText)),
    words,
  );
  await letFootOpen(tester);
  await tester.tap(
    find.descendant(of: card, matching: find.text(CardFoot.addNoteLabel)),
  );
  await letPageSettle(tester);
}

/// Where the words [words] stand down the open card.
double topInCard(WidgetTester tester, String words) => tester
    .getTopLeft(
      find.descendant(of: card, matching: find.text(words, findRichText: true)),
    )
    .dy;

/// Design pages coordinating its member "reviewer", among the page's chats:
/// its agent is named coordinator everywhere (L454).
final coordinatingChats = [
  for (final chat in DecisionsPage.chats)
    chat.id == ReviewPage.chat.id
        ? chat.copyWith(
            members: const [Member(chat: ChatId(901), name: 'reviewer')],
          )
        : chat,
];

void main() {
  readsSemantics();

  group('Given the review given the window, with no note on it yet,', () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets(
      "when Design pages' agent opens its own note on lines 42 to 43, "
      "then it stands open between line 43 and line 44, with Design pages' face, and a dot as one you haven't read.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        backend.openAgentNote(ReviewPage.id, pageEntryOf(onLines42To43())!);
        await letPageSettle(tester);

        expect(
          (
            between: standsBetween(tester, card, above: line43, below: line44),
            faces: facesIn(tester, card).join(', '),
            dots: countIn(card, find.byType(UnreadDot)),
          ),
          (between: true, faces: ReviewPage.chat.avatarSeed, dots: 1),
        );
      },
    );
  });

  group(
    "Given the review docked beside its chat, its notes going at once, and Design pages' agent's own note on lines 42 to 43, which you haven't read,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          row: ReviewPage.row.copyWith(notes: PageNotes.atOnce),
          view: reviewPageViewOf(
            ReviewPage.id,
            [onLines42To43()],
            unread: ['n2'],
          ),
        ),
      );

      testWidgets('when it opens, '
          'then the server reads it, as its card shows it.', (tester) async {
        await startWithReview(tester, backend);

        await openReviewDocked(tester);

        expect(backend.pageReads, [(ReviewPage.id, 'n2')]);
      });

      testWidgets(
        'when it opens, '
        "then its card marks the agent's note with a dot, as one you hadn't read.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewDocked(tester);

          expect(countIn(card, find.byType(UnreadDot)), 1);
        },
      );
    },
  );

  group(
    "Given the review given the window, its notes going at once, and Design pages' agent's own note on lines 42 to 43, which you haven't read,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          row: ReviewPage.row.copyWith(notes: PageNotes.atOnce),
          view: reviewPageViewOf(
            ReviewPage.id,
            [onLines42To43()],
            unread: ['n2'],
          ),
        ),
      );

      testWidgets(
        'when its card is clicked, and your words are written in its card and sent, '
        'then the server takes them in its thread.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await clickCard(tester);
          await answerInCard(tester, 'Keep it once, then.');

          expect(
            [
              for (final (page, entry) in backend.pageNotes)
                (page, entry.kind, entry.note, entry.words),
            ],
            [(ReviewPage.id, PageEntryKind.write, 'n2', 'Keep it once, then.')],
          );
        },
      );

      testWidgets(
        'when its card is clicked, your words are written in its card and sent, its agent replies, and its card is opened whole, '
        "then its card reads the agent's note, your words, then its reply.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await clickCard(tester);
          await answerInCard(tester, 'Keep it once, then.');
          backend.replyInPageNote(ReviewPage.id, 'n2', 'Kept once, in v2.');
          await letPageSettle(tester);
          await openWhole(tester, card);

          final note = topInCard(
            tester,
            'A second pick of the same model keeps it again.',
          );
          final yours = topInCard(tester, 'Keep it once, then.');
          final reply = topInCard(tester, 'Kept once, in v2.');
          expect(
            (noteOverYours: note < yours, yoursOverReply: yours < reply),
            (noteOverYours: true, yoursOverReply: true),
          );
        },
      );

      testWidgets('when its card is clicked, and Resolve on it, '
          'then the server resolves it.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await clickCard(tester);
        await tester.tap(inReview(find.bySemanticsLabel('Resolve')));
        await letPageSettle(tester);

        expect(backend.pageNotesResolved, [(ReviewPage.id, 'n2')]);
      });

      testWidgets('when its card is clicked, and Resolve on it, '
          'then its thread folds to its line, as a resolved one does.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await clickCard(tester);
        await tester.tap(inReview(find.bySemanticsLabel('Resolve')));
        await letPageSettle(tester);

        expect(
          (folded: folded.evaluate().length, open: card.evaluate().length),
          (folded: 1, open: 0),
        );
      });
    },
  );

  group(
    "Given the review given the window, its notes going together and none sent yet, and Design pages' agent's own note on lines 42 to 43,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: reviewPageViewOf(ReviewPage.id, [onLines42To43()]),
        ),
      );

      testWidgets(
        'when it opens, '
        "then its card shows the agent's words with no Edit and no Delete, and the review no Send notes.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            (
              words: countIn(
                card,
                find.text(
                  'A second pick of the same model keeps it again.',
                  findRichText: true,
                ),
              ),
              edit: countIn(card, findTip('Edit')),
              delete: countIn(card, findTip('Delete')),
              send: inReview(find.text('Send notes')).evaluate().length,
            ),
            (words: 1, edit: 0, delete: 0, send: 0),
          );
        },
      );
    },
  );

  group(
    "Given Design pages coordinating its member \"reviewer\", its review given the window, with its agent's own note on lines 42 to 43 and its reply under your words,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          chats: coordinatingChats,
          view: reviewPageViewOf(ReviewPage.id, [
            onLines42To43(),
            wire.PageEntry(
              id: 'n3',
              kind: wire.PageEntryKind.write,
              at: DateTime.utc(2026, 11, 6, 14, 3),
              note: 'n2',
              text: 'Keep it once, then.',
            ),
            wire.PageEntry(
              id: 'n4',
              kind: wire.PageEntryKind.reply,
              at: DateTime.utc(2026, 11, 6, 14, 4),
              note: 'n2',
              text: 'Kept once, in v2.',
            ),
          ]),
        ),
      );

      // One agent, one name, its chat's, as everywhere (L454; L520; L539).
      testWidgets(
        'when it opens and its card is opened whole, '
        'then its note and its reply are both headed Design pages, by its chat\'s name, and the card is its note (L539).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await clickCard(tester);
          await openWhole(tester, card);

          expect(
            find.descendant(
              of: card,
              matching: find.textContaining(RegExp('^Design pages · ')),
            ),
            findsNWidgets(2),
          );
          expect(
            inReviewCode(
              find.bySemanticsLabel(
                RegExp("^Design pages's note on picker.dart 42–43"),
              ),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, and Brief's agent's own note on lines 42 to 43, written before the review moved to Design pages,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: reviewPageViewOf(ReviewPage.id, [
            onLines42To43().copyWith(byChatId: DecisionsPage.brief.id.value),
          ]),
        ),
      );

      testWidgets(
        'when it opens, '
        "then its card keeps Brief's face, and is named Brief's note on its lines.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            (
              faces: facesIn(tester, card).join(', '),
              named: inReview(
                find.bySemanticsLabel(
                  RegExp("^Brief's note on picker.dart 42–43"),
                ),
              ).evaluate().length,
            ),
            (faces: DecisionsPage.brief.avatarSeed, named: 1),
          );
        },
      );

      testWidgets(
        'when it opens, '
        "then its card draws the agent's words under Brief's face and name.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            (
              faces: facesIn(tester, card).join(', '),
              named: countIn(card, find.textContaining(RegExp('^Brief · '))),
            ),
            (faces: DecisionsPage.brief.avatarSeed, named: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the review given the window, the picker's test shown, and Design pages' agent's own note on the picker's lines 42 to 43 then come, which you haven't read, which put the picker under Waiting on you, "
    'when its row under Waiting on you is clicked, '
    "then the note's card opens in the code.",
    (tester) async {
      final backend = ReviewPage.backend(
        view: reviewPageViewOf(ReviewPage.id, const []),
        review: ReviewPage.reviewOf(
          state: ReviewPage.stateOf(pickerGroup: ReviewGroup.waitingOnYou),
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(testRow);
      await letPageSettle(tester);
      backend.tellPage(
        ReviewPage.id,
        reviewPageViewOf(ReviewPage.id, [onLines42To43()], unread: ['n2']),
      );
      await letPageSettle(tester);

      await tester.tap(pickerRows.first);
      await letPageSettle(tester);

      expect(cardsOpen(tester), 'n2');
    },
  );

  testWidgets(
    "Given the review given the window, and Design pages' agent's own note on the review itself, which you haven't read, "
    'when Threads is clicked in its list, '
    "then it lists the review waiting on you, with the agent's words and a dot as one you haven't read.",
    (tester) async {
      final backend = ReviewPage.backend(
        view: reviewPageViewOf(
          ReviewPage.id,
          [
            wire.PageEntry(
              id: 'n2',
              kind: wire.PageEntryKind.agentNote,
              at: DateTime.utc(2026, 11, 6, 14, 2),
              path: reviewItselfPath,
              text: 'The picker and its list could split.',
              byChatId: ReviewPage.chat.id.value,
            ),
          ],
          unread: ['n2'],
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(threadsKey);
      await letPageSettle(tester);

      expect(
        (
          listed: listedUnder(tester, 'WAITING ON YOU').join(' / '),
          dots: countIn(reviewList, find.byType(UnreadDot)),
        ),
        (
          listed:
              'WAITING ON YOU / 1 / The review / '
              'The picker and its list could split.',
          dots: 1,
        ),
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, Design pages' agent's own note on the picker's lines 42 to 43, and the comment its agent drafted in its thread, "
    'when it opens, '
    "then GitHub's card on its lines shows the draft, drafted by its agent.",
    (tester) async {
      final backend = PullReview.backend(
        thread: [
          for (final entry in [
            onLines42To43(),
            wire.PageEntry(
              id: 'n3',
              kind: wire.PageEntryKind.draft,
              at: DateTime.utc(2026, 11, 6, 14, 4),
              note: 'n2',
              text:
                  'A second pick of the same model keeps it again: return first.',
            ),
          ])
            pageEntryOf(entry)!,
        ],
      );
      await startWithReview(tester, backend);

      await openReviewOnFile(tester, 'picker.dart');

      expect(
        find.descendant(
          of: inGitHubCard(find.byType(PendingReply)),
          matching: find.textContaining('drafted by '),
        ),
        findsOneWidget,
      );
    },
  );
}
