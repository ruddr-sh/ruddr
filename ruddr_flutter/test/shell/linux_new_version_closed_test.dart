@TestOn('linux')
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/clock_icon.dart';
import 'package:ruddr_flutter/src/shell/goes_on_closed.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/clock_icon.dart';
import '../support/fixtures.dart';
import '../support/linux_desktop.dart';
import '../support/motion.dart';
import 'new_version_closed_test.dart' show startB1, startNext;

// What a Linux desktop still shows of Ruddr as a new version takes its place
// by itself (A546): the desktop gives a click back by a number of its own, so
// the new one knows it from the one before. Windows' is in
// new_version_closed_test.dart.

/// Every test here runs as on Linux.
final onLinux = TargetPlatformVariant.only(TargetPlatform.linux);

void main() {
  group('Given a Linux desktop that shows what Ruddr said on b1, '
      'and b2 in its place, its window closed,', () {
    late LinuxDesktop gnome;
    late FakeBackend backend;
    late ClosingFrame next;

    /// Has b1 say what [says] does, then b2 take its place by itself.
    Future<void> takeB2(
      WidgetTester tester,
      Future<void> Function() says,
    ) async {
      gnome = await LinuxDesktop.start(
        tester,
        notifies: true,
        idle: null,
        tellsLock: false,
      );
      backend = callsBackend();
      final install = FakeInstall(build: 'b2');
      final frame = ClosingFrame();
      await startB1(
        tester,
        install: install,
        frame: frame,
        backend: backend,
        notifications: gnome.notifications,
      );
      await tester.runAsync(says);
      await gnome.answer();
      frame.close();
      await tester.pump(renewsAfter);
      await settle(tester);
      await gnome.startsNext(startedWith: install.starts.single);
      next = await startNext(
        tester,
        install: install,
        backend: backend,
        notifications: gnome.notifications,
      );
      await gnome.answer();
    }

    testWidgets("when you click Cadernos's call, "
        "then b2 opens on Cadernos, its window holding your click's token.", (
      tester,
    ) async {
      await takeB2(
        tester,
        () => gnome.notifications.show(CallsPage.cadernosFinished),
      );

      await gnome.click(CallsPage.cadernosFinished, token: 'a-click');
      await settle(tester);

      expect(next.closed.value, isFalse);
      expect(
        containerOf(tester).read(openChatIdProvider),
        ChatState.cadernos.id,
      );
      expect(gnome.tokens, contains('a-click'));
    }, variant: onLinux);

    testWidgets('when you pick Quit Ruddr on the first notice, '
        'then b2 hears it.', (tester) async {
      await takeB2(tester, () => gnome.closedNote.showClosed());
      final picked = <ClockPick>[];
      gnome.closedNote.closedPicked.listen(picked.add);

      await gnome.pick('Ruddr still calls you', 'quit', token: 'a-click');

      expect(picked, [ClockPick.quit]);
    }, variant: onLinux);
  });
}
