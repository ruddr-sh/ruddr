import 'dart:async' show Completer;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart' show pairingNameOf;
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/kept_box_draft.dart' show KeptWhy;
import 'package:ruddr_flutter/src/shell/kept_sends.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show
        GitHubThreadCard,
        NoteCard,
        OnGitHubMark,
        OpensCard,
        PendingReply,
        PreviewToggle,
        ReviewThreadCards;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show ThreadLink;
import 'package:ruddr_flutter/src/widgets/github_face.dart' show GitHubFace;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart' show deliver, drawingClock;
import '../support/code_read.dart' show bringToMiddle, restMouse, topOf;
import '../support/cut_off.dart' show SendsOnDevice, closeWindow, cutOffStart;
import '../support/decision_read.dart' show paragraphs, topsOf;
import '../support/draft_first.dart' show talkFolded, talkHead;
import '../support/links.dart';
import '../support/motion.dart' show eachFrame, midMotion, motionLimit, settle;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart' show inConversation, openConversation;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/thread_cards.dart';
import '../support/thread_lines.dart';
import 'draft_last_word_test.dart' as last_word show standsIn;
import 'review_github_comment_test.dart' show inPending;
import 'review_github_threads_test.dart'
    show
        gitHubCard,
        inGitHubCard,
        inTalkCard,
        openGitHubThread,
        restOn,
        talkCard;
import 'review_note_card_test.dart' show edgeOf, paletteIn;
import 'review_outdated_test.dart' show clickRowInThreads;

// GitHub's thread and your talk with the agent stand as two cards (A786;
// review.md, *GitHub's thread and your talk stand as two cards*; page 154;
// thread-apart/p1 A): what each holds, which box writes where, what opens the
// other and folds yours away, and that it's one thread still. The phone's are in
// test/phone/review_two_cards_test.dart.

/// tvaldez's words on the picker's lines 42 to 43, on GitHub.
const theirs = 'Why return when the model is picked already?';

/// Your question to the agent in that thread at 11:00, and its answer two minutes
/// later.
const asked = 'Does a second pick write it?';
const answer = 'No: it returns before it keeps the model.';
final talkOnTheirs = [
  PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 23, 11),
    id: 'n4',
    note: 'n4',
    words: asked,
    path: '${ReviewPage.picker}:42-43',
    github: 501,
  ),
  PageEntry(
    kind: PageEntryKind.reply,
    at: DateTime(2026, 11, 23, 11, 2),
    id: 'n5',
    note: 'n4',
    words: answer,
  ),
];

/// Your word after that answer, three minutes later.
final yourLastWord = PageEntry(
  kind: PageEntryKind.write,
  at: DateTime(2026, 11, 23, 11, 5),
  id: 'n6',
  note: 'n4',
  words: 'Then leave it.',
);

/// mira-k answers tvaldez on GitHub with [words], [at] its time, and the review is
/// read again.
void answeredByMira(FakeBackend backend, String words, {DateTime? at}) =>
    backend.tellReview(
      PullReview.reviewOf(
        github: PullReview.githubOf(
          threads: [
            ReviewGitHubThread(
              id: 501,
              path: ReviewPage.picker,
              line: 43,
              startLine: 42,
              side: CodeSide.head,
              commit: ReviewPage.second,
              comments: [
                ...PullReview.thread.comments,
                ReviewGitHubComment(
                  id: 502,
                  who: 'mira-k',
                  at: at ?? DateTime.utc(2026, 11, 23, 14),
                  body: words,
                ),
              ],
            ),
          ],
        ),
      ),
    );

/// The one box tvaldez's thread had before its two cards, as a version from then
/// names it.
final _oneBox = DraftPlace.page(ReviewPage.id, 'reply:gh501');

/// How many times [words] stand in [card].
int saysIn(Finder card, String words) => find
    .descendant(
      of: card,
      matching: find.textContaining(words, findRichText: true),
    )
    .evaluate()
    .length;

/// Clicks your talk's open card's head, by its name, and waits out what that
/// moves.
Future<void> _clickTalkHead(WidgetTester tester) async {
  await tester.tap(inTalkCard(find.text(talkHead)));
  await letPageSettle(tester);
}

/// The thread's cards in the code, and how tall they stand.
Finder get _cards => inReviewCode(find.byType(ReviewThreadCards));
double _tall(WidgetTester tester) => tester.getSize(_cards).height;

