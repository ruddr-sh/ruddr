import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show Size, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueGlanceOver;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show BarBadges, PageBar;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;

import '../support/app.dart' show FakeFrame;
import '../support/calls.dart' show containerOf;
import '../support/fixtures.dart' show MadeUp;
import '../support/glances.dart' show glanced, shiftClick;
import '../support/issue_beside.dart' show clickInIssueBar;
import '../support/keys.dart' show findTip;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show siteWeb;
import '../support/pull_asks.dart' show HarborAsk, openPullFromRow;
import '../support/pull_closes.dart';
import '../support/pull_requests.dart';
import '../support/pull_standing.dart' show chipReads, drawnWhole, pullChip;
import '../support/semantics.dart';
import '../support/way_back.dart' show desktopShows;
import 'page_bar_test.dart' show inMenu, menuItems;

// A pull request's review names each issue it closes in its bar, and one opens in the
// review's place, ‹ coming back to the review; and so does each number GitHub's words
// name (A770).

/// #4007, open, and #3410, closed since.
final _tides = HarborPulls.issues[4007]!;
final _schema = PullRequestIssue(
  number: 3410,
  title: 'Configure a database schema for each harbor',
  open: false,
  openedAt: HarborPulls.daysAgo(400),
);

/// #4516, open.
final _events = HarborPulls.issues[4516]!;

/// harbor's own issue #7, which no pull request closes.
final _harborsSeven = IssueGlance(
  number: 7,
  title: 'A buoy for the north pier',
  url: 'https://github.com/harbor-dev/harbor/issues/7',
  post: IssueComment(
    id: 707,
    login: 'ferrylane',
    at: HarborPulls.daysAgo(9),
    body: 'One light is enough.',
  ),
  login: 'harbor-owner',
);

/// Which pull request the issue that shows says closes it, as `Closed by #5602`; null for
/// none.
String? _closedBy(WidgetTester tester) => tester
    .widgetList<Text>(inIssue(find.byType(Text)))
    .map((text) => text.data ?? text.textSpan!.toPlainText())
    .where((words) => words.startsWith('Closed by'))
    .firstOrNull;

