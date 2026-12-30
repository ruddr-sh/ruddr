import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionState;
import 'package:ruddr_flutter/src/model/goals.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/model/machine.dart'
    show UsageWindow, UsageWindowKind;
import 'package:ruddr_flutter/src/model/review.dart'
    show ReviewClose, ReviewCommitDiff, ReviewFile;
import 'package:ruddr_flutter/src/model/work.dart' show WorkWaits;
import 'package:ruddr_flutter/src/model/page.dart' show PagesStyle;
import 'package:ruddr_flutter/src/shell/context_donut.dart' show ContextDonut;
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show CardOn;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/new_team.dart' show TeamRowView;
import 'package:ruddr_flutter/src/widgets/count_pill.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyph;
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart'
    show GlideScrollView;

import '../fidelity/handbrake_test.dart' show showAllPausedOnPhone;
import '../fidelity/pages_styles_test.dart' as gallery show showOnPhone;
import '../fidelity/pages_test.dart' show twoNotesBackend;
import '../fidelity/phone_decision_test.dart' show showP13Answer, showP13Option;
import '../fidelity/phone_projects_test.dart'
    show pumpProjects, showFieldNotebook;
import '../shell/agent_card_test.dart' show openRoles;
import '../shell/codex_subscription_add_test.dart'
    show codexLogin, codexMain, codexWeek, withCodex;
import '../shell/message_chip_border_test.dart' show reply;
import '../shell/not_in_plan_test.dart' show stoppedOn;
import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_notes_test.dart' show waitingBackend;
import '../shell/project_code_test.dart' show openReviewed;
import '../shell/page_threads_one_view_captures_test.dart' show review;
import '../shell/projects_rail_test.dart' show projectView;
import '../shell/review_github_threads_captures_test.dart' show answered;
import '../shell/team_test.dart' show withMember;
import '../shell/decision_history_test.dart' show p8AtV2;
import '../support/agents_page_fixtures.dart';
import '../support/answered_fixtures.dart';
import '../support/app.dart';
import '../support/big_review.dart';
import '../support/bring_in.dart';
import '../support/changes_fixtures.dart';
import '../support/chat_filter.dart';
import '../support/chat_menu.dart';
import '../support/chat_terminals.dart';
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart' show lookThrough;
import '../support/issues.dart' show HarborIssues;
import '../support/large_text.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pause_steps_fixtures.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/phone_head_fixtures.dart';
import '../support/phone_issues.dart'
    show openLocalDatabaseOnPhone, startOnIssuesPhone;
import '../support/phone_send_notes.dart' show openPageOnPhone, pageWithNotes;
import '../support/new_project_fixtures.dart';
import '../support/picker_fixtures.dart';
import '../support/project_terminals.dart';
import '../support/pull_checks.dart';
import '../support/pull_asks.dart' show HarborAsk, clickInSheet, inAskSheet;
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart' show PullReview;
import '../support/quiet_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/review_tests_fixtures.dart' show BoardTests;
import '../support/review_tests_view.dart' show openTestsOnPhone;
import '../support/reviews.dart';
import '../support/routines.dart'
    show openRoutines, startPhoneOnOverview, startPhoneOnRoutines;
import '../support/routines_fixtures.dart' show ProjectRoutinesPage;
import '../support/semantics.dart';
import '../support/state_strip.dart';
import '../support/templates.dart';
import '../support/terminal.dart' show terminalShows;
import '../support/thread_fixtures.dart';
import '../support/thread_cards.dart' show fieldOf, gitHubCardIn;
import '../support/threads.dart';
import '../support/unposted.dart';
import '../support/work_fixtures.dart';
import 'agent_sheet_test.dart' show openSheet;
import 'centre_asks_captures_test.dart' show askDelete;
import 'compaction_test.dart' as context show openOnPhone;
import 'demo_root_test.dart' show openOnPairing, tryTheDemo;
import 'emergency_test.dart' show emergency, onScreen, pushRetryFixScreen;
import 'feedback_test.dart' show tapSendFeedbackInMachine;
import 'file_threads_test.dart' show openFileThreads;
import 'files_test.dart' show showFilesOnPhone;
import 'not_in_plan_test.dart' as stopped show showPhone;
import 'page_notes_test.dart' show n1OnPhone, n4OnPhone;
import 'menus_test.dart' show chooseInSheet, openDecisionMenu;
import 'page_screen_test.dart' show openAtQuestion, openFromCard, risingLineOf;
import 'pause_steps_test.dart' show pullOnPhone, tapPauseAll;
import 'review_github_threads_test.dart' show sheetGitHubThread;
import 'review_list_test.dart' show withFiveFiles;
import 'review_phone_captures_test.dart' show phoneBackend, showCommits;
import 'review_phone_test.dart' show line42, phoneThreads;
import 'review_pull_captures_test.dart' show drafted;
import 'review_pull_test.dart' show postAtFoot;
import 'roles_screen_captures_test.dart' show showRoles;
import 'roles_screen_test.dart' show on, rolesScreen;
import 'team_test.dart' show openTeamSheet;
import 'whats_new_test.dart' show startWith;

// The phone's screens at larger text (A496): at 130 %, Android's Largest
// before 14, and at 200 %, the phone's most, every word stands whole on its
// line or ends in …, none over another, and every button is in reach, on a
// phone as wide as the drawings' and on one 360 px wide ([unreadable]). The
// phone has no Settings and no R's menu to walk (go-to-market/p1 A).

/// How tall a phone's keyboard stands.
const keyboardTall = 336.0;

/// Opens Home, its chats listed.
Future<void> showHomeWalked(WidgetTester tester) => showPhone(
  tester,
  FakeBackend(machine: MachineDrawn.pc, chats: ChatState.chats),
);

/// Opens Home's Focus.
Future<void> showFocus(WidgetTester tester) async {
  await showHomeWalked(tester);
  await lookThrough(tester, 'Focus');
}

/// Opens the filter's sheet over Home.
Future<void> showFilter(WidgetTester tester) async {
  await showHomeWalked(tester);
  await openFilter(tester);
}

