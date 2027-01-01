import 'dart:io';

import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_run.dart'
    show BackgroundRuns;
import 'package:ruddr_flutter/src/phone/bring_in_screen.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/code_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_history_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/phone/file_screen.dart';
import 'package:ruddr_flutter/src/phone/find_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/issue_screen.dart';
import 'package:ruddr_flutter/src/phone/live_page_screen.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/phone/project_screen.dart';
import 'package:ruddr_flutter/src/phone/roles_screen.dart';
import 'package:ruddr_flutter/src/phone/run_screen.dart';
import 'package:ruddr_flutter/src/phone/threads_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_filter.dart' show ChatFilter;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../phone/code_door_test.dart' show openBrief;
import '../phone/emergency_test.dart' show pushRetryFixScreen;
import '../phone/files_test.dart' show showFilesOnPhone;
import '../phone/live_page_test.dart' show openArtifact, showDesignPages;
import '../phone/menus_test.dart' show chooseInSheet, openDecisionMenu;
import '../phone/pair_with_pc_test.dart' show phoneKeepingNothing;
import '../phone/roles_screen_test.dart'
    show openNewChatsRoleIn, rolesScreen, templateScreen, yourReviewer;
import '../shell/decision_history_test.dart' show p8V3;
import '../shell/project_code_test.dart' show heldOnce, workRow;
import '../shell/projects_rail_test.dart' show projectView;
import 'agents_page_fixtures.dart' show TemplatesPage;
import 'app.dart';
import 'bring_in.dart';
import 'chat_find.dart' show chooseChatFind;
import 'decision_fixtures.dart';
import 'files_fixtures.dart';
import 'fixtures.dart';
import 'held_fixtures.dart' show HeldPage;
import 'in_background.dart' show clickLine, heldSheet, startPhoneOnHeld;
import 'issue_threads.dart' show backendOn;
import 'motion.dart' show settle;
import 'opened_runs.dart' show OpenedRuns, clickRun;
import 'page_fixtures.dart';
import 'pages.dart';
import 'pair_with_pc.dart';
import 'phone.dart';
import 'phone_decision.dart' show showPhoneDecision, tapAndSettle;
import 'phone_decision_fixtures.dart';
import 'phone_issues.dart' show openLocalDatabaseOnPhone, startOnIssuesPhone;
import 'review_fixtures.dart' show ReviewPage;
import 'reviews.dart' show openReviewOnPhone;
import 'semantics.dart' show doByName;
import 'templates.dart';
import 'thread_fixtures.dart';
import 'threads.dart' show startThreadedPhone;
import 'work_fixtures.dart';

class PhoneReaderScreen {
  const PhoneReaderScreen(this.type, this.open, {this.landmark});

  final Type type;
  final Future<void> Function(WidgetTester) open;

  /// Spoken text that distinguishes a state of a screen with several states.
  final String? landmark;
}

/// What the subagent was started for, which its screen is titled, and what the
/// command unfolded in the sheet was.
const _map = 'Map the review pane as built';
const _machines =
    'Tell me once the build machines take a run again, asking once an hour';

