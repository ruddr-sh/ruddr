import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show CommitWaits, PageBar;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;
import 'package:ruddr_flutter/src/widgets/whole_pixels.dart' show WholePixelBox;

import '../support/app.dart' show FakeFrame;
import '../support/keys.dart' show shownTip;
import '../support/motion.dart' show settle;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart' show postOnHead;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/state_strip.dart' show restMouseOn;
import 'review_card_test.dart' show pushedTo44;
import 'review_docked_test.dart' show backToWork;
import 'review_outdated_test.dart'
    show card, clickRowInThreads, inIt, line44, short, standsRightUnder;

// A commit waits, on the review's bar while your note is open on screen: a
// click on it lets it in, the note still open (A513; review.md, *The thread
// you're in holds still*); and a narrow panel's bar always keeps its ‹, its
// list's button and the start of its name: the waiting commit goes to its
// dot first, its words in its tip, then Since your review is cut before
// its count.

/// Your note on the picker's line 41, on the review of the branch picker,
/// [since] the commits since your review.
FakeBackend noteAt41({required List<String> since}) => ReviewPage.backend(
  view: ReviewPage.viewOf([ReviewPage.movedNote]),
  review: ReviewPage.reviewOf(
    state: ReviewPage.stateOf(
      seenHead: ReviewPage.first,
      since: since,
      places: {'n1': (path: '${ReviewPage.picker}:41', side: CodeSide.head)},
    ),
  ),
);

/// The same as a team's review at [head], [landed] commits on its
/// coordinator's branch, the second one since your review.
Review teamOf({required int landed, required String head}) {
  final branch = ReviewPage.reviewOf();
  return Review(
    page: ReviewPage.id,
    source: ReviewSource.team,
    branch: branch.branch,
    baseBranch: branch.baseBranch,
    base: ReviewPage.base,
    head: head,
    files: branch.files,
    commits: [
      ...branch.commits,
      for (var n = branch.commits.length; n < landed; n++)
        ReviewCommit(
          sha: '$n'.padLeft(40, '0'),
          subject: 'Landed $n',
          author: 'harbor-owner',
          at: DateTime(2026, 11, 6),
          files: const [ReviewPage.picker],
          changes: const [],
        ),
    ],
    state: ReviewPage.stateOf(
      seenHead: ReviewPage.first,
      since: const [ReviewPage.second],
      places: {'n1': (path: '${ReviewPage.picker}:41', side: CodeSide.head)},
    ),
  );
}

/// Opens the review docked in a panel [panel] wide, in a window that holds
/// it beside its chat, and your note's thread from its row in Threads.
Future<void> openNoteDocked(
  WidgetTester tester,
  FakeBackend backend, {
  required double panel,
  Size window = const Size(1700, 900),
}) async {
  await startWithReview(
    tester,
    backend,
    size: window,
    frame: FakeFrame(sideWidths: SideWidths(panel: panel)),
  );
  await openReviewDocked(tester);
  await showReviewList(tester);
  await clickRowInThreads(tester, 'Line 41  picker.dart');
}

/// The review's name on its bar.
Finder nameOnBar(String name) => inReview(
  find.descendant(of: find.byType(PageBar), matching: find.text(name)),
);

/// The waiting commit's dot on the bar.
Finder get waitsDot => find.descendant(
  of: find.byType(CommitWaits),
  matching: find.byType(WholePixelBox),
);

/// The words, and the count, of Since your review on the bar.
Finder get sinceWords =>
    find.descendant(of: sinceLens, matching: find.text('Since your review'));
Finder get sinceCount => find.descendant(
  of: sinceLens,
  matching: find.textContaining(RegExp(r'^\d+$')),
);

/// How the bar shows the words [finder] finds: `whole`; `cut` at their end,
/// their first letters shown; or `none`.
String shownOf(WidgetTester tester, Finder finder) {
  if (finder.hitTestable().evaluate().isEmpty) return 'none';
  final words = tester.renderObject<RenderParagraph>(finder);
  if (words.size.width >= words.getMaxIntrinsicWidth(double.infinity)) {
    return 'whole';
  }
  final start = words.getBoxesForSelection(
    const TextSelection(baseOffset: 0, extentOffset: 1),
  );
  return start.single.right < words.size.width ? 'cut' : 'none';
}

/// Whether each of [parts] ends before the next starts.
bool standApart(WidgetTester tester, List<Finder> parts) {
  final rects = [for (final part in parts) tester.getRect(part)];
  return [
    for (final (at, rect) in rects.indexed.skip(1))
      rects[at - 1].right <= rect.left,
  ].every((apart) => apart);
}

