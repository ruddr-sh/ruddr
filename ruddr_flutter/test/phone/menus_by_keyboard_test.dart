import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show LivePageRow;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;

import '../shell/composer_test.dart' show written;
import '../shell/live_pages_test.dart' show openEach;
import '../shell/staged_test.dart' show codex, efforts, searchStaging, stack;
import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/menu_keys.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_head_fixtures.dart';
import '../support/semantics.dart';
import 'live_page_test.dart'
    show
        flutterTesting,
        openMore,
        openOpenPages,
        pullRequest,
        showDesignPages,
        syncDemo,
        threeSitesWeb;
import 'menus_test.dart' show homeRowOf, openDecisionMenu;
import 'staged_test.dart' show openSearchOnThePhone;
import 'team_test.dart' show openTeamSheet;

// The phone's sheets take a keyboard joined to it as the desktop's menus do
// (A660, A680): ↓ comes on each item once, and → opens the menu a row has of
// its own.

void main() {
  readsSemantics();

  testWidgets(
    "Given a chat's sheet open from its row on Home, "
    'when it is walked by ↓, '
    "then the keyboard comes on New's three buttons and each item under them.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
        clock: drawingClock(PhoneHead.drawnAt),
      );
      await tester.longPress(homeRowOf('Conflict resolution v2'));
      await settle(tester);

      final reached = await walkMenu(tester);

      expect(reached, [
        'New thread',
        'New page',
        'New terminal',
        'Rename',
        'Find in this chat',
        'Start fresh',
        "Agent's terminal",
        'Pause…',
        'Archive',
        'Delete…',
      ]);
    },
  );

  testWidgets("Given Search's team in its sheet, "
      'when it is walked by ↓, '
      'then the keyboard comes on each member.', (tester) async {
    setPhoneDrawingSize(tester);
    await openTeamSheet(tester, row: 'Search · Larch', chats: TeamState.atRest);
    final pressable = pressableInMenu();

    final reached = await walkMenu(tester);

    expect(reached.length, greaterThan(1));
    expect(reached, hasLength(pressable.length));
  });

  group('Given three sites open in Design pages, their sheet up,', () {
    Future<void> open(WidgetTester tester) async {
      await showDesignPages(tester, threeSitesWeb());
      await openEach(tester, [syncDemo, pullRequest, flutterTesting]);
      await openOpenPages(tester);
    }

    testWidgets('when it is walked by ↓, '
        'then the keyboard comes on each site.', (tester) async {
      await open(tester);

      final reached = await walkMenu(tester);

      expect(reached, [
        'Sync demo',
        'Retry the chip on the last error · #203',
        'Testing Flutter apps',
      ]);
    });

    testWidgets('when ↓ is pressed on through them, the last on screen, '
        'then the ground of the one the keyboard is on alone changes.', (
      tester,
    ) async {
      await open(tester);
      final rows = find.byType(LivePageRow);
      final rest = groundsOnMenu(tester, rows);

      final changed = <List<int>>[];
      for (var press = 0; press < 3; press++) {
        await pressInMenu(tester, LogicalKeyboardKey.arrowDown);
        final now = groundsOnMenu(tester, rows);
        changed.add([
          for (final (at, ground) in now.indexed)
            if (ground != rest[at]) at,
        ]);
      }

      expect(changed, [
        [0],
        [1],
        [2],
      ]);
    });

    testWidgets(
      'when → is pressed on the second, then ←, '
      "then the site's own menu opens over the sheet on its first item, and closes alone.",
      (tester) async {
        await open(tester);
        await downBy(tester, 2);
        final site = keyboardOn();

        await pressInMenu(tester, LogicalKeyboardKey.arrowRight);
        final its = (
          menus: find.byType(MenuPanel).evaluate().length,
          first: keyboardOn(),
        );
        await pressInMenu(tester, LogicalKeyboardKey.arrowLeft);

        expect(its.menus, 2);
        expect(its.first, isNot(site));
        expect(
          (find.byType(MenuPanel).evaluate().length, keyboardOn()),
          (1, site),
        );
      },
    );
  });

  testWidgets("Given a live page on the phone, its ⋯'s sheet up, "
      'when it is walked by ↓, '
      'then the keyboard comes on each item it has.', (tester) async {
    await showDesignPages(tester, threeSitesWeb());
    await openEach(tester, [syncDemo, pullRequest]);
    await openMore(tester);
    final pressable = pressableInMenu();

    final reached = await walkMenu(tester);

    expect(reached, contains('Copy the address'));
    expect(reached, unorderedEquals(pressable));
  });

  testWidgets("Given a decision's ⋮'s sheet up, "
      'when it is walked by ↓, '
      'then the keyboard comes on History and Copy its id.', (tester) async {
    await showPhoneDecision(
      tester,
      DecisionsPage.backend(),
      DecisionsPage.p8.id,
    );
    await openDecisionMenu(tester);

    final reached = await walkMenu(tester);

    expect(reached, ['History', 'Copy its id']);
  });

  testWidgets('Given two messages staged in Search, their sheet up, '
      'when ↓ is pressed twice, then Enter, '
      'then the second comes back into the box.', (tester) async {
    await openSearchOnThePhone(tester, searchStaging([efforts, codex]));
    await tester.longPress(stack);
    await settle(tester);

    await downBy(tester, 2);
    await pressInMenu(tester, LogicalKeyboardKey.enter);

    expect(written(tester), codex);
  });
}
