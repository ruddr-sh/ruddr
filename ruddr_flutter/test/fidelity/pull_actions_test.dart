import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageEntry;
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_acts.dart';
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show ThreadLink;

import '../support/captures.dart';
import '../support/chat_menu.dart' show rightClick;
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show phoneDrawing;
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/pull_standing.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// A pull request's own actions on GitHub (A787), for the coordinator to hold to
// design page 156's A: its state after its title and its reviewers at its
// Conversation's head, its state's menu, Ask for a review, Close, a thread
// resolved from its row, and the phone's; and the project's list with a draft's
// mark and a row's menu, which the page doesn't draw.

/// Page 156's pull request, a draft of yours, in its words: tvaldez's review
/// with a thread on line 43, which you answered, and one resolved on line 12;
/// mira-k's review asked for; fxschwartz and dara-o suggested; [thread] its
/// page's thread.
FakeBackend _drawn({List<PageEntry> thread = const []}) {
  final github = ReviewGitHub(
    login: 'you-there',
    talk: [
      ReviewTalk(
        kind: ReviewTalkKind.description,
        who: 'you-there',
        at: DateTime.utc(2026, 11, 4, 12),
        body:
            'A table with an hour missing read as low tide at that hour. It '
            'stays empty now, and the chart leaves a gap.',
      ),
      ReviewTalk(
        kind: ReviewTalkKind.review,
        who: 'tvaldez',
        at: DateTime.utc(2026, 11, 4, 14),
        body: 'Reads well. Two things on the lines.',
        state: ReviewTalkState.commented,
        threads: const [501, 502],
      ),
    ],
    threads: [
      ReviewGitHubThread(
        id: 501,
        path: ReviewPage.picker,
        line: 43,
        side: CodeSide.head,
        commit: ReviewPage.second,
        canMove: true,
        comments: [
          ReviewGitHubComment(
            id: 501,
            who: 'tvaldez',
            at: DateTime.utc(2026, 11, 4, 14),
            body: 'Do the older readers get the gap too?',
          ),
          ReviewGitHubComment(
            id: 503,
            who: 'you-there',
            at: DateTime.utc(2026, 11, 4, 15),
            body: 'They read this same table, so the gap shows there too.',
          ),
        ],
      ),
      ReviewGitHubThread(
        id: 502,
        path: ReviewPage.picker,
        line: 12,
        side: CodeSide.head,
        commit: ReviewPage.second,
        canMove: true,
        resolved: true,
        resolvedBy: 'you-there',
        comments: [
          ReviewGitHubComment(
            id: 502,
            who: 'tvaldez',
            at: DateTime.utc(2026, 11, 4, 14),
            body: 'This row can go.',
          ),
        ],
      ),
    ],
  );
  return PullReview.backend(github: github, thread: thread)
    ..tellReview(
      ReviewPage.reviewOf(
        source: ReviewSource.pr,
        url: 'https://github.com/harbor-dev/harbor/pull/5710',
        title: 'fix: Read a tide table with an hour missing',
        github: github,
        state: ReviewPage.stateOf(),
      ).withPullStanding(
        PullStanding(
          state: PullState.draft,
          may: const {PullAct.ready, PullAct.close, PullAct.ask},
          login: 'you-there',
          reviewers: [
            PullReviewer(
              name: 'tvaldez',
              said: ReviewTalkState.commented,
              saidAt: DateTime.utc(2026, 11, 4, 14),
            ),
            PullReviewer(
              name: 'mira-k',
              asked: true,
              askedAt: DateTime.utc(2026, 11, 4, 12),
            ),
          ],
        ),
      ),
    )
    ..peopleSuggested = const [
      PullPerson(name: 'fxschwartz', changedFiles: true),
      PullPerson(name: 'dara-o', changedFiles: true),
    ];
}

