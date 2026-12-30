import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/shell/page_acts.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show GitHubThreadFold;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show ThreadLink;
import 'package:ruddr_flutter/src/shell/thread_says.dart'
    show resolvedHereLabel, resolvedLabel;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;

import '../support/chat_menu.dart' show inMenuToast;
import '../support/descendant.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_reviews.dart';
import '../support/pull_standing.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_github_threads_test.dart'
    show gitHubCard, inGitHubCard, openGitHubThread;
import 'review_outdated_test.dart' show showThreads;

// ✓ on a GitHub thread resolves it on GitHub too, with Undo, from its card on
// the lines and from its row in Conversation, and here alone where GitHub
// doesn't let you (A787; review.md, *A pull request's own actions stand where
// each shows*; pull-actions/p1 A). The phone's:
// test/phone/pull_actions_test.dart.

const _open = PullStanding(state: PullState.open, login: 'you-there');

const _refusal = Refused(
  'GitHub refused this: “Resource not accessible by integration.” The thread '
  'stands as it did.',
);

/// Your note in tvaldez's thread, which your agent has.
final _note = PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 6, 13, 50),
  id: 'n4',
  note: 'n4',
  words: 'Ask them which model.',
  path: '${ReviewPage.picker}:42-43',
  github: 501,
);

/// What GitHub was asked of the thread, in order: resolved, or opened again.
List<String> _asked(FakeBackend backend) => [
  for (final (page, thread, :resolved) in backend.gitHubThreadsMoved)
    '${page == ReviewPage.id ? '' : 'elsewhere '}$thread '
        '${resolved ? 'resolved' : 'opened'}',
];

/// Opens the review on [backend], given the window, on the thread's lines, and
/// the thread whole.
Future<void> _opensThread(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend);
  await openReviewOnFile(tester, 'picker.dart');
  await openGitHubThread(tester);
}

/// Opens the review on [backend], given the window, on its Conversation.
Future<void> _opensConversation(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await openConversation(tester);
}

/// Clicks ✓ on the thread's card, saying [label].
Future<void> _tick(WidgetTester tester, String label) async {
  await tester.tap(inGitHubCard(find.bySemanticsLabel(label)));
  await letPageSettle(tester);
}

/// The thread's line in Conversation, and ✓ at its end, saying [label].
Finder get _line => inConversation(find.byType(ThreadLink));
Finder _tickOnLine(String label) =>
    descendant(of: _line, matching: find.bySemanticsLabel(label));

/// What the line says at its end: Resolved, Resolved here, and how many ✓ it
/// has.
({int resolved, int here, int ticks}) _lineSays() {
  int count(Finder finder) =>
      descendant(of: _line, matching: finder).evaluate().length;
  return (
    resolved: count(find.text(resolvedLabel)),
    here: count(find.text(resolvedHereLabel)),
    ticks: count(find.byType(IconButtonGhost)),
  );
}

/// What the line the thread folds to says.
Finder _folded(String words) => inReviewCode(
  descendant(
    of: find.byType(GitHubThreadFold),
    matching: find.textContaining(words),
  ),
);

