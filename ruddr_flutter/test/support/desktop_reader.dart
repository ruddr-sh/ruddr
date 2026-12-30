import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/shell/bring_in_view.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_find_view.dart';
import 'package:ruddr_flutter/src/shell/chat_terminals.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/files_view.dart';
import 'package:ruddr_flutter/src/shell/new_project.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/post_issue.dart' show PostIssueSheet;
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/project_menu.dart';
import 'package:ruddr_flutter/src/shell/providers_panel.dart'
    show AddSubscription;
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/rail_find.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/routines.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../shell/first_minutes_test.dart' show everyAgentMissing;
import '../shell/page_margin_test.dart' show twoNotesBackend, webWith;
import '../shell/post_issue_test.dart'
    show fidelityCard, kestrelOnGitHub, kestrelsNotes, openNotes, openPost;
import '../shell/project_menu_test.dart' show kestrelRow, rowMore;
import 'agents_page_fixtures.dart';
import 'app.dart';
import 'chat_filter.dart';
import 'chat_find.dart';
import 'chat_menu.dart';
import 'chat_terminals.dart';
import 'decision_fixtures.dart';
import 'decision_panel.dart';
import 'files_fixtures.dart';
import 'first_minutes.dart';
import 'fixtures.dart';
import 'held_fixtures.dart';
import 'in_background.dart';
import 'issue_beside.dart'
    show backendGiven, clickOpenIssue, startOnReleaseNotes;
import 'issues.dart';
import 'machine.dart';
import 'machine_fixtures.dart';
import 'motion.dart';
import 'new_project_fixtures.dart';
import 'page_fixtures.dart';
import 'pages.dart';
import 'project_terminals.dart';
import 'pull_asks.dart' show HarborAsk;
import 'pull_requests.dart';
import 'review_fixtures.dart';
import 'reviews.dart';
import 'routines.dart';
import 'routines_fixtures.dart';
import 'sign_in.dart';
import 'state_strip.dart' show restMouseOn;
import 'templates.dart';
import 'thread_fixtures.dart';
import 'threads.dart';
import 'work_fixtures.dart';

class DesktopReaderView {
  const DesktopReaderView(this.name, this.finder, this.open);

  final String name;
  final Finder Function() finder;
  final Future<void> Function(WidgetTester) open;
}

Future<void> readerChat(WidgetTester tester, {required bool open}) async {
  await showDesktop(tester, FakeBackend(chats: [ChatState.search]));
  if (open) await showChat(tester, ChatState.search.id);
  await settle(tester);
}

Future<void> openReaderRailFind(WidgetTester tester) async {
  await readerChat(tester, open: false);
  await tester.tap(iconButtonSaying('Find a chat'));
  await settle(tester);
}

Future<void> _newChat(WidgetTester tester) async {
  await readerChat(tester, open: false);
  await tapPlus(tester);
  await settle(tester);
}

Future<void> _review(WidgetTester tester) async {
  await startWithReview(tester, ReviewPage.backend());
  await openReviewDocked(tester);
  await showReviewList(tester);
}

Future<void> _file(WidgetTester tester) async {
  await showFilesOn(
    tester,
    CodeFiles.backend(
      chats: CodeWork.chats,
      worktrees: CodeFiles.worktrees,
      files: CodeFiles.files,
    ),
    FakePageWeb(),
  );
  await openInTree(tester, ['ruddr_server', 'lib', 'hc', 'socket_path.dart']);
}

Future<void> _page(WidgetTester tester) async {
  await startWithPage(tester, twoNotesBackend(), webWith());
  await openPageExpanded(tester);
  await openThreads(tester);
}

/// Providers, on Add a subscription.
Future<void> openAddSubscription(WidgetTester tester) async {
  await showDesktop(tester, FakeBackend(machine: MachinePage.drawn));
  await openProvidersPanel(tester, claudeMark);
  await tapInProviders(tester, addOn(tester, 'Claude'));
}

Future<void> openReaderChatMenu(WidgetTester tester) async {
  await readerChat(tester, open: true);
  await tester.tap(headerMenu);
  await settle(tester);
}