/// How tall the thread's cards stand in the middle of the motion [press] begins,
/// by motion.md's limit, and once nothing moves, a screen's frame at a time: each
/// follows what folds or opens in it from one to the next.
Future<({double midway, double byLimit, double rests})> _tallAsItMoves(
  WidgetTester tester,
  Finder press,
) async {
  await tester.tap(press);
  await tester.pump();
  await tester.pump();
  await eachFrame(tester, midMotion, () => null);
  final midway = _tall(tester);
  await eachFrame(tester, motionLimit - midMotion, () => null);
  final byLimit = _tall(tester);
  await letPageSettle(tester);
  await settle(tester);
  return (midway: midway, byLimit: byLimit, rests: _tall(tester));
}

/// Whether [card]'s one box has your cursor.
bool _writesIn(WidgetTester tester, Finder card) =>
    tester.widget<EditableText>(fieldOf(card)).focusNode.hasFocus;

void main() {
  readsSemantics();

  group(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on the picker's lines 42 to 43, and your question to its agent there, answered,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend(thread: talkOnTheirs));

      Future<void> open(WidgetTester tester, {OpenedLinks? links}) async {
        await startWithReview(
          tester,
          backend,
          clock: drawingClock(DateTime(2026, 11, 23, 15)),
          overrides: [if (links != null) links.override],
        );
        await openReviewOnFile(tester, 'picker.dart');
      }

      testWidgets(
        'when it opens, '
        "then GitHub's card holds tvaldez's comment alone, and your talk's your question and its answer alone, each with a box of its own (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          ({int theirs, int asked, int answer, int boxes}) holds(Finder card) =>
              (
                theirs: saysIn(card, theirs),
                asked: saysIn(card, asked),
                answer: saysIn(card, answer),
                boxes: fieldOf(card).evaluate().length,
              );
          expect(
            (gitHubs: holds(gitHubCard), talks: holds(talkCard)),
            (
              gitHubs: (theirs: 1, asked: 0, answer: 0, boxes: 1),
              talks: (theirs: 0, asked: 1, answer: 1, boxes: 1),
            ),
          );
        },
      );

      testWidgets(
        'when it opens, '
        "then your talk's card hangs under GitHub's, set in from its left and as far right, a note's pink at its side and GitHub's blue at that one's (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          final gitHubs = tester.getRect(gitHubCard);
          final talks = tester.getRect(talkCard);
          final palette = paletteIn(tester);
          expect(
            (
              under: talks.top > gitHubs.bottom,
              setIn: talks.left > gitHubs.left,
              asFarRight: (talks.right - gitHubs.right).abs() < .5,
              edges: (edgeOf(tester, gitHubCard), edgeOf(tester, talkCard)),
            ),
            (
              under: true,
              setIn: true,
              asFarRight: true,
              edges: (palette.github, palette.kind3),
            ),
          );
        },
      );

      testWidgets(
        'when it opens, '
        "then Here only stands on your talk's head alone, and Resolve here on GitHub's alone, as it's one thread (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          expect(
            (
              hereOnly: (
                saysIn(gitHubCard, 'Here only'),
                saysIn(talkCard, 'Here only'),
              ),
              resolve: (
                inGitHubCard(
                  find.bySemanticsLabel('Resolve here'),
                ).evaluate().length,
                inTalkCard(find.bySemanticsLabel('Resolve')).evaluate().length,
              ),
            ),
            (hereOnly: (0, 1), resolve: (1, 0)),
          );
        },
      );

      testWidgets(
        'when mira-k answers on GitHub, '
        "then the answer stands in GitHub's card, by that name and face, and never in your talk's (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          answeredByMira(backend, 'It keeps the list from flickering.');
          await letPageSettle(tester);

          expect(
            (
              gitHubs: saysIn(gitHubCard, 'It keeps the list from flickering.'),
              name: saysIn(gitHubCard, 'mira-k'),
              faces: [
                for (final face in tester.widgetList<GitHubFace>(
                  inGitHubCard(find.byType(GitHubFace)),
                ))
                  face.login,
              ].join(', '),
              talks: saysIn(talkCard, 'It keeps the list from flickering.'),
              talksFaces: inTalkCard(find.byType(GitHubFace)).evaluate().length,
            ),
            (
              gitHubs: 1,
              name: 1,
              faces: 'tvaldez, mira-k',
              talks: 0,
              talksFaces: 0,
            ),
          );
        },
      );

      testWidgets(
        "when the pointer rests on tvaldez's comment, and Open on GitHub is clicked, "
        'then the comment itself opens there (thread-apart/p1 A).',
        (tester) async {
          final links = OpenedLinks();
          await open(tester, links: links);
          await restOn(
            tester,
            inGitHubCard(find.textContaining(theirs, findRichText: true)),
          );

          await tester.tap(
            inGitHubCard(find.bySemanticsLabel(OnGitHubMark.opens)),
          );
          await tester.pump();

          expect(links.opened, [
            (
              Uri.parse('${PullReview.url}#discussion_r501'),
              LaunchMode.externalApplication,
            ),
          ]);
        },
      );

      testWidgets(
        'when words are written in each box, '
        "then each holds its own, GitHub's foot starting a review and your talk's adding a note (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          await writeIn(tester, gitHubCard, 'It keeps nothing.');
          await writeIn(tester, talkCard, 'And the list?');

          expect(
            (
              gitHubs: heldIn(tester, gitHubCard),
              starts: saysIn(gitHubCard, 'Start a review'),
              talks: heldIn(tester, talkCard),
              adds: saysIn(talkCard, 'Add note'),
            ),
            (
              gitHubs: 'It keeps nothing.',
              starts: 1,
              talks: 'And the list?',
              adds: 1,
            ),
          );
        },
      );

      testWidgets(
        "when \"It keeps nothing.\" is sent from GitHub's box, "
        "then your reply waits in that card in the box's place, Pending, with no Preview, your talk's box and its Preview as they were (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          await sendIn(tester, gitHubCard, 'It keeps nothing.');

          int previews(Finder card) => find
              .descendant(
                of: card,
                matching: find.bySemanticsLabel(PreviewToggle.label),
              )
              .evaluate()
              .length;
          expect(
            (
              pending: inPending(
                gitHubCard,
                find.textContaining('It keeps nothing.', findRichText: true),
              ).evaluate().length,
              boxes: (
                fieldOf(gitHubCard).evaluate().length,
                fieldOf(talkCard).evaluate().length,
              ),
              previews: (previews(gitHubCard), previews(talkCard)),
            ),
            (pending: 1, boxes: (0, 1), previews: (0, 1)),
          );
        },
      );

      testWidgets(
        'when Make it the draft is clicked on its answer, '
        "then the answer waits in GitHub's card as your reply, drafted by its agent, and stays in your talk's (thread-apart/p1 A).",
        (tester) async {
          await open(tester);
          await restOn(
            tester,
            inTalkCard(find.textContaining(answer, findRichText: true)),
          );

          await tester.tap(
            inTalkCard(find.bySemanticsLabel('Make it the draft')),
          );
          await letPageSettle(tester);

          expect(
            (
              waits: inPending(
                gitHubCard,
                find.textContaining(answer, findRichText: true),
              ).evaluate().length,
              by: inPending(
                gitHubCard,
                find.textContaining('drafted by Design pages'),
              ).evaluate().length,
              talks: saysIn(talkCard, answer),
              drafts: inTalkCard(find.byType(PendingReply)).evaluate().length,
            ),
            (waits: 1, by: 1, talks: 1, drafts: 0),
          );
        },
      );

      testWidgets(
        'when Threads is clicked in its list, '
        'then the thread has one row, under Waiting on you, and Threads counts one (thread-apart/p1 A).',
        (tester) async {
          await open(tester);

          await tester.tap(threadsKey);
          await letPageSettle(tester);

          expect(
            (
              rows: inReviewList(
                findWords('Lines 42–43  picker.dart'),
              ).evaluate().length,
              waiting: reviewListed(tester).contains('WAITING ON YOU'),
              answered: reviewListed(tester).contains('ANSWERED'),
              key: reviewKeysRead(tester)[1],
            ),
            (rows: 1, waiting: true, answered: false, key: 'Threads 1'),
          );
        },
      );

      testWidgets(
        'when its Conversation is opened, and the link to its lines in it clicked, '
        "then its two cards stand on them, GitHub's over your talk's (thread-apart/p1 A).",
        (tester) async {
          await startWithReview(
            tester,
            backend,
            clock: drawingClock(DateTime(2026, 11, 23, 15)),
          );
          await openReviewExpanded(tester);
          await openConversation(tester);
          final link = inConversation(find.byType(ThreadLink));
          await tester.ensureVisible(link);
          await letPageSettle(tester);

          await tester.tap(link);
          await letPageSettle(tester);

          expect(_apart(tester, reviewCode), (
            theirs: 1,
            answer: 1,
            under: true,
          ));
        },
      );

      testWidgets(
        "when your talk's box is clicked, "
        'then both cards stand in their ring, as you are in the one thread (thread-apart/p1 A).',
        (tester) async {
          await open(tester);

          await tester.tap(fieldOf(talkCard));
          await letPageSettle(tester);

          expect(
            (
              gitHubs: tester.widget<GitHubThreadCard>(gitHubCard).focused,
              talks: tester.widget<NoteCard>(talkCard).focused,
            ),
            (gitHubs: true, talks: true),
          );
        },
      );

      testWidgets(
        "when your talk's head is clicked, "
        'then it folds to one line, with its two notes and when the last came, its words and its box away (thread-apart/p1 A).',
        (tester) async {
          await open(tester);

          await _clickTalkHead(tester);

          expect(
            (
              says: saysIn(talkCard, '2 notes · 11:02'),
              words: saysIn(talkCard, answer),
              boxes: fieldOf(talkCard).evaluate().length,
              gitHubs: saysIn(gitHubCard, theirs),
            ),
            (says: 1, words: 0, boxes: 0, gitHubs: 1),
          );
        },
      );

      testWidgets(
        "when your talk's head is clicked twice, "
        'then it stands whole again, its count gone from its head (thread-apart/p1 A).',
        (tester) async {
          await open(tester);

          await _clickTalkHead(tester);
          await tester.tap(inTalkCard(find.text(talkFolded)));
          await letPageSettle(tester);

          expect(
            (
              says: saysIn(talkCard, '2 notes'),
              words: saysIn(talkCard, answer),
              boxes: fieldOf(talkCard).evaluate().length,
            ),
            (says: 0, words: 1, boxes: 1),
          );
        },
      );

      testWidgets(
        "when your talk's head is clicked, and its agent says something new, "
        'then it opens on it (thread-apart/p1 A).',
        (tester) async {
          await open(tester);

          await _clickTalkHead(tester);
          backend.replyInPageNote(
            ReviewPage.id,
            'n4',
            'Its test picks it twice.',
          );
          await letPageSettle(tester);

          expect(
            (
              words: saysIn(talkCard, 'Its test picks it twice.'),
              boxes: fieldOf(talkCard).evaluate().length,
            ),
            (words: 1, boxes: 1),
          );
        },
      );

      testWidgets(
        "when your talk's head is clicked, and mira-k answers on GitHub, "
        "then it stays folded under GitHub's card (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          await _clickTalkHead(tester);
          answeredByMira(backend, 'It keeps the list from flickering.');
          await letPageSettle(tester);

          expect(
            (
              gitHubs: saysIn(gitHubCard, 'It keeps the list from flickering.'),
              boxes: fieldOf(talkCard).evaluate().length,
            ),
            (gitHubs: 1, boxes: 0),
          );
        },
      );

      testWidgets(
        "when your talk's head is clicked, and Ask about it on tvaldez's comment, "
        'then it opens again, the comment quoted in its box (thread-apart/p1 A).',
        (tester) async {
          await open(tester);
          await _clickTalkHead(tester);
          await restOn(
            tester,
            inGitHubCard(find.textContaining(theirs, findRichText: true)),
          );

          await tester.tap(inGitHubCard(find.bySemanticsLabel('Ask about it')));
          await letPageSettle(tester);

          expect(heldIn(tester, talkCard)?.trim(), '> @tvaldez:\n> $theirs');
        },
      );

      testWidgets(
        "when your talk's head is clicked, "
        "then midway it's on its way to its line, there by motion.md's limit (thread-apart/p1 A).",
        (tester) async {
          await open(tester);
          final whole = _tall(tester);

          final (:midway, :byLimit, :rests) = await _tallAsItMoves(
            tester,
            inTalkCard(find.text(talkHead)),
          );

          expect(
            (
              between: rests < midway && midway < whole,
              there: (byLimit - rests).abs() < .5,
            ),
            (between: true, there: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion, PR #212's review given the window, and your talk in tvaldez's thread on GitHub open under GitHub's card, "
    "when its head is clicked, "
    'then one frame folds it to its line.',
    (tester) async {
      setReducedMotion(tester);
      await startWithReview(tester, PullReview.backend(thread: talkOnTheirs));
      await openReviewOnFile(tester, 'picker.dart');
      final whole = _tall(tester);

      await tester.tap(inTalkCard(find.text(talkHead)));
      await tester.pump();
      final first = _tall(tester);
      await letPageSettle(tester);

      expect(
        (first: first, folded: _tall(tester) < whole),
        (first: _tall(tester), folded: true),
      );
    },
  );

  group(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on the picker's lines 42 to 43, and nothing said to its agent there,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend());

      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
      }

      /// How many of your talk's card, and of Ask on GitHub's head, stand.
      ({int talks, int asks}) stands() => (
        talks: talkCard.evaluate().length,
        asks: inGitHubCard(
          find.text(OpensCard.askLabel('Design pages')),
        ).evaluate().length,
      );

      testWidgets(
        'when it opens, '
        "then GitHub's card stands alone, with Ask Design pages on its head (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          expect(stands(), (talks: 0, asks: 1));
        },
      );

      testWidgets(
        'when Ask Design pages is clicked, '
        "then your talk's card opens under it, your cursor in its box, and Ask goes from the head (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          await askDesignPages(tester, reviewCode);

          expect(
            (stands: stands(), writes: _writesIn(tester, talkCard)),
            (stands: (talks: 1, asks: 0), writes: true),
          );
        },
      );

      testWidgets(
        'when Ask Design pages is clicked, and Escape pressed with nothing written, '
        "then your talk's card is gone, and Ask is back (thread-apart/p1 A).",
        (tester) async {
          await open(tester);
          await askDesignPages(tester, reviewCode);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(stands(), (talks: 0, asks: 1));
        },
      );

      testWidgets(
        'when Ask Design pages is clicked, "And the list?" written, and Escape pressed, '
        "then your talk's card stays, holding it (thread-apart/p1 A).",
        (tester) async {
          await open(tester);
          await askDesignPages(tester, reviewCode);
          await writeIn(tester, talkCard, 'And the list?');

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(
            (stands: stands(), holds: heldIn(tester, talkCard)),
            (stands: (talks: 1, asks: 0), holds: 'And the list?'),
          );
        },
      );

      testWidgets(
        'when Ask Design pages is clicked, '
        "then midway your talk's card is on its way open, there by motion.md's limit (thread-apart/p1 A).",
        (tester) async {
          await open(tester);
          await openGitHubThread(tester);
          final alone = _tall(tester);

          final (:midway, :byLimit, :rests) = await _tallAsItMoves(
            tester,
            inGitHubCard(find.text(OpensCard.askLabel('Design pages'))),
          );

          expect(
            (
              between: alone < midway && midway < rests,
              there: (byLimit - rests).abs() < .5,
            ),
            (between: true, there: true),
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, nothing on GitHub on the picker's lines 42 to 43, and your note to its agent there,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note],
          github: PullReview.githubOf(threads: const []),
        ),
      );

      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
      }

      /// How many of GitHub's card, and of Comment on your talk's head, stand.
      ({int gitHubs, int comments}) stands() => (
        gitHubs: gitHubCard.evaluate().length,
        comments: inTalkCard(
          find.text(OpensCard.commentLabel),
        ).evaluate().length,
      );

      testWidgets(
        'when it opens, '
        "then your card stands alone, with Comment and Resolve on its head (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          expect(
            (
              stands: stands(),
              resolve: inTalkCard(
                find.bySemanticsLabel('Resolve'),
              ).evaluate().length,
            ),
            (stands: (gitHubs: 0, comments: 1), resolve: 1),
          );
        },
      );

      testWidgets(
        'when Comment is clicked, '
        "then GitHub's card opens over it, your cursor in its box, which writes a comment for GitHub (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          await commentOver(tester, reviewCode);

          expect(
            (
              stands: stands(),
              over:
                  tester.getRect(gitHubCard).bottom <=
                  tester.getRect(talkCard).top,
              hint: saysIn(gitHubCard, 'Write a comment for GitHub'),
              writes: _writesIn(tester, gitHubCard),
            ),
            (
              stands: (gitHubs: 1, comments: 0),
              over: true,
              hint: 1,
              writes: true,
            ),
          );
        },
      );

      testWidgets(
        'when Comment is clicked, and Escape pressed with nothing written, '
        "then GitHub's card is gone, and Comment is back (thread-apart/p1 A).",
        (tester) async {
          await open(tester);
          await commentOver(tester, reviewCode);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(stands(), (gitHubs: 0, comments: 1));
        },
      );

      testWidgets(
        'when Comment is clicked, and "Keep it once." sent from the box that opens, '
        "then the server holds it as your draft in your note's thread, and its agent is told nothing (thread-apart/p1 A).",
        (tester) async {
          await open(tester);
          await commentOver(tester, reviewCode);

          await sendIn(tester, gitHubCard, 'Keep it once.');

          expect(
            (
              drafts: [
                for (final (_, entry) in backend.reviewDrafts)
                  '${entry.note} ${entry.words} ${entry.byYou}',
              ].join(', '),
              notes: backend.pageNotes.length,
              posted: backend.reviewsPosted.length,
            ),
            (drafts: 'n1 Keep it once. true', notes: 0, posted: 0),
          );
        },
      );

      testWidgets(
        'when Comment is clicked, and "Keep it once." sent from the box that opens, '
        "then it waits in GitHub's card in that box's place, over your talk's card with your note (thread-apart/p1 A).",
        (tester) async {
          await open(tester);
          await commentOver(tester, reviewCode);

          await sendIn(tester, gitHubCard, 'Keep it once.');

          expect(
            (
              pending: inPending(
                gitHubCard,
                find.textContaining('Keep it once.', findRichText: true),
              ).evaluate().length,
              boxes: fieldOf(gitHubCard).evaluate().length,
              note: saysIn(talkCard, ReviewPage.note.words!),
            ),
            (pending: 1, boxes: 0, note: 1),
          );
        },
      );

      testWidgets(
        'when Comment is clicked, "Keep it once." sent from the box that opens, and the server takes a draft of its agent\'s before it, '
        "then it waits under that draft, a blank line between, as the one comment (A620; thread-apart/p1 A).",
        (tester) async {
          final taken = Completer<void>();
          await open(tester);
          await commentOver(tester, reviewCode);
          await writeIn(tester, gitHubCard, 'Keep it once.');
          backend.notedAfter = taken.future;
          await tester.tap(lastInFoot(gitHubCard));
          await tester.pump();

          backend.draftInPageNote(ReviewPage.id, 'n1', 'It returns early.');
          taken.complete();
          await letPageSettle(tester);

          expect(
            (
              held: backend.reviewDrafts.last.$2.words,
              shown: tester
                  .widget<PendingReply>(inGitHubCard(find.byType(PendingReply)))
                  .draft
                  .words,
            ),
            (
              held: 'It returns early.\n\nKeep it once.',
              shown: 'It returns early.\n\nKeep it once.',
            ),
          );
        },
      );

      testWidgets(
        'when Comment is clicked, "Keep it once." written in the box that opens, and sent as its agent\'s draft stands over it, to a server from before A786, '
        'then the one comment there holds both, a blank line between (A620; thread-apart/p1 A).',
        (tester) async {
          backend.readsNoAdds = true;
          await open(tester);
          await commentOver(tester, reviewCode);
          await writeIn(tester, gitHubCard, 'Keep it once.');
          backend.draftInPageNote(ReviewPage.id, 'n1', 'It returns early.');
          await letCardsFollow(tester);

          await tester.tap(lastInFoot(gitHubCard));
          await letPageSettle(tester);

          expect(
            backend.reviewDrafts.last.$2.words,
            'It returns early.\n\nKeep it once.',
          );
        },
      );

      testWidgets(
        'when Comment is clicked, '
        "then midway GitHub's card is on its way open, there by motion.md's limit (thread-apart/p1 A).",
        (tester) async {
          await open(tester);
          await openWhole(tester, talkCard);
          final alone = _tall(tester);

          final (:midway, :byLimit, :rests) = await _tallAsItMoves(
            tester,
            inTalkCard(find.text(OpensCard.commentLabel)),
          );

          expect(
            (
              between: alone < midway && midway < rests,
              there: (byLimit - rests).abs() < .5,
            ),
            (between: true, there: true),
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, a draft asked of its agent in tvaldez's thread on GitHub, and \"Why not warn?\" written in the box of GitHub's card,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 23, 11),
              id: 'n4',
              note: 'n4',
              words: '',
              path: '${ReviewPage.picker}:42-43',
              github: 501,
              asksDraft: true,
            ),
          ],
        ),
      );

      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await openGitHubThread(tester);
        await writeIn(tester, gitHubCard, 'Why not warn?');
      }

      testWidgets(
        "when its agent's draft comes, "
        'then it stands over that box, which keeps your words (thread-apart/p1 A).',
        (tester) async {
          await open(tester);

          backend.draftInPageNote(ReviewPage.id, 'n4', 'It returns early.');
          await letPageSettle(tester);

          final draft = inGitHubCard(find.byType(PendingReply));
          expect(
            (
              over:
                  tester.getRect(draft).bottom <=
                  tester.getRect(fieldOf(gitHubCard)).top,
              holds: heldIn(tester, gitHubCard),
            ),
            (over: true, holds: 'Why not warn?'),
          );
        },
      );

      testWidgets(
        "when its agent's draft comes, and the words are sent, "
        'then your one reply holds the draft with them under, a blank line between, and the box is gone (A620; thread-apart/p1 A).',
        (tester) async {
          await open(tester);
          backend.draftInPageNote(ReviewPage.id, 'n4', 'It returns early.');
          await letCardsFollow(tester);

          await tester.tap(lastInFoot(gitHubCard));
          await letPageSettle(tester);

          expect(
            (
              reply: tester
                  .widget<PendingReply>(inGitHubCard(find.byType(PendingReply)))
                  .draft
                  .words,
              boxes: fieldOf(gitHubCard).evaluate().length,
            ),
            (reply: 'It returns early.\n\nWhy not warn?', boxes: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, \"Why not warn?\" begun in the one box tvaldez's thread on GitHub had before its two cards, and Comment chosen since in another thread, "
    'when the thread is opened whole, '
    "then your talk's box holds the words, and GitHub's is empty (thread-apart/p1 A).",
    (tester) async {
      final backend = PullReview.backend();
      backend.boxDrafts.write(_oneBox, const BoxDraft(text: 'Why not warn?'));
      await backend.setReviewBox(ReviewPage.id, ReviewBox.comment);
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');

      await openGitHubThread(tester);

      expect(
        (talks: heldIn(tester, talkCard), gitHubs: heldIn(tester, gitHubCard)),
        (talks: 'Why not warn?', gitHubs: ''),
      );
    },
  );

  group(
    "Given \"Why not warn?\" back Not sent in the one box tvaldez's thread on GitHub had before its two cards, as the review had moved on, and Ruddr closed on it,",
    () {
      const words = 'Why not warn?';
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = PullReview.backend();
        backend.boxDrafts.write(_oneBox, const BoxDraft(text: words));
        sends = SendsOnDevice()
          ..holds = KeptSendsFile.encode(
            KeptSends(
              pairingNameOf(backend.pairedToken!),
              const [],
              whys: [
                KeptWhy(
                  place: _oneBox,
                  digest: KeptWhy.digestOf(words),
                  why: 'the review moved on',
                ),
              ],
            ),
          );
      });

      Future<void> open(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await openReviewOnFile(tester, 'picker.dart');
        await openGitHubThread(tester);
        await tester.pump(draftPause);
        await letPageSettle(tester);
      }

      testWidgets(
        'when it starts again, and the thread is opened whole, '
        "then your talk's box holds the words, saying why they were not sent.",
        (tester) async {
          await open(tester);

          expect(
            (
              talks: heldIn(tester, talkCard),
              why: saysIn(talkCard, 'Not sent · the review moved on'),
              gitHubs: heldIn(tester, gitHubCard),
            ),
            (talks: words, why: 1, gitHubs: ''),
          );
        },
      );

      testWidgets(
        'when it starts again, the thread is opened whole, and it closes and starts once more, '
        "then your talk's box says still why they were not sent.",
        (tester) async {
          await open(tester);
          await closeWindow(tester);

          await open(tester);

          expect(
            (
              talks: heldIn(tester, talkCard),
              why: saysIn(talkCard, 'Not sent · the review moved on'),
            ),
            (talks: words, why: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, five comments in tvaldez's thread on GitHub with your answers among them, and two questions of yours to its agent there, each answered, "
    'when it opens, '
    'then each card folds its own earlier messages to lines, and none of the other (thread-apart/p1 A).',
    (tester) async {
      final backend = gitHubSaying(
        [
          them('Why return here?'),
          you(long('So that it keeps nothing.')),
          them(long('Then it could come first.')),
          you('It does now. Better?'),
          them('Much better, thanks.'),
        ],
        here: [
          you(long('What do we answer?')),
          them(long('That a second pick keeps nothing.')),
          you('Is it so?'),
          them('It is, by its test.'),
        ],
      );
      await startWithReview(tester, backend);

      await openReviewOnFile(tester, 'picker.dart');

      expect(
        (
          gitHubs: standsIn(tester, gitHubCard).join('\n'),
          talks: standsIn(tester, talkCard).join('\n'),
        ),
        (
          gitHubs: [
            'Why return here?',
            'line So that it keeps nothing.',
            'line Then it could come first.',
            'It does now. Better?',
            'Much better, thanks.',
          ].join('\n'),
          talks: [
            'What do we answer?',
            'line That a second pick keeps nothing.',
            'Is it so?',
            'It is, by its test.',
          ].join('\n'),
        ),
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, your talk under tvaldez's thread on GitHub, and the pointer at rest on the agent's answer in it, "
    'when tvaldez answers on GitHub in three paragraphs, '
    "then the agent's answer stands where it stood in every frame, as GitHub's card grows over it (A708; thread-apart/p1 A).",
    (tester) async {
      final backend = gitHubSaying(
        [them(theirs)],
        here: [you(asked), them(answer)],
      );
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      final read = inTalkCard(find.textContaining(answer, findRichText: true));
      await bringToMiddle(tester, read);
      await restMouse(tester, read);
      final stood = topOf(tester, read);
      final tall = tester.getSize(gitHubCard).height;

      backend.tellReview(
        gitHubReviewSaying([
          them(theirs),
          them(paragraphs('Theirs', 3)),
        ], seen: null),
      );
      await deliver(tester);
      final tops = await topsOf(tester, read);

      expect(
        (
          grown: tester.getSize(gitHubCard).height > tall,
          moved: [
            for (final top in tops)
              if ((top - stood).abs() > .01) top - stood,
          ].join(', '),
        ),
        (grown: true, moved: ''),
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, and tvaldez's thread on GitHub outdated, your question to its agent in it answered, "
    "when its pile at the picker's foot is clicked, "
    "then the same two cards stand in it, GitHub's over your talk's (thread-apart/p1 A).",
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(
          github: _outdatedOn(ReviewPage.picker),
          thread: talkOnTheirs,
        ),
      );
      await openReviewOnFile(tester, 'picker.dart');
      await takeCodeToFoot(tester);

      await tester.tap(
        inReviewCode(find.text('1 outdated thread: its lines have changed')),
      );
      await letPageSettle(tester);

      expect(_apart(tester, reviewCode), (theirs: 1, answer: 1, under: true));
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on a file no longer in it, and your question to its agent there answered, "
    'when Threads and its row are clicked in its list, '
    "then the same two cards stand alone in the code's place, GitHub's over your talk's (thread-apart/p1 A).",
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(
          github: _outdatedOn(ReviewPage.modelList),
          thread: talkOnTheirs,
        ),
      );
      await openReviewExpanded(tester);

      await clickRowInThreads(tester, 'Lines 5–6  model_list.dart');

      expect(_apart(tester, threadAlone), (theirs: 1, answer: 1, under: true));
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on the picker's lines 42 to 43, and your talk with its agent there, the last word yours, "
    'when its list shows its threads, and mira-k then answers on GitHub, '
    "then the thread goes from Answered, by your word in your talk's card, to Waiting on you, by the one in GitHub's (thread-apart/p1 A).",
    (tester) async {
      final backend = PullReview.backend(
        thread: [...talkOnTheirs, yourLastWord],
      );
      await startWithReview(
        tester,
        backend,
        clock: drawingClock(DateTime(2026, 11, 23, 15)),
      );
      await openReviewExpanded(tester);
      await tester.tap(threadsKey);
      await letPageSettle(tester);
      final before = last_word.standsIn(tester).under;

      answeredByMira(
        backend,
        'It keeps the list from flickering.',
        at: DateTime(2026, 11, 23, 12),
      );
      await letPageSettle(tester);

      expect(
        (before: before, now: last_word.standsIn(tester).under),
        (before: 'ANSWERED', now: 'WAITING ON YOU'),
      );
    },
  );
}

/// tvaldez's thread on GitHub, outdated, on lines 5 to 6 of [path] at the first
/// commit.
ReviewGitHub _outdatedOn(String path) => PullReview.githubOf(
  threads: [
    ReviewGitHubThread(
      id: 501,
      path: path,
      originalLine: 6,
      originalStartLine: 5,
      side: CodeSide.head,
      commit: ReviewPage.first,
      text: '  final List<Model> models;\n  final Model? picked;',
      outdated: true,
      comments: PullReview.thread.comments,
    ),
  ],
);

/// How often tvaldez's comment stands in GitHub's card in [place], and its agent's
/// answer in your talk's; and whether that one stands under GitHub's.
({int theirs, int answer, bool under}) _apart(
  WidgetTester tester,
  Finder place,
) => (
  theirs: saysIn(gitHubCardIn(place), theirs),
  answer: saysIn(talkCardIn(place), answer),
  under:
      tester.getRect(talkCardIn(place)).top >
      tester.getRect(gitHubCardIn(place)).bottom,
);