/// harbor's list with #1 open, which GitHub lets you do anything to, and the
/// draft #2, its fold open.
Future<void> _showsList(
  WidgetTester tester,
  Brightness brightness, {
  required bool onPhone,
}) async {
  setSystemBrightness(tester, brightness);
  final backend = HarborPulls.backend([
    pr(1, days: 9).standingAs(
      const PullStanding(
        state: PullState.open,
        may: {PullAct.draft, PullAct.close, PullAct.ask},
        login: 'harbor-owner',
      ),
    ),
    pr(2, days: 8, draft: true).standingAs(
      const PullStanding(
        state: PullState.draft,
        may: {PullAct.ready, PullAct.close},
        login: 'harbor-owner',
      ),
    ),
  ]);
  if (onPhone) {
    await startOnHarborPhone(tester, backend);
  } else {
    await startOnHarbor(tester, backend);
  }
  await tester.tap(prFold('1 draft'));
  await letPageSettle(tester);
}

/// Its Conversation docked beside its chat, in [brightness], with [thread] as
/// its page's thread.
Future<void> _shows(
  WidgetTester tester,
  Brightness brightness, {
  List<PageEntry> thread = const [],
}) async {
  setSystemBrightness(tester, brightness);
  await startWithReview(tester, _drawn(thread: thread));
  await openReviewDocked(tester);
}

/// The same on the phone.
Future<void> _showsOnPhone(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await openReviewOnPhone(tester, _drawn());
  await openConversation(tester);
}

/// Opens Close's card, a word in it.
Future<void> _closing(WidgetTester tester) async {
  await openStateMenu(tester);
  await pickInMenu(tester, 'Close…');
  await writeWord(tester, 'Folded into #5712.');
}

