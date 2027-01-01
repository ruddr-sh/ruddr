import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show OnGitHubMark, OpensCard, PendingReply;
import 'package:ruddr_flutter/src/widgets/fold.dart' show Fold;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../shell/draft_last_word_test.dart' as last_word show standsIn;
import '../shell/review_github_comment_test.dart' show inPending;
import '../shell/review_two_cards_test.dart'
    show
        answer,
        answeredByMira,
        asked,
        saysIn,
        talkOnTheirs,
        theirs,
        yourLastWord;
import '../shell/one_card_test.dart' show latestDotShown, latestShown;
import '../shell/thread_foot_test.dart' show talkIn;
import '../support/app.dart' show drawingClock;
import '../support/cut_off.dart' show closeWindow;
import '../support/decision_read.dart' show paragraphs;
import '../support/draft_first.dart' show talkHead;
import '../support/links.dart';
import '../support/motion.dart' show eachFrame, midMotion, motionLimit, settle;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/sent_notes.dart' show scrolledUp, standsAtTop;
import '../support/thread_cards.dart';
import '../support/thread_lines.dart';
import 'review_github_comment_test.dart' show openSheetOn;
import 'review_github_threads_test.dart' show inSheetThread, sheetGitHubThread;

// GitHub's thread and your talk with the agent stand as two cards in the phone's
// sheet too (A786; review.md, *GitHub's thread and your talk stand as two cards*;
// page 154; thread-apart/p1 A), one under the other, each box at its own card's
// foot. The desktop's are in test/shell/review_two_cards_test.dart.

/// GitHub's card on the sheet, and your talk's, whichever of the two the thread
/// began with.
Finder get _gitHubs => gitHubCardIn(reviewSheet);
Finder get _talk => talkCardIn(reviewSheet);

/// What [finder] finds in each.
Finder _inGitHubs(Finder finder) =>
    find.descendant(of: _gitHubs, matching: finder);
Finder _inTalk(Finder finder) => find.descendant(of: _talk, matching: finder);

/// Whether [card]'s one box has your cursor.
bool _writesIn(WidgetTester tester, Finder card) =>
    tester.widget<EditableText>(fieldOf(card)).focusNode.hasFocus;