/// Each phone route, opened using the same app and fixtures as its feature tests.
final phoneReaderScreens = <PhoneReaderScreen>[
  PhoneReaderScreen(Home, (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
  }),
  PhoneReaderScreen(
    Home,
    (tester) => startOnKestrelPhone(tester, CodeWork.backend()),
    landmark: 'Overview',
  ),
  // The list's filter, open over it.
  PhoneReaderScreen(Home, (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await doByName(tester, ChatFilter.label);
  }, landmark: 'Group by project'),
  PhoneReaderScreen(PairWithPcScreen, _pair),
  PhoneReaderScreen(ScanScreen, _scan),
  PhoneReaderScreen(TypeItScreen, (tester) async {
    await _scan(tester);
    await tapAndSlide(tester, find.text('Type it instead'));
  }),
  PhoneReaderScreen(
    BringInScreen,
    (tester) => showBringInPageOnPhone(tester, BringInPage.backend()),
  ),
  PhoneReaderScreen(
    ChatScreen,
    (tester) => startThreadedPhone(tester, Threaded.backend()),
  ),
  // The chat's menu, open over it.
  PhoneReaderScreen(ChatScreen, (tester) async {
    await startThreadedPhone(tester, Threaded.backend());
    await doByName(tester, 'More');
  }, landmark: 'Archive'),
  PhoneReaderScreen(FindScreen, (tester) async {
    await startThreadedPhone(tester, Threaded.backend());
    await chooseChatFind(tester);
  }),
  // A subagent's run, which runs beside its agent's turn.
  PhoneReaderScreen(RunScreen, (tester) async {
    await startPhoneOnHeld(
      tester,
      HeldPage.backend(HeldPage.drawings(BackgroundRuns([HeldPage.map])))
        ..tellRun(
          OpenedRuns.drawings,
          OpenedRuns.running,
          items: OpenedRuns.itemsSoFar,
        ),
      chat: OpenedRuns.drawings,
    );
    await clickLine(tester, _map);
  }, landmark: _map),
  // The sheet of what an agent left running, a command unfolded in it.
  PhoneReaderScreen(ChatScreen, (tester) async {
    await startPhoneOnHeld(
      tester,
      OpenedRuns.withCommand(OpenedRuns.machines()),
      chat: OpenedRuns.desk,
    );
    await clickLine(tester, '8 commands running');
    final row = find.descendant(of: heldSheet, matching: find.text(_machines));
    await tester.ensureVisible(row);
    await tester.pump();
    await clickRun(tester, row);
  }, landmark: 'What it printed'),
  PhoneReaderScreen(ThreadsScreen, (tester) async {
    await startThreadedPhone(tester, Threaded.backend());
    await _followDoor(tester, PanelKind.threads);
  }),
  PhoneReaderScreen(PagesScreen, (tester) async {
    await _showPagesChat(tester);
    await _followDoor(tester, PanelKind.pages);
  }),
  PhoneReaderScreen(DecisionsScreen, (tester) async {
    await _showPagesChat(tester);
    await _followDoor(tester, PanelKind.decisions);
  }),
  PhoneReaderScreen(ChatCodeScreen, (tester) async {
    await openBrief(tester, CodeWork.backend());
    await _followDoor(tester, PanelKind.code);
  }),
  PhoneReaderScreen(PageScreen, (tester) async {
    await _showPagesChat(tester);
    await tapAndSettle(tester, find.text('Open page'));
  }),
  PhoneReaderScreen(LivePageScreen, (tester) async {
    await showDesignPages(tester, FakePageWeb());
    await openArtifact(tester);
  }),
  PhoneReaderScreen(
    DecisionScreen,
    (tester) => showPhoneDecision(
      tester,
      PhoneDecisionPage.backend(),
      PhoneDecisionPage.p13.id,
    ),
  ),
  PhoneReaderScreen(DecisionHistoryScreen, _history),
  PhoneReaderScreen(DecisionVersionScreen, (tester) async {
    await _history(tester);
    await tapAndSettle(tester, find.text('Show v2'));
  }),
  PhoneReaderScreen(
    ProjectScreen,
    (tester) => startOnIssuesPhone(tester, backendOn()),
  ),
  PhoneReaderScreen(
    IssueScreen,
    (tester) => openLocalDatabaseOnPhone(tester, backendOn()),
  ),
  PhoneReaderScreen(
    ReviewScreen,
    (tester) => openReviewOnPhone(tester, ReviewPage.backend()),
  ),
  PhoneReaderScreen(ReviewOnItsWayScreen, (tester) async {
    final (:backend, opens: _) = heldOnce();
    await startOnKestrelPhone(tester, backend);
    await tester.tap(projectView('Code'));
    await letPageSettle(tester);
    await tapAndSettle(tester, workRow('Brief'));
  }),
  PhoneReaderScreen(FilesFileScreen, (tester) async {
    await showFilesOnPhone(
      tester,
      CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: CodeFiles.files,
      ),
    );
    await openInTree(tester, ['ruddr_server', 'lib', 'hc', 'socket_path.dart']);
  }),
  PhoneReaderScreen(
    EmergencyScreen,
    (tester) => pushRetryFixScreen(
      tester,
      FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = 'ready',
    ),
  ),
  PhoneReaderScreen(RolesScreen, _roles),
  PhoneReaderScreen(TemplateScreen, _role),
  PhoneReaderScreen(TemplateScreen, (tester) async {
    await _roles(tester);
    await tapAndSettle(
      tester,
      find.descendant(of: rolesScreen, matching: find.text('Small team')),
    );
  }, landmark: '3 agents, each in its role'),
  PhoneReaderScreen(RoleInstructionsScreen, (tester) async {
    await _role(tester);
    await tapAndSettle(
      tester,
      find.descendant(of: templateScreen, matching: find.text('Edit')),
    );
  }),
];

/// Public phone screens each need an entry in the walk. ListScreen is the
/// shared frame inside several of those routes.
Set<String> phoneScreenTypes() {
  final declaration = RegExp(
    r'^class (Home|[A-Z]\w*Screen)\b',
    multiLine: true,
  );
  return {
    for (final file in Directory('lib/src/phone').listSync().whereType<File>())
      if (file.path.endsWith('.dart'))
        for (final match in declaration.allMatches(file.readAsStringSync()))
          if (match[1] != 'ListScreen') match[1]!,
  };
}

Future<void> _pair(WidgetTester tester) =>
    showPairingPhone(tester, phoneKeepingNothing(), scanner: StillScanner());

Future<void> _scan(WidgetTester tester) async {
  await _pair(tester);
  await tapAndSlide(tester, find.text('Scan the code'));
}

Future<void> _showPagesChat(WidgetTester tester) async {
  await startPhoneWithPage(tester, PagesPage.backend(), FakePageWeb());
  await showChat(tester, PagesPage.chat.id);
}

Future<void> _followDoor(WidgetTester tester, PanelKind kind) async {
  final door = tester.getSemantics(doorTo(kind));
  door.owner!.performAction(door.id, SemanticsAction.tap);
  await letPageSettle(tester);
}

Future<void> _history(WidgetTester tester) async {
  final p8 = DecisionsPage.p8;
  await showPhoneDecision(
    tester,
    DecisionsPage.backend(
      decisions: DecisionsPage.decisionsWith(
        p8.copyWith(latestVersion: 3, seenVersion: 3),
      ),
      views: {p8.id: p8V3()},
      versions: {
        (p8.id, 1): DecisionsPage.p8View,
        (p8.id, 2): DecisionsPage.p8Thread,
      },
    ),
    p8.id,
  );
  await openDecisionMenu(tester);
  await chooseInSheet(tester, 'History');
}

Future<void> _roles(WidgetTester tester) async {
  await openNewChatsRoleIn(
    tester,
    TemplatesPage.backend(bodies: {yourReviewer: TemplatesPage.reviewerBody}),
    project: Projects.pebbleSync.name,
  );
  await pickInRole(tester, 'Roles and teams…');
}

Future<void> _role(WidgetTester tester) async {
  await _roles(tester);
  await tester.tap(
    find.descendant(of: rolesScreen, matching: find.text('reviewer')),
  );
  await settle(tester);
}