/// The desktop's root surfaces, including the two ways into a chat menu.
final desktopReaderViews = [
  DesktopReaderView(
    'Rail',
    () => find.byType(Rail),
    (tester) => readerChat(tester, open: false),
  ),
  DesktopReaderView(
    'Rail Find',
    () => find.byType(RailFindHead),
    openReaderRailFind,
  ),
  DesktopReaderView(
    'Chat',
    () => find.byType(ChatBody),
    (tester) => readerChat(tester, open: true),
  ),
  DesktopReaderView('Page and margin', () => find.byType(PageMargin), _page),
  DesktopReaderView(
    'Decision',
    () => find.byType(DecisionPane),
    (tester) =>
        showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id),
  ),
  DesktopReaderView('Review and file list', () => reviewList, _review),
  DesktopReaderView('File', () => filesCode, _file),
  DesktopReaderView('Roles and teams', () => rolesView, (tester) async {
    await showDesktop(tester, TemplatesPage.backend());
    await openRolesAndTeams(tester);
  }),
  DesktopReaderView('Machine', () => machinePanel, (tester) async {
    await showDesktop(tester, FakeBackend(machine: MachinePage.drawn));
    await openMachinePanel(tester, findGlyph(Glyphs.cpu));
  }),
  DesktopReaderView('Providers', () => providersPanel, (tester) async {
    await showDesktop(tester, FakeBackend(machine: MachinePage.drawn));
    await openProvidersPanel(tester, claudeMark);
  }),
  DesktopReaderView(
    'Add a subscription',
    () => find.byType(AddSubscription),
    openAddSubscription,
  ),
  DesktopReaderView('Post as an issue', () => find.byType(PostIssueSheet), (
    tester,
  ) async {
    await openNotes(tester, kestrelsNotes(kestrelOnGitHub));
    await openPost(tester, fidelityCard);
  }),
  DesktopReaderView('Bring in', () => find.byType(BringInView), (tester) async {
    await readerChat(tester, open: false);
    await tester.tap(railBringIn);
    await settle(tester);
  }),
  DesktopReaderView('New project dialog', () => find.byType(NewProjectSheet), (
    tester,
  ) async {
    await showDesktop(tester, ProjectOfYourOwn.backend());
    await openNewProject(tester);
  }),
  DesktopReaderView('New chat', () => newChatCard, _newChat),
  DesktopReaderView('Role menu', () => find.text('Roles and teams…'), (
    tester,
  ) async {
    await showDesktop(tester, TemplatesPage.backend());
    await openNewChatsRole(tester);
  }),
  DesktopReaderView('New team dialog', () => teamSheet, (tester) async {
    await showDesktop(tester, TemplatesPage.backend());
    await openNewTeam(tester, 'Small team');
  }),
  DesktopReaderView(
    'Chat menu from its button',
    () => chatMenu,
    openReaderChatMenu,
  ),
  DesktopReaderView('Chat context menu', () => chatMenu, (tester) async {
    await readerChat(tester, open: false);
    await rightClick(tester, railRowOf('Search'));
    await settle(tester);
  }),
  DesktopReaderView('Delete chat dialog', () => deleteSheet, (tester) async {
    await readerChat(tester, open: true);
    await chooseInChatMenu(tester, 'Delete…');
    await settle(tester);
  }),
  DesktopReaderView('First minutes', () => firstMinutes, (tester) async {
    final backend = notAnsweringYet();
    await startFirst(tester, backend);
    await answerWith(tester, backend, readingWith(missing: everyAgentMissing));
    await letItMove(tester);
  }),
  DesktopReaderView('Account menu', () => accountMenu, (tester) async {
    await showDesktop(tester, FakeBackend(machine: MachinePage.drawn));
    await clickAndSettle(tester, theR);
  }),
  DesktopReaderView(
    'Project menu from its button',
    () => find.byType(ProjectMenuPanel),
    (tester) async {
      await showDesktop(tester, CodeWork.backend());
      await showProject(tester, Projects.kestrel.id);
      await restMouseOn(tester, kestrelRow);
      await tester.tap(rowMore);
      await settle(tester);
    },
  ),
  DesktopReaderView(
    'Project context menu',
    () => find.byType(ProjectMenuPanel),
    (tester) async {
      await showDesktop(tester, CodeWork.backend());
      await showProject(tester, Projects.kestrel.id);
      await rightClick(tester, kestrelRow);
      await settle(tester);
    },
  ),
  DesktopReaderView('Chat filter', () => filterPanel, (tester) async {
    await showDesktop(tester, FakeBackend(chats: ChatState.atRest));
    await openFilter(tester);
  }),
];

