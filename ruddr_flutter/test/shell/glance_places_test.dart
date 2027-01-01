import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart'
    show IssueComment, IssueGlance;
import 'package:ruddr_flutter/src/model/thread.dart' show AgentMessage;
import 'package:ruddr_flutter/src/shell.dart' show Shell;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/github_door.dart' show GitHubDoor;
import 'package:ruddr_flutter/src/shell/issue_view.dart' show IssueBar;
import 'package:ruddr_flutter/src/shell/live_glance.dart' show LiveGlanceOver;
import 'package:ruddr_flutter/src/shell/live_pages.dart' show livePagesProvider;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageBar;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/project_work.dart'
    show CodeShows, codeShowsProvider;
import 'package:ruddr_flutter/src/shell/review_conversation.dart' show TalkCard;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;

import '../support/app.dart' show FakeFrame;
import '../support/calls.dart' show containerOf;
import '../support/captures.dart' show desktopDrawing;
import '../support/chat_menu.dart' show rightClick;
import '../support/check_logs.dart';
import '../support/code_cursor.dart' show clickWord, selectedIn;
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart' show MadeUp, Projects;
import '../support/glances.dart';
import '../support/issue_beside.dart';
import '../support/issues.dart';
import '../support/keys.dart' show findTip, tipSays;
import '../support/links.dart';
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_asks.dart' show HarborAsk, openPullFromRow;
import '../support/pull_checks.dart';
import '../support/pull_closes.dart';
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart' show openConversation;
import '../support/pull_says.dart';
import '../support/pull_says_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart' show readsSemantics;
import '../support/unposted.dart';
import '../support/way_back.dart' show desktopShows;
import '../support/work_fixtures.dart' show CodeWork, startOnKestrel;
import 'code_door_test.dart' show inPanel, openCodeDoor;
import 'project_code_test.dart' show openCode;
import 'review_github_threads_test.dart' show inGitHubCard, restOn;
import 'site_clicks_test.dart' show glanceBox, glanceButton, restOnGlanceEdge;
import 'up_one_level_test.dart' show pressEscape;

// Shift+click opens at a glance wherever a link or a door marked ↗ stands, over
// the pane it stands in, whatever that shows (live.md, *A Glance*; A808): each
// place here, and the chat's own words in glance_over_chat_test.dart.

/// harbor's PR #5602 and #5603, and its issue #6150, on GitHub.
const _harbor = 'https://github.com/harbor-dev/harbor';
const _pull = '$_harbor/pull/5602';

/// A tide table on the web.
final _tables = Uri.parse('https://tides.example/tables');

/// Longer than a pull request's address is waited for.
const _longerThanARead = Duration(seconds: 6);

/// The door to GitHub in the review's bar.
Finder get _doorInBar => inReview(
  find.descendant(
    of: find.byType(PageBar),
    matching: findTip(GitHubDoor.label),
  ),
);

/// The door to GitHub among what a row holds as the pointer rests on it.
Finder _doorIn(Finder row) =>
    find.descendant(of: row, matching: findTip(GitHubDoor.label));