void main() {
  readsSemantics();

  group(
    "Given the review given a window 480 tall, your note on the picker's line 41 open from its row in Threads, And here? typed in its box, and an agent's third commit pushing its lines down to 44 waiting,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          ReviewPage.movedNote,
          path: '${ReviewPage.picker}:41',
          files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
        ),
      );

      /// Opens the note's thread, types in its box and tells the commit.
      Future<void> waiting(WidgetTester tester) async {
        await startWithReview(tester, backend, size: short);
        await openReviewExpanded(tester);
        await clickRowInThreads(tester, 'Line 41  picker.dart');
        await tester.enterText(
          find.descendant(of: card, matching: find.byType(EditableText)),
          'And here?',
        );
        backend.tellReview(pushedTo44());
        await settle(tester);
      }

      testWidgets(
        'when A commit waits is clicked, '
        'then its card stands open right under line 44 with your words in its box, no commit waiting.',
        (tester) async {
          await waiting(tester);

          await tester.tap(commitWaits);
          await settle(tester);

          expect(
            (
              inIt: inIt(tester),
              under: standsRightUnder(tester, card, line44),
              words: find
                  .descendant(of: card, matching: find.text('And here?'))
                  .evaluate()
                  .length,
              waits: commitWaits.evaluate().length,
            ),
            (inIt: true, under: true, words: 1, waits: 0),
          );
        },
      );

      testWidgets('when A commit waits is clicked, '
          "then its card stands where it stood in the code's view.", (
        tester,
      ) async {
        await waiting(tester);
        final stood = tester.getTopLeft(card).dy;

        await tester.tap(commitWaits);
        await settle(tester);

        expect(tester.getTopLeft(card).dy, moreOrLessEquals(stood));
      });

      testWidgets(
        'when A commit waits is clicked, and a force-push then takes the branch back to its second commit, '
        'then its card still stands right under line 44, a commit waiting.',
        (tester) async {
          await waiting(tester);

          await tester.tap(commitWaits);
          await settle(tester);
          backend.tellReview(
            ReviewPage.reviewOf(
              files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
              state: ReviewPage.stateOf(
                places: {
                  'n1': (path: '${ReviewPage.picker}:41', side: CodeSide.head),
                },
              ),
            ),
          );
          await settle(tester);

          expect(
            (
              under: standsRightUnder(tester, card, line44),
              waits: commitWaits.evaluate().length,
            ),
            (under: true, waits: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the review of the branch picker docked in a panel 700 wide, a commit since your review, and your note open on the picker's line 41, "
    "when an agent's third commit comes, "
    'then its bar holds its name, A commit waits and Since your review, each whole.',
    (tester) async {
      final backend = noteAt41(since: const [ReviewPage.second]);
      await openNoteDocked(tester, backend, panel: 700);

      backend.tellReview(ReviewPage.atThird());
      await settle(tester);

      expect(
        (
          name: shownOf(tester, nameOnBar('picker')),
          waits: shownOf(tester, commitWaits),
          since: shownOf(tester, sinceWords),
        ),
        (name: 'whole', waits: 'whole', since: 'whole'),
      );
    },
  );

  group(
    "Given the review of the branch picker docked in a panel 518 wide, a commit since your review, and your note open on the picker's line 41,",
    () {
      late FakeBackend backend;

      setUp(() => backend = noteAt41(since: const [ReviewPage.second]));

      testWidgets(
        "when an agent's third commit comes, "
        'then its bar holds its ‹, its list and its name whole, the waiting commit its dot alone, and Since your review whole, none over another.',
        (tester) async {
          await openNoteDocked(tester, backend, panel: 518);

          backend.tellReview(ReviewPage.atThird());
          await settle(tester);

          expect(
            (
              back: backToWork.hitTestable().evaluate().length,
              list: listButton.hitTestable().evaluate().length,
              name: shownOf(tester, nameOnBar('picker')),
              waits: shownOf(tester, commitWaits),
              since: shownOf(tester, sinceWords),
              apart: standApart(tester, [
                backToWork,
                listButton,
                nameOnBar('picker'),
                waitsDot,
                sinceLens,
              ]),
            ),
            (
              back: 1,
              list: 1,
              name: 'whole',
              waits: 'none',
              since: 'whole',
              apart: true,
            ),
          );
        },
      );

      testWidgets(
        "when an agent's third commit comes, and the mouse rests on its dot, "
        'then a tip says A commit waits.',
        (tester) async {
          await openNoteDocked(tester, backend, panel: 518);
          backend.tellReview(ReviewPage.atThird());
          await settle(tester);

          await restMouseOn(tester, waitsDot);

          expect(
            find.descendant(
              of: shownTip,
              matching: find.text('A commit waits'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when an agent's third commit comes, and the bar is clicked just past its dot, "
        'then no commit waits, you still in the thread.',
        (tester) async {
          await openNoteDocked(tester, backend, panel: 518);
          backend.tellReview(ReviewPage.atThird());
          await settle(tester);

          await tester.tapAt(
            tester.getRect(waitsDot).centerRight + const Offset(4, 0),
          );
          await settle(tester);

          expect(
            (waits: commitWaits.evaluate().length, inIt: inIt(tester)),
            (waits: 0, inIt: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the review of the branch picker docked in a panel 518 wide, no commit since your review, and your note open on the picker's line 41, "
    "when an agent's third commit comes, "
    'then its bar holds its name and A commit waits, both whole.',
    (tester) async {
      final backend = noteAt41(since: const []);
      await openNoteDocked(tester, backend, panel: 518);

      backend.tellReview(ReviewPage.atThird());
      await settle(tester);

      expect(
        (
          name: shownOf(tester, nameOnBar('picker')),
          waits: shownOf(tester, commitWaits),
        ),
        (name: 'whole', waits: 'whole'),
      );
    },
  );

  testWidgets(
    'Given the review of the branch picker, and a commit since your review, '
    'when it opens docked in a panel 518 wide, '
    'then its bar holds its name and Since your review, both whole.',
    (tester) async {
      await startWithReview(
        tester,
        noteAt41(since: const [ReviewPage.second]),
        frame: FakeFrame(sideWidths: const SideWidths(panel: 518)),
      );

      await openReviewDocked(tester);

      expect(
        (
          name: shownOf(tester, nameOnBar('picker')),
          since: shownOf(tester, sinceWords),
        ),
        (name: 'whole', since: 'whole'),
      );
    },
  );

  testWidgets(
    "Given the review of the branch picker docked in a panel 460 wide, a commit since your review, and your note open on the picker's line 41, "
    "when an agent's third commit comes, "
    'then its bar holds its ‹, its list and the start of its name, the waiting commit its dot alone, and Since your review cut before its whole count.',
    (tester) async {
      final backend = noteAt41(since: const [ReviewPage.second]);
      await openNoteDocked(tester, backend, panel: 460);

      backend.tellReview(ReviewPage.atThird());
      await settle(tester);

      expect(
        (
          back: backToWork.hitTestable().evaluate().length,
          list: listButton.hitTestable().evaluate().length,
          name: shownOf(tester, nameOnBar('picker')),
          waits: shownOf(tester, commitWaits),
          since: shownOf(tester, sinceWords),
          count: shownOf(tester, sinceCount),
        ),
        (
          back: 1,
          list: 1,
          name: 'cut',
          waits: 'none',
          since: 'cut',
          count: 'whole',
        ),
      );
    },
  );

  testWidgets(
    "Given PR #212's review docked in a panel at its least, a commit since your review, and your note open on the picker's line 41, "
    "when an agent's third commit comes, "
    'then its bar holds its ‹, its list, the start of its name and Post review, and nothing overflows.',
    (tester) async {
      final backend = ReviewPage.backend(
        view: ReviewPage.viewOf([ReviewPage.movedNote]),
        review: ReviewPage.reviewOf(
          source: PullReview.reviewOf().source,
          url: PullReview.url,
          title: PullReview.title,
          github: PullReview.githubOf(threads: const []),
          state: ReviewPage.stateOf(
            seenHead: ReviewPage.first,
            since: const [ReviewPage.second],
            places: {
              'n1': (path: '${ReviewPage.picker}:41', side: CodeSide.head),
            },
          ),
        ),
      );
      await openNoteDocked(tester, backend, panel: SideWidths.panelLeast);

      backend.tellReview(
        PullReview.atThird(github: PullReview.githubOf(threads: const [])),
      );
      await settle(tester);

      expect(
        (
          back: backToWork.hitTestable().evaluate().length,
          list: listButton.hitTestable().evaluate().length,
          name: shownOf(tester, nameOnBar(PullReview.title)),
          post: postOnHead.hitTestable().evaluate().length,
          overflow: tester.takeException(),
        ),
        (back: 1, list: 1, name: 'cut', post: 1, overflow: null),
      );
    },
  );

  testWidgets(
    "Given a team's review docked in a panel at its least, a hundred and twenty commits landed since main, one since your review, and your note open on the picker's line 41, "
    "when an agent's third commit comes, "
    'then its bar holds both counts whole, and nothing overflows.',
    (tester) async {
      final backend = ReviewPage.backend(
        view: ReviewPage.viewOf([ReviewPage.movedNote]),
        review: teamOf(landed: 120, head: ReviewPage.second),
      );
      await openNoteDocked(tester, backend, panel: SideWidths.panelLeast);

      backend.tellReview(teamOf(landed: 120, head: ReviewPage.third));
      await settle(tester);

      expect(
        (
          landed: shownOf(tester, inReview(find.text('120'))),
          since: shownOf(tester, sinceCount),
          overflow: tester.takeException(),
        ),
        (landed: 'whole', since: 'whole', overflow: null),
      );
    },
  );
}
