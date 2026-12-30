import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/clock_icon.dart';

import '../support/windows_notifications.dart';
import 'package_notifications_test.dart' show startNotifications;

// What the system says the first time you close Ruddr's window (design page
// 129; A546): that Ruddr goes on calling you, where it is, and how to quit it.
// And what it says of a new version that didn't start while it was (A665).

void main() {
  group('Given Ruddr on Windows, its window closed for the first time,', () {
    late FakeWindowsToasts windows;

    setUp(() {
      windows = FakeWindowsToasts(
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
      );
    });

    test('when it says so, '
        'then Windows shows its words, with Quit Ruddr and Dismiss.', () async {
      final notifications = await startNotifications(from: null);

      await notifications.showClosed();

      final said = windows.xml.values.single;
      expect(RegExp('<text>(.*?)</text>').allMatches(said).map((m) => m[1]), [
        'Ruddr still calls you',
        "It's under ^ by the clock. Quit is there too.",
      ]);
      expect(RegExp('content="(.*?)"').allMatches(said).map((m) => m[1]), [
        'Quit Ruddr',
        'Dismiss',
      ]);
    });

    test('when you pick Quit Ruddr on it, '
        'then Ruddr hears it, and no call is opened.', () async {
      final notifications = await startNotifications(from: null);
      await notifications.showClosed();
      final opened = <Object>[];
      notifications.opened.listen(opened.add);
      final picked = notifications.closedPicked.first.timeout(
        const Duration(minutes: 1),
      );

      windows.click(_argumentOf('Quit Ruddr', windows.xml.values.single));
      final pick = await picked;

      expect(pick, ClockPick.quit);
      expect(opened, isEmpty);
    });

    test('when the window opens again, '
        'then nothing of it is left.', () async {
      final notifications = await startNotifications(from: null);

      await notifications.showClosed();
      await notifications.takeClosedDown();

      expect(windows.showing, isEmpty);
    });
  });

  group("Given 1.2.0 that didn't start while Ruddr was closed on Windows,", () {
    late FakeWindowsToasts windows;

    setUp(() {
      windows = FakeWindowsToasts(
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
      );
    });

    test('when it says so, '
        'then Windows shows its words, with Open and Dismiss.', () async {
      final notifications = await startNotifications(from: null);

      await notifications.showNotStarted('1.2.0');

      final said = windows.xml.values.single;
      expect(RegExp('<text>(.*?)</text>').allMatches(said).map((m) => m[1]), [
        "Ruddr 1.2.0 didn't start",
        'This version goes on. Reopen tries again.',
      ]);
      expect(RegExp('content="(.*?)"').allMatches(said).map((m) => m[1]), [
        'Open',
        'Dismiss',
      ]);
    });

    test('when you pick Open on it, '
        'then Ruddr hears it.', () async {
      final notifications = await startNotifications(from: null);
      await notifications.showNotStarted('1.2.0');
      final picked = notifications.closedPicked.first.timeout(
        const Duration(minutes: 1),
      );

      windows.click(_argumentOf('Open', windows.xml.values.single));
      final pick = await picked;

      expect(pick, ClockPick.open);
    });

    test('when Ruddr tries it again, '
        'then nothing of it is left.', () async {
      final notifications = await startNotifications(from: null);
      await notifications.showNotStarted('1.2.0');

      await notifications.takeNotStartedDown();

      expect(windows.showing, isEmpty);
    });
  });
}

/// What the button called [content] in [toast] gives back, as Windows does.
String _argumentOf(String content, String toast) => RegExp(
  'content="$content" arguments="(.*?)"',
).firstMatch(toast)![1]!.replaceAll('&quot;', '"');