void main() {
  readsSemantics();

  /// Starts on harbor's PRs with PR #5602's review beside them, the panel [panel] points
  /// wide, in a [window] so big, else a desktop drawing's.
  Future<void> openReview(
    WidgetTester tester,
    FakeBackend backend, {
    double? panel,
    Size? window,
  }) async {
    await startOnHarbor(
      tester,
      backend,
      window: window,
      overrides: [pageWebProvider.overrideWithValue(siteWeb())],
      frame: FakeFrame(sideWidths: SideWidths(panel: panel)),
    );
    await openPullFromRow(tester, 5602);
  }

  group(
    "Given harbor's PRs on the desktop, PR #5602 closing #4007, which is open, and #3410, which is closed,",
    () {
      late FakeBackend backend;

      setUp(() => backend = closingBackend(closes: [_tides, _schema]));

      testWidgets("when #5602's review opens, "
          'then its bar names both after its title, #3410 as closed (A770).', (
        tester,
      ) async {
        await openReview(tester, backend);

        expect(badgesInBar(tester), '#4007 #3410 closed');
      });

      testWidgets(
        "when #4007's badge in the bar is clicked, "
        "then the issue stands in the review's place, beside the PRs (A770).",
        (tester) async {
          await openReview(tester, backend);

          await clickBarBadge(tester, 4007);

          expect(desktopShows(tester), "#4007 beside harbor's PRs");
        },
      );

      testWidgets("when #4007's badge is clicked and ‹ in the issue's bar, "
          'then the review stands again beside the PRs (A770).', (
        tester,
      ) async {
        await openReview(tester, backend);
        await clickBarBadge(tester, 4007);

        await clickInIssueBar(tester, 'Back to ${HarborAsk.row.titleLabel}');

        expect(desktopShows(tester), "a review beside harbor's PRs");
      });

      testWidgets(
        "when #4007 is opened from its badge, its Closed by #5602 clicked, #4007 opened again and ‹ clicked twice, "
        'then the PRs stand alone, nothing left under them (A770).',
        (tester) async {
          await openReview(tester, backend);
          await clickBarBadge(tester, 4007);
          await tester.tap(find.textContaining('Closed by #5602'));
          await settle(tester);
          await clickBarBadge(tester, 4007);

          containerOf(tester).read(sidePanelProvider.notifier).goBack();
          await settle(tester);
          containerOf(tester).read(sidePanelProvider.notifier).goBack();
          await settle(tester);

          expect(desktopShows(tester), "harbor's PRs");
        },
      );

      testWidgets(
        "when #4007's badge is clicked with the review given the window, "
        'then the issue has the window, over the PRs (A770).',
        (tester) async {
          await openReview(tester, backend);
          await tester.tap(findTip('Expand'));
          await settle(tester);

          await clickBarBadge(tester, 4007);

          expect(
            desktopShows(tester),
            "#4007, given the window, over harbor's PRs",
          );
        },
      );

      testWidgets(
        "when #4007's badge is Shift+clicked, "
        'then the issue shows at a glance, the review standing under it (A770).',
        (tester) async {
          await openReview(tester, backend);

          await clickBarBadge(tester, 4007, glance: true);

          expect(
            (
              glances: issueGlance.evaluate().length,
              shows: desktopShows(tester),
            ),
            (glances: 1, shows: "a review beside harbor's PRs"),
          );
        },
      );

      testWidgets(
        "when #4007 is shown at a glance and Open the issue is clicked on it, "
        "then it stands in the review's place, the glance gone (A770).",
        (tester) async {
          await openReview(tester, backend);
          await clickBarBadge(tester, 4007, glance: true);

          await tester.tap(findTip(IssueGlanceOver.placeLabel));
          await settle(tester);

          expect(
            (
              glances: issueGlance.evaluate().length,
              shows: desktopShows(tester),
            ),
            (glances: 0, shows: "#4007 beside harbor's PRs"),
          );
        },
      );

      testWidgets("when its description comes to close #3410 alone, "
          'then its bar names #3410 alone (A770).', (tester) async {
        await openReview(tester, backend);

        backend.tellReview(closingReview(closes: [_schema]));
        await settle(tester);

        expect(badgesInBar(tester), '#3410 closed');
      });
    },
  );

  testWidgets(
    "Given harbor's PRs on the desktop, PR #5602 closing #4007, #3410 and #4516, "
    "when #5602's review opens in a panel 400 points wide and ⋯ is clicked in its bar, "
    'then the first two stand in the bar and the third is a row of ⋯ (A770).',
    (tester) async {
      await openReview(
        tester,
        closingBackend(closes: [_tides, _schema, _events]),
        panel: 400,
      );

      await tester.tap(buttonIn(find.byType(PageBar), 'More'));
      await settle(tester);

      expect(
        (
          bar: badgesInBar(tester),
          more: menuItems(
            tester,
          ).where((item) => item.contains('#')).join(' / '),
        ),
        (
          bar: '#4007 #3410 closed',
          more: '#4516 Schedules that react to database events',
        ),
      );
    },
  );

  group(
    "Given harbor's PRs on the desktop, PR #5602, open on GitHub, where you can close it, closing #4007, #3410 and #4516,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = closingBackend(
          closes: [_tides, _schema, _events],
          standing: const PullStanding(
            state: PullState.open,
            may: {PullAct.draft, PullAct.close},
            login: 'you-there',
          ),
        ),
      );

      testWidgets(
        "when #5602's review opens and is given the window, "
        'then its state stands after its title, then the issues, each inside the bar (A787, A770).',
        (tester) async {
          await openReview(tester, backend);
          await tester.tap(findTip('Expand'));
          await settle(tester);

          final bar = tester.getRect(find.byType(PageBar));
          final title = tester.getRect(
            find.descendant(
              of: find.byType(PageBar),
              matching: find.textContaining(HarborAsk.pull.title),
            ),
          );
          final state = tester.getRect(pullChip);
          final issues = tester.getRect(find.byType(BarBadges));
          expect(
            (
              state: chipReads(tester),
              issues: badgesInBar(tester),
              afterTitle: state.left >= title.right,
              afterState: issues.left >= state.right,
              inBar: title.left >= bar.left && issues.right <= bar.right,
            ),
            (
              state: 'Open',
              issues: '#4007 #3410 closed #4516',
              afterTitle: true,
              afterState: true,
              inBar: true,
            ),
          );
        },
      );

      testWidgets(
        "when #5602's review opens in a panel 400 points wide and ⋯ is clicked in its bar, "
        'then its state stands whole, and each issue stands in the bar or is a row of ⋯ (A787, A770).',
        (tester) async {
          await openReview(tester, backend, panel: 400);
          final whole = drawnWhole(tester, 'Open', within: pullChip);
          final named = badgesInBar(tester);

          await tester.tap(buttonIn(find.byType(PageBar), 'More'));
          await settle(tester);

          final rows = [
            for (final item in menuItems(tester))
              if (item.startsWith('#')) item.split(' ').first,
          ];
          expect(
            (
              whole: whole,
              each: [
                for (final word in named.split(' '))
                  if (word.startsWith('#')) word,
                ...rows,
              ].join(' '),
            ),
            (whole: true, each: '#4007 #3410 #4516'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given harbor's PRs on the desktop, from a server that doesn't say which issues a review closes, "
    "when #5602's review opens, "
    'then its bar names none (A770).',
    (tester) async {
      await openReview(tester, closingBackend(closes: null));

      expect(badgesInBar(tester), '');
    },
  );

  group(
    "Given PR #5602's review beside harbor's PRs, its description naming #4007, #5603, an open pull request of harbor's, atlas-dev/atlas#12, a repository of none of your projects, and `#3410` in code,",
    () {
      Future<void> open(WidgetTester tester) => openReview(
        tester,
        closingBackend(
          closes: [_tides],
          says:
              'Fixes #4007 after #5603, as atlas-dev/atlas#12 did; `#3410` stays.',
        ),
      );

      testWidgets("when #4007 is clicked, "
          "then the issue stands in the review's place (A770).", (
        tester,
      ) async {
        await open(tester);

        await clickNumber(tester, '#4007');

        expect(desktopShows(tester), "#4007 beside harbor's PRs");
      });

      testWidgets('when #5603 is clicked, '
          "then its review stands there, as from its row (A770).", (
        tester,
      ) async {
        await open(tester);

        await clickNumber(tester, '#5603');

        expect(
          containerOf(tester).read(sidePanelProvider).code.review,
          dockRow.id,
        );
      });

      testWidgets('when atlas-dev/atlas#12 is clicked, '
          "then its page on GitHub opens as any web page (A770).", (
        tester,
      ) async {
        await open(tester);

        await clickNumber(tester, 'atlas-dev/atlas#12');

        expect(
          desktopShows(tester),
          "https://github.com/atlas-dev/atlas/issues/12 beside harbor's PRs",
        );
      });

      testWidgets('when #3410, in code, is clicked, '
          'then the review stands as it was (A770).', (tester) async {
        await open(tester);

        await clickNumber(tester, '#3410');

        expect(desktopShows(tester), "a review beside harbor's PRs");
      });
    },
  );

  group(
    "Given harbor's #4007 opened from the review's bar, its post naming #3410,",
    () {
      Future<void> open(WidgetTester tester) async {
        await openReview(
          tester,
          closingBackend(closes: [_tides], posted: 'As in #3410.'),
        );
        await clickBarBadge(tester, 4007);
      }

      testWidgets('when #3410 is clicked, '
          'then it stands in its place (A770).', (tester) async {
        await open(tester);

        await clickNumber(tester, '#3410');

        expect(desktopShows(tester), "#3410 beside harbor's PRs");
      });

      testWidgets("when #3410 is clicked and ‹ in its bar, "
          'then #4007 stands again (A770).', (tester) async {
        await open(tester);
        await clickNumber(tester, '#3410');

        await clickInIssueBar(tester, 'Back to #4007');

        expect(desktopShows(tester), "#4007 beside harbor's PRs");
      });

      testWidgets('when #3410 is clicked and ‹ twice, '
          'then the review stands again (A770).', (tester) async {
        await open(tester);
        await clickNumber(tester, '#3410');

        await clickInIssueBar(tester, 'Back to #4007');
        await clickInIssueBar(tester, 'Back to ${HarborAsk.row.titleLabel}');

        expect(desktopShows(tester), "a review beside harbor's PRs");
      });
    },
  );

  testWidgets(
    "Given harbor's #4007 opened from the review's bar, its post naming #3410, whose own post names #4007, "
    'when #3410 is clicked, #4007 in it, and ‹ twice, '
    'then the review stands again, each issue passed once (A770).',
    (tester) async {
      final backend = closingBackend(closes: [_tides], posted: 'As in #3410.')
        ..tellIssue(
          MadeUp.harbor.id,
          saidAgain(HarborPulls.glances[3410]!, 'As in #4007.'),
        );
      await openReview(tester, backend);
      await clickBarBadge(tester, 4007);

      await clickNumber(tester, '#3410');
      await clickNumber(tester, '#4007');
      await clickInIssueBar(tester, 'Back to #3410');
      await clickInIssueBar(tester, 'Back to ${HarborAsk.row.titleLabel}');

      expect(desktopShows(tester), "a review beside harbor's PRs");
    },
  );

  testWidgets("Given harbor's #4007 in its PRs' place, its post naming #3410, "
      'when #3410 is clicked and ‹ in its bar, '
      'then #4007 stands there again (A770).', (tester) async {
    await startOnHarbor(
      tester,
      closingBackend(closes: [_tides], posted: 'As in #3410.'),
    );
    await tester.tap(issueBadge(4007));
    await settle(tester);
    await clickInPlace(tester);

    await clickNumber(tester, '#3410');
    await clickInIssueBar(tester, 'Back to #4007');

    expect(desktopShows(tester), "#4007 in harbor's PRs");
  });

  testWidgets(
    "Given harbor's PR #5602's review beside its PRs, its description naming tide-dev/tide#5602, tide's own open pull request, "
    'when that is clicked, '
    "then tide's review stands there, not harbor's of the same number (A770).",
    (tester) async {
      await openReview(
        tester,
        closingBackend(closes: [_tides], says: 'After tide-dev/tide#5602.'),
      );

      await clickNumber(tester, 'tide-dev/tide#5602');

      expect(
        containerOf(tester).read(sidePanelProvider).code.review,
        tideRow.id,
      );
    },
  );

  testWidgets(
    "Given harbor's #4007 opened from the review's bar, read down to where its post names #3410, "
    'when #3410 is clicked and ‹ in its bar, '
    'then #4007 stands as far down as you had read (A770).',
    (tester) async {
      await openReview(
        tester,
        closingBackend(closes: [_tides], posted: longPost('#3410')),
      );
      await clickBarBadge(tester, 4007);
      await readDown(tester, 400);
      final read = talkStands(tester);

      await clickNumber(tester, '#3410');
      await clickInIssueBar(tester, 'Back to #4007');

      expect(
        (read: read > 0, stands: talkStands(tester)),
        (read: true, stands: read),
      );
    },
  );

  testWidgets(
    "Given harbor's #4007 in its PRs' place, read down to where its post names tide-dev/tide#7, "
    'when that is clicked and ‹ in its bar, '
    "then #4007 stands in harbor's PRs again, as far down as you had read (A770).",
    (tester) async {
      await startOnHarbor(
        tester,
        closingBackend(closes: [_tides], posted: longPost('tide-dev/tide#7')),
      );
      await tester.tap(issueBadge(4007));
      await settle(tester);
      await clickInPlace(tester);
      await readDown(tester, 400);
      final read = talkStands(tester);

      await clickNumber(tester, 'tide-dev/tide#7');
      final opened = desktopShows(tester);
      await clickInIssueBar(tester, 'Back to #4007');

      expect(
        (
          opened: opened,
          back: desktopShows(tester),
          read: read > 0,
          stands: talkStands(tester),
        ),
        (
          opened: "#7 in tide's Issues",
          back: "#4007 in harbor's PRs",
          read: true,
          stands: read,
        ),
      );
    },
  );

  testWidgets(
    "Given PR #5602's review beside harbor's PRs, its description naming #4007 and #3410, on a server slow to say what each is, "
    'when #4007 is clicked, then #3410, and the server answers both, '
    'then the last one clicked stands there, over nothing but the review (A770).',
    (tester) async {
      final backend = closingBackend(
        closes: [_tides],
        says: 'After #4007 and #3410.',
      );
      final answers = Completer<void>();
      await openReview(tester, backend);
      backend.issueOpensAfter = answers.future;

      await clickNumber(tester, '#4007');
      await clickNumber(tester, '#3410');
      answers.complete();
      await settle(tester);
      final opened = desktopShows(tester);
      await clickInIssueBar(tester, 'Back to ${HarborAsk.row.titleLabel}');

      expect(
        (opened: opened, back: desktopShows(tester)),
        (
          opened: "#3410 beside harbor's PRs",
          back: "a review beside harbor's PRs",
        ),
      );
    },
  );

  group(
    "Given harbor's PRs in a full HD window, a review's panel 900 points wide beside them, PR #5602 closing harbor's #4007, #7 of tide, a project of yours, and #12 of pier_docs, a repository of none of your projects,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = closingBackend(closes: [_tides, tidesClosed, docsClosed]),
      );

      Future<void> openWide(WidgetTester tester) => openReview(
        tester,
        backend,
        panel: 900,
        window: const Size(1920, 1080),
      );

      testWidgets(
        "when #5602's review opens, "
        'then its bar names each after its title, those of another repository with its name (A807).',
        (tester) async {
          await openWide(tester);

          expect(badgesInBar(tester), '#4007 tide#7 pier_docs#12');
        },
      );

      testWidgets(
        "when tide#7's badge in the bar is clicked, "
        "then tide's issue stands in the review's place, beside harbor's PRs (A807).",
        (tester) async {
          await openWide(tester);

          await clickBarBadge(tester, 7);

          expect(
            (
              shows: desktopShows(tester),
              tides: inIssue(find.text(tidesIssue.title)).evaluate().isNotEmpty,
            ),
            (shows: "#7 beside harbor's PRs", tides: true),
          );
        },
      );

      testWidgets("when tide#7's badge is clicked and ‹ in the issue's bar, "
          "then the review stands again beside harbor's PRs (A807).", (
        tester,
      ) async {
        await openWide(tester);
        await clickBarBadge(tester, 7);

        await clickInIssueBar(tester, 'Back to ${HarborAsk.row.titleLabel}');

        expect(desktopShows(tester), "a review beside harbor's PRs");
      });

      testWidgets("when pier_docs#12's badge in the bar is clicked, "
          "then its page on GitHub stands in the review's place (A807).", (
        tester,
      ) async {
        await openWide(tester);

        await clickBarBadge(tester, 12);

        expect(
          desktopShows(tester),
          "https://github.com/pier-dev/pier_docs/issues/12 beside harbor's PRs",
        );
      });

      testWidgets("when pier_docs#12's badge is clicked and Escape pressed, "
          "then the review stands again beside harbor's PRs (A807).", (
        tester,
      ) async {
        await openWide(tester);
        await clickBarBadge(tester, 12);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(desktopShows(tester), "a review beside harbor's PRs");
      });

      testWidgets(
        "when tide#7's badge is Shift+clicked, "
        'then the issue shows at a glance, the review standing under it (A807).',
        (tester) async {
          await openWide(tester);

          await clickBarBadge(tester, 7, glance: true);

          expect(
            (
              glances: issueGlance.evaluate().length,
              shows: desktopShows(tester),
            ),
            (glances: 1, shows: "a review beside harbor's PRs"),
          );
        },
      );

      testWidgets("when pier_docs#12's badge is Shift+clicked, "
          "then its page on GitHub shows at a glance over the review (A807).", (
        tester,
      ) async {
        await openWide(tester);

        await shiftClick(tester, badgeInBar(12));

        expect(
          (glanced: glanced(tester), shows: desktopShows(tester)),
          (
            glanced:
                'https://github.com/pier-dev/pier_docs/issues/12 over the side panel',
            shows: "a review beside harbor's PRs",
          ),
        );
      });

      testWidgets(
        "when a mouse rests on pier_docs#12's badge in the bar, "
        'then its card names it with its repository, and says how it opens at a glance (A807).',
        (tester) async {
          await openWide(tester);

          await restOnBadge(tester, 12);

          expect(issueCardRead(tester), [
            'How a berth is booked in winter',
            'pier_docs#12 · open · 2 comments · 12 d',
            'guide',
            'Shift+click opens it at a glance',
          ]);
        },
      );

      testWidgets(
        "when #5602's review opens and its description comes to close pier_docs' #12 alone, "
        'then its bar names pier_docs#12 alone (A807).',
        (tester) async {
          await openWide(tester);

          backend.tellReview(closingReview(closes: [docsClosed]));
          await settle(tester);

          expect(badgesInBar(tester), 'pier_docs#12');
        },
      );
    },
  );

  group(
    "Given PR #5602's review in a panel 400 points wide, closing harbor's #4007 and #3410, #7 of tide, a project of yours, and #12 of pier_docs, a repository of none of your projects,",
    () {
      Future<void> openMore(WidgetTester tester) async {
        await openReview(
          tester,
          closingBackend(closes: [_tides, _schema, tidesClosed, docsClosed]),
          panel: 400,
        );
        await tester.tap(buttonIn(find.byType(PageBar), 'More'));
        await settle(tester);
      }

      testWidgets(
        'when ⋯ is clicked in its bar, '
        'then the two with no room there are its rows, each named with its repository (A807).',
        (tester) async {
          await openMore(tester);

          expect(
            (
              bar: badgesInBar(tester),
              more: menuItems(
                tester,
              ).where((item) => item.contains('#')).join(' / '),
            ),
            (
              bar: '#4007 #3410 closed',
              more:
                  'tide#7 The moon is a day late in March / pier_docs#12 How a berth is booked in winter',
            ),
          );
        },
      );

      testWidgets("when tide#7's row in ⋯ is clicked, "
          "then tide's issue stands in the review's place (A807).", (
        tester,
      ) async {
        await openMore(tester);

        await tester.tap(inMenu('tide#7 The moon is a day late in March'));
        await settle(tester);

        expect(desktopShows(tester), "#7 beside harbor's PRs");
      });

      testWidgets("when pier_docs#12's row in ⋯ is clicked, "
          "then its page on GitHub stands in the review's place (A807).", (
        tester,
      ) async {
        await openMore(tester);

        await tester.tap(
          inMenu('pier_docs#12 How a berth is booked in winter'),
        );
        await settle(tester);

        expect(
          desktopShows(tester),
          "https://github.com/pier-dev/pier_docs/issues/12 beside harbor's PRs",
        );
      });
    },
  );

  group(
    "Given harbor's PRs on the desktop, PR #1 closing harbor's #4007, #7 of tide, a project of yours, and #12 of pier_docs, a repository of none of your projects,",
    () {
      Future<void> showRow(WidgetTester tester) => startOnHarbor(
        tester,
        closingBackend(
          closes: null,
          pulls: [
            pr(1, days: 2, closes: [_tides, tidesClosed, docsClosed]),
          ],
        ),
        overrides: [pageWebProvider.overrideWithValue(siteWeb())],
      );

      testWidgets(
        'when its row shows, '
        'then its second line names each, those of another repository with its name (A807).',
        (tester) async {
          await showRow(tester);

          expect(
            rowRead(tester, 1)[1],
            '#1 · tolsen · [#4007][tide#7][pier_docs#12]',
          );
        },
      );

      testWidgets(
        "when tide#7's badge in the row is clicked, "
        "then tide's issue opens in tide's Issues, as a link to it does, not at a glance (A807).",
        (tester) async {
          await showRow(tester);

          await tester.tap(issueBadge(7));
          await settle(tester);

          expect(
            (
              glances: issueGlance.evaluate().length,
              shows: desktopShows(tester),
            ),
            (glances: 0, shows: "#7 in tide's Issues"),
          );
        },
      );

      testWidgets("when tide#7's badge in the row is Shift+clicked, "
          "then the issue shows at a glance over harbor's PRs (A807).", (
        tester,
      ) async {
        await showRow(tester);

        await shiftClick(tester, issueBadge(7));

        expect(
          (glances: issueGlance.evaluate().length, shows: desktopShows(tester)),
          (glances: 1, shows: "harbor's PRs"),
        );
      });

      testWidgets("when pier_docs#12's badge in the row is clicked, "
          "then its page on GitHub opens beside harbor's PRs (A807).", (
        tester,
      ) async {
        await showRow(tester);

        await tester.tap(issueBadge(12));
        await settle(tester);

        expect(
          desktopShows(tester),
          "https://github.com/pier-dev/pier_docs/issues/12 beside harbor's PRs",
        );
      });

      testWidgets(
        "when a mouse rests on tide#7's badge in the row, "
        'then its card names it with its repository, and says how it opens at a glance (A807).',
        (tester) async {
          await showRow(tester);

          await restOnBadge(tester, 7);

          expect(issueCardRead(tester), [
            'The moon is a day late in March',
            'tide#7 · open · no comments · 40 d',
            'Shift+click opens it at a glance',
          ]);
        },
      );
    },
  );

  group(
    "Given harbor's PRs on the desktop, PR #5602 closing harbor's #4007 and tide's #7, harbor having a #7 of its own,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = closingBackend(
          closes: [_tides, tidesClosed],
          pulls: [
            pr(5602, days: 127, closes: [_tides, tidesClosed]),
          ],
          says: '#7 asked for it. Fixes #4007.',
        )..tellIssue(MadeUp.harbor.id, _harborsSeven),
      );

      testWidgets("when harbor's #4007 is opened from the review's bar, "
          'then it says Closed by #5602 (A770).', (tester) async {
        await openReview(tester, backend);

        await clickBarBadge(tester, 4007);

        expect(
          (shows: desktopShows(tester), closedBy: _closedBy(tester)),
          (shows: "#4007 beside harbor's PRs", closedBy: 'Closed by #5602'),
        );
      });

      testWidgets("when tide's #7 is opened from the review's bar, "
          "then it says Closed by harbor#5602, by its repository (A807).", (
        tester,
      ) async {
        await openReview(tester, backend);

        await clickBarBadge(tester, 7);

        expect(
          (shows: desktopShows(tester), closedBy: _closedBy(tester)),
          (shows: "#7 beside harbor's PRs", closedBy: 'Closed by harbor#5602'),
        );
      });

      testWidgets(
        "when tide's #7 is opened from the review's bar and Closed by harbor#5602 clicked, "
        "then harbor's review stands there again, not tide's own #5602 (A807).",
        (tester) async {
          await openReview(tester, backend);
          await clickBarBadge(tester, 7);

          await tester.tap(find.textContaining('Closed by harbor#5602'));
          await settle(tester);

          expect(
            containerOf(tester).read(sidePanelProvider).code.review,
            HarborAsk.page,
          );
        },
      );

      testWidgets("when tide's #7 is clicked in the row of harbor's PR, "
          "then it says Closed by harbor#5602 in tide's Issues (A807).", (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        await tester.tap(issueBadge(7));
        await settle(tester);

        expect(
          (shows: desktopShows(tester), closedBy: _closedBy(tester)),
          (shows: "#7 in tide's Issues", closedBy: 'Closed by harbor#5602'),
        );
      });

      testWidgets("when tide's #7 is Shift+clicked in the row of harbor's PR, "
          'then it says Closed by harbor#5602 at a glance (A807).', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        await shiftClick(tester, issueBadge(7));

        expect(
          inGlance(find.textContaining('Closed by harbor#5602')),
          findsOneWidget,
        );
      });

      testWidgets(
        "when harbor's #7 is opened from the review's description, "
        "then nothing says a pull request closes it, as #5602 closes tide's (A807).",
        (tester) async {
          await openReview(tester, backend);

          await clickNumber(tester, '#7');

          expect(
            (shows: desktopShows(tester), closedBy: _closedBy(tester)),
            (shows: "#7 beside harbor's PRs", closedBy: null),
          );
        },
      );
    },
  );
}
