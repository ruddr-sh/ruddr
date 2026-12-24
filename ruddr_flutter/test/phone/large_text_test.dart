import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/goals.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/model/machine.dart'
    show UsageWindow, UsageWindowKind;
import 'package:ruddr_flutter/src/model/review.dart' show ReviewClose;
import 'package:ruddr_flutter/src/model/work.dart' show WorkWaits;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../fidelity/pages_test.dart' show twoNotesBackend;
import '../fidelity/phone_decision_test.dart' show showP13Answer, showP13Option;
import '../fidelity/phone_projects_test.dart'
    show pumpProjects, showFieldNotebook;
import '../shell/agent_card_test.dart' show openRoles;
import '../shell/codex_subscription_add_test.dart'
    show codexLogin, codexMain, codexWeek, withCodex;
import '../shell/message_chip_border_test.dart' show reply;
import '../shell/not_in_plan_test.dart' show stoppedOn;
import '../shell/project_code_test.dart' show openReviewed;
import '../shell/projects_rail_test.dart' show projectView;
import '../shell/team_test.dart' show withMember;
import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/bring_in.dart';
import '../support/changes_fixtures.dart';
import '../support/chat_filter.dart';
import '../support/chat_menu.dart';
import '../support/chat_terminals.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart' show lookThrough;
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
import '../support/phone_send_notes.dart' show openPageOnPhone, pageWithNotes;
import '../support/new_project_fixtures.dart';
import '../support/picker_fixtures.dart';
import '../support/project_terminals.dart';
import '../support/pull_checks.dart';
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
import '../support/threads.dart';
import '../support/unposted.dart';
import '../support/work_fixtures.dart';
import 'agent_sheet_test.dart' show openSheet;
import 'centre_asks_captures_test.dart' show askDelete;
import 'demo_root_test.dart' show openOnPairing, tryTheDemo;
import 'emergency_test.dart' show emergency, pushRetryFixScreen;
import 'files_test.dart' show showFilesOnPhone;
import 'not_in_plan_test.dart' as stopped show showPhone;
import 'page_screen_test.dart' show openAtQuestion, openFromCard;
import 'pause_steps_test.dart' show pullOnPhone;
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

/// Opens a new chat, its agent's card open.
Future<void> showNewChat(WidgetTester tester) async {
  await showHomeWalked(tester);
  await chooseNewChat(tester);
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
          waitsUntil: DateTime(2026, 11, 7, 20, 55),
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

/// Opens a page, two notes on it waiting to go together.
Future<void> showPageWithNotesToSend(WidgetTester tester) => openPageOnPhone(
  tester,
  PagesPage.backend(row: PagesPage.together, view: pageWithNotes(2)),
);

/// Opens a chat's Pages.
Future<void> showPages(WidgetTester tester) async {
  await startPhoneWithPage(tester, twoNotesBackend(), FakePageWeb());
  await showChat(tester, PagesPage.chat.id);
  await openPages(tester);
}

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

/// Opens a review's list.
Future<void> showReview(WidgetTester tester) =>
    openReviewOnPhone(tester, ReviewPage.backend());

/// Opens a review's code.
Future<void> showReviewCode(WidgetTester tester) async {
  await showReview(tester);
  await openOnPhone(tester, 'picker.dart');
}

/// Opens a review's tests, by file.
Future<void> showReviewTests(WidgetTester tester) =>
    openTestsOnPhone(tester, BoardTests.backend());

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

/// What [told] says is wrong, without of what or by how much.
String kindOf(String told) => told.split(RegExp(': | by ')).first;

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

    testWidgets('when a new chat opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showNewChat);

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

    testWidgets('when Pause all is held, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPausing);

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

    testWidgets('when a page opens, two notes on it waiting to go, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPageWithNotesToSend);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's Pages open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPages);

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

    testWidgets('when a review opens on its list, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showReview);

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

    testWidgets('when a new chat opens, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showNewChat);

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

    testWidgets('when Pause all is held, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPausing);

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
        'then all of it but the head of its sheet can be read and used.', (
      tester,
    ) async {
      final told = await unreadableByWidth(tester, showPageQuestion);

      expect(told, {
        412: [
          'cut in its height: Threads',
          'cut in its height: 1 of 1',
          'cut in its height: Waits on you',
        ],
        360: [
          'cut in its height: Threads',
          'cut in its height: 1 of 1',
          'cut in its height: Waits on you',
        ],
      });
    });

    testWidgets('when a page opens with its notes, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPageThreads);

      expect(told, isEmpty);
    });

    testWidgets('when a page opens, two notes on it waiting to go, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPageWithNotesToSend);

      expect(told, isEmpty);
    });

    testWidgets("when a chat's Pages open, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showPages);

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

    testWidgets('when a review opens on its list, '
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showReview);

      expect(told, isEmpty);
    });

    testWidgets(
      "when a review's code opens, "
      'then all of it but its lines, which stand over each other, can be read and used.',
      (tester) async {
        final told = await unreadableByWidth(tester, showReviewCode);

        expect(
          [for (final lines in told.values) lines.toSet().map(kindOf).toSet()],
          [
            {'over each other'},
            {'over each other'},
          ],
        );
      },
    );

    testWidgets("when a review's tests show, "
        'then all of it can be read and used.', (tester) async {
      final told = await unreadableByWidth(tester, showReviewTests);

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

    testWidgets(
      "when What's new opens over Home, "
      'then all of it but its head and its foot, 360 px wide, can be read and used.',
      (tester) async {
        final told = await unreadableByWidth(tester, showWhatsNew);

        expect(
          {
            for (final MapEntry(key: width, value: lines) in told.entries)
              width: [...lines.map(kindOf)],
          },
          {
            360: ['A RenderFlex overflowed', 'broken in a word'],
          },
        );
      },
    );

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

    testWidgets(
      'when the demo is tried, '
      "then all of it but the demo's own words, 360 px wide, can be read and used.",
      (tester) async {
        final told = await unreadableByWidth(tester, showDemo);

        expect(told, {
          360: ['broken in a word: This is a demo with made-up data'],
        });
      },
    );
  });
}
