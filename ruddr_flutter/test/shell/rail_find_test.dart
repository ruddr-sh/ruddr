import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart' show ProjectPageView;
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/rail_choices.dart';
import 'package:ruddr_flutter/src/shell/rail_find.dart' show FoundChats;
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/list_find.dart' show findHasKeys, foundSaid;
import '../support/motion.dart';
import '../support/rail_find.dart';
import '../support/system.dart' show setReducedMotion;
import 'new_chat_draft_test.dart' show leaveNewChatWith, startOnSearch;
import 'projects_rail_test.dart' show projectView, showView;

// Find in the desktop's rail (design page 129, state go, rules 5 and 6;
// navigation.md: every list has Find, and Ctrl+F finds in the list showing;
// L646): the magnifier, and Ctrl+F with the keys in the list, open it in the head's place; the first one found is ready, and
// Escape gives everything back as it was.

/// Design pages open on the desktop with [words] in its box, the cursor
/// before the last [back] letters of them.
Future<void> _writing(
  WidgetTester tester,
  String words, {
  required int back,
}) async {
  await showAgentsPage(
    tester,
    AgentsPage.backend(),
    chat: ChatState.designPages.id,
  );
  await tester.tap(composerField);
  await tester.pump();
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: words,
      selection: TextSelection.collapsed(offset: words.length - back),
    ),
  );
  await tester.pump();
}

/// The chat the window shows.
ChatId? _open(WidgetTester tester) =>
    containerOf(tester).read(openChatIdProvider);

