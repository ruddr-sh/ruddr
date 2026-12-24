import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show LivePageRow;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/project_terminals.dart';
import '../support/selection.dart'
    show
        dragOver,
        rightClickAt,
        selectThenRightClick,
        selectionBar,
        wordsRectIn;
import 'menus_test.dart' show upToPages;
import 'new_chat_draft_test.dart'
    show draftRow, leaveNewChatWith, startOnSearch;
import 'new_page_test.dart' show drift;
import 'overview_menu_test.dart' show showOverview;
import 'project_overview_test.dart' show treeRow;
import 'project_rename_test.dart' show pebbleSyncRow;
import 'window_keys_test.dart' show withAllDoors;

// A menu at the pointer takes the side where it fits: under the pointer,
// its top left corner there, or over it, its bottom left corner there,
// growing from that corner; where neither side holds it whole, the taller,
// where its items scroll. The one rule is RightClickMenu's, the words'
// SelectionMenu's too, so every place that opens one keeps it (L512).

/// Shortens the window, its width kept, until [room] px stand under the
/// foot of what [row] finds, and lets what that moves settle.
Future<void> endWindowUnder(
  WidgetTester tester,
  Finder row,
  double room,
) async {
  await endWindowAt(tester, tester.getRect(row).bottom + room);
}

/// Makes the window [height] px tall, its width kept, and lets what that
/// moves settle.
Future<void> endWindowAt(WidgetTester tester, double height) async {
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  setWindowSize(tester, Size(width, height));
  await settle(tester);
}

/// [chats] with [count] more members in [team]'s team, `checker-0` on, as
/// a large team lists them under it; [of] is the chat the team is made of.
List<Chat> withCheckers(
  List<Chat> chats, {
  required Chat of,
  required int count,
}) {
  final checkers = [
    for (var at = 0; at < count; at++)
      TeamState.member(
        id: 900 + at,
        name: 'checker-$at',
        of: of,
        kind: AgentKind.claude,
        seed: 'ab${at}q',
      ),
  ];
  return [
    for (final chat in chats)
      chat.id == of.id
          ? chat.copyWith(
              members: [
                ...chat.members,
                for (final checker in checkers)
                  Member(chat: checker.id, name: checker.memberName!),
              ],
            )
          : chat,
    ...checkers,
  ];
}

/// [count] shells Observações runs, `tail 0` on, beside its own two.
List<ChatTerminal> moreOfObservacoes(int count) => [
  for (var at = 0; at < count; at++)
    ChatTerminal(
      address: 't-tail-$at',
      chat: ProjectState.observacoes.id,
      name: 'tail $at',
      startedAt: ProjectState.drawnAt,
      printedAt: ProjectState.drawnAt,
    ),
];

/// The shell's chats at rest, each waiting on you for its push.
final everyChatWaiting = [
  for (final chat in ChatState.atRest)
    chat.copyWith(
      approvals: [
        Approval(
          id: 'push-${chat.id.value}',
          summary: 'git push',
          requestedAt: DateTime(2026, 11, 6, 14, 7),
          tool: 'Bash',
        ),
      ],
    ),
];

/// The row in Pages of the live page at [url].
Finder livePageRowOf(Uri url) => find.byWidgetPredicate(
  (widget) => widget is LivePageRow && widget.page.url == url,
);

/// The menu that shows, where it is drawn.
Rect menuDrawn(WidgetTester tester) => tester.getRect(find.byType(MenuPanel));

