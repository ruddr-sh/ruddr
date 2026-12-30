import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/project_prs.dart' show PullRequestTile;

import '../support/app.dart' show FakeFrame, FakeInstall, runningBuild;
import '../support/calls.dart' show containerOf;
import '../support/fixtures.dart' show MadeUp;
import '../support/keys.dart' show findTip;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show FakePageWeb, startReopened;
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/semantics.dart';
import '../support/threads.dart' show iconNamed;
import '../support/way_back.dart' show desktopShows, escapeToTheEnd;
import 'reopen_view_test.dart' show clickReopen;

// A PR opens beside its list, as a page or a decision opens beside its own
// (the owner, 2026-12-28: "It should open by the side of the list, as pages
// and decisions do"; github.md, *Pull requests, Collaborators*; A659): the
// list stays where it was, its row marked, and the panel's ⤢ gives the
// review the window.

/// The PRs of harbor's these open, in the lane's order.
const _opened = [5602, 5603, 5690, 5902, 4863];

/// The page of PR [number]'s review.
PageId _pageOf(int number) => PageId(9000 + number);

/// harbor's PRs, each of [_opened] with a review of its own, no chat's,
/// PR #5602's change in each.
FakeBackend _backend() => FakeBackend(
  chats: MadeUp.chats,
  projects: [MadeUp.atlas, MadeUp.harborOnGitHub, MadeUp.tide],
  pullRequests: {MadeUp.harbor.id: HarborPulls.all},
  pullOpens: {
    for (final number in _opened)
      (MadeUp.harbor.id, number): AgentPage(
        id: _pageOf(number),
        project: MadeUp.harbor.id,
        topic: 'pr-harbor-dev-harbor-$number',
        chat: null,
        file: '',
        latestVersion: 0,
        kind: PageKind.review,
        openedAt: HarborPulls.drawnAt,
        notes: PageNotes.together,
        title: 'PR $number',
      ),
  },
  reviews: {for (final number in _opened) _pageOf(number): HarborAsk.review},
  pageViews: {
    for (final number in _opened)
      _pageOf(number): AgentPageView(
        page: _pageOf(number),
        version: 0,
        file: '',
      ),
  },
);

/// The PRs whose rows the lane marks.
List<int> _marked(WidgetTester tester) => [
  for (final tile in tester.widgetList<PullRequestTile>(
    find.byType(PullRequestTile),
  ))
    if (tile.selected ?? false) tile.row.number,
];

/// The review the panel shows, by its page.
PageId? _reviewShown(WidgetTester tester) =>
    containerOf(tester).read(sidePanelProvider).code.review;

/// How far down harbor's lane stands scrolled.
double _scrolled(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: prsLane, matching: find.byType(Scrollable)).first,
    )
    .position
    .pixels;

/// Clicks the panel's button named [name], and lets what it moves rest.
Future<void> _click(WidgetTester tester, String name) async {
  await tester.tap(iconNamed(name));
  await settle(tester);
}

/// Clicks the review's ‹, and lets what it moves rest.
Future<void> _goBack(WidgetTester tester) async {
  await tester.tap(findTip('Back to PRs'));
  await settle(tester);
}