void main() {
  readsSemantics();
  testWidgets(
    "Given page 156's draft open beside its chat, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, Brightness.light);

      final size = await captureWindow(tester, 'pull-actions-rest.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open beside its chat, in the light theme, "
    'when its state is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, Brightness.light);

      await openStateMenu(tester);

      final size = await captureWindow(tester, 'pull-actions-menu.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open beside its chat, in the light theme, "
    'when Ask for a review is clicked, fxschwartz ticked, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, Brightness.light);

      await openAsk(tester);
      await tick(tester, 'fxschwartz');

      final size = await captureWindow(tester, 'pull-actions-ask.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open beside its chat, in the light theme, "
    'when Close… is picked, a word written, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, Brightness.light);

      await _closing(tester);

      final size = await captureWindow(tester, 'pull-actions-close.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open beside its chat, in the light theme, "
    "when ✓ on line 43's thread is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, Brightness.light);

      await tester.tap(
        find.descendant(
          of: inConversation(find.byType(ThreadLink)).first,
          matching: find.bySemanticsLabel(resolveOnGitHubLabel),
        ),
      );
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'pull-actions-resolved.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given page 156's draft open beside its chat, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await _shows(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pull-actions-rest.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given page 156's draft open beside its chat, in the dark theme, "
      'when its state is clicked and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await _shows(tester, Brightness.dark);

    await openStateMenu(tester);

    final size = await captureWindow(tester, 'pull-actions-menu.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given page 156's draft open beside its chat, in the dark theme, "
      'when Ask for a review is clicked, fxschwartz ticked, and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await _shows(tester, Brightness.dark);

    await openAsk(tester);
    await tick(tester, 'fxschwartz');

    final size = await captureWindow(tester, 'pull-actions-ask.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given page 156's draft open beside its chat, in the dark theme, "
      'when Close… is picked, a word written, and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await _shows(tester, Brightness.dark);

    await _closing(tester);

    final size = await captureWindow(tester, 'pull-actions-close.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given page 156's draft open beside its chat, in the dark theme, "
      "when ✓ on line 43's thread is clicked and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    await _shows(tester, Brightness.dark);

    await tester.tap(
      find.descendant(
        of: inConversation(find.byType(ThreadLink)).first,
        matching: find.bySemanticsLabel(resolveOnGitHubLabel),
      ),
    );
    await letPageSettle(tester);

    final size = await captureWindow(tester, 'pull-actions-resolved.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given page 156's draft open on its Conversation on the phone, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(tester, Brightness.light);

      final size = await captureWindow(tester, 'pull-actions-phone-rest.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open on its Conversation on the phone, in the light theme, "
    'when its state is tapped and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(tester, Brightness.light);

      await openStateMenu(tester);

      final size = await captureWindow(tester, 'pull-actions-phone-menu.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open on its Conversation on the phone, in the light theme, "
    'when Ask for a review is tapped, fxschwartz ticked, and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(tester, Brightness.light);

      await openAsk(tester);
      await tick(tester, 'fxschwartz');

      final size = await captureWindow(tester, 'pull-actions-phone-ask.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open on its Conversation on the phone, in the light theme, "
    'when Close… is picked, a word written, and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(tester, Brightness.light);

      await _closing(tester);

      final size = await captureWindow(
        tester,
        'pull-actions-phone-close.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open on its Conversation on the phone, in the light theme, "
    "when ✓ on line 43's thread is tapped and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(tester, Brightness.light);

      await tester.tap(
        find.descendant(
          of: inConversation(find.byType(ThreadLink)).first,
          matching: find.bySemanticsLabel(resolveOnGitHubLabel),
        ),
      );
      await letPageSettle(tester);

      final size = await captureWindow(
        tester,
        'pull-actions-phone-resolved.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open on its Conversation on the phone, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(tester, Brightness.dark);

      final size = await captureWindow(tester, 'pull-actions-phone-rest.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open on its Conversation on the phone, in the dark theme, "
    'when its state is tapped and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(tester, Brightness.dark);

      await openStateMenu(tester);

      final size = await captureWindow(tester, 'pull-actions-phone-menu.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open on its Conversation on the phone, in the dark theme, "
    'when Ask for a review is tapped, fxschwartz ticked, and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(tester, Brightness.dark);

      await openAsk(tester);
      await tick(tester, 'fxschwartz');

      final size = await captureWindow(tester, 'pull-actions-phone-ask.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open on its Conversation on the phone, in the dark theme, "
    'when Close… is picked, a word written, and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(tester, Brightness.dark);

      await _closing(tester);

      final size = await captureWindow(tester, 'pull-actions-phone-close.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open on its Conversation on the phone, in the dark theme, "
    "when ✓ on line 43's thread is tapped and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(tester, Brightness.dark);

      await tester.tap(
        find.descendant(
          of: inConversation(find.byType(ThreadLink)).first,
          matching: find.bySemanticsLabel(resolveOnGitHubLabel),
        ),
      );
      await letPageSettle(tester);

      final size = await captureWindow(
        tester,
        'pull-actions-phone-resolved.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open beside its chat, line 43's thread resolved here alone before, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, Brightness.light, thread: resolvedHere);

      final size = await captureWindow(tester, 'pull-actions-here.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given page 156's draft open beside its chat, line 43's thread resolved here alone before, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, Brightness.dark, thread: resolvedHere);

      final size = await captureWindow(tester, 'pull-actions-here.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs open, #1 and the draft #2, in the light theme, "
    "when #1's row is right-clicked and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showsList(tester, Brightness.light, onPhone: false);

      await rightClick(tester, faceIn(prRow(1)));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'pull-actions-list.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs open, #1 and the draft #2, in the dark theme, "
    "when #1's row is right-clicked and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showsList(tester, Brightness.dark, onPhone: false);

      await rightClick(tester, faceIn(prRow(1)));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'pull-actions-list.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs open on the phone, #1 and the draft #2, in the light theme, "
    "when #1's row is pressed long and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsList(tester, Brightness.light, onPhone: true);

      await pressRowLong(tester, 1);

      final size = await captureWindow(tester, 'pull-actions-phone-list.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs open on the phone, #1 and the draft #2, in the dark theme, "
    "when #1's row is pressed long and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsList(tester, Brightness.dark, onPhone: true);

      await pressRowLong(tester, 1);

      final size = await captureWindow(tester, 'pull-actions-phone-list.dark');

      expect(size, phoneDrawing);
    },
  );
}
