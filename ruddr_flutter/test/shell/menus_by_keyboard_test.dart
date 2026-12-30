import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/account.dart' show SignedOut;
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind, RunsOn;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show LivePageRow;
import 'package:ruddr_flutter/src/shell/whats_new.dart' show WhatsNewSheet;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart' show HeaderChip;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/code_cursor.dart' show pathSegment;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/changes_fixtures.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/goals.dart';
import '../support/handover_fixtures.dart';
import '../support/key_stops.dart' show heardKeyed, pressOn, tabTo;
import '../support/keys.dart' show pressKey;
import '../support/menu_keys.dart';
import '../support/motion.dart';
import '../support/nested_code.dart';
import '../support/new_project_fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/picker_fixtures.dart';
import '../support/pull_requests.dart';
import '../support/repository_door.dart';
import '../support/selection.dart' show dragAcross;
import '../support/selection.dart' as words show rightClick;
import '../support/semantics.dart';
import '../support/sign_in.dart';
import '../support/templates.dart';
import '../support/work_fixtures.dart';
import 'agent_card_models_test.dart'
    show backendOn, claudeBeyondItsTabs, searchModels;
import 'agent_card_test.dart'
    show openAgents, openCard, openDesignPages, rowsOf;
import 'files_cursor_test.dart' show showNestedFile;
import 'files_test.dart' show showKestrelFiles;
import 'goal_box_test.dart' show click, openSearch;
import 'page_bar_test.dart' show openAtLeast;
import 'head_beside_page_test.dart'
    show clickPageTitle, eightSites, headButton, openBeside, openMoreTabs;
import 'project_menu_test.dart' show kestrelRow;
import 'project_rename_test.dart' show pebbleSyncRow;
import 'team_lines_test.dart' show clipboardOf;
import 'whats_new_test.dart' show startWith;

// Every menu of the desktop answers to the keyboard (A680): ↓ comes on each of
// its items once, whatever they are, a menu's own item, a button beside
// others, a row or an offer's button, as many as a screen reader can press in
// it. The rules themselves are in ../widgets/menu_keys_test.dart, the phone's
// sheets in ../phone/menus_by_keyboard_test.dart.

