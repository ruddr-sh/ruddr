@TestOn('linux')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/clock_icon.dart';

import '../support/linux_desktop.dart';

// What a Linux desktop says the first time you close Ruddr's window (A546),
// over D-Bus as the desktop hears it; Windows' is closed_note_test.dart.

void main() {
  group(
    'Given Ruddr on a Linux desktop, its window closed for the first time,',
    () {
      testWidgets('when it says so, '
          "then the desktop shows it in Linux's words.", (tester) async {
        final desktop = await LinuxDesktop.start(
          tester,
          notifies: true,
          idle: null,
          tellsLock: false,
        );

        await tester.runAsync(desktop.closedNote.showClosed);

        expect(desktop.shown, [
          (
            title: 'Ruddr still calls you',
            body: 'Its icon is in your desktop&apos;s bar. Quit is there too.',
          ),
        ]);
      });

      testWidgets('when you pick Quit Ruddr on it, '
          'then Ruddr hears it.', (tester) async {
        final desktop = await LinuxDesktop.start(
          tester,
          notifies: true,
          idle: null,
          tellsLock: false,
        );
        await tester.runAsync(desktop.closedNote.showClosed);
        final picked = <ClockPick>[];
        desktop.closedNote.closedPicked.listen(picked.add);

        await desktop.pick('Ruddr still calls you', 'quit', token: 'a-click');

        expect(picked, [ClockPick.quit]);
      });

      testWidgets('when you click it, '
          'then Ruddr opens, its window holding the token of your click.', (
        tester,
      ) async {
        final desktop = await LinuxDesktop.start(
          tester,
          notifies: true,
          idle: null,
          tellsLock: false,
        );
        await tester.runAsync(desktop.closedNote.showClosed);
        final picked = <ClockPick>[];
        desktop.closedNote.closedPicked.listen(picked.add);

        await desktop.pick(
          'Ruddr still calls you',
          'default',
          token: 'a-click',
        );

        expect(picked, [ClockPick.open]);
        expect(desktop.tokens, ['a-click']);
      });

      testWidgets('when the window opens again, '
          'then the desktop shows nothing of it.', (tester) async {
        final desktop = await LinuxDesktop.start(
          tester,
          notifies: true,
          idle: null,
          tellsLock: false,
        );

        await tester.runAsync(desktop.closedNote.showClosed);
        await tester.runAsync(desktop.closedNote.takeClosedDown);

        expect(desktop.shown, isEmpty);
      });
    },
  );
}