void main() {
  testWidgets('Given Search in Chats on the desktop, '
      'when you open Find and type zzzquartz, '
      'then it says Nothing found and offers Clear.', (tester) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));

    await clickRailGlass(tester);
    await typeInRailFind(tester, 'zzzquartz');
    await settle(tester);

    expect(find.text('Nothing found').hitTestable(), findsOneWidget);
    expect(find.widgetWithText(Button, 'Clear').hitTestable(), findsOneWidget);
  });

  testWidgets(
    'Given Search in Chats on the desktop and a Find for zzzquartz with no results, '
    'when you click Clear under Nothing found, '
    'then the chat list shows Search again.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
      await clickRailGlass(tester);
      await typeInRailFind(tester, 'zzzquartz');
      await settle(tester);

      await tester.tap(find.widgetWithText(Button, 'Clear'));
      await settle(tester);

      expect(
        find
            .descendant(
              of: find.byType(Rail),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is ChatRow && widget.chat.id == ChatState.search.id,
              ),
            )
            .hitTestable(),
        findsOneWidget,
      );
      expect(find.text('Nothing found'), findsNothing);
    },
  );

  group(
    'Given Design pages open on the desktop, "Draw the rail" half written in its box, the cursor after Draw,',
    () {
      testWidgets(
        'when the magnifier over the chats is clicked, '
        "then Find stands in the rail's head's place with the keys, and the box's words are as they were.",
        (tester) async {
          await _writing(tester, 'Draw the rail', back: 9);

          await clickRailGlass(tester);

          expect(findHasKeys(tester, find.byType(Rail)), isTrue);
          expect(find.text('Projects').hitTestable(), findsNothing);
          expect(boxStands(tester).words, 'Draw the rail');
        },
      );

      testWidgets(
        "when the magnifier is clicked, 'sync' typed and then Escape pressed, "
        'then Find is gone, and the box has the keys again, its cursor after Draw.',
        (tester) async {
          await _writing(tester, 'Draw the rail', back: 9);

          await clickRailGlass(tester);
          await typeInRailFind(tester, 'sync');
          await pressAndSettle(tester, LogicalKeyboardKey.escape);

          expect(railFind, findsNothing);
          expect(boxStands(tester), (
            words: 'Draw the rail',
            cursor: 4,
            keys: true,
          ));
        },
      );

      testWidgets(
        'when the magnifier is clicked and then the × of Find clicked, '
        'then Find is gone, and the box has the keys again.',
        (tester) async {
          await _writing(tester, 'Draw the rail', back: 9);

          await clickRailGlass(tester);
          await tester.tap(closeRailFind);
          await settle(tester);

          expect(railFind, findsNothing);
          expect(boxStands(tester).keys, isTrue);
        },
      );

      testWidgets(
        "when Ctrl+K is pressed, 'sync' typed and then Escape pressed, "
        'then Find is gone, and the box has the keys again, its cursor after Draw.',
        (tester) async {
          await _writing(tester, 'Draw the rail', back: 9);

          await pressFindChat(tester);
          await typeInRailFind(tester, 'sync');
          await pressAndSettle(tester, LogicalKeyboardKey.escape);

          expect(railFind, findsNothing);
          expect(boxStands(tester), (
            words: 'Draw the rail',
            cursor: 4,
            keys: true,
          ));
        },
      );

      testWidgets('when Ctrl+F is pressed in the box, '
          "then the rail's Find stays closed.", (tester) async {
        await _writing(tester, 'Draw the rail', back: 9);

        await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
        await settle(tester);

        expect(railFind, findsNothing);
      });

      testWidgets(
        "when the rail's All is clicked and Ctrl+F pressed, the keys in the list, "
        "then the rail's Find opens with the keys.",
        (tester) async {
          await _writing(tester, 'Draw the rail', back: 9);

          await tester.tap(find.text('All'), kind: PointerDeviceKind.mouse);
          await settle(tester);
          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await settle(tester);

          expect(findHasKeys(tester, find.byType(Rail)), isTrue);
        },
      );

      testWidgets(
        "when the rail's All is clicked, then a message in the thread, and Ctrl+F pressed, "
        "then the rail's Find stays closed.",
        (tester) async {
          await _writing(tester, 'Draw the rail', back: 9);

          await tester.tap(find.text('All'), kind: PointerDeviceKind.mouse);
          await settle(tester);
          await tester.tapAt(
            tester.getCenter(find.byType(ThreadView)),
            kind: PointerDeviceKind.mouse,
          );
          await settle(tester);
          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await settle(tester);

          expect(railFind, findsNothing);
        },
      );

      testWidgets(
        "when the magnifier is clicked, 'pebble' typed, the rail's empty foot clicked and Escape pressed, "
        'then Find is gone, and the box has the keys again.',
        (tester) async {
          await _writing(tester, 'Draw the rail', back: 9);

          await clickRailGlass(tester);
          await typeInRailFind(tester, 'pebble');
          await tester.tapAt(
            tester.getBottomLeft(find.byType(FoundChats)) +
                const Offset(40, -8),
            kind: PointerDeviceKind.mouse,
          );
          await settle(tester);
          await pressAndSettle(tester, LogicalKeyboardKey.escape);

          expect(railFind, findsNothing);
          expect(boxStands(tester).keys, isTrue);
        },
      );

      testWidgets("when the rail's + is clicked, "
          "then the new chat's box has the keys.", (tester) async {
        await _writing(tester, 'Draw the rail', back: 9);

        await tester.tap(plusButton, kind: PointerDeviceKind.mouse);
        await settle(tester);

        expect(boxStands(tester), (words: '', cursor: 0, keys: true));
      });
    },
  );

  group(
    "Given design page 17's chats on the desktop, Design pages open, Retry fix and Retry backoff, archived, in pebble_sync,",
    () {
      testWidgets(
        "when the magnifier over the chats is clicked and 'pebble_sync' typed, "
        'then both show, Retry fix ready, and Find says 2 found.',
        (tester) async {
          await showAgentsPage(
            tester,
            AgentsPage.backend(),
            chat: ChatState.designPages.id,
          );

          await clickRailGlass(tester);
          await typeInRailFind(tester, 'pebble_sync');

          expect(railFound(tester), ['Retry fix', 'Retry backoff']);
          expect(railReady(tester), 'Retry fix');
          expect(foundSaid(tester, find.byType(Rail)), '2 found');
        },
      );

      testWidgets(
        "when the magnifier is clicked, 'pebble_sync' typed and Enter pressed, "
        'then Retry fix opens with the keys in its box, and Find is gone.',
        (tester) async {
          await showAgentsPage(
            tester,
            AgentsPage.backend(),
            chat: ChatState.designPages.id,
          );

          await clickRailGlass(tester);
          await typeInRailFind(tester, 'pebble_sync');
          await pressAndSettle(tester, LogicalKeyboardKey.enter);

          expect(_open(tester), ChatState.retryFix.id);
          expect(boxStands(tester).keys, isTrue);
          expect(railFind, findsNothing);
        },
      );

      testWidgets(
        "when the magnifier is clicked, 'pebble_sync' typed, then ↓ and Enter pressed, "
        'then Retry backoff opens, archived as it is.',
        (tester) async {
          await showAgentsPage(
            tester,
            AgentsPage.backend(),
            chat: ChatState.designPages.id,
          );

          await clickRailGlass(tester);
          await typeInRailFind(tester, 'pebble_sync');
          await pressAndSettle(tester, LogicalKeyboardKey.arrowDown);
          await pressAndSettle(tester, LogicalKeyboardKey.enter);

          expect(_open(tester), AgentsPage.retryBackoff.id);
        },
      );

      testWidgets(
        "when the magnifier is clicked, 'pebble_sync' typed, then ↓ and ↑ pressed, "
        'then Retry fix is ready again.',
        (tester) async {
          await showAgentsPage(
            tester,
            AgentsPage.backend(),
            chat: ChatState.designPages.id,
          );

          await clickRailGlass(tester);
          await typeInRailFind(tester, 'pebble_sync');
          await pressAndSettle(tester, LogicalKeyboardKey.arrowDown);
          await pressAndSettle(tester, LogicalKeyboardKey.arrowUp);

          expect(railReady(tester), 'Retry fix');
        },
      );

      testWidgets(
        "when the magnifier is clicked, 'pebble_sync' typed, ↓ pressed and 'retry' typed in its place, "
        'then the first one found is ready again.',
        (tester) async {
          await showAgentsPage(
            tester,
            AgentsPage.backend(),
            chat: ChatState.designPages.id,
          );

          await clickRailGlass(tester);
          await typeInRailFind(tester, 'pebble_sync');
          await pressAndSettle(tester, LogicalKeyboardKey.arrowDown);
          await typeInRailFind(tester, 'retry');

          expect(railReady(tester), 'Retry fix');
        },
      );

      testWidgets(
        "when the magnifier is clicked, 'backoff' typed and Retry backoff's row clicked, "
        'then Retry backoff opens, and Find is gone.',
        (tester) async {
          await showAgentsPage(
            tester,
            AgentsPage.backend(),
            chat: ChatState.designPages.id,
          );

          await clickRailGlass(tester);
          await typeInRailFind(tester, 'backoff');
          await tester.tap(archivedRowOf('Retry backoff').hitTestable());
          await settle(tester);

          expect(_open(tester), AgentsPage.retryBackoff.id);
          expect(railFind, findsNothing);
        },
      );

      testWidgets(
        "when the magnifier is clicked, 'marsh' typed, which no row says, and Enter pressed, "
        'then Find says 0 found, and Design pages stays open.',
        (tester) async {
          await showAgentsPage(
            tester,
            AgentsPage.backend(),
            chat: ChatState.designPages.id,
          );

          await clickRailGlass(tester);
          await typeInRailFind(tester, 'marsh');
          await pressAndSettle(tester, LogicalKeyboardKey.enter);

          expect(foundSaid(tester, find.byType(Rail)), '0 found');
          expect(_open(tester), ChatState.designPages.id);
        },
      );
    },
  );

  group(
    "Given Focus shown on the desktop, field_notebook hidden in the filter, and its Cadernos resting,",
    () {
      testWidgets("when the magnifier is clicked and 'cadernos' typed, "
          'then Cadernos shows, under All.', (tester) async {
        await showAgentsPage(tester, AgentsPage.backend());
        containerOf(tester).read(railChoicesProvider.notifier)
          ..look(ChatsLens.focus)
          ..tick(Projects.fieldNotebook.id);
        await settle(tester);

        await clickRailGlass(tester);
        await typeInRailFind(tester, 'cadernos');

        expect(railFound(tester), ['Cadernos']);
        expect(
          tester.widget<LensTabs>(find.byType(LensTabs).hitTestable()).finding,
          isTrue,
        );
      });

      testWidgets(
        "when the magnifier is clicked, 'cadernos' typed and Escape pressed, "
        'then the list is as it was, in Focus with field_notebook hidden.',
        (tester) async {
          await showAgentsPage(tester, AgentsPage.backend());
          final choices = containerOf(tester).read(railChoicesProvider.notifier)
            ..look(ChatsLens.focus)
            ..tick(Projects.fieldNotebook.id);
          await settle(tester);
          final before = _listed(tester);

          await clickRailGlass(tester);
          await typeInRailFind(tester, 'cadernos');
          await pressAndSettle(tester, LogicalKeyboardKey.escape);

          expect(_listed(tester), before);
          expect(
            choices.state,
            RailChoices(
              hidden: {Projects.fieldNotebook.id},
              lens: ChatsLens.focus,
            ),
          );
        },
      );
    },
  );

  group("Given Projects shown on the desktop, on kestrel's Overview,", () {
    testWidgets("when the magnifier is clicked and 'lar' typed, "
        'then Larch alone shows among the projects, and Find says 1 found.', (
      tester,
    ) async {
      await _onKestrel(tester);

      await clickRailGlass(tester);
      await typeInRailFind(tester, 'lar');

      expect(_projects(tester), ['Larch']);
      expect(foundSaid(tester, find.byType(Rail)), '1 found');
    });

    testWidgets("when the magnifier is clicked, 'lar' typed and Enter pressed, "
        'then Larch opens in Projects, and Find is gone.', (tester) async {
      await _onKestrel(tester);

      await clickRailGlass(tester);
      await typeInRailFind(tester, 'lar');
      await pressAndSettle(tester, LogicalKeyboardKey.enter);

      expect(
        containerOf(tester).read(railProvider),
        RailState(
          view: RailView.projects,
          project: Projects.larch.id,
          page: ProjectPage.overview,
        ),
      );
      expect(railFind, findsNothing);
    });

    testWidgets(
      "when kestrel's Decisions is clicked in the rail and Ctrl+F pressed, "
      'then the Find of its decisions has the keys.',
      (tester) async {
        await _onKestrel(tester);

        await tester.tap(
          projectView('Decisions'),
          kind: PointerDeviceKind.mouse,
        );
        await settle(tester);
        await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
        await settle(tester);

        expect(findHasKeys(tester, find.byType(ProjectPageView)), isTrue);
        expect(railFind, findsNothing);
      },
    );

    testWidgets(
      "when kestrel's Pages is clicked in the rail and Ctrl+F pressed, "
      'then the Find of its pages has the keys.',
      (tester) async {
        await _onKestrel(tester);

        await tester.tap(projectView('Pages'), kind: PointerDeviceKind.mouse);
        await settle(tester);
        await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
        await settle(tester);

        expect(findHasKeys(tester, find.byType(ProjectPageView)), isTrue);
        expect(railFind, findsNothing);
      },
    );

    testWidgets(
      "when kestrel's Notes is clicked in the rail and Ctrl+F pressed, "
      'then the Find of its notes has the keys.',
      (tester) async {
        await _onKestrel(tester);

        await tester.tap(projectView('Notes'), kind: PointerDeviceKind.mouse);
        await settle(tester);
        await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
        await settle(tester);

        expect(findHasKeys(tester, find.byType(ProjectPageView)), isTrue);
        expect(railFind, findsNothing);
      },
    );

    testWidgets(
      "when the empty room under kestrel's chats is clicked and Ctrl+F pressed, "
      "then the rail's Find opens with the keys.",
      (tester) async {
        await _onKestrel(tester);

        await tester.tapAt(
          tester.getBottomLeft(_list) + const Offset(40, -8),
          kind: PointerDeviceKind.mouse,
        );
        await settle(tester);
        await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
        await settle(tester);

        expect(findHasKeys(tester, find.byType(Rail)), isTrue);
      },
    );

    testWidgets("when Ctrl+K is pressed and 'cadernos' typed, "
        'then Cadernos shows, a chat of another project.', (tester) async {
      await _onKestrel(tester);

      await pressFindChat(tester);
      await typeInRailFind(tester, 'cadernos');

      expect(railFound(tester), ['Cadernos']);
    });

    testWidgets("when Ctrl+K is pressed, 'cadernos' typed and Enter pressed, "
        'then Cadernos opens, the rail on Chats.', (tester) async {
      await _onKestrel(tester);

      await pressFindChat(tester);
      await typeInRailFind(tester, 'cadernos');
      await pressAndSettle(tester, LogicalKeyboardKey.enter);

      expect(
        (
          chat: _open(tester),
          view: containerOf(tester).read(railProvider).view,
        ),
        (chat: ChatState.cadernos.id, view: RailView.chats),
      );
    });

    testWidgets(
      "when Ctrl+K is pressed, 'cadernos' typed and Escape pressed, "
      "then the rail is on Projects, kestrel's Overview shown, as you had it.",
      (tester) async {
        await _onKestrel(tester);
        final before = containerOf(tester).read(railProvider);

        await pressFindChat(tester);
        await typeInRailFind(tester, 'cadernos');
        await pressAndSettle(tester, LogicalKeyboardKey.escape);

        expect(containerOf(tester).read(railProvider), before);
        expect(find.text('Projects').hitTestable(), findsOneWidget);
      },
    );
  });

  testWidgets(
    'Given a list of chats longer than the window on the desktop, scrolled down, '
    "when the magnifier is clicked, 'cadernos' typed and Escape pressed, "
    'then the list stands where it was scrolled to.',
    (tester) async {
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        window: const Size(1280, 480),
      );
      await tester.drag(_list, const Offset(0, -140));
      await settle(tester);
      final before = _scrolled(tester);
      expect(before, greaterThan(0));

      await clickRailGlass(tester);
      await typeInRailFind(tester, 'cadernos');
      await pressAndSettle(tester, LogicalKeyboardKey.escape);

      expect(_scrolled(tester), before);
    },
  );

  testWidgets(
    "Given Design pages' panel given the whole window on the desktop, "
    'when Ctrl+K is pressed and then Escape, '
    'then Find had the keys in the rail, and the panel has the whole window again.',
    (tester) async {
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: ChatState.designPages.id,
      );
      containerOf(tester).read(sidePanelProvider.notifier)
        ..listPages(ChatState.designPages.id)
        ..expand();
      await settle(tester);

      await pressFindChat(tester);
      final had = findHasKeys(tester, find.byType(Rail));
      await pressAndSettle(tester, LogicalKeyboardKey.escape);

      expect(
        (had: had, whole: containerOf(tester).read(sidePanelProvider).expanded),
        (had: true, whole: true),
      );
    },
  );

  testWidgets(
    'Given a new chat left with "The empty state." in its box on the desktop, '
    "when the magnifier is clicked, 'new chat' typed and Enter pressed, "
    'then it opens again, its words in its box.',
    (tester) async {
      await startOnSearch(tester);
      await leaveNewChatWith(tester, 'The empty state.');

      await clickRailGlass(tester);
      await typeInRailFind(tester, 'new chat');
      await pressAndSettle(tester, LogicalKeyboardKey.enter);

      expect(boxStands(tester).words, 'The empty state.');
    },
  );

  group("Given design page 17's chats on the desktop,", () {
    testWidgets(
      'when the magnifier is clicked, '
      "then midway Find is widening over the rail's head, short of its whole width.",
      (tester) async {
        await showAgentsPage(tester, AgentsPage.backend());
        final glass = tester.getSize(railGlass).width;

        await pressRailGlass(tester);
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getSize(railFind).width;
        await settle(tester);

        expect(midway, inExclusiveRange(glass, tester.getSize(railFind).width));
      },
    );

    testWidgets('when the magnifier is clicked, '
        "then Find is whole within motion.md's limit.", (tester) async {
      await showAgentsPage(tester, AgentsPage.backend());

      await pressRailGlass(tester);
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
    });

    testWidgets('when the magnifier is clicked under reduced motion, '
        "then Find stands over the head's whole width after one frame.", (
      tester,
    ) async {
      setReducedMotion(tester);
      await showAgentsPage(tester, AgentsPage.backend());

      await pressRailGlass(tester);
      await tester.pump();
      final first = tester.getSize(railFind).width;
      await settle(tester);

      expect(first, tester.getSize(railFind).width);
    });

    testWidgets('when the pointer rests on the magnifier, '
        'then its tip reads Find a chat, with its key.', (tester) async {
      await showAgentsPage(tester, AgentsPage.backend());

      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(railGlass));
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);

      expect(tipSays(railGlass, 'Find a chat', keys: 'Ctrl+K'), findsOneWidget);
    });
  });
}

/// The rows the rail's own list shows, down it.
List<String> _listed(WidgetTester tester) => [
  for (final row in tester.widgetList<ChatRow>(
    find.descendant(of: find.byType(Rail), matching: find.byType(ChatRow)),
  ))
    row.chat.name,
];

/// The rail's own list, as it scrolls.
final _list = find
    .ancestor(of: find.byType(ChatList), matching: find.byType(Scrollable))
    .first;

/// How far down it is scrolled.
double _scrolled(WidgetTester tester) =>
    tester.state<ScrollableState>(_list).position.pixels;

/// Starts the desktop on kestrel's Overview, in Projects, its projects those
/// of the shell page.
Future<void> _onKestrel(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    FakeBackend(chats: AgentsPage.chats, projects: Projects.all),
    chat: ChatState.designPages.id,
  );
  await showView(tester, 'Projects');
}

/// The projects at the rail's foot, by their names.
List<String> _projects(WidgetTester tester) => [
  for (final project in Projects.all)
    if (find
        .descendant(
          of: find.byType(ProjectList),
          matching: find.text(project.name),
        )
        .hitTestable()
        .evaluate()
        .isNotEmpty)
      project.name,
];