/// Opens Home in Projects, on a project.
Future<void> showProject(WidgetTester tester) async {
  await pumpProjects(tester);
  await showFieldNotebook(tester);
}

/// Opens a project's Overview, its agents, one of them a team, over a
/// routine with a long name.
Future<void> showOverview(WidgetTester tester) => startPhoneOnOverview(
  tester,
  FakeBackend(chats: TeamState.atRest, routines: [ProjectRoutinesPage.stores]),
  project: Projects.larch.id,
);

/// Opens Machine's sheet.
Future<void> showMachine(WidgetTester tester) async {
  await showHomeWalked(tester);
  await openMachineSheet(tester);
}

/// Opens Send feedback's form, from Machine's foot.
Future<void> showFeedback(WidgetTester tester) async {
  await showHomeWalked(tester);
  await tapSendFeedbackInMachine(tester);
}

/// Opens Providers' sheet.
Future<void> showProviders(WidgetTester tester) async {
  await showPhone(tester, FakeBackend(machine: ProvidersDrawn.machine));
  await openProvidersSheet(tester);
}

/// Opens Providers' sheet, a Codex subscription in it on a plan that its
/// week can't be combined by.
Future<void> showProvidersApart(WidgetTester tester) async {
  UsageWindow week(double used, {required String plan}) => codexWeek(
    used,
    plan: plan,
    resetsAt: MachinePage.readAt.add(const Duration(days: 12)),
    readAt: MachinePage.readAt,
  );
  final main = week(40, plan: 'Plus');
  await showPhone(
    tester,
    FakeBackend(
      machine: withCodex(
        codexReadAt: MachinePage.readAt,
        codexWindows: [main],
        codexSubscriptions: [
          codexMain(main),
          codexLogin('Second', id: 4, week: week(10, plan: 'Pro 200')),
        ],
      ),
    ),
  );
  await openProvidersSheet(tester);
}

/// Opens Providers' sheet, both of Claude's subscriptions out of their week.
Future<void> showProvidersOut(WidgetTester tester) async {
  await showPhone(
    tester,
    FakeBackend(machine: PlansDrawn.machineWith(PlansDrawn.bothOut)),
  );
  await openProvidersSheet(tester);
}

/// Opens a new chat, its agent's card open.
Future<void> showNewChat(WidgetTester tester) async {
  await showHomeWalked(tester);
  await chooseNewChat(tester);
  await settle(tester);
}

/// Sends a new chat's first message, its card folding away.
Future<void> showNewChatSent(WidgetTester tester) async {
  await showNewChat(tester);
  await sendFromComposer(tester, 'Next: the empty state for Search.');
  await settle(tester);
}

/// Opens Bring in.
Future<void> showBringIn(WidgetTester tester) =>
    showBringInPageOnPhone(tester, BringInPage.backend());

/// Opens a chat, its team and its doors under its bar.
Future<void> showWalkedChat(WidgetTester tester) async {
  await showPhone(
    tester,
    PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
  );
  await showChat(tester, PhoneHead.alone.id);
}

/// Opens a chat's team, a member of it held by a usage limit until Saturday.
Future<void> showTeam(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await openTeamSheet(
    tester,
    row: 'Search · Larch',
    chats: withMember(
      TeamState.atRest,
      TeamState.reviewer.copyWith(
        interruption: Interruption(
          cause: InterruptionCause.usageLimit,
          since: DateTime(2026, 11, 6, 14, 20),
          nextTryAt: DateTime(2026, 11, 7, 21),
          window: UsageWindowKind.week,
          waitsFor: LimitWait.room,
        ),
      ),
    ),
  );
}

/// Opens Pause all's sheet, five of sixteen agents at work.
Future<void> showPausing(WidgetTester tester) => pullOnPhone(
  tester,
  PauseStepsPage.running,
  size: phoneDrawing,
  backend: PauseStepsPage.backend,
);

/// Opens what Pause all asks first, five of sixteen agents at work.
Future<void> showPauseAsks(WidgetTester tester) =>
    tapPauseAll(tester, PauseStepsPage.running, size: phoneDrawing);

/// Opens a chat's menu.
Future<void> showChatMenu(WidgetTester tester) async {
  await showWalkedChat(tester);
  await tester.tap(headerMenu);
  await settle(tester);
}

/// Opens Home, a chat stopped on a model its plan leaves out.
Future<void> showStopped(WidgetTester tester) =>
    stopped.showPhone(tester, stoppedOn('GPT-6 Luna'));

/// Opens the chat stopped so, its card in it.
Future<void> showStoppedChat(WidgetTester tester) async {
  await showStopped(tester);
  await showChat(tester, PickerPage.designPages.id);
}

/// Opens a chat whose reply names another chat, as its chip.
Future<void> showChips(WidgetTester tester) async {
  await showPhone(
    tester,
    FakeBackend(
      chats: TeamState.atRest,
      threads: {
        TeamState.search.id: [
          reply(
            'chip',
            30,
            "I had the cause of chat 1's stuck history wrong earlier.\n"
                'The fix has passed review and is waiting to land.',
          ),
        ],
      },
    ),
  );
  await showChat(tester, TeamState.search.id);
}

/// Opens an agent's card, over its chat.
Future<void> showAgentCard(WidgetTester tester) async {
  await showPhone(tester, FakeBackend(chats: ChatState.chats));
  await showChat(tester, ChatState.search.id);
  await openSheet(tester);
}

/// Opens a chat's context, over its chat.
Future<void> showContext(WidgetTester tester) async {
  final search = CompactionState.searchAtRest(
    tokens: 31200,
    window: 600000,
    ended: DateTime(2026, 11, 6, 15, 20),
    warmUntil: DateTime(2026, 11, 6, 16, 20),
    autoCompact: true,
  );
  await context.openOnPhone(
    tester,
    FakeBackend(chats: CompactionState.withChat(search)),
    now: DateTime(2026, 11, 6, 15, 21),
    row: 'Search · Larch',
  );
  await tester.tap(find.byType(ContextDonut));
  await settle(tester);
}