void main() {
  readsSemantics();

  late OpenedLinks links;
  late FakePageWeb web;

  setUp(() {
    links = OpenedLinks();
    web = siteWeb();
  });

  group(
    "Given harbor's PRs on the desktop, PR #5602 closing #4007, its description naming #4007, #5603, a pull request of harbor's, and atlas-dev/atlas#12, of none of your projects,",
    () {
      Future<void> start(WidgetTester tester, {double? panel}) => startOnHarbor(
        tester,
        closingBackend(
          closes: [HarborPulls.issues[4007]!],
          says: 'Fixes #4007 after #5603, as atlas-dev/atlas#12 did.',
        ),
        overrides: [pageWebProvider.overrideWithValue(web), links.override],
        frame: FakeFrame(sideWidths: SideWidths(panel: panel)),
      );

      Future<void> startOnReview(WidgetTester tester, {double? panel}) async {
        await start(tester, panel: panel);
        await openPullFromRow(tester, 5602);
      }

      testWidgets(
        "when the pointer rests on #5602's row and its Open on GitHub is clicked with Shift, "
        "then GitHub's page of it stands at a glance over the PRs, and the browser opens nothing (A808).",
        (tester) async {
          await start(tester);
          await restOnPr(tester, 5602);
          await settle(tester);

          await shiftClick(tester, _doorIn(prRow(5602)));

          expect(
            (
              glanced: glanced(tester),
              shows: desktopShows(tester),
              browser: links.opened.length,
            ),
            (
              glanced: '$_pull over the chat area',
              shows: "harbor's PRs",
              browser: 0,
            ),
          );
        },
      );

      testWidgets(
        "when #5602's row is clicked with Shift, "
        "then GitHub's page of it stands at a glance over the PRs, its review not opened (A808).",
        (tester) async {
          await start(tester);

          await shiftClick(tester, faceIn(prRow(5602)));

          expect(
            (glanced: glanced(tester), shows: desktopShows(tester)),
            (glanced: '$_pull over the chat area', shows: "harbor's PRs"),
          );
        },
      );

      testWidgets(
        "when #5602's row is right-clicked and Open on GitHub in its menu clicked with Shift, "
        "then GitHub's page of it stands at a glance over the PRs (A808).",
        (tester) async {
          await start(tester);
          await rightClick(tester, prRow(5602));
          await settle(tester);

          await shiftClick(
            tester,
            find.descendant(of: rowMenu, matching: find.text('Open on GitHub')),
          );

          expect(glanced(tester), '$_pull over the chat area');
        },
      );

      testWidgets(
        "when #5602's review is opened, Open on GitHub in its bar is clicked with Shift, "
        "then GitHub's page of it stands at a glance over the side panel, the review under it (A808).",
        (tester) async {
          await startOnReview(tester);

          await shiftClick(tester, _doorInBar);

          expect(
            (
              glanced: glanced(tester),
              shows: desktopShows(tester),
              browser: links.opened.length,
            ),
            (
              glanced: '$_pull over the side panel',
              shows: "a review beside harbor's PRs",
              browser: 0,
            ),
          );
        },
      );

      testWidgets(
        "when #5602's review is opened in the narrowest panel, its bar's ⋯ too, and Open on GitHub in that is clicked with Shift, "
        'then the Glance stands whole inside the panel, under its head (A808).',
        (tester) async {
          await startOnReview(tester, panel: SideWidths.panelLeast);
          await tester.tap(
            inReview(
              find.descendant(
                of: find.byType(PageBar),
                matching: findTip('More'),
              ),
            ),
          );
          await settle(tester);

          await shiftClick(tester, find.text(GitHubDoor.label));

          final review = tester.getRect(theReview);
          final glance = tester.getRect(glanceBox);
          expect(
            (
              glanced: glanced(tester),
              inside: review.expandToInclude(glance) == review,
            ),
            (glanced: '$_pull over the side panel', inside: true),
          );
        },
      );

      testWidgets(
        "when #5602's review is given the window and Open on GitHub in its bar is clicked with Shift, and Escape pressed, "
        'then the Glance goes alone, the review still given the window (A808).',
        (tester) async {
          await startOnReview(tester);
          await tester.tap(findTip('Expand'));
          await settle(tester);

          await shiftClick(tester, _doorInBar);
          final over = glanced(tester);
          await pressEscape(tester);

          expect(
            (over: over, glanced: glanced(tester), shows: desktopShows(tester)),
            (
              over: '$_pull over the side panel',
              glanced: '',
              shows: "a review, given the window, over harbor's PRs",
            ),
          );
        },
      );

      testWidgets(
        "when #5602's review is opened, #4007 in its description is clicked with Shift, "
        'then the issue itself stands at a glance over the side panel (A808).',
        (tester) async {
          await startOnReview(tester);

          await shiftClickLink(
            tester,
            '#4007',
            within: find.byType(TalkCard).hitTestable(),
          );

          expect(glanced(tester), '#4007 over the side panel');
        },
      );

      testWidgets(
        "when #5602's review is opened, #5603 in its description is clicked with Shift, "
        "then GitHub's page of that pull request stands at a glance over the side panel, #5602's review under it (A808).",
        (tester) async {
          await startOnReview(tester);

          await shiftClickLink(
            tester,
            '#5603',
            within: find.byType(TalkCard).hitTestable(),
          );

          expect(
            (
              glanced: glanced(tester),
              review: containerOf(tester).read(sidePanelProvider).code.review,
            ),
            (
              glanced: '$_harbor/issues/5603 over the side panel',
              review: HarborAsk.page,
            ),
          );
        },
      );

      testWidgets(
        "when #5602's review is opened, atlas-dev/atlas#12 in its description is clicked with Shift, "
        "then GitHub's page of it stands at a glance over the side panel (A808).",
        (tester) async {
          await startOnReview(tester);

          await shiftClickLink(
            tester,
            'atlas-dev/atlas#12',
            within: find.byType(TalkCard).hitTestable(),
          );

          expect(
            glanced(tester),
            'https://github.com/atlas-dev/atlas/issues/12 over the side panel',
          );
        },
      );

      testWidgets(
        "when GitHub's page of #5602 is glanced at over its review and its Open as a tab is clicked, "
        "then it's a tab in the panel, as a click on a link there opens one, in the Glance's own view, loaded once (A808).",
        (tester) async {
          await startOnReview(tester);
          await shiftClick(tester, _doorInBar);
          final glance = web.sites.last;

          await restOnGlanceEdge(tester);
          await tester.tap(glanceButton(LiveGlanceOver.tabLabel));
          await letPageSettle(tester);

          expect(
            (
              glanced: glanced(tester),
              shows: desktopShows(tester),
              views: web.sites.length,
              loads: glance.loads.join(', '),
            ),
            (
              glanced: '',
              shows: "$_pull beside harbor's PRs",
              views: 1,
              loads: _pull,
            ),
          );
        },
      );

      testWidgets(
        "when GitHub's page of #5602 is glanced at over its review and the panel is closed, "
        'then the Glance goes with it, its view let go (A808).',
        (tester) async {
          await startOnReview(tester);
          await shiftClick(tester, _doorInBar);
          final glance = web.sites.last;

          containerOf(tester).read(sidePanelProvider.notifier).close();
          await letPageSettle(tester);

          expect(
            (glanced: glanced(tester), letGo: glance.disposed),
            (glanced: '', letGo: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review on its checks, one of them failed, "
    'when the mouse rests on it and its Open on GitHub is clicked with Shift, '
    'then its page stands at a glance over the side panel (A808).',
    (tester) async {
      await startWithPage(
        tester,
        MadeChecks.backend(MadeChecks.drawn),
        web,
        overrides: [links.override],
      );
      await openReviewExpanded(tester);
      await openChecks(tester);
      await restOn(tester, checkLine(MadeChecks.failedName));

      await shiftClick(
        tester,
        checkButton(MadeChecks.failedName, GitHubDoor.label),
      );

      expect(
        (glanced: glanced(tester), browser: links.opened.length),
        (glanced: '${MadeChecks.failedUrl} over the side panel', browser: 0),
      );
    },
  );

  testWidgets("Given PR #212's review on the log of a check that failed, "
      "when Open on GitHub in the log's head is clicked with Shift, "
      'then the check stands at a glance over the side panel (A808).', (
    tester,
  ) async {
    await startWithPage(
      tester,
      CheckLogs.backend(),
      web,
      size: checksWindow,
      overrides: [links.override],
    );
    await openReviewExpanded(tester);
    await openChecks(tester);
    await pressOn(tester, checkLine(CheckLogs.failed.name));

    await shiftClick(tester, logButton(GitHubDoor.label));

    expect(
      (glanced: glanced(tester), browser: links.opened.length),
      (glanced: '${CheckLogs.failed.url} over the side panel', browser: 0),
    );
  });

  testWidgets(
    "Given PR #212's review on picker.dart, tvaldez's comment from GitHub on its lines, "
    "when the pointer rests on the comment and its Open on GitHub is clicked with Shift, "
    'then the comment stands at a glance over the side panel (A808).',
    (tester) async {
      await startWithPage(
        tester,
        PullReview.backend(),
        web,
        overrides: [links.override],
      );
      await openReviewOnFile(tester, 'picker.dart');
      await restOn(
        tester,
        inGitHubCard(
          find.textContaining(
            'Why return when the model is picked already?',
            findRichText: true,
          ),
        ),
      );

      await shiftClick(
        tester,
        inGitHubCard(find.bySemanticsLabel(GitHubDoor.label)),
      );

      expect(
        (glanced: glanced(tester), browser: links.opened.length),
        (
          glanced: '${PullReview.url}#discussion_r501 over the side panel',
          browser: 0,
        ),
      );
    },
  );

  testWidgets(
    "Given PR #212's review on its Conversation, "
    "when the PR's number in Conversation's head is clicked with Shift, "
    "then GitHub's page of it stands at a glance over the side panel (A808).",
    (tester) async {
      await startWithPage(
        tester,
        PullReview.backend(),
        web,
        overrides: [links.override],
      );
      await openReviewExpanded(tester);
      await openConversation(tester);

      await shiftClick(tester, inReview(find.text('#212 on GitHub')));

      expect(
        (glanced: glanced(tester), browser: links.opened.length),
        (glanced: '${PullReview.url} over the side panel', browser: 0),
      );
    },
  );

  group("Given harbor's issues, Community open, #5983 closed by PR #5602,", () {
    Future<void> start(WidgetTester tester) async {
      await startOnIssues(
        tester,
        HarborIssues.backend(),
        overrides: [pageWebProvider.overrideWithValue(web), links.override],
      );
      await showIssueTab(tester, IssueTab.community);
      await settle(tester);
    }

    testWidgets(
      "when the pointer rests on #5983's row and its Open on GitHub is clicked with Shift, "
      "then GitHub's page of it stands at a glance over the issues (A808).",
      (tester) async {
        await start(tester);
        await restOnIssue(tester, 5983);

        await shiftClick(tester, _doorIn(issueRow(5983)));

        expect(
          (glanced: glanced(tester), browser: links.opened.length),
          (glanced: '$_harbor/issues/5983 over the chat area', browser: 0),
        );
      },
    );

    testWidgets("when #5602's badge in #5983's row is clicked with Shift, "
        "then GitHub's page of it stands at a glance over the issues (A808).", (
      tester,
    ) async {
      await start(tester);

      await shiftClick(tester, inIssueRow(5983, find.text('#5602')));

      expect(
        (glanced: glanced(tester), shows: desktopShows(tester)),
        (glanced: '$_pull over the chat area', shows: "harbor's Issues"),
      );
    });
  });

  testWidgets(
    "Given harbor's #6021 beside Release notes, which works on it, "
    "when Open on GitHub in the issue's bar is clicked with Shift, "
    "then GitHub's page of it stands at a glance over the side panel, under the issue's bar (A808).",
    (tester) async {
      await startOnReleaseNotes(
        tester,
        backendGiven(HarborIssues.cliFlag, worksOn: HarborAsk.releaseNotes.id),
        overrides: [pageWebProvider.overrideWithValue(web), links.override],
      );
      await clickOpenIssue(tester);

      await shiftClick(tester, inIssueBar(GitHubDoor.label));

      expect(
        (
          glanced: glanced(tester),
          under:
              tester.getRect(glanceBox).top >
              tester.getRect(find.byType(IssueBar)).bottom,
          browser: links.opened.length,
        ),
        (
          glanced: '$_harbor/issues/6021 over the side panel',
          under: true,
          browser: 0,
        ),
      );
    },
  );

  testWidgets(
    "Given harbor's #6021 beside Release notes, which works on it, quayside's comment on it linking a tide table, "
    'when the link is clicked with Shift, '
    'then the table stands at a glance over the side panel (A808).',
    (tester) async {
      final issue = HarborIssues.glanceOf(HarborIssues.cliFlag);
      await startOnReleaseNotes(
        tester,
        backendGiven(HarborIssues.cliFlag, worksOn: HarborAsk.releaseNotes.id)
          ..tellIssue(
            MadeUp.harbor.id,
            IssueGlance(
              number: issue.number,
              title: issue.title,
              url: issue.url,
              post: issue.post,
              comments: [
                IssueComment(
                  id: 602101,
                  login: 'quayside',
                  at: HarborIssues.ago(const Duration(hours: 20)),
                  body: 'See [the tables]($_tables).',
                ),
              ],
              login: issue.login,
              chat: HarborAsk.releaseNotes.id,
            ),
          ),
        overrides: [pageWebProvider.overrideWithValue(web)],
      );
      await clickOpenIssue(tester);

      await shiftClickLink(tester, 'the tables');

      expect(glanced(tester), '$_tables over the side panel');
    },
  );

  testWidgets(
    "Given harbor's Unposted, your review of PR #5602 waiting there, "
    "when its row is clicked with Shift, "
    "then GitHub's page of the pull request stands at a glance over the list (A808).",
    (tester) async {
      await startOnHarbor(
        tester,
        HarborUnposted.backend(waits: [HarborUnposted.review]),
        overrides: [pageWebProvider.overrideWithValue(web), links.override],
      );
      await chooseTab(tester, 'Unposted');

      await shiftClick(tester, unpostedRow(HarborUnposted.review.number));

      expect(
        (glanced: glanced(tester), shows: desktopShows(tester)),
        (
          glanced:
              '$_harbor/pull/${HarborUnposted.review.number} over the chat area',
          shows: "harbor's PRs",
        ),
      );
    },
  );

  testWidgets(
    "Given kestrel's Work, a chat's review of harbor's PR #479 in it, "
    'when its row is clicked with Shift, '
    "then GitHub's page of the pull request stands at a glance over Work, its review not opened (A808).",
    (tester) async {
      await startOnKestrel(
        tester,
        SaidPull.backend(FourPulls.all),
        web: web,
        overrides: [links.override],
      );
      await openCode(tester);

      await shiftClick(
        tester,
        find.textContaining('in Safari', findRichText: true),
      );

      expect(
        (glanced: glanced(tester), shows: desktopShows(tester)),
        (
          glanced: '$_harbor/pull/479 over the chat area',
          shows: "kestrel's Code",
        ),
      );
    },
  );

  testWidgets(
    "Given kestrel's Work, its row of PR #479 clicked with Shift, the server yet to say its address, "
    "when Files is shown in Work's place and the address comes, "
    'then nothing opens over Files (A808).',
    (tester) async {
      final says = Completer<void>();
      await startOnKestrel(
        tester,
        SaidPull.backend(FourPulls.all)..reviewsHeld = says.future,
        web: web,
        overrides: [links.override],
      );
      await openCode(tester);
      await shiftClick(
        tester,
        find.textContaining('in Safari', findRichText: true),
      );

      containerOf(tester)
          .read(codeShowsProvider(Projects.kestrel.id).notifier)
          .show(CodeShows.files);
      await letPageSettle(tester);
      says.complete();
      await letPageSettle(tester);

      expect(
        (glanced: glanced(tester), shows: desktopShows(tester)),
        (glanced: '', shows: "kestrel's Files"),
      );
    },
  );

  testWidgets(
    "Given kestrel's Work, its row of PR #479 clicked with Shift, the server yet to say its address, "
    "when Files is shown in Work's place and the address doesn't come in time, "
    'then no review opens beside Files (A808).',
    (tester) async {
      final says = Completer<void>();
      await startOnKestrel(
        tester,
        SaidPull.backend(FourPulls.all)..reviewsHeld = says.future,
        web: web,
        overrides: [links.override],
      );
      await openCode(tester);
      await shiftClick(
        tester,
        find.textContaining('in Safari', findRichText: true),
      );

      containerOf(tester)
          .read(codeShowsProvider(Projects.kestrel.id).notifier)
          .show(CodeShows.files);
      await letPageSettle(tester);
      await tester.pump(_longerThanARead);
      await letPageSettle(tester);

      expect(desktopShows(tester), "kestrel's Files");
    },
  );

  testWidgets(
    "Given kestrel's Work, its row of PR #479 clicked with Shift, the server yet to say its address, "
    "when Files is shown in Work's place, then Work again, and the address comes, "
    'then nothing opens over Work (A808).',
    (tester) async {
      final says = Completer<void>();
      await startOnKestrel(
        tester,
        SaidPull.backend(FourPulls.all)..reviewsHeld = says.future,
        web: web,
        overrides: [links.override],
      );
      await openCode(tester);
      await shiftClick(
        tester,
        find.textContaining('in Safari', findRichText: true),
      );

      final code = containerOf(
        tester,
      ).read(codeShowsProvider(Projects.kestrel.id).notifier);
      code.show(CodeShows.files);
      await letPageSettle(tester);
      code.show(CodeShows.work);
      await letPageSettle(tester);
      says.complete();
      await letPageSettle(tester);

      expect(
        (glanced: glanced(tester), shows: desktopShows(tester)),
        (glanced: '', shows: "kestrel's Code"),
      );
    },
  );

  testWidgets(
    "Given Design pages' Code beside it, its review of harbor's PR #479 there, "
    "when its row is clicked with Shift and the Glance's Open as a tab is clicked, "
    "then GitHub's page of the pull request is a tab of Design pages' (A808).",
    (tester) async {
      await startOnKestrel(
        tester,
        SaidPull.backend(FourPulls.all),
        web: web,
        overrides: [links.override],
      );
      await openCodeDoor(tester, CodeWork.designPages.id);
      await shiftClick(
        tester,
        inPanel(find.textContaining('in Safari', findRichText: true)),
      );

      await restOnGlanceEdge(tester);
      await tester.tap(glanceButton(LiveGlanceOver.tabLabel));
      await letPageSettle(tester);

      expect(
        (
          shows: desktopShows(tester),
          tabs: [
            for (final tab in containerOf(
              tester,
            ).read(livePagesProvider).of(CodeWork.designPages.id))
              '${tab.url}',
          ].join(', '),
        ),
        (
          shows: '$_harbor/pull/479 beside Design pages',
          tabs: '$_harbor/pull/479',
        ),
      );
    },
  );

  group(
    "Given Release notes' thread The berth path, its agent's reply linking a tide table,",
    () {
      final thread = ChatThread(
        id: const ChatThreadId(1),
        chat: HarborAsk.releaseNotes.id,
        number: 1,
        topic: 'The berth path',
        openedAt: HarborIssues.ago(const Duration(hours: 2)),
        replies: 1,
        lastAt: HarborIssues.ago(const Duration(hours: 1)),
        lastByAgent: true,
      );

      /// Opens it in the side panel, or, with [lane], in the lane a window with
      /// room for one stands Threads in.
      Future<void> openThread(WidgetTester tester, {required bool lane}) async {
        await startOnReleaseNotes(
          tester,
          HarborIssues.backend(
            chatThreads: {
              HarborAsk.releaseNotes.id: [thread],
            },
            threadItems: {
              thread.id: [
                AgentMessage(
                  id: 'r1',
                  at: HarborIssues.ago(const Duration(hours: 1)),
                  text: 'See [the tables]($_tables).',
                ),
              ],
            },
          ),
          window: lane ? const Size(2000 * Shell.zoom, 990) : desktopDrawing,
          overrides: [pageWebProvider.overrideWithValue(web)],
        );
        containerOf(tester)
            .read(sidePanelProvider.notifier)
            .openThread(HarborAsk.releaseNotes.id, thread.id);
        await settle(tester);
        // Its reply comes as the panel reads it, and rises in.
        await settle(tester);
      }

      testWidgets(
        'when it stands in the side panel and the link is clicked with Shift, '
        'then the table stands at a glance over the side panel (A808).',
        (tester) async {
          await openThread(tester, lane: false);

          await shiftClickLink(tester, 'the tables');

          expect(glanced(tester), '$_tables over the side panel');
        },
      );

      testWidgets(
        "when it stands in Threads' lane and the link is clicked with Shift, "
        'then the table stands at a glance over the lane (A808).',
        (tester) async {
          await openThread(tester, lane: true);

          await shiftClickLink(tester, 'the tables');

          expect(glanced(tester), "$_tables over Threads' lane");
        },
      );
    },
  );

  testWidgets(
    'Given Shell P8 open beside Design pages, its context linking a tide table, '
    'when the link is clicked with Shift, '
    'then the table stands at a glance over the side panel, the decision under it (A808).',
    (tester) async {
      final backend = PagesPage.backend()
        ..tellView(
          DecisionsPage.p8.id,
          DecisionView(
            version: 1,
            blocks: [
              const DecisionBlock(id: 'q', text: DecisionsPage.p8Question),
              DecisionBlock(id: 'ctx', text: 'See [the tables]($_tables).'),
              const DecisionBlock(id: 'A', title: 'Docked'),
              const DecisionBlock(id: 'B', title: 'Its own window'),
            ],
          ),
        );
      await startWithPage(tester, backend, web);
      containerOf(
        tester,
      ).read(sidePanelProvider.notifier).open(DecisionsPage.p8.id);
      await letPageOpen(tester);

      await shiftClickLink(tester, 'the tables');

      expect(
        (glanced: glanced(tester), shows: desktopShows(tester)),
        (
          glanced: '$_tables over the side panel',
          shows: 'P8 beside Design pages',
        ),
      );
    },
  );

  testWidgets(
    "Given your note's thread open on the decisions page beside Design pages, its agent's reply linking a tide table, "
    'when the link is clicked with Shift, '
    'then the table stands at a glance over the side panel, the page under it (A808).',
    (tester) async {
      final backend = PagesPage.backend(
        view: AgentPageView(
          page: PagesPage.id,
          version: 1,
          file: PagesPage.file,
          thread: [
            PagesPage.note,
            PageEntry(
              kind: PageEntryKind.reply,
              at: DateTime(2026, 11, 6, 14, 3),
              id: 'n2',
              note: 'n1',
              words: 'See [the tables]($_tables).',
            ),
          ],
        ),
      );
      await startWithPage(tester, backend, web);
      await openPageIn(tester, shows: const PageNoteShows('n1'));

      await shiftClickLink(tester, 'the tables');

      expect(glanced(tester), '$_tables over the side panel');
    },
  );

  testWidgets(
    "Given PR #212's review on picker.dart, line 42's first word clicked, "
    "when line 43's is clicked with Shift, "
    'then the selection widens to there, and nothing opens at a glance (A808).',
    (tester) async {
      await startWithReview(tester, PullReview.backend());
      await openReviewOnFile(tester, 'picker.dart');
      final first = ReviewPage.pickerAtHead[41];
      final second = ReviewPage.pickerAtHead[42];
      await clickWord(tester, reviewCode, first, first.trim().split(' ').first);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await clickWord(
        tester,
        reviewCode,
        second,
        second.trim().split(' ').first,
      );
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await letPageSettle(tester);

      expect(
        (
          lines: selectedIn(tester, reviewCode).split('\n').length,
          glanced: glanced(tester),
        ),
        (lines: 2, glanced: ''),
      );
    },
  );

  group("Given PR #212's review given the window, on its Conversation,", () {
    Future<void> startOnConversation(WidgetTester tester) async {
      await startWithPage(
        tester,
        PullReview.backend(),
        web,
        overrides: [links.override],
      );
      await openReviewExpanded(tester);
      await openConversation(tester);
    }

    testWidgets(
      "when the mouse's middle button is clicked on Open on GitHub in its bar with Shift, "
      'then the pull request opens in the browser, as without it, and nothing at a glance (A808).',
      (tester) async {
        await startOnConversation(tester);

        await shiftMiddleClick(tester, _doorInBar);

        expect(
          (
            browser: [for (final (url, _) in links.opened) '$url'].join(', '),
            glanced: glanced(tester),
          ),
          (browser: PullReview.url, glanced: ''),
        );
      },
    );

    testWidgets(
      "when the mouse's middle button is clicked on its number with Shift, "
      'then the pull request opens in the browser, as without it, and nothing at a glance (A808).',
      (tester) async {
        await startOnConversation(tester);

        await shiftMiddleClick(tester, inReview(find.text('#212 on GitHub')));

        expect(
          (
            browser: [for (final (url, _) in links.opened) '$url'].join(', '),
            glanced: glanced(tester),
          ),
          (browser: PullReview.url, glanced: ''),
        );
      },
    );
  });

  testWidgets("Given PR #212's review beside its chat, "
      'when the pointer rests on Open on GitHub in its bar, '
      'then its tip says so, and after it "Shift+click: at a glance" (A808).', (
    tester,
  ) async {
    await startWithReview(tester, PullReview.backend());
    await openReviewDocked(tester);

    await restOn(tester, _doorInBar);

    expect(
      tipSays(_doorInBar, GitHubDoor.label, keys: GitHubDoor.glancesLabel),
      findsOneWidget,
    );
  });

  testWidgets(
    'Given Release notes in a desktop window narrowed to the phone, its agent linking a tide table, '
    'when the link is clicked with Shift, '
    'then the table opens on its own screen, as a click opens it, and nothing at a glance (A808).',
    (tester) async {
      await startOnReleaseNotes(
        tester,
        HarborIssues.backend(
          threads: {
            HarborAsk.releaseNotes.id: [
              AgentMessage(
                id: 'links',
                at: HarborIssues.ago(const Duration(hours: 1)),
                text: 'See [the tables]($_tables).',
              ),
            ],
          },
        ),
        window: const Size(420 * Shell.zoom, 900),
        overrides: [pageWebProvider.overrideWithValue(web)],
      );

      await shiftClickLink(tester, 'the tables');

      expect(
        (
          glanced: glanced(tester),
          site: containerOf(tester).read(sidePanelProvider).webShown,
        ),
        (glanced: '', site: _tables),
      );
    },
  );
}