void main() {
  readsSemantics();

  testWidgets(
    "Given a chat's row in the rail, "
    'when its menu is walked by ↓, '
    "then the keyboard comes on New's three buttons and each item under them.",
    (tester) async {
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: ChatState.designPages.id,
      );
      await rightClick(tester, railRowOf('Triage'));
      await settle(tester);
      final pressable = pressableInMenu();

      final reached = await walkMenu(tester);

      expect(reached.take(4), [
        'New thread',
        'New page',
        'New terminal',
        'Rename',
      ]);
      expect(reached, unorderedEquals(pressable));
    },
  );

  group("Given kestrel's menu open from its row at the foot of Projects,", () {
    Future<void> open(WidgetTester tester) async {
      await showAgentsPage(tester, ProjectOfYourOwn.backend());
      await showProject(tester, Projects.pebbleSync.id);
      // A click on the open project's row unfolds the rest.
      await tester.tap(pebbleSyncRow);
      await settle(tester);
      await rightClick(tester, kestrelRow);
      await settle(tester);
    }

    testWidgets('when it is walked by ↓, '
        'then the keyboard comes on each of its items.', (tester) async {
      await open(tester);

      final reached = await walkMenu(tester);

      expect(reached, ['Rename…', 'Colour…', 'Archive', 'Delete…']);
    });

    testWidgets(
      'when a note opens over the window from its first item and ↓ is pressed, '
      'then the menu under the note stays on that item.',
      (tester) async {
        await open(tester);
        await pressInMenu(tester, LogicalKeyboardKey.arrowDown);

        await pressKey(
          tester,
          LogicalKeyboardKey.keyN,
          ctrl: true,
          shift: true,
        );
        await settle(tester);
        final notes = find.text('New note').evaluate().length;
        await pressInMenu(tester, LogicalKeyboardKey.arrowDown);

        expect(notes, 1);
        expect(litItems(tester), ['Rename…']);
      },
    );
  });

  testWidgets('Given Ruddr signed out, '
      "when the R's menu is walked by ↓, "
      "then the keyboard comes on the offer's button and on each item.", (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [ChatState.search],
        account: const SignedOut(),
      ),
      frame: FakeFrame(),
    );
    await settle(tester);
    await clickAndSettle(tester, theR);
    final pressable = pressableInMenu();

    final reached = await walkMenu(tester);

    expect(reached, contains('Start 7 days free'));
    expect(reached, unorderedEquals(pressable));
  });

  group('Given a new chat,', () {
    Future<void> open(WidgetTester tester) async {
      await showAgentsPage(
        tester,
        TemplatesPage.backend(),
        chat: ChatState.designPages.id,
      );
    }

    testWidgets(
      "when its card's Role is walked by ↓, "
      'then the keyboard comes on each role, each team and Roles and teams….',
      (tester) async {
        await open(tester);
        await openNewChatsRole(tester);
        final pressable = pressableInMenu();

        final reached = await walkMenu(tester);

        expect(reached.last, 'Roles and teams…');
        expect(reached, unorderedEquals(pressable));
      },
    );

    testWidgets(
      "when its project's menu is walked by ↓, "
      'then the keyboard comes on each project, No project and Another folder….',
      (tester) async {
        await open(tester);
        await tapPlus(tester);
        await settle(tester);
        await tester.tap(find.widgetWithText(HeaderChip, 'kestrel').first);
        await settle(tester);
        final pressable = pressableInMenu();

        final reached = await walkMenu(tester);

        expect(reached.skip(reached.length - 2), [
          'No project',
          'Another folder…',
        ]);
        expect(reached, unorderedEquals(pressable));
      },
    );

    testWidgets('when Another folder… is pressed by Enter and a path typed, '
        'then the keyboard is on no item, and Enter is for the path.', (
      tester,
    ) async {
      await open(tester);
      await tapPlus(tester);
      await settle(tester);
      await tester.tap(find.widgetWithText(HeaderChip, 'kestrel').first);
      await settle(tester);
      await pressInMenu(tester, LogicalKeyboardKey.arrowUp);

      await pressInMenu(tester, LogicalKeyboardKey.enter);
      tester.testTextInput.enterText('~/tide');
      await settle(tester);
      final on = keyboardOn();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);

      expect(on, isNull);
      expect(find.byType(MenuItem), findsNothing);
    });
  });

  testWidgets('Given New team on Build team, '
      'when the menu of what it starts from is walked by ↓, '
      'then the keyboard comes on each template and Empty.', (tester) async {
    await showAgentsPage(
      tester,
      TemplatesPage.backend(),
      chat: ChatState.designPages.id,
    );
    await openNewTeam(tester, 'Build team');
    await tester.tap(chipSaying('Build team'));
    await settle(tester);
    final pressable = pressableInMenu();

    final reached = await walkMenu(tester);

    expect(reached.last, 'Empty');
    expect(reached, unorderedEquals(pressable));
  });

  testWidgets(
    "Given an agent's card open on Claude, its server one that moves a chat to another agent, "
    'when its agents are walked by ↓, '
    'then the keyboard comes on each of them.',
    (tester) async {
      await pumpApp(
        tester,
        backend: HandoverPage.backend(
          HandoverPage.designPagesOn(
            AgentKind.claude,
            version: '2.1.356',
            runsOn: const RunsOn('Opus', 'high'),
          ),
          agents: HandoverPage.takingOver(FakeAgents.all),
          codexOwn: null,
        ),
        clock: drawingClock(HandoverPage.now),
      );
      await showChat(tester, HandoverPage.chat);
      await openCard(tester);
      await openAgents(tester);
      final pressable = pressableInMenu();

      final reached = await walkMenu(tester);

      expect(reached.length, greaterThan(1));
      expect(reached, unorderedEquals(pressable));
    },
  );

  testWidgets("Given an agent's card open on Claude, "
      'when 4 is typed in its models, ↓ pressed twice, then Enter, '
      'then the second model it found is picked.', (tester) async {
    await openDesignPages(
      tester,
      backendOn(PickerPage.designPages, [claudeBeyondItsTabs]),
    );
    await openCard(tester);
    await searchModels(tester);
    tester.testTextInput.enterText('4');
    await settle(tester);
    final found = [
      for (final item in tester.widgetList<MenuItem>(find.byType(MenuItem)))
        item.label,
    ];

    await downBy(tester, 2);
    await pressInMenu(tester, LogicalKeyboardKey.enter);

    expect(found, ['Opus 4.8', 'Haiku 4.5']);
    expect(rowsOf(tester).first.chosen, 'Haiku 4.5');
  });

  testWidgets("Given Search's box on Claude, which keeps goals and loops, "
      'when Run on a loop is pressed by Enter and its intervals are walked, '
      'then the keyboard starts on the first of them and comes on each.', (
    tester,
  ) async {
    await openSearch(tester, searchWith(const []));
    await click(tester, goalButton);
    await downBy(tester, 2);

    await pressInMenu(tester, LogicalKeyboardKey.enter);
    final first = keyboardOn();
    final pressable = pressableInMenu();
    final reached = await walkMenu(tester);

    expect(first, pressable.first);
    expect(reached, unorderedEquals(pressable));
  });

  testWidgets('Given harbor with a fork of yours, '
      "when its repositories' menu is walked by ↓, "
      'then the keyboard comes on the source and on your fork.', (
    tester,
  ) async {
    await startOnHarbor(
      tester,
      forkedBackend(
        harborForked(
          source: 'harbor-dev/harbor',
          fork: 'harbor-owner/harbor',
          ghDefault: 'harbor-owner/harbor',
          reads: 'harbor-dev/harbor',
        ),
        rows: HarborPulls.all,
        others: {'harbor-owner/harbor': const []},
      ),
    );
    await openRepositories(tester);

    final reached = await walkMenu(tester);

    expect(reached, ['harbor-dev/harbor', 'harbor-owner/harbor']);
  });

  testWidgets("Given Files on kestrel, with more of its worktrees folded, "
      'when its worktrees are walked by ↓, '
      'then the keyboard comes on each and on what unfolds the rest.', (
    tester,
  ) async {
    await showKestrelFiles(
      tester,
      CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: CodeFiles.files,
      ),
    );
    await tester.tap(worktreeChip);
    await letPageSettle(tester);

    final reached = await walkMenu(tester);

    expect(reached, ['kestrel', '2 more', 'kestrel-optimizer']);
  });

  group('Given eight sites open beside a page, more than its head holds,', () {
    Future<void> open(WidgetTester tester) async {
      await openBeside(
        tester,
        eightSites,
        expanded: false,
        titles: {for (final site in eightSites) site: site.path},
      );
      await clickPageTitle(tester);
      await openMoreTabs(tester);
    }

    testWidgets('when "N more" is walked by ↓, '
        'then the keyboard comes on each site it holds and on New page.', (
      tester,
    ) async {
      await open(tester);
      final sites = [
        for (final row in tester.widgetList<LivePageRow>(
          find.byType(LivePageRow),
        ))
          row.page.label,
      ];

      final reached = await walkMenu(tester);

      expect(sites, isNotEmpty);
      expect(reached, [...sites, 'New page: search or an address…']);
    });

    testWidgets('when ↓ is pressed twice in "N more", '
        "then the second site's ground alone is another than it was.", (
      tester,
    ) async {
      await open(tester);
      final rows = find.byType(LivePageRow);
      final rest = groundsOnMenu(tester, rows);

      await downBy(tester, 2);

      final now = groundsOnMenu(tester, rows);
      expect(
        [
          for (final (at, ground) in now.indexed)
            if (ground != rest[at]) at,
        ],
        [1],
      );
    });
  });

  testWidgets(
    "Given a file open in Files, the menu of what stands beside its path's first folder open, "
    'when Enter is pressed on ruddr_server, the last in it, '
    'then the keyboard is on hooks, the first of what that folder holds.',
    (tester) async {
      await showNestedFile(tester, NestedCode.filesBackend());
      await tester.tap(pathSegment('lib'));
      await letPageSettle(tester);
      final beside = pressableInMenu();
      await downBy(tester, beside.length);
      final folder = keyboardOn();

      await pressInMenu(tester, LogicalKeyboardKey.enter);

      expect((beside.last, folder), ('ruddr_server', 'ruddr_server'));
      expect(pressableInMenu(), ['hooks', 'lib', 'test']);
      expect(keyboardOn(), 'hooks');
    },
  );

  testWidgets('Given a decision open in the panel, '
      "when its box's pin is walked by ↓, "
      'then the keyboard comes on the question and on each option.', (
    tester,
  ) async {
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);
    await tester.tap(footPin);
    await settle(tester);
    final pressable = pressableInMenu();

    final reached = await walkMenu(tester);

    expect(reached.first, 'The question');
    expect(reached, unorderedEquals(pressable));
  });

  testWidgets(
    'Given a page open in the panel at its least, its tools folded into ⋯, '
    'when ⋯ is walked by ↓, '
    'then the keyboard comes on each of them.',
    (tester) async {
      await openAtLeast(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 1),
          view: PagesPage.v2,
        ),
        FakePageWeb(),
        update: true,
      );
      await tester.tap(headButton('More'));
      await letPageSettle(tester);
      final pressable = pressableInMenu();

      final reached = await walkMenu(tester);

      expect(reached, isNotEmpty);
      expect(reached, unorderedEquals(pressable));
    },
  );

  testWidgets("Given Design pages open, the keyboard on its header's ⋯, "
      'when Enter opens its menu, '
      'then a screen reader hears the keyboard on its first item alone.', (
    tester,
  ) async {
    await showAgentsPage(
      tester,
      AgentsPage.backend(),
      chat: ChatState.designPages.id,
    );
    await tabTo(tester, headerMenu);

    await pressOn(tester, LogicalKeyboardKey.enter);

    expect(heardKeyed(), [pressableInMenu().first]);
  });

  testWidgets("Given a change of What's new selected, its menu open, "
      'when ↓ and Enter are pressed, '
      'then the change is copied, still selected as the menu took the keys.', (
    tester,
  ) async {
    await startWith(tester, PageChanges.afterReopen);
    final copied = clipboardOf(tester);
    final change = find.descendant(
      of: find.byType(WhatsNewSheet),
      matching: find.text(PageChanges.bold.text),
    );
    await dragAcross(tester, from: change, to: change);
    await words.rightClick(tester, change);

    await pressInMenu(tester, LogicalKeyboardKey.arrowDown);
    await pressInMenu(tester, LogicalKeyboardKey.enter);

    expect(copied, [PageChanges.bold.text]);
  });
}