/// Opens a chat's threads.
Future<void> showThreads(WidgetTester tester) async {
  await startThreadedPhone(tester, Threaded.backend());
  await goThrough(tester, PanelKind.threads);
  await settle(tester);
}

/// Opens where a chat's things stand.
Future<void> showState(WidgetTester tester) async {
  await showRound2OnPhone(tester, QuietPage.backend());
  await openState(tester);
}

/// Opens a decision's question.
Future<void> showQuestion(WidgetTester tester) => showPhoneDecision(
  tester,
  PhoneDecisionPage.backend(),
  PhoneDecisionPage.p13.id,
);

/// Opens a decision's first option.
Future<void> showOption(WidgetTester tester) async {
  await showQuestion(tester);
  await showP13Option(tester, pages: 1);
}

/// Opens your answer to a decision, being written.
Future<void> showAnswer(WidgetTester tester) async {
  await showQuestion(tester);
  await showP13Answer(tester);
}

/// Opens a page, its question in its sheet.
Future<void> showPageQuestion(WidgetTester tester) =>
    openAtQuestion(tester, FakePageWeb(), backend: twoNotesBackend());

/// Opens a page, its notes in its sheet.
Future<void> showPageThreads(WidgetTester tester) =>
    openFromCard(tester, FakePageWeb());

/// Opens a page's threads, yours on two of them waiting for Send notes.
Future<void> showThreadsToSend(WidgetTester tester) async {
  await startPhoneWithPage(
    tester,
    waitingBackend(),
    webWith(n4: n4OnPhone, n1: n1OnPhone),
  );
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await backToTheList(tester);
}

/// Opens a page, two notes on it waiting to go together.
Future<void> showPageWithNotesToSend(WidgetTester tester) => openPageOnPhone(
  tester,
  PagesPage.backend(row: PagesPage.together, view: pageWithNotes(2)),
);

/// Opens a chat's Decisions, two of them waiting.
Future<void> showDecisions(WidgetTester tester) async {
  await startPhoneWithPage(tester, KestrelPages.backend(), FakePageWeb());
  await showChat(tester, DecisionsPage.designPages.id);
  await goThrough(tester, PanelKind.decisions);
  await settle(tester);
}

/// Opens a chat's Pages.
Future<void> showPages(WidgetTester tester) async {
  await startPhoneWithPage(tester, twoNotesBackend(), FakePageWeb());
  await showChat(tester, PagesPage.chat.id);
  await openPages(tester);
}

/// Opens a chat's Pages as a gallery.
Future<void> showGallery(WidgetTester tester) =>
    gallery.showOnPhone(tester, Brightness.light, PagesStyle.gallery);

/// Opens a project's pull requests.
Future<void> showPullRequests(WidgetTester tester) async {
  await startOnHarborPhone(tester, HarborPulls.backend(HarborPulls.all));
}

/// Opens what you haven't posted on a project's pull requests.
Future<void> showUnpostedReviews(WidgetTester tester) async {
  await startOnHarborPhone(
    tester,
    HarborUnposted.backend(waits: HarborUnposted.reviews),
  );
  await chooseTab(tester, 'Unposted');
}

/// Opens a project's issues.
Future<void> showIssues(WidgetTester tester) =>
    startOnIssuesPhone(tester, HarborIssues.backend());

/// Opens an issue, its comments under it.
Future<void> showIssue(WidgetTester tester) =>
    openLocalDatabaseOnPhone(tester, HarborIssues.backend());

/// Opens what you haven't posted on a project's issues.
Future<void> showUnpostedReplies(WidgetTester tester) async {
  await startOnIssuesPhone(
    tester,
    HarborUnposted.backend(waits: HarborUnposted.replies),
  );
  await chooseTab(tester, 'Unposted');
}

/// Opens a review's list.
Future<void> showReview(WidgetTester tester) =>
    openReviewOnPhone(tester, ReviewPage.backend());

/// Opens a review's threads, one of them resolved.
Future<void> showReviewThreads(WidgetTester tester) async {
  await openReviewOnPhone(tester, review());
  await tester.tap(phoneThreads);
  await letPageSettle(tester);
}

/// Opens a review's code.
Future<void> showReviewCode(WidgetTester tester) async {
  await showReview(tester);
  await openOnPhone(tester, 'picker.dart');
}

/// Opens your note's thread over a review's code.
Future<void> showReviewThread(WidgetTester tester) async {
  await openReviewOnPhone(tester, phoneBackend());
  await openOnPhone(tester, 'picker.dart');
  await putAtTopOf(tester, phoneCode, line42);
  await tester.tap(phoneText(line42.trimLeft()));
  await letPageSettle(tester);
}

/// Opens a review's tests, by file.
Future<void> showReviewTests(WidgetTester tester) =>
    openTestsOnPhone(tester, BoardTests.backend());

/// Opens a review's History, its newest commit open in it.
Future<void> showHistory(WidgetTester tester) async {
  await openReviewOnPhone(tester, ReviewPage.backend(review: withFiveFiles()));
  await tester.tap(inReviewList(find.text('Commits')));
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text('History')));
  await letPageSettle(tester);
}

/// Opens a review of a branch's 5,052 files on its Files.
Future<void> showLongReview(WidgetTester tester) =>
    openBigReviewOnPhone(tester, BigReview.backend());

/// Opens Post's sheet over a pull request's review.
Future<void> showPost(WidgetTester tester) async {
  await openReviewOnPhone(tester, drafted());
  await tester.tap(postAtFoot);
  await letPageSettle(tester);
}

/// Opens Delete's question over a chat.
Future<void> showDelete(WidgetTester tester) =>
    askDelete(tester, Brightness.light);

/// Opens New team's sheet.
Future<void> showNewTeam(WidgetTester tester) async {
  await showAgentsPageOnPhone(tester, TemplatesPage.backend());
  await chooseNewChat(tester);
  await settle(tester);
  await openRoles(tester);
  await pickInRole(tester, 'Small team');
  await settle(tester);
}