void main() {
  readsSemantics();

  group("Given harbor's PRs on the desktop,", () {
    late FakeBackend backend;

    setUp(() => backend = _backend());

    testWidgets("when PR #5602's row is clicked, "
        'then its review stands beside the lane, its row marked (A659).', (
      tester,
    ) async {
      await startOnHarbor(tester, backend);

      await openPullFromRow(tester, 5602);

      expect(
        (
          shows: desktopShows(tester),
          lane: prsLane.hitTestable().evaluate().length,
          marked: _marked(tester).join(', '),
        ),
        (shows: "a review beside harbor's PRs", lane: 1, marked: '5602'),
      );
    });

    testWidgets(
      "when PR #5602's row is clicked, the server yet to open its review, "
      'then its row is marked already (A659).',
      (tester) async {
        final answers = Completer<void>();
        backend.pullOpensAfter = answers.future;
        await startOnHarbor(tester, backend);

        await openPullFromRow(tester, 5602);
        final marked = _marked(tester);
        answers.complete();
        await settle(tester);

        expect(marked, [5602]);
      },
    );

    testWidgets(
      "when PR #5602's row is clicked, then #5690's, "
      "then #5690's review takes its place beside the lane, its row alone marked (A659).",
      (tester) async {
        await startOnHarbor(tester, backend);
        await openPullFromRow(tester, 5602);

        await openPullFromRow(tester, 5690);

        expect(
          (
            shows: desktopShows(tester),
            review: _reviewShown(tester),
            marked: _marked(tester).join(', '),
          ),
          (
            shows: "a review beside harbor's PRs",
            review: _pageOf(5690),
            marked: '5690',
          ),
        );
      },
    );

    testWidgets(
      "when PR #5602's row is clicked, and #5690's while the server still opens the first's review, "
      "then #5690's review alone stands beside the lane (A659).",
      (tester) async {
        final answers = Completer<void>();
        backend.pullOpensAfter = answers.future;
        await startOnHarbor(tester, backend);

        await openPullFromRow(tester, 5602);
        await openPullFromRow(tester, 5690);
        answers.complete();
        await settle(tester);

        expect(
          (review: _reviewShown(tester), marked: _marked(tester).join(', ')),
          (review: _pageOf(5690), marked: '5690'),
        );
      },
    );

    testWidgets(
      "when PR #5602's row is clicked, and clicked again, the server yet to answer the second, "
      'then its review stands beside the lane all the while (A659).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await openPullFromRow(tester, 5602);
        final answers = Completer<void>();
        addTearDown(answers.complete);
        backend.pullOpensAfter = answers.future;

        await openPullFromRow(tester, 5602);

        expect(
          (
            review: pullReview.hitTestable().evaluate().length,
            shows: desktopShows(tester),
            marked: _marked(tester).join(', '),
          ),
          (review: 1, shows: "a review beside harbor's PRs", marked: '5602'),
        );
      },
    );

    testWidgets(
      "when PR #5602's row is clicked, and another review is opened in the panel while the server still opens the first's, "
      'then that review stands beside the lane, no row marked (A659).',
      (tester) async {
        final answers = Completer<void>();
        backend.pullOpensAfter = answers.future;
        await startOnHarbor(tester, backend);
        await openPullFromRow(tester, 5602);

        containerOf(
          tester,
        ).read(sidePanelProvider.notifier).openReview(_pageOf(5690));
        answers.complete();
        await settle(tester);

        expect(
          (review: _reviewShown(tester), marked: _marked(tester).join(', ')),
          (review: _pageOf(5690), marked: ''),
        );
      },
    );

    testWidgets(
      'when the lane is scrolled down, and the rows of five PRs clicked in turn, '
      'then the lane stands where it was (A659).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await tester.drag(prsLane, const Offset(0, -40));
        await settle(tester);
        final before = _scrolled(tester);

        for (final number in _opened) {
          await openPullFromRow(tester, number);
        }

        expect(
          (scrolled: _scrolled(tester), review: _reviewShown(tester)),
          (scrolled: before, review: _pageOf(_opened.last)),
        );
      },
    );

    testWidgets("when PR #5602's row is clicked, and its review's ⤢, "
        'then the review is given the window (A659).', (tester) async {
      await startOnHarbor(tester, backend);
      await openPullFromRow(tester, 5602);

      await _click(tester, 'Expand');

      expect(
        desktopShows(tester),
        "a review, given the window, over harbor's PRs",
      );
    });

    testWidgets(
      "when the lane is scrolled down, PR #5602's row clicked, its review's ⤢, then its ‹, "
      'then the lane alone stands as you left it (A659).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await tester.drag(prsLane, const Offset(0, -40));
        await settle(tester);
        final before = _scrolled(tester);
        await openPullFromRow(tester, 5602);
        await _click(tester, 'Expand');

        await _goBack(tester);

        expect(
          (shows: desktopShows(tester), scrolled: _scrolled(tester)),
          (shows: "harbor's PRs", scrolled: before),
        );
      },
    );

    testWidgets(
      "when PR #5602's row is clicked, its review's ⤢, then its Collapse, "
      'then the review stands beside the lane again, its row marked (A659).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await openPullFromRow(tester, 5602);
        await _click(tester, 'Expand');

        await _click(tester, 'Collapse');

        expect(
          (shows: desktopShows(tester), marked: _marked(tester).join(', ')),
          (shows: "a review beside harbor's PRs", marked: '5602'),
        );
      },
    );

    testWidgets("when PR #5602's row is clicked, and its review's ✕, "
        'then the lane alone stands, no row marked (A659).', (tester) async {
      await startOnHarbor(tester, backend);
      await openPullFromRow(tester, 5602);

      await _click(tester, 'Close the panel');

      expect(
        (shows: desktopShows(tester), marked: _marked(tester).join(', ')),
        (shows: "harbor's PRs", marked: ''),
      );
    });

    testWidgets(
      "when PR #5602's row is clicked, and Escape pressed to the end, "
      'then you go back to the lane (A659).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await openPullFromRow(tester, 5602);

        final way = await escapeToTheEnd(tester);

        expect(way, ["a review beside harbor's PRs", "harbor's PRs"]);
      },
    );
  });

  testWidgets(
    "Given harbor's PRs in a window 900 px wide, too narrow for the lane and the panel, "
    "when PR #5602's row is clicked, "
    "then its review takes the lane's place, its ‹ a way back to it, as a page's does there (A659).",
    (tester) async {
      await startOnHarbor(tester, _backend(), window: const Size(900, 800));

      await openPullFromRow(tester, 5602);
      final (review, lane) = (
        pullReview.hitTestable().evaluate().length,
        prsLane.hitTestable().evaluate().length,
      );
      await _goBack(tester);

      expect(
        (
          review: review,
          lane: lane,
          back: prsLane.hitTestable().evaluate().length,
        ),
        (review: 1, lane: 0, back: 1),
      );
    },
  );

  testWidgets(
    "Given PR #5602's review beside harbor's PRs, and another build installed, "
    'when Reopen is clicked and the app it starts comes up, '
    'then the review stands beside the lane, its row marked (A659).',
    (tester) async {
      final backend = _backend();
      final install = FakeInstall(build: 'b2');
      await startOnHarbor(
        tester,
        backend,
        overrides: runningBuild('b1', install: install),
      );
      await openPullFromRow(tester, 5602);

      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );
      await settle(tester);

      expect(
        (shows: desktopShows(tester), marked: _marked(tester).join(', ')),
        (shows: "a review beside harbor's PRs", marked: '5602'),
      );
    },
  );
}