void main() {
  readsSemantics();

  group(
    "Given PR #212's review given the window, tvaldez's thread on the picker's lines 42 to 43, which GitHub lets you resolve,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pullStands(
          _open,
          threads: [tvaldezThread(canMove: true)],
        ),
      );

      testWidgets(
        'when Resolve on GitHub is clicked on its line in Conversation, '
        'then the line stands as tall as it did, so that nothing under it moves.',
        (tester) async {
          await _opensConversation(tester, backend);
          await tester.ensureVisible(_line);
          await letPageSettle(tester);
          final stood = tester.getSize(_line).height;

          await tester.tap(_tickOnLine(resolveOnGitHubLabel));
          await letPageSettle(tester);

          expect(
            (says: _lineSays().resolved, tall: tester.getSize(_line).height),
            (says: 1, tall: stood),
          );
        },
      );

      testWidgets(
        'when Resolve on GitHub is clicked on its card, GitHub yet to take it, '
        'then it folds at once, resolved by you on GitHub, and the toast has Undo (pull-actions/p1 A).',
        (tester) async {
          final takes = Completer<void>();
          addTearDown(takes.complete);
          backend.gitHubTakes.add(takes.future);
          await _opensThread(tester, backend);

          await _tick(tester, resolveOnGitHubLabel);

          expect(
            _folded('Resolved by you on GitHub · 1 comment'),
            findsOneWidget,
          );
          expect(toastReads(tester), [resolvedOnGitHub, 'Undo']);
        },
      );

      testWidgets('when Resolve on GitHub is clicked on its card, '
          'then GitHub is asked for it, once, and no comment is added.', (
        tester,
      ) async {
        await _opensThread(tester, backend);

        await _tick(tester, resolveOnGitHubLabel);

        expect(_asked(backend), ['501 resolved']);
        expect(
          (
            here: backend.reviewThreadsResolved.length,
            posted: backend.reviewsPosted.length,
            comments: backend.issueRepliesPosted.length,
          ),
          (here: 0, posted: 0, comments: 0),
        );
      });

      testWidgets(
        'when Resolve on GitHub is clicked on its card, then Undo in the toast, '
        'then it stands open again, and GitHub is asked to open it.',
        (tester) async {
          await _opensThread(tester, backend);
          await _tick(tester, resolveOnGitHubLabel);

          await tester.tap(inMenuToast(find.text('Undo')));
          await letPageSettle(tester);

          expect(_asked(backend), ['501 resolved', '501 opened']);
          expect(
            (
              cards: gitHubCard.evaluate().length,
              folds: inReviewCode(
                find.byType(GitHubThreadFold),
              ).evaluate().length,
            ),
            (cards: 1, folds: 0),
          );
        },
      );

      testWidgets(
        'when Resolve on GitHub is clicked on its card, and GitHub refuses it, '
        "then it stands open again, and the toast says why in GitHub's words.",
        (tester) async {
          backend.gitHubRefusal = _refusal;
          await _opensThread(tester, backend);

          await _tick(tester, resolveOnGitHubLabel);
          final reported = tester.takeException();

          expect(gitHubCard, findsOneWidget);
          expect(toastReads(tester), [resolveOnGitHubLabel, _refusal.reason]);
          expect('$reported', '$_refusal');
        },
      );

      testWidgets(
        "when Resolve on GitHub is clicked on its line in tvaldez's review in Conversation, "
        'then its line says Resolved, the toast has Undo, and GitHub is asked for it (pull-actions/p1 A).',
        (tester) async {
          await _opensConversation(tester, backend);
          await tester.ensureVisible(_line);
          await letPageSettle(tester);

          await tester.tap(_tickOnLine(resolveOnGitHubLabel));
          await letPageSettle(tester);

          expect(_asked(backend), ['501 resolved']);
          expect(toastReads(tester), [resolvedOnGitHub, 'Undo']);
          expect(
            (
              says: descendant(
                of: _line,
                matching: find.text(resolvedLabel),
              ).evaluate().length,
              ticks: _tickOnLine(resolveOnGitHubLabel).evaluate().length,
            ),
            (says: 1, ticks: 0),
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, tvaldez's thread, which GitHub lets you resolve, and your note to your agent in it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pullStands(
          _open,
          threads: [tvaldezThread(canMove: true)],
          thread: [_note],
        ),
      );

      testWidgets(
        'when Resolve on GitHub is clicked on its card, '
        "then its row stands under Resolved in the list's Threads, your talk with it.",
        (tester) async {
          await _opensThread(tester, backend);

          await _tick(tester, resolveOnGitHubLabel);
          await showThreads(tester);

          expect(reviewListed(tester), contains('RESOLVED'));
          expect(
            [
              for (final entry in backend.pageViewOf(ReviewPage.id)!.thread)
                if (entry.kind == PageEntryKind.resolve) entry.note,
            ],
            ['n4'],
          );
        },
      );

      testWidgets(
        'when Resolve on GitHub is clicked on its card, then Undo in the toast, '
        'then your talk in it is open again too.',
        (tester) async {
          await _opensThread(tester, backend);
          await _tick(tester, resolveOnGitHubLabel);

          await tester.tap(inMenuToast(find.text('Undo')));
          await letPageSettle(tester);
          await showThreads(tester);

          expect(reviewListed(tester), isNot(contains('RESOLVED')));
          expect(gitHubCard, findsOneWidget);
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, tvaldez's thread resolved on GitHub by fxschwartz, which GitHub lets you open again,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pullStands(
          _open,
          threads: [tvaldezThread(canMove: true, resolvedBy: 'fxschwartz')],
        ),
      );

      testWidgets('when its file is opened, '
          'then it stands folded on its lines, saying who resolved it.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewOnFile(tester, 'picker.dart');

        expect(
          _folded('Resolved by fxschwartz on GitHub · 1 comment'),
          findsOneWidget,
        );
      });

      testWidgets(
        'when its line is clicked, and Open again on GitHub on its card, '
        'then GitHub is asked to open it, and it can be resolved again.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await tester.tap(inReviewCode(find.byType(GitHubThreadFold)));
          await letPageSettle(tester);

          await _tick(tester, openOnGitHubLabel);

          expect(_asked(backend), ['501 opened']);
          expect(
            inGitHubCard(find.bySemanticsLabel(resolveOnGitHubLabel)),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, tvaldez's thread, which GitHub doesn't let you resolve,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pullStands(
          _open,
          threads: [tvaldezThread(canMove: false)],
        ),
      );

      testWidgets(
        'when Resolve here is clicked on its card, '
        'then it is resolved here alone, with no toast of GitHub (pull-actions/p1 A).',
        (tester) async {
          await _opensThread(tester, backend);

          await _tick(tester, resolveHereLabel);

          expect(backend.reviewThreadsResolved, [(ReviewPage.id, 501)]);
          expect(_asked(backend), isEmpty);
          expect(toastReads(tester), isEmpty);
        },
      );

      testWidgets(
        'when Resolve here is clicked on its line in Conversation, '
        'then its line says Resolved here, with no ✓, and nothing goes to GitHub.',
        (tester) async {
          await _opensConversation(tester, backend);
          await tester.ensureVisible(_line);
          await letPageSettle(tester);

          await tester.tap(_tickOnLine(resolveHereLabel));
          await letPageSettle(tester);

          expect(_lineSays(), (resolved: 0, here: 1, ticks: 0));
          expect(_asked(backend), isEmpty);
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, tvaldez's thread, which you resolved here alone before Ruddr could on GitHub, and GitHub lets you,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pullStands(
          _open,
          threads: [tvaldezThread(canMove: true)],
          thread: resolvedHere,
        ),
      );

      testWidgets(
        'when its Conversation is opened, '
        'then its line says Resolved here, ✓ beside it, and nothing went to GitHub.',
        (tester) async {
          await _opensConversation(tester, backend);

          expect(_lineSays(), (resolved: 0, here: 1, ticks: 1));
          expect(_asked(backend), isEmpty);
        },
      );

      testWidgets(
        'when Resolve on GitHub too is clicked on its line, '
        'then GitHub is asked for it, the line says Resolved, and the toast has Undo.',
        (tester) async {
          await _opensConversation(tester, backend);
          await tester.ensureVisible(_line);
          await letPageSettle(tester);

          await tester.tap(_tickOnLine(resolveOnGitHubTooLabel));
          await letPageSettle(tester);

          expect(_asked(backend), ['501 resolved']);
          expect(_lineSays(), (resolved: 1, here: 0, ticks: 0));
          expect(toastReads(tester), [resolvedOnGitHub, 'Undo']);
        },
      );

      testWidgets(
        'when Resolve on GitHub too is clicked on its line, then Undo in the toast, '
        'then GitHub has it open, and it stands resolved here as it did, its talk with nothing new.',
        (tester) async {
          await _opensConversation(tester, backend);
          await tester.ensureVisible(_line);
          await letPageSettle(tester);
          await tester.tap(_tickOnLine(resolveOnGitHubTooLabel));
          await letPageSettle(tester);

          await tester.tap(inMenuToast(find.text('Undo')));
          await letPageSettle(tester);

          expect(_asked(backend), ['501 resolved', '501 opened']);
          expect(_lineSays(), (resolved: 0, here: 1, ticks: 1));
          expect(
            backend.pageViewOf(ReviewPage.id)!.thread.length,
            resolvedHere.length,
          );
        },
      );

      testWidgets(
        'when its file is opened, and Resolve on GitHub too clicked on the line it is folded to, '
        'then that line goes from Resolved here to resolved by you on GitHub.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          final before = _folded(resolvedHereLabel).evaluate().length;

          await tester.tap(
            inReviewCode(find.bySemanticsLabel(resolveOnGitHubTooLabel)),
          );
          await letPageSettle(tester);

          expect(
            (
              here: before,
              there: _folded('Resolved by you on GitHub').evaluate().length,
            ),
            (here: 1, there: 1),
          );
        },
      );

      testWidgets(
        'when its file is opened, and the line it is folded to clicked, '
        'then its card says Resolved here too, ✓ on its head.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          await tester.tap(_folded(resolvedHereLabel));
          await letPageSettle(tester);

          expect(
            (
              says: inGitHubCard(
                find.text(resolvedHereLabel),
              ).evaluate().length,
              ticks: inGitHubCard(
                find.bySemanticsLabel(resolveOnGitHubTooLabel),
              ).evaluate().length,
            ),
            (says: 1, ticks: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread resolved on GitHub, which GitHub doesn't let you open again, "
    'when its line on the picker is clicked, '
    'then nothing on its card offers to open it.',
    (tester) async {
      await startWithReview(
        tester,
        pullStands(
          _open,
          threads: [tvaldezThread(canMove: false, resolvedBy: 'fxschwartz')],
        ),
      );
      await openReviewOnFile(tester, 'picker.dart');

      await tester.tap(inReviewCode(find.byType(GitHubThreadFold)));
      await letPageSettle(tester);

      expect(gitHubCard, findsOneWidget);
      expect(find.bySemanticsLabel(openOnGitHubLabel), findsNothing);
    },
  );
}