/// Opens New project's sheet.
Future<void> showNewProject(WidgetTester tester) async {
  await showAgentsPageOnPhone(tester, ProjectOfYourOwn.backend());
  await openNewProject(tester);
}

/// Opens an agent's screen, narrower than its readers need.
Future<void> showAgentsScreen(WidgetTester tester) => pushRetryFixScreen(
  tester,
  FakeBackend(
    chats: FailedState.atRest(FailedState.blocked),
    threads: {ChatState.retryFix.id: FailedState.thread},
  )..screens[ChatState.retryFix.id] = FailedState.screen,
);

/// Opens an agent's screen, your keys going to its terminal.
Future<void> showAgentsScreenTyped(WidgetTester tester) async {
  await showAgentsScreen(tester);
  await tester.tapAt(terminalShows(tester, emergency).center);
  await settle(tester);
}

/// Asks whether to send Ctrl+C, on an agent's screen.
Future<void> showCtrlCAsked(WidgetTester tester) async {
  await showAgentsScreen(tester);
  await tester.tap(onScreen(find.text('^C')));
  await settle(tester);
}

/// Opens a chat's Terminals, two in it.
Future<void> showChatsTerminals(WidgetTester tester) async {
  final chat = ChatState.search.id;
  await startPhoneOnTerminals(
    tester,
    FakeBackend(chats: ChatState.chats)
      ..addChatTerminal(
        ChatTerminal(
          address: 't-run',
          chat: chat,
          name: 'flutter run',
          startedAt: DateTime(2026, 12, 7, 13, 58),
        ),
      )
      ..addChatTerminal(
        ChatTerminal(
          address: 't-bash',
          chat: chat,
          name: 'bash',
          startedAt: DateTime(2026, 12, 7, 14, 2),
          unseen: true,
        ),
      ),
    chat: chat,
  );
  await tester.tap(terminalsDoor);
  await settle(tester);
}

/// Opens a project's Terminals.
Future<void> showProjectsTerminals(WidgetTester tester) async {
  await startPhoneOnFieldNotebook(
    tester,
    FieldNotebookTerminals.backend([
      FieldNotebookTerminals.flutterRun,
      FieldNotebookTerminals.bash,
      FieldNotebookTerminals.dartTest,
    ]),
  );
  await tester.tap(projectViewNamed('Terminals'));
  await settle(tester);
}

/// Opens Roles and teams.
Future<void> showRolesAndTeams(WidgetTester tester) =>
    showRoles(tester, Brightness.light);

/// Opens a role two chats are in.
Future<void> showRole(WidgetTester tester) async {
  await showRolesAndTeams(tester);
  await tester.tap(on(rolesScreen, find.text('reviewer')));
  await settle(tester);
}

/// Opens a chat's one routine, on its clock.
Future<void> showRoutine(WidgetTester tester) async {
  await startPhoneOnRoutines(
    tester,
    FakeBackend(chats: ChatState.chats, routines: [ProjectRoutinesPage.stores]),
    chat: ProjectRoutinesPage.stores.chat,
  );
  await openRoutines(tester);
}

/// Opens a chat whose agent is on a goal and a loop.
Future<void> showGoalAndLoop(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(chats: ChatState.atRest)
      ..setGoal(
        ChatState.search.id,
        goal: const ChatGoal(
          objective: 'Capture B with no search history, at both widths',
          state: GoalState.checking,
          checks: 1,
          actions: [GoalAction.clear],
        ),
        loop: ChatLoop(
          prompt: 'Check the nightly build and say what broke',
          since: DateTime(2026, 11, 6, 14, 30),
          everySeconds: 300,
          nextAt: DateTime(2026, 11, 6, 14, 40),
        ),
      ),
    clock: drawingClock(DateTime(2026, 11, 6, 14, 36)),
  );
  await showChat(tester, ChatState.search.id);
  await settle(tester);
}

/// Opens a review's checks.
Future<void> showChecks(WidgetTester tester) async {
  await openReviewOnPhone(tester, PullChecks.backend(PullChecks.drawn));
  await openChecks(tester);
}

/// Opens a project's work, a review closed as its PR merged, the agent's
/// answer to your note unread.
Future<void> showWork(WidgetTester tester) async {
  await startOnKestrelPhone(
    tester,
    CodeWork.backend(
      work: [
        CodeWork.pullClosed(
          ReviewClose.merged,
          title: PullReview.title,
          waits: WorkWaits.answer,
        ),
      ],
      review: PullReview.closedReview(),
      view: ReviewPage.viewOf([
        ReviewPage.note,
        ReviewPage.reply,
        PullReview.closeAs(ReviewClose.merged),
      ]),
    ),
  );
  await tester.tap(projectView('Code'));
  await letPageSettle(tester);
  await openReviewed(tester);
}

/// Opens a project's Files.
Future<void> showFiles(WidgetTester tester) => showFilesOnPhone(
  tester,
  CodeFiles.backend(
    chats: CodeWork.chats,
    worktrees: CodeFiles.worktrees,
    files: CodeFiles.files,
  ),
);

/// Opens What's new's sheet over Home.
Future<void> showWhatsNew(WidgetTester tester) =>
    startWith(tester, PageChanges.afterReopen, version: '1.1.0');

/// Opens every change since the first build.
Future<void> showAllChanges(WidgetTester tester) async {
  await showWhatsNew(tester);
  await tester.tap(find.text('All changes'));
  await settle(tester);
}

/// Opens Pair with your PC.
Future<void> showPairing(WidgetTester tester) => openOnPairing(tester);

/// Opens Scan the code.
Future<void> showScan(WidgetTester tester) async {
  await openOnPairing(tester);
  await tester.tap(find.text('Scan the code'));
  await settle(tester);
}

/// Opens the pairing's address and code, typed.
Future<void> showTypeIt(WidgetTester tester) async {
  await openOnPairing(tester);
  await tester.tap(find.text('Type it instead'));
  await settle(tester);
}

