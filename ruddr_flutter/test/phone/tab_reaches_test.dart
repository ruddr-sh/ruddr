import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/key_stops.dart' show TakesKeys;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;

import '../support/app.dart';
import '../support/key_stops.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_head_fixtures.dart';
import '../support/semantics.dart';
import '../support/terminal.dart' show keyBytes;
import 'live_page_test.dart' show showDesignPages, threeSitesWeb;
import 'menus_test.dart' show homeRowOf;
import 'push_test.dart' show rowOf;
import 'terminal_keyboard_test.dart' show retryFixReady, typedIn;

// A keyboard joined to the phone reaches every button as the desktop's does
// (navigation.md, *Tab reaches every button*; A660, A681).

void main() {
  readsSemantics();

  testWidgets(
    'Given Home on the phone, '
    'when Tab is pressed until it comes round, '
    'then it comes on every button a screen reader can press, but the rows of a list.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
        clock: drawingClock(PhoneHead.drawnAt),
      );
      await settle(tester);
      final pressable = pressableOutsideLists(tester);

      final reached = await tabRound(tester);

      expect(pressable, isNotEmpty);
      expect(missedOf(pressable, reached), isEmpty);
    },
  );

  testWidgets(
    'Given a chat open on the phone, '
    'when Tab is pressed until it comes round, '
    'then it comes on every button a screen reader can press there, and on none of Home under it.',
    (tester) async {
      await showDesignPages(tester, threeSitesWeb());
      await settle(tester);
      final pressable = pressableOutsideLists(tester);

      final reached = await tabRound(tester);

      expect(pressable, isNotEmpty);
      expect(missedOf(pressable, reached), isEmpty);
      expect(reached.values, isNot(contains('Home')));
    },
  );

  testWidgets('Given Home on the phone, '
      'when Tab is pressed until it comes round, '
      'then a screen reader hears the keyboard on all it came on.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
      clock: drawingClock(PhoneHead.drawnAt),
    );
    await settle(tester);

    expect(await unheardRound(tester), isEmpty);
  });

  testWidgets("Given a stopped agent's terminal open on the phone, "
      'when Tab comes on it, Enter is pressed and then Tab, '
      'then the agent gets that Tab, and nothing before it.', (tester) async {
    final backend = retryFixReady();
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: backend);
    await tester.tap(rowOf('Retry fix · pebble_sync'));
    await settle(tester);
    await tester.tap(find.text('Open its terminal'));
    await settle(tester);
    await tabTo(tester, find.byType(TakesKeys));

    await pressOn(tester, LogicalKeyboardKey.enter);
    final before = typedIn(backend);
    await pressOn(tester, LogicalKeyboardKey.tab);

    expect((before, typedIn(backend)), ('', keyBytes.tab));
  });

  testWidgets("Given a chat's row on Home, "
      'when its sheet is open and Tab is pressed, '
      'then the sheet closes and the keyboard is on Home again.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
      clock: drawingClock(PhoneHead.drawnAt),
    );
    await tester.longPress(homeRowOf('Conflict resolution v2'));
    await settle(tester);

    final [on] = await tab(tester);

    expect(find.byType(MenuPanel), findsNothing);
    expect(on, isNotNull);
  });
}
