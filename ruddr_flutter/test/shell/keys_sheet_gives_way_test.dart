import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/keys.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/rail_find.dart';
import 'keys_sheet_test.dart' show keysSheet, pressShowKeys;
import 'window_keys_test.dart'
    show clickComposer, openDesignPages, withAllDoors;

// Keys' sheet gives way to what another of the window's keys opens (L699):
// never over it, the keys gone from it.

void main() {
  group(
    "Given Keys' sheet open over Design pages, its box holding the cursor,",
    () {
      testWidgets('when Ctrl+K is pressed, '
          "then the rail's Find is open, and Keys' sheet is gone.", (
        tester,
      ) async {
        await openDesignPages(tester, withAllDoors());
        await clickComposer(tester);
        await pressShowKeys(tester);

        await pressKey(tester, LogicalKeyboardKey.keyK, ctrl: true);
        await letPageSettle(tester);

        expect(
          (railFind.evaluate().length, keysSheet.evaluate().length),
          (1, 0),
        );
      });

      testWidgets('when Ctrl+K and then Escape are pressed, '
          "then the rail's Find is gone, and the cursor is in the box again.", (
        tester,
      ) async {
        await openDesignPages(tester, withAllDoors());
        await clickComposer(tester);
        await pressShowKeys(tester);

        await pressKey(tester, LogicalKeyboardKey.keyK, ctrl: true);
        await letPageSettle(tester);
        await pressKey(tester, LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(
          (
            railFind.evaluate().length,
            tester.widget<EditableText>(composerField).focusNode.hasFocus,
          ),
          (0, true),
        );
      });

      testWidgets('when Ctrl+N is pressed, '
          "then a new chat is open, and Keys' sheet is gone.", (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickComposer(tester);
        await pressShowKeys(tester);

        await pressKey(tester, LogicalKeyboardKey.keyN, ctrl: true);
        await letPageSettle(tester);

        expect(
          (
            inChatArea('New chat').evaluate().length,
            keysSheet.evaluate().length,
          ),
          (1, 0),
        );
      });
    },
  );
}