/// Opens the demo's Home.
Future<void> showDemo(WidgetTester tester) async {
  await openOnPairing(tester);
  await tryTheDemo(tester);
}

/// Opens a pull request's thread on GitHub, your reply in its box, over the keyboard.
Future<void> showGitHubReply(WidgetTester tester) async {
  await openReviewOnPhone(tester, answered());
  await tester.tap(threadsKey);
  await letPageSettle(tester);
  await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
  await letPageSettle(tester);
  await tester.enterText(
    fieldOf(gitHubCardIn(sheetGitHubThread)),
    'It returns so that a second pick of the same model keeps nothing.',
  );
  await raiseKeyboard(tester, keyboardTall);
  await letPageSettle(tester);
}

/// Opens your answer to a decision, over the keyboard.
Future<void> showAnswerOverKeyboard(WidgetTester tester) async {
  await showOption(tester);
  await raiseKeyboard(tester, keyboardTall);
  await settle(tester);
}

/// Opens a chat whose agent answered your notes on its review and on its
/// page, neither read.
Future<void> showAnswered(WidgetTester tester) async {
  final backend = AnsweredChat.backend(
    clock: Clock.fixed(DateTime(2026, 11, 6, 14, 3)),
  );
  backend.replyInPageNote(ReviewPage.id, 'n1', AnsweredChat.reviewReply);
  backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
  await showPhone(tester, backend);
  await showChat(tester, AnsweredChat.chat.id);
  await settle(tester);
}

/// Asks a new reviewer of a pull request, eight lines of it written, over the
/// keyboard.
Future<void> showAskOverKeyboard(WidgetTester tester) async {
  await startOnHarborPhone(tester, HarborAsk.backend());
  await pressRowLong(tester, 5602);
  await tapInRowMenu(tester, 'Ask an agent');
  await clickInSheet(tester, 'New reviewer');
  await tester.enterText(
    inAskSheet(find.byType(EditableText)),
    'One.\nTwo.\nThree.\nFour.\nFive.\nSix.\nSeven.\nEight.',
  );
  await raiseKeyboard(tester, keyboardTall);
  await settle(tester);
}

/// Sends a new chat's first message over the keyboard, its card folding
/// away in the room that leaves.
Future<void> showNewChatSentOverKeyboard(WidgetTester tester) async {
  await showNewChat(tester);
  await raiseKeyboard(tester, keyboardTall);
  await settle(tester);
  await sendFromComposer(tester, 'Next: the empty state for Search.');
  await settle(tester);
}

/// Opens a chat, a decision's card in it, its options listed.
Future<void> showDecisionCard(WidgetTester tester) async {
  await showPhone(
    tester,
    DecisionsPage.backend(
      threads: {
        DecisionsPage.designPages.id: [DecisionsPage.p8Card],
      },
    ),
  );
  await showChat(tester, DecisionsPage.designPages.id);
  await settle(tester);
}

/// Opens a decision's history, settled after your answer.
Future<void> showDecisionHistory(WidgetTester tester) async {
  await showPhoneDecision(
    tester,
    DecisionsPage.backend(
      decisions: DecisionsPage.decisionsWith(
        p8AtV2.copyWith(state: DecisionState.settled),
      ),
      views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
      versions: {(DecisionsPage.p8.id, 1): DecisionsPage.p8View},
    ),
    DecisionsPage.p8.id,
  );
  await openDecisionMenu(tester);
  await chooseInSheet(tester, 'History');
}

/// Opens a thread on a file's lines, the agent that answers it said at its
/// foot.
Future<void> showFileThread(WidgetTester tester) async {
  await openFileThreads(
    tester,
    CodeFiles.backend(
      chats: CodeWork.chats,
      worktrees: CodeFiles.worktrees,
      files: CodeFiles.files,
      notes: [CodeFiles.macNote],
    ),
  );
  await tapThenSettle(tester, fileThreadRow(CodeFiles.macNote.topic));
}

/// Opens a chat, its state's line under its bar.
Future<void> showStateLine(WidgetTester tester) async {
  final backend = QuietPage.backend();
  await showRound2OnPhone(tester, backend);
  await tellRound2(tester, backend, QuietPage.atRest);
}

/// Taps Resume all, every agent paused, which says to hold it.
Future<void> showHoldToResume(WidgetTester tester) async {
  await showAllPausedOnPhone(tester);
  await tester.tap(find.text('Resume all'));
  await settle(tester);
}