/// Android's Back, which takes the sheet away, and waits out what that moves.
Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub on the picker's lines 42 to 43, and your question to its agent there, answered,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend(thread: talkOnTheirs));

      Future<void> open(WidgetTester tester, {OpenedLinks? links}) async {
        await openReviewOnPhone(
          tester,
          backend,
          clock: drawingClock(DateTime(2026, 11, 23, 15)),
          overrides: [if (links != null) links.override],
        );
        await openSheetOn(tester, 'Lines 42–43  picker.dart');
      }

      testWidgets(
        "when its list's Threads and the thread's row are tapped, "
        "then GitHub's card holds tvaldez's comment alone, and your talk's your question and its answer alone (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          ({int theirs, int asked, int answer}) holds(Finder card) => (
            theirs: saysIn(card, theirs),
            asked: saysIn(card, asked),
            answer: saysIn(card, answer),
          );
          expect(
            (gitHubs: holds(_gitHubs), talks: holds(_talk)),
            (
              gitHubs: (theirs: 1, asked: 0, answer: 0),
              talks: (theirs: 0, asked: 1, answer: 1),
            ),
          );
        },
      );

      testWidgets(
        "when its list's Threads and the thread's row are tapped, "
        "then your talk's card stands under GitHub's, as wide, each with its box at its own foot (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          final gitHubs = tester.getRect(_gitHubs);
          final talks = tester.getRect(_talk);
          bool atFoot(Finder card, String last) =>
              tester.getRect(fieldOf(card)).top >
              tester
                  .getRect(
                    find.descendant(
                      of: card,
                      matching: find.textContaining(last, findRichText: true),
                    ),
                  )
                  .bottom;
          expect(
            (
              under: talks.top > gitHubs.bottom,
              asWide:
                  (talks.left - gitHubs.left).abs() < .5 &&
                  (talks.right - gitHubs.right).abs() < .5,
              boxes: (atFoot(_gitHubs, theirs), atFoot(_talk, answer)),
            ),
            (under: true, asWide: true, boxes: (true, true)),
          );
        },
      );

      testWidgets(
        'when mira-k answers on GitHub, '
        "then the answer stands in GitHub's card, by that name, and never in your talk's (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          answeredByMira(backend, 'It keeps the list from flickering.');
          await letPageSettle(tester);

          expect(
            (
              gitHubs: saysIn(_gitHubs, 'It keeps the list from flickering.'),
              name: saysIn(_gitHubs, 'mira-k'),
              talks: saysIn(_talk, 'It keeps the list from flickering.'),
            ),
            (gitHubs: 1, name: 1, talks: 0),
          );
        },
      );

      testWidgets(
        "when tvaldez's comment is tapped, and Open on GitHub in what that shows, "
        'then the comment itself opens there (thread-apart/p1 A).',
        (tester) async {
          final links = OpenedLinks();
          await open(tester, links: links);
          await tester.tap(
            _inGitHubs(find.textContaining(theirs, findRichText: true)),
          );
          await letPageSettle(tester);

          await tester.tap(
            _inGitHubs(find.bySemanticsLabel(OnGitHubMark.opens)),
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
        "when tvaldez's comment is tapped, "
        'then Ask about it, Open on GitHub and Copy stand apart, inside the sheet (thread-apart/p1 A).',
        (tester) async {
          await open(tester);

          await tester.tap(
            _inGitHubs(find.textContaining(theirs, findRichText: true)),
          );
          await letPageSettle(tester);

          final sheet = tester.getRect(reviewSheet);
          final acts = [
            for (final label in ['Ask about it', OnGitHubMark.opens, 'Copy'])
              tester.getRect(_inGitHubs(find.bySemanticsLabel(label)).first),
          ];
          expect(
            (
              apart:
                  acts[0].right <= acts[1].left &&
                  acts[1].right <= acts[2].left,
              inside:
                  acts.first.left >= sheet.left &&
                  acts.last.right <= sheet.right,
            ),
            (apart: true, inside: true),
          );
        },
      );

      testWidgets(
        "when \"It keeps nothing.\" is sent from GitHub's box, "
        "then your reply waits in that card in the box's place, Pending, your talk's box as it was (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          await sendIn(tester, _gitHubs, 'It keeps nothing.');

          expect(
            (
              pending: inPending(
                _gitHubs,
                find.textContaining('It keeps nothing.', findRichText: true),
              ).evaluate().length,
              boxes: (
                fieldOf(_gitHubs).evaluate().length,
                fieldOf(_talk).evaluate().length,
              ),
            ),
            (pending: 1, boxes: (0, 1)),
          );
        },
      );

      testWidgets(
        "when \"And the list?\" is sent from your talk's box, "
        "then it stands in your talk, as your word to its agent, and never in GitHub's card (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          await sendIn(tester, _talk, 'And the list?');

          expect(
            (
              notes: [
                for (final (_, entry) in backend.pageNotes)
                  '${entry.note} ${entry.words}',
              ].join(', '),
              talks: saysIn(_talk, 'And the list?'),
              gitHubs: saysIn(_gitHubs, 'And the list?'),
            ),
            (notes: 'n4 And the list?', talks: 1, gitHubs: 0),
          );
        },
      );

      testWidgets(
        "when its answer is tapped, and Make it the draft in what that shows, "
        "then the answer waits in GitHub's card as your reply, and stays in your talk's (thread-apart/p1 A).",
        (tester) async {
          await open(tester);
          await tester.tap(
            _inTalk(find.textContaining(answer, findRichText: true)),
          );
          await letPageSettle(tester);

          await tester.tap(_inTalk(find.bySemanticsLabel('Make it the draft')));
          await letPageSettle(tester);

          expect(
            (
              waits: inPending(
                _gitHubs,
                find.textContaining(answer, findRichText: true),
              ).evaluate().length,
              talks: saysIn(_talk, answer),
            ),
            (waits: 1, talks: 1),
          );
        },
      );

      testWidgets(
        "when its list's Threads and the thread's row are tapped, and Ruddr closes on it, "
        'then it closes with no error (thread-apart/p1 A).',
        (tester) async {
          await open(tester);

          await closeWindow(tester);

          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        "when your talk's head is tapped, "
        'then it folds to one line, with its two notes and when the last came (thread-apart/p1 A).',
        (tester) async {
          await open(tester);

          await tester.tap(_inTalk(find.text(talkHead)));
          await letPageSettle(tester);

          expect(
            (
              says: saysIn(_talk, '2 notes · 11:02'),
              words: saysIn(_talk, answer),
              boxes: fieldOf(_talk).evaluate().length,
              gitHubs: saysIn(_gitHubs, theirs),
            ),
            (says: 1, words: 0, boxes: 0, gitHubs: 1),
          );
        },
      );

      testWidgets(
        "when your talk's head is tapped, and its agent says something new, "
        'then it opens on it (thread-apart/p1 A).',
        (tester) async {
          await open(tester);

          await tester.tap(_inTalk(find.text(talkHead)));
          await letPageSettle(tester);
          backend.replyInPageNote(
            ReviewPage.id,
            'n4',
            'Its test picks it twice.',
          );
          await letPageSettle(tester);

          expect(
            (
              words: saysIn(_talk, 'Its test picks it twice.'),
              boxes: fieldOf(_talk).evaluate().length,
            ),
            (words: 1, boxes: 1),
          );
        },
      );

      testWidgets(
        "when your talk's head is tapped, "
        "then midway it's on its way to its line, there by motion.md's limit (thread-apart/p1 A).",
        (tester) async {
          await open(tester);
          double tall() => tester.getSize(_talk).height;
          final whole = tall();

          // A screen's frame at a time: the card follows what folds in it from
          // each to the next.
          await tester.tap(_inTalk(find.text(talkHead)));
          await tester.pump();
          await tester.pump();
          await eachFrame(tester, midMotion, () => null);
          final midway = tall();
          await eachFrame(tester, motionLimit - midMotion, () => null);
          final byLimit = tall();
          await letPageSettle(tester);
          await settle(tester);

          expect(
            (
              between: tall() < midway && midway < whole,
              there: (byLimit - tall()).abs() < .5,
            ),
            (between: true, there: true),
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review open on the phone, and tvaldez's thread on GitHub, nothing said to its agent there, in its sheet,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend());

      Future<void> open(WidgetTester tester) async {
        await openReviewOnPhone(tester, backend);
        await openSheetOn(tester, 'Lines 42–43  picker.dart');
      }

      testWidgets(
        'when Ask Design pages is tapped, '
        "then your talk's card opens under GitHub's, in the same sheet, your cursor in its box (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          await askDesignPages(tester, sheetGitHubThread);

          expect(
            (
              under:
                  tester.getRect(_talk).top > tester.getRect(_gitHubs).bottom,
              asks: inSheetThread(
                find.text(OpensCard.askLabel('Design pages')),
              ).evaluate().length,
              writes: _writesIn(tester, _talk),
            ),
            (under: true, asks: 0, writes: true),
          );
        },
      );

      testWidgets(
        'when Ask Design pages is tapped, Back takes the sheet away with nothing written, and the thread is opened again, '
        "then GitHub's card stands alone, with Ask Design pages on its head (thread-apart/p1 A).",
        (tester) async {
          await open(tester);
          await askDesignPages(tester, sheetGitHubThread);

          await _back(tester);
          await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
          await letPageSettle(tester);

          expect(
            (
              talks: _talk.evaluate().length,
              asks: _inGitHubs(
                find.text(OpensCard.askLabel('Design pages')),
              ).evaluate().length,
            ),
            (talks: 0, asks: 1),
          );
        },
      );

      testWidgets(
        "when \"It keeps\" is written in GitHub's box, and Ask Design pages tapped, "
        'then that box keeps your words as the second card opens (thread-apart/p1 A).',
        (tester) async {
          await open(tester);
          await writeIn(tester, _gitHubs, 'It keeps');

          await askDesignPages(tester, sheetGitHubThread);

          expect(
            (gitHubs: heldIn(tester, _gitHubs), talks: heldIn(tester, _talk)),
            (gitHubs: 'It keeps', talks: ''),
          );
        },
      );

      testWidgets(
        'when Ask Design pages is tapped, '
        "then midway your talk's card is on its way open, there by motion.md's limit (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          await tester.tap(
            _inGitHubs(find.text(OpensCard.askLabel('Design pages'))),
          );
          // The card that stood goes into the sheet's one scroll first.
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final midway = _shownOfTalk(tester);
          await tester.pump(motionLimit - midMotion);
          final byLimit = _shownOfTalk(tester);
          await letPageSettle(tester);
          await settle(tester);
          final whole = _shownOfTalk(tester);

          expect(
            (
              between: 0 < midway && midway < whole,
              there: (byLimit - whole).abs() < .5,
            ),
            (between: true, there: true),
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review open on the phone, and your note on the picker's lines 42 to 43, nothing on GitHub there, in its sheet,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note],
          github: PullReview.githubOf(threads: const []),
        ),
      );

      Future<void> open(WidgetTester tester) async {
        await openReviewOnPhone(tester, backend);
        await openSheetOn(tester, 'Lines 42–43  picker.dart');
      }

      testWidgets(
        'when Comment is tapped, '
        "then GitHub's card opens over yours, your cursor in its box, which writes a comment for GitHub (thread-apart/p1 A).",
        (tester) async {
          await open(tester);

          await commentOver(tester, reviewSheet);

          expect(
            (
              over: tester.getRect(_gitHubs).bottom < tester.getRect(_talk).top,
              hint: saysIn(_gitHubs, 'Write a comment for GitHub'),
              writes: _writesIn(tester, _gitHubs),
            ),
            (over: true, hint: 1, writes: true),
          );
        },
      );

      testWidgets(
        'when Comment is tapped, and "Keep it once." sent from the box that opens, '
        "then it waits in GitHub's card in that box's place, as your draft in your note's thread (thread-apart/p1 A).",
        (tester) async {
          await open(tester);
          await commentOver(tester, reviewSheet);

          await sendIn(tester, _gitHubs, 'Keep it once.');

          expect(
            (
              drafts: [
                for (final (_, entry) in backend.reviewDrafts)
                  '${entry.note} ${entry.words} ${entry.byYou}',
              ].join(', '),
              waits: _inGitHubs(find.byType(PendingReply)).evaluate().length,
              boxes: fieldOf(_gitHubs).evaluate().length,
            ),
            (drafts: 'n1 Keep it once. true', waits: 1, boxes: 0),
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review open on the phone, and your talk under tvaldez's thread on GitHub in its sheet, together longer than that holds,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = gitHubSaying(
          [them(paragraphs('Theirs', 4))],
          here: [you(asked), them(paragraphs('Answer', 6))],
        ),
      );

      Future<void> open(WidgetTester tester) async {
        await openReviewOnPhone(tester, backend);
        await openSheetOn(tester, 'Lines 42–43  picker.dart');
        standsAtTop(tester, talkIn(sheetGitHubThread));
      }

      /// How opaque To the latest is drawn in the sheet, and its dot.
      ({double shown, double dot}) latest(WidgetTester tester) => (
        shown: latestShown(tester, sheetGitHubThread),
        dot: latestDotShown(tester, sheetGitHubThread),
      );

      testWidgets(
        'when you scroll up from its foot, and tvaldez answers on GitHub, '
        'then To the latest shows, with its dot (thread-apart/p1 A).',
        (tester) async {
          await open(tester);
          await scrolledUp(tester, sheetGitHubThread);

          backend.tellReview(
            gitHubReviewSaying([
              them(paragraphs('Theirs', 4)),
              them('It keeps the list from flickering.'),
            ], seen: null),
          );
          await letPageSettle(tester);

          expect(latest(tester), (shown: 1, dot: 1));
        },
      );

      testWidgets(
        'when its agent drafts your reply on GitHub, read from its top, '
        'then To the latest shows, with no dot (thread-apart/p1 A).',
        (tester) async {
          await open(tester);

          backend.draftInPageNote(ReviewPage.id, 'n1', 'It returns early.');
          await letPageSettle(tester);

          expect(latest(tester), (shown: 1, dot: 0));
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, a draft asked of its agent in tvaldez's thread on GitHub, and \"Why not warn?\" written in GitHub's card's box in its sheet, "
    "when the agent's draft comes, and the words are sent, "
    'then your one reply holds the draft with them under, a blank line between, and the box is gone (A620; thread-apart/p1 A).',
    (tester) async {
      final backend = PullReview.backend(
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
      );
      await openReviewOnPhone(tester, backend);
      await openSheetOn(tester, 'Lines 42–43  picker.dart');
      await writeIn(tester, _gitHubs, 'Why not warn?');

      backend.draftInPageNote(ReviewPage.id, 'n4', 'It returns early.');
      await letCardsFollow(tester);
      await tester.tap(lastInFoot(_gitHubs));
      await letPageSettle(tester);

      expect(
        (
          reply: tester
              .widget<PendingReply>(_inGitHubs(find.byType(PendingReply)))
              .draft
              .words,
          boxes: fieldOf(_gitHubs).evaluate().length,
        ),
        (reply: 'It returns early.\n\nWhy not warn?', boxes: 0),
      );
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, tvaldez's thread on GitHub on the picker's lines 42 to 43, and your talk with its agent there, the last word yours, "
    'when its list shows its threads, and mira-k then answers on GitHub, '
    "then the thread goes from Answered, by your word in your talk's card, to Waiting on you, by the one in GitHub's (thread-apart/p1 A).",
    (tester) async {
      final backend = PullReview.backend(
        thread: [...talkOnTheirs, yourLastWord],
      );
      await openReviewOnPhone(
        tester,
        backend,
        clock: drawingClock(DateTime(2026, 11, 23, 15)),
      );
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

/// How tall your talk's card stands in what opens it under GitHub's.
double _shownOfTalk(WidgetTester tester) => tester
    .getSize(find.ancestor(of: _talk, matching: find.byType(Fold)).first)
    .height;