/// How far the items of the menu that shows scroll past what it shows.
double menuScrollsPast(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(MenuPanel),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position
    .maxScrollExtent;

/// Opens Design pages' Pages listing four live pages over its decisions
/// page and its state page, in a desktop window shortened until [room] px
/// stand under its ANSWERED head, and finds the head.
Future<Finder> openPagesWithAnswered(
  WidgetTester tester, {
  required double room,
}) async {
  final answered = find.descendant(
    of: pagesList,
    matching: find.text('ANSWERED'),
  );
  await startWithPage(
    tester,
    KestrelPages.backend(),
    FakePageWeb(),
    frame: FakeFrame(),
  );
  await openLink(tester, Uri.parse('https://pub.dev/packages/riverpod'));
  await openLink(tester, Uri.parse('https://pub.dev/packages/hooks_riverpod'));
  await openLink(tester, Uri.parse('https://pub.dev/packages/flutter_hooks'));
  await openLink(tester, drift);
  await openPages(tester);
  await endWindowUnder(tester, answered, room);
  return answered;
}

void main() {
  testWidgets(
    "Given Triage's row in the rail, 40 px of the window under it, "
    'when it is right-clicked, '
    'then its menu opens over the pointer, whole, its bottom left corner there (L512).',
    (tester) async {
      await showAgentsPage(tester, AgentsPage.backend());
      await endWindowUnder(tester, railRowOf('Triage'), 40);
      final pointer = tester.getCenter(railRowOf('Triage'));

      await rightClick(tester, railRowOf('Triage'));
      await settle(tester);

      final menu = menuDrawn(tester);
      expect(
        (
          left: (menu.left - pointer.dx).abs() < 1,
          foot: (menu.bottom - pointer.dy).abs() < 1,
          whole: menuScrollsPast(tester) == 0,
        ),
        (left: true, foot: true, whole: true),
      );
    },
  );

  testWidgets(
    "Given Triage's row in the rail, 40 px of the window under it, "
    'when it is right-clicked and its menu is halfway in, '
    'then the menu grows from its bottom left corner, at the pointer (L512).',
    (tester) async {
      await showAgentsPage(tester, AgentsPage.backend());
      await endWindowUnder(tester, railRowOf('Triage'), 40);
      final pointer = tester.getCenter(railRowOf('Triage'));

      await rightClick(tester, railRowOf('Triage'));
      await tester.pump(midMotion);

      final menu = menuDrawn(tester);
      final grown = grownOf(tester, find.byType(MenuPanel));
      expect(
        (
          growing: grown > 0 && grown < 1,
          left: (menu.left - pointer.dx).abs() < 1,
          foot: (menu.bottom - pointer.dy).abs() < 1,
        ),
        (growing: true, left: true, foot: true),
      );
    },
  );

  testWidgets(
    'Given every chat in the rail waiting on you, '
    "and a new chat's draft left for Search under them, 40 px of the window under its row, "
    'when its row is right-clicked 2 px over its foot, '
    'then its menu opens over the pointer, whole, its bottom left corner there (L512).',
    (tester) async {
      const words = 'Next: the empty state for Search.';
      await startOnSearch(
        tester,
        backend: FakeBackend(chats: everyChatWaiting),
      );
      await leaveNewChatWith(tester, words);
      // The rail builds the rows in sight: a window tall enough for this one.
      await endWindowAt(tester, 1600);
      await endWindowUnder(tester, draftRow(words), 40);
      final row = tester.getRect(draftRow(words));
      final at = Offset(row.width / 2, row.height - 2);

      await rightClick(tester, draftRow(words), at: at);
      await settle(tester);

      final pointer = row.topLeft + at;

      final menu = menuDrawn(tester);
      expect(
        (
          left: (menu.left - pointer.dx).abs() < 1,
          foot: (menu.bottom - pointer.dy).abs() < 1,
          whole: menuScrollsPast(tester) == 0,
        ),
        (left: true, foot: true, whole: true),
      );
    },
  );

  testWidgets(
    "Given Projects open on pebble_sync, its row at the rail's foot, "
    'when its row is right-clicked 2 px over its foot, '
    'then its menu opens over the pointer, whole, its bottom left corner there (L512).',
    (tester) async {
      await showAgentsPage(tester, ProjectOfYourOwn.backend());
      await showProject(tester, Projects.pebbleSync.id);
      final row = tester.getRect(pebbleSyncRow);
      final at = Offset(row.width / 2, row.height - 2);

      await rightClick(tester, pebbleSyncRow, at: at);
      await settle(tester);

      final pointer = row.topLeft + at;
      final menu = menuDrawn(tester);
      expect(
        (
          left: (menu.left - pointer.dx).abs() < 1,
          foot: (menu.bottom - pointer.dy).abs() < 1,
          whole: menuScrollsPast(tester) == 0,
        ),
        (left: true, foot: true, whole: true),
      );
    },
  );

  testWidgets(
    "Given field_notebook's Terminals, Observações running four more shells over Contagens's row, "
    'and a window 480 px tall, too short over the row or under it for its menu, '
    'when its row is right-clicked, '
    'then its menu opens over the pointer, the taller side, its bottom left corner there, its items scrolling (L512).',
    (tester) async {
      await startOnFieldNotebook(
        tester,
        FieldNotebookTerminals.backend([
          FieldNotebookTerminals.flutterRun,
          FieldNotebookTerminals.bash,
          ...moreOfObservacoes(4),
          FieldNotebookTerminals.dartTest,
        ]),
        page: ProjectPage.terminals,
      );
      await endWindowAt(tester, 480);
      final pointer = tester.getCenter(chatRowOf('Contagens'));

      await rightClick(tester, chatRowOf('Contagens'));
      await settle(tester);

      final menu = menuDrawn(tester);
      expect(
        (
          left: (menu.left - pointer.dx).abs() < 1,
          foot: (menu.bottom - pointer.dy).abs() < 1,
          scrolls: menuScrollsPast(tester) > 0,
        ),
        (left: true, foot: true, scrolls: true),
      );
    },
  );

  testWidgets(
    "Given field_notebook's Overview, Contagens's team eight checkers larger over Cadernos's row in its tree, "
    'and 40 px of the window under that row, '
    'when its row is right-clicked, '
    'then its menu opens over the pointer, whole, its bottom left corner there (L512).',
    (tester) async {
      await showOverview(
        tester,
        FakeBackend(
          chats: withCheckers(
            ProjectState.chats,
            of: ChatState.contagens,
            count: 8,
          ),
        ),
      );
      await endWindowUnder(tester, treeRow('Cadernos'), 40);
      final pointer = tester.getCenter(treeRow('Cadernos'));

      await rightClick(tester, treeRow('Cadernos'));
      await settle(tester);

      final menu = menuDrawn(tester);
      expect(
        (
          left: (menu.left - pointer.dx).abs() < 1,
          foot: (menu.bottom - pointer.dy).abs() < 1,
          whole: menuScrollsPast(tester) == 0,
        ),
        (left: true, foot: true, whole: true),
      );
    },
  );

  testWidgets(
    "Given kestrel's Overview, Design pages' team eight checkers larger, its archived shown under them, "
    "and 20 px of the window under Brief, round 3's row, "
    'when its row is right-clicked, '
    'then its menu opens over the pointer, whole, its bottom left corner there (L512).',
    (tester) async {
      await showAgentsPage(
        tester,
        AgentsPage.backend(
          chats: withCheckers(
            AgentsPage.chats,
            of: ChatState.designPages,
            count: 8,
          ),
        ),
      );
      await showProject(tester, Projects.kestrel.id);
      await tester.tap(overviewArchivedFoot);
      await settle(tester);
      await endWindowUnder(tester, overviewRowOf('Brief, round 3'), 20);
      final pointer = tester.getCenter(overviewRowOf('Brief, round 3'));

      await rightClick(tester, overviewRowOf('Brief, round 3'));
      await settle(tester);

      final menu = menuDrawn(tester);
      expect(
        (
          left: (menu.left - pointer.dx).abs() < 1,
          foot: (menu.bottom - pointer.dy).abs() < 1,
          whole: menuScrollsPast(tester) == 0,
        ),
        (left: true, foot: true, whole: true),
      );
    },
  );

  testWidgets(
    "Given Design pages' Pages listing four live pages, drift's last, 150 px of the window under its row, "
    "when drift's row is right-clicked 40 px in from its left, "
    'then its menu opens over the pointer, whole, its bottom left corner there (L512).',
    (tester) async {
      await startWithPage(
        tester,
        withAllDoors(),
        siteWeb(),
        frame: FakeFrame(),
      );
      await openLink(tester, Uri.parse('https://pub.dev/packages/riverpod'));
      await openLink(
        tester,
        Uri.parse('https://pub.dev/packages/hooks_riverpod'),
      );
      await openLink(
        tester,
        Uri.parse('https://pub.dev/packages/flutter_hooks'),
      );
      await openLink(tester, drift);
      await upToPages(tester);
      await endWindowUnder(tester, livePageRowOf(drift), 150);
      final row = tester.getRect(livePageRowOf(drift));
      final at = Offset(40, row.height / 2);

      await rightClick(tester, livePageRowOf(drift), at: at);
      await settle(tester);

      final pointer = row.topLeft + at;

      final menu = menuDrawn(tester);
      expect(
        (
          left: (menu.left - pointer.dx).abs() < 1,
          foot: (menu.bottom - pointer.dy).abs() < 1,
          whole: menuScrollsPast(tester) == 0,
        ),
        (left: true, foot: true, whole: true),
      );
    },
  );

  group("Given Design pages' Pages listing four live pages over its decisions page and its state page, "
      'and 60 px of the window under its ANSWERED head,', () {
    testWidgets(
      'when the words ANSWERED are selected and right-clicked, '
      'then their menu opens over the pointer, whole, its bottom left corner there (L512).',
      (tester) async {
        final answered = await openPagesWithAnswered(tester, room: 60);
        final pointer = wordsRectIn(tester, answered, 'ANSWERED').center;

        await selectThenRightClick(tester, answered, 'ANSWERED');

        final menu = menuDrawn(tester);
        expect(
          (
            left: (menu.left - pointer.dx).abs() < 1,
            foot: (menu.bottom - pointer.dy).abs() < 1,
            whole: menuScrollsPast(tester) == 0,
          ),
          (left: true, foot: true, whole: true),
        );
      },
    );

    testWidgets(
      'when the words ANSWERED are selected with the mouse and let go, '
      'then the bar where you let go opens over the words, clear of them, inside the window (L512).',
      (tester) async {
        final answered = await openPagesWithAnswered(tester, room: 60);
        final words = wordsRectIn(tester, answered, 'ANSWERED');

        await dragOver(tester, answered, 'ANSWERED');
        await settle(tester);

        final bar = tester.getRect(selectionBar);
        expect(
          (over: bar.bottom <= words.top, inside: bar.top >= 0),
          (over: true, inside: true),
        );
      },
    );
  });

  testWidgets(
    "Given Design pages' Pages listing four live pages over its decisions page and its state page, "
    'and 40 px of the window under its ANSWERED head, '
    'when the word ANSWERED is right-clicked with nothing selected, '
    'then its menu opens over the pointer, whole, its bottom left corner there (L512).',
    (tester) async {
      final answered = await openPagesWithAnswered(tester, room: 40);
      final pointer = wordsRectIn(tester, answered, 'ANSWERED').center;

      await rightClickAt(tester, pointer);

      final menu = menuDrawn(tester);
      expect(
        (
          left: (menu.left - pointer.dx).abs() < 1,
          foot: (menu.bottom - pointer.dy).abs() < 1,
          whole: menuScrollsPast(tester) == 0,
        ),
        (left: true, foot: true, whole: true),
      );
    },
  );
}