void main() {
  readsSemantics();

  group("Given the phone's text at 130 %,", () {
    setUp(() => setTextScaleOfPhone(largestBefore14));

    testWidgets('when Home shows, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showHomeWalked);

      expect(told, isEmpty);
    });

    testWidgets("when Home's Focus shows, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showFocus);

      expect(told, isEmpty);
    });

    testWidgets("when Home's filter opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showFilter);

      expect(told, isEmpty);
    });

    testWidgets('when a project shows on Home, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showProject);

      expect(told, isEmpty);
    });

    testWidgets("when a project's Overview opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showOverview);

      expect(told, isEmpty);
    });

    testWidgets("when Machine's sheet opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showMachine);

      expect(told, isEmpty);
    });

    testWidgets("when Send feedback's form opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showFeedback);

      expect(told, isEmpty);
    });

    testWidgets("when Providers' sheet opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showProviders);

      expect(told, isEmpty);
    });

    testWidgets("when Providers' sheet opens, a subscription apart in it, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showProvidersApart);

      expect(told, isEmpty);
    });

    testWidgets(
      "when Providers' sheet opens, each subscription out of its week, "
      'then all of it can be read and used.',
      (tester) async {
        final told = await unreadableByWidth(tester, showProvidersOut);

        expect(told, isEmpty);
      },
    );

    testWidgets('when a new chat opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showNewChat);

      expect(told, isEmpty);
    });

    testWidgets("when a new chat's first message is sent, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showNewChatSent);

      expect(told, isEmpty);
    });

    testWidgets('when Bring in opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showBringIn);

      expect(told, isEmpty);
    });

    testWidgets('when a chat with a team and every door opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showWalkedChat);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's team opens, one of it held until Saturday, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showTeam);

      expect(told, isEmpty);
    });

    testWidgets('when Pause all is tapped, '
        'then all of what it asks can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPauseAsks);

      expect(told, isEmpty);
    });

    testWidgets('when Pause all is held, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPausing);

      expect(told, isEmpty);
    });

    testWidgets('when every agent is paused, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAllPausedOnPhone);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's menu opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showChatMenu);

      expect(told, isEmpty);
    });

    testWidgets(
      'when Home shows a chat stopped on a model its plan leaves out, '
      'then all of it can be read and used.',
      (tester) async {
        final told = await unreadableByWidth(tester, showStopped);

        expect(told, isEmpty);
      },
    );

    testWidgets('when a chat stopped on a model its plan leaves out opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showStoppedChat);

      expect(told, isEmpty);
    });

    testWidgets('when a chat opens whose reply names another by its chip, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showChips);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's agent's card opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAgentCard);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's context opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showContext);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's threads open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showThreads);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's state opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showState);

      expect(told, isEmpty);
    });

    testWidgets('when a decision opens on its question, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showQuestion);

      expect(told, isEmpty);
    });

    testWidgets("when a decision's first option shows, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showOption);

      expect(told, isEmpty);
    });

    testWidgets('when your answer to a decision is written, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAnswer);

      expect(told, isEmpty);
    });

    testWidgets('when a page opens at its question, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPageQuestion);

      expect(told, isEmpty);
    });

    testWidgets('when a page opens with its notes, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPageThreads);

      expect(told, isEmpty);
    });

    testWidgets(
      "when a page's threads open, your notes waiting for Send notes, "
      'then all of it can be read and used.',
      (tester) async {
        final told = await unreadableByWidth(tester, showThreadsToSend);

        expect(told, isEmpty);
      },
    );

    testWidgets('when a page opens, two notes on it waiting to go, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPageWithNotesToSend);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's Decisions open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showDecisions);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's Pages open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPages);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's Pages open as a gallery, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showGallery);

      expect(told, isEmpty);
    });

    testWidgets("when a project's pull requests show, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPullRequests);

      expect(told, isEmpty);
    });

    testWidgets(
      "when what you haven't posted on a project's pull requests shows, "
      'then all of it can be read and used.',
      (tester) async {
        final told = await unreadableByWidth(tester, showUnpostedReviews);

        expect(told, isEmpty);
      },
    );

    testWidgets("when a project's issues show, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showIssues);

      expect(told, isEmpty);
    });

    testWidgets("when a project's issue opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showIssue);

      expect(told, isEmpty);
    });

    testWidgets("when what you haven't posted on a project's issues shows, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showUnpostedReplies);

      expect(told, isEmpty);
    });

    testWidgets('when a review opens on its list, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showReview);

      expect(told, isEmpty);
    });

    testWidgets("when a review's threads show, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showReviewThreads);

      expect(told, isEmpty);
    });

    testWidgets("when a review's code opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showReviewCode);

      expect(told, isEmpty);
    });

    testWidgets("when a review's tests show, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showReviewTests);

      expect(told, isEmpty);
    });

    testWidgets("when a review's History opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showHistory);

      expect(told, isEmpty);
    });

    testWidgets("when a review of a branch's 5,052 files opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showLongReview);

      expect(told, isEmpty);
    });

    testWidgets("when a review's thread opens over its code, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showReviewThread);

      expect(told, isEmpty);
    });

    testWidgets("when a review's commits show, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showCommits);

      expect(told, isEmpty);
    });

    testWidgets("when Post's sheet opens over a pull request's review, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPost);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's Delete asks, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showDelete);

      expect(told, isEmpty);
    });

    testWidgets("when an agent's screen opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAgentsScreen);

      expect(told, isEmpty);
    });

    testWidgets("when an agent's screen takes your keys, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAgentsScreenTyped);

      expect(told, isEmpty);
    });

    testWidgets("when an agent's screen asks whether to send Ctrl+C, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showCtrlCAsked);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's Terminals open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showChatsTerminals);

      expect(told, isEmpty);
    });

    testWidgets("when a project's Terminals open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showProjectsTerminals);

      expect(told, isEmpty);
    });

    testWidgets('when Roles and teams opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showRolesAndTeams);

      expect(told, isEmpty);
    });

    testWidgets('when a role opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showRole);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's routine opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showRoutine);

      expect(told, isEmpty);
    });

    testWidgets('when a chat with a goal and a loop opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showGoalAndLoop);

      expect(told, isEmpty);
    });

    testWidgets("when a review's checks open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showChecks);

      expect(told, isEmpty);
    });

    testWidgets("when a project's work shows, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showWork);

      expect(told, isEmpty);
    });

    testWidgets("when a project's Files open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showFiles);

      expect(told, isEmpty);
    });

    testWidgets("when New team's sheet opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showNewTeam);

      expect(told, isEmpty);
    });

    testWidgets("when New project's sheet opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showNewProject);

      expect(told, isEmpty);
    });

    testWidgets("when What's new opens over Home, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showWhatsNew);

      expect(told, isEmpty);
    });

    testWidgets("when every change opens from What's new, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAllChanges);

      expect(told, isEmpty);
    });

    testWidgets('when Pair with your PC shows, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPairing);

      expect(told, isEmpty);
    });

    testWidgets('when Scan the code is tapped, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showScan);

      expect(told, isEmpty);
    });

    testWidgets('when Type it instead is tapped, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showTypeIt);

      expect(told, isEmpty);
    });

    testWidgets('when the demo is tried, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showDemo);

      expect(told, isEmpty);
    });

    testWidgets("when a reply to GitHub's thread is written over the keyboard, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showGitHubReply);

      expect(told, isEmpty);
    });

    testWidgets("when a decision's option shows over the keyboard, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAnswerOverKeyboard);

      expect(told, isEmpty);
    });

    testWidgets('when a chat opens whose agent answered your notes, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAnswered);

      expect(told, isEmpty);
    });

    testWidgets('when you ask a new reviewer in eight lines over the keyboard, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAskOverKeyboard);

      expect(told, isEmpty);
    });

    testWidgets("when a new chat's first message is sent over the keyboard, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showNewChatSentOverKeyboard);

      expect(told, isEmpty);
    });

    testWidgets("when a chat opens on a decision's card, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showDecisionCard);

      expect(told, isEmpty);
    });

    testWidgets("when a decision's history opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showDecisionHistory);

      expect(told, isEmpty);
    });

    testWidgets("when a thread on a file's lines opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showFileThread);

      expect(told, isEmpty);
    });

    testWidgets("when a chat opens with its state's line, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showStateLine);

      expect(told, isEmpty);
    });

    testWidgets('when Resume all is tapped, which says to hold it, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showHoldToResume);

      expect(told, isEmpty);
    });
  });

  group("Given the phone's text at 200 %,", () {
    setUp(() => setTextScaleOfPhone(largestText));

    testWidgets('when Home shows, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showHomeWalked);

      expect(told, isEmpty);
    });

    testWidgets("when Home's Focus shows, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showFocus);

      expect(told, isEmpty);
    });

    testWidgets("when Home's filter opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showFilter);

      expect(told, isEmpty);
    });

    testWidgets('when a project shows on Home, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showProject);

      expect(told, isEmpty);
    });

    testWidgets("when a project's Overview opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showOverview);

      expect(told, isEmpty);
    });

    testWidgets("when Machine's sheet opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showMachine);

      expect(told, isEmpty);
    });

    testWidgets("when Send feedback's form opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showFeedback);

      expect(told, isEmpty);
    });

    testWidgets("when Providers' sheet opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showProviders);

      expect(told, isEmpty);
    });

    testWidgets("when Providers' sheet opens, a subscription apart in it, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showProvidersApart);

      expect(told, isEmpty);
    });

    testWidgets(
      "when Providers' sheet opens, each subscription out of its week, "
      'then all of it can be read and used.',
      (tester) async {
        final told = await unreadableByWidth(tester, showProvidersOut);

        expect(told, isEmpty);
      },
    );

    testWidgets('when a new chat opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showNewChat);

      expect(told, isEmpty);
    });

    testWidgets("when a new chat's first message is sent, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showNewChatSent);

      expect(told, isEmpty);
    });

    testWidgets('when Bring in opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showBringIn);

      expect(told, isEmpty);
    });

    testWidgets('when a chat with a team and every door opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showWalkedChat);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's team opens, one of it held until Saturday, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showTeam);

      expect(told, isEmpty);
    });

    testWidgets('when Pause all is tapped, '
        'then all of what it asks can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPauseAsks);

      expect(told, isEmpty);
    });

    testWidgets('when Pause all is held, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPausing);

      expect(told, isEmpty);
    });

    testWidgets('when every agent is paused, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAllPausedOnPhone);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's menu opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showChatMenu);

      expect(told, isEmpty);
    });

    testWidgets(
      'when Home shows a chat stopped on a model its plan leaves out, '
      'then all of it can be read and used.',
      (tester) async {
        final told = await unreadableByWidth(tester, showStopped);

        expect(told, isEmpty);
      },
    );

    testWidgets('when a chat stopped on a model its plan leaves out opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showStoppedChat);

      expect(told, isEmpty);
    });

    testWidgets('when a chat opens whose reply names another by its chip, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showChips);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's agent's card opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAgentCard);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's context opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showContext);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's threads open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showThreads);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's state opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showState);

      expect(told, isEmpty);
    });

    testWidgets('when a decision opens on its question, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showQuestion);

      expect(told, isEmpty);
    });

    testWidgets("when a decision's first option shows, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showOption);

      expect(told, isEmpty);
    });

    testWidgets('when your answer to a decision is written, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAnswer);

      expect(told, isEmpty);
    });

    testWidgets('when a page opens at its question, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPageQuestion);

      expect(told, isEmpty);
    });

    testWidgets('when a page opens with its notes, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPageThreads);

      expect(told, isEmpty);
    });

    testWidgets(
      "when a page's threads open, your notes waiting for Send notes, "
      'then all of it can be read and used.',
      (tester) async {
        final told = await unreadableByWidth(tester, showThreadsToSend);

        expect(told, isEmpty);
      },
    );

    testWidgets('when a page opens, two notes on it waiting to go, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPageWithNotesToSend);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's Decisions open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showDecisions);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's Pages open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPages);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's Pages open as a gallery, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showGallery);

      expect(told, isEmpty);
    });

    testWidgets("when a project's pull requests show, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPullRequests);

      expect(told, isEmpty);
    });

    testWidgets(
      "when what you haven't posted on a project's pull requests shows, "
      'then all of it can be read and used.',
      (tester) async {
        final told = await unreadableByWidth(tester, showUnpostedReviews);

        expect(told, isEmpty);
      },
    );

    testWidgets("when a project's issues show, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showIssues);

      expect(told, isEmpty);
    });

    testWidgets("when a project's issue opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showIssue);

      expect(told, isEmpty);
    });

    testWidgets("when what you haven't posted on a project's issues shows, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showUnpostedReplies);

      expect(told, isEmpty);
    });

    testWidgets('when a review opens on its list, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showReview);

      expect(told, isEmpty);
    });

    testWidgets("when a review's threads show, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showReviewThreads);

      expect(told, isEmpty);
    });

    testWidgets("when a review's code opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showReviewCode);

      expect(told, isEmpty);
    });

    testWidgets("when a review's tests show, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showReviewTests);

      expect(told, isEmpty);
    });

    testWidgets("when a review's History opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showHistory);

      expect(told, isEmpty);
    });

    testWidgets("when a review of a branch's 5,052 files opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showLongReview);

      expect(told, isEmpty);
    });

    testWidgets("when a review's thread opens over its code, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showReviewThread);

      expect(told, isEmpty);
    });

    testWidgets("when a review's commits show, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showCommits);

      expect(told, isEmpty);
    });

    testWidgets("when Post's sheet opens over a pull request's review, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPost);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's Delete asks, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showDelete);

      expect(told, isEmpty);
    });

    testWidgets("when an agent's screen opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAgentsScreen);

      expect(told, isEmpty);
    });

    testWidgets("when an agent's screen takes your keys, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAgentsScreenTyped);

      expect(told, isEmpty);
    });

    testWidgets("when an agent's screen asks whether to send Ctrl+C, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showCtrlCAsked);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's Terminals open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showChatsTerminals);

      expect(told, isEmpty);
    });

    testWidgets("when a project's Terminals open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showProjectsTerminals);

      expect(told, isEmpty);
    });

    testWidgets('when Roles and teams opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showRolesAndTeams);

      expect(told, isEmpty);
    });

    testWidgets('when a role opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showRole);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's routine opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showRoutine);

      expect(told, isEmpty);
    });

    testWidgets('when a chat with a goal and a loop opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showGoalAndLoop);

      expect(told, isEmpty);
    });

    testWidgets("when a review's checks open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showChecks);

      expect(told, isEmpty);
    });

    testWidgets("when a project's work shows, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showWork);

      expect(told, isEmpty);
    });

    testWidgets("when a project's Files open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showFiles);

      expect(told, isEmpty);
    });

    testWidgets("when New team's sheet opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showNewTeam);

      expect(told, isEmpty);
    });

    testWidgets("when New project's sheet opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showNewProject);

      expect(told, isEmpty);
    });

    testWidgets("when What's new opens over Home, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showWhatsNew);

      expect(told, isEmpty);
    });

    testWidgets("when every change opens from What's new, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAllChanges);

      expect(told, isEmpty);
    });

    testWidgets('when Pair with your PC shows, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPairing);

      expect(told, isEmpty);
    });

    testWidgets('when Scan the code is tapped, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showScan);

      expect(told, isEmpty);
    });

    testWidgets('when Type it instead is tapped, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showTypeIt);

      expect(told, isEmpty);
    });

    testWidgets('when the demo is tried, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showDemo);

      expect(told, isEmpty);
    });

    testWidgets("when a reply to GitHub's thread is written over the keyboard, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showGitHubReply);

      expect(told, isEmpty);
    });

    testWidgets("when a decision's option shows over the keyboard, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAnswerOverKeyboard);

      expect(told, isEmpty);
    });

    testWidgets('when a chat opens whose agent answered your notes, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAnswered);

      expect(told, isEmpty);
    });

    testWidgets('when you ask a new reviewer in eight lines over the keyboard, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showAskOverKeyboard);

      expect(told, isEmpty);
    });

    testWidgets("when a new chat's first message is sent over the keyboard, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showNewChatSentOverKeyboard);

      expect(told, isEmpty);
    });

    testWidgets("when a chat opens on a decision's card, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showDecisionCard);

      expect(told, isEmpty);
    });

    testWidgets("when a decision's history opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showDecisionHistory);

      expect(told, isEmpty);
    });

    testWidgets("when a thread on a file's lines opens, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showFileThread);

      expect(told, isEmpty);
    });

    testWidgets("when a chat opens with its state's line, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showStateLine);

      expect(told, isEmpty);
    });

    testWidgets('when Resume all is tapped, which says to hold it, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showHoldToResume);

      expect(told, isEmpty);
    });

    testWidgets("when a chat opens with a count on its Decisions' icon, "
        'then the count leaves some of the icon in sight.', (tester) async {
      await showWalkedChat(tester);

      final door = doorTo(PanelKind.decisions);
      final icon = tester.getRect(
        find.descendant(of: door, matching: find.byType(Glyph)).first,
      );
      final count = tester.getRect(
        find.descendant(of: door, matching: find.byType(CountPill)),
      );
      expect(
        count.contains(icon.topLeft) && count.contains(icon.bottomRight),
        isFalse,
      );
    });

    testWidgets(
      "when n4's thread opens in a page's sheet, on a phone tall enough to leave its element in sight, "
      "then the light line to its element rises from the thread's first line.",
      (tester) async {
        await openFromCard(tester, webWith(n4: n4OnPhone, n1: n1OnPhone));
        setWindowSize(tester, const Size(412, 1400));
        await letPageSettle(tester);

        await tester.tap(n4Row);
        await letPageSettle(tester);

        final first = tester.getRect(
          find.descendant(of: theSheet, matching: find.byType(CardOn)).first,
        );
        expect(
          risingLineOf(tester)?.start.dy,
          inInclusiveRange(first.top, first.bottom),
        );
      },
    );

    testWidgets(
      "when New team's sheet opens, the phone turns sideways and its first agent's row is scrolled to, "
      'then the row stands whole in sight.',
      (tester) async {
        await showNewTeam(tester);
        setWindowSize(tester, phoneSideways);
        await settle(tester);

        final row = find.byType(TeamRowView).first;
        await tester.ensureVisible(row);
        await settle(tester);

        final list = tester.getRect(
          find.ancestor(of: row, matching: find.byType(GlideScrollView)).first,
        );
        final stands = tester.getRect(row);
        expect(
          stands.top >= list.top - 1 && stands.bottom <= list.bottom + 1,
          isTrue,
        );
      },
    );
  });

  testWidgets(
    "Given a review's History at 100 %, a commit of five files open in it, "
    "when the phone's text grows to 200 %, "
    "then its files' names stand whole.",
    (tester) async {
      setTextScaleOfPhone(1);
      final review = withFiveFiles();
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(
          review: review,
          commitDiffs: [
            ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              files: [
                for (final path in review.commits.last.files)
                  ReviewFile(path: path, changes: const []),
              ],
            ),
          ],
        ),
      );
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('History')));
      await letPageSettle(tester);
      // Tall enough for the five files under the commit's words.
      setWindowSize(tester, const Size(412, 3000));
      await settle(tester);

      setTextScaleOfPhone(largestText);
      await settle(tester);

      expect(unreadable(tester), isEmpty);
    },
  );
}