/// Explicit entries for every project view keep a new tab from escaping the walk.
final projectReaderViews = <ProjectPage, DesktopReaderView>{
  ProjectPage.overview: _project(ProjectPage.overview),
  ProjectPage.decisions: _project(ProjectPage.decisions),
  ProjectPage.pages: _project(ProjectPage.pages),
  ProjectPage.notes: _project(ProjectPage.notes),
  ProjectPage.issues: DesktopReaderView(
    'Project Issues',
    () => find.byType(ProjectPageView),
    (tester) async {
      await showDesktop(tester, HarborIssues.backend());
      await showProject(tester, MadeUp.harbor.id, page: ProjectPage.issues);
    },
  ),
  ProjectPage.pullRequests: DesktopReaderView(
    'Project PRs',
    () => find.byType(ProjectPageView),
    (tester) async {
      await showDesktop(
        tester,
        HarborPulls.backend([HarborPulls.berthFixtures]),
      );
      await showProject(
        tester,
        MadeUp.harbor.id,
        page: ProjectPage.pullRequests,
      );
    },
  ),
  ProjectPage.code: _project(ProjectPage.code),
  ProjectPage.terminals: _project(ProjectPage.terminals),
};

DesktopReaderView _project(ProjectPage page) => DesktopReaderView(
  'Project ${page.label}',
  () => find.byType(ProjectPageView),
  (tester) async {
    await showDesktop(tester, CodeWork.backend());
    await showProject(tester, Projects.kestrel.id, page: page);
  },
);

/// The chat's side panel can show any of these views in the same place.
final panelReaderViews = <PanelKind, DesktopReaderView>{
  PanelKind.pages: DesktopReaderView('Chat Pages', () => pagesList, (
    tester,
  ) async {
    await startWithPage(tester, PagesPage.backend(), FakePageWeb());
    await goThrough(tester, PanelKind.pages);
  }),
  PanelKind.decisions: DesktopReaderView(
    'Chat Decisions',
    () => find.byType(ChatDecisions),
    (tester) async {
      await startWithPage(tester, PagesPage.backend(), FakePageWeb());
      await goThrough(tester, PanelKind.decisions);
    },
  ),
  PanelKind.threads: DesktopReaderView(
    'Chat Threads',
    () => threadsList,
    (tester) => showThreads(tester, Threaded.backend()),
  ),
  PanelKind.code: DesktopReaderView('Chat Code', () => find.byType(ChatCode), (
    tester,
  ) async {
    await showDesktop(tester, CodeWork.backend());
    await showChat(tester, CodeWork.designPages.id);
    await goThrough(tester, PanelKind.code);
  }),
  PanelKind.background: DesktopReaderView(
    'Chat In the background',
    () => heldPanel,
    (tester) async {
      final drawings = HeldPage.drawings(
        BackgroundRuns([HeldPage.map, ...HeldPage.three]),
      );
      await startOnHeld(
        tester,
        HeldPage.backend(drawings, subagentsAt: HeldPage.twoAt),
        chat: drawings.id,
      );
      await clickLine(tester, '3 commands running');
    },
  ),
  PanelKind.terminals: DesktopReaderView(
    'Chat Terminals',
    () => find.byType(TerminalsShows),
    (tester) async {
      await startOnTerminals(
        tester,
        FieldNotebookTerminals.backend([FieldNotebookTerminals.bash]),
        chat: FieldNotebookTerminals.bash.chat,
      );
      await openTerminals(tester);
    },
  ),
  PanelKind.routines: DesktopReaderView(
    'Chat Routines',
    () => find.byType(RoutinesShows),
    (tester) async {
      await startOnRoutines(
        tester,
        RoutinesPage.backend(),
        chat: RoutinesPage.marketing.id,
      );
      await goThrough(tester, PanelKind.routines);
    },
  ),
  PanelKind.issue: DesktopReaderView('Issue beside its chat', () => issueView, (
    tester,
  ) async {
    await startOnReleaseNotes(
      tester,
      backendGiven(HarborIssues.cliFlag, worksOn: HarborAsk.releaseNotes.id),
    );
    await clickOpenIssue(tester);
  }),
  PanelKind.find: DesktopReaderView(
    'Chat Find',
    () => find.byType(ChatFindView),
    (tester) async {
      await readerChat(tester, open: true);
      await openChatFind(tester);
    },
  ),
};

Future<void> dismissReaderMenu(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await settle(tester);
}

/// The chat area's route constructors are the desktop equivalent of the
/// phone's screens. The project and side-panel routes have their own enums.
Set<String> desktopChatAreaRoutes() {
  final source = File('lib/src/shell/chat_area.dart').readAsStringSync();
  final start = source.indexOf('final Widget view = switch');
  final end = source.indexOf('return ActsHere(', start);
  final routes = source.substring(start, end);
  final constructor = RegExp(r'\b(_?[A-Z]\w*(?:View|Screen|Pane))\(');
  return {for (final match in constructor.allMatches(routes)) match[1]!};
}
