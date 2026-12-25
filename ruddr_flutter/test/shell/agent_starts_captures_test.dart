import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';
import '../support/starts.dart';
import '../support/stops.dart';
import '../support/system.dart';

// Captures of an agent's start (A487), for the coordinator to look at:
// Design pages' first start since 14:31, your first message waiting for it,
// at 40 s, then called after the 5 minutes its server gives a start.

/// Every chat at rest, with Design pages as [designPages], your first
/// message in it waiting for its agent.
FakeBackend _firstStart(Chat designPages) => FakeBackend(
  chats: [
    for (final chat in ChatState.atRest)
      chat.id == designPages.id ? designPages : chat,
  ],
  projects: Projects.all,
  threads: {
    ChatState.designPages.id: [
      YourMessage(
        id: 'ask',
        at: at(14, 31),
        text: 'Draw the Projects view.',
        queued: true,
        held: true,
      ),
    ],
  },
);

/// Design pages starting since 14:31, a start given 5 minutes.
Chat _starting() =>
    designPagesStarting(since: at(14, 31), limit: const Duration(minutes: 5));

/// Design pages called after 5 minutes.
Chat _called() => designPagesCalled(limit: const Duration(minutes: 5));

void main() {
  testWidgets(
    'Given Design pages open on the desktop in the light theme, its agent starting since 14:31, '
    'when its start has lasted 40 s and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showOnDesktop(tester, _firstStart(_starting()));

      await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));
      final size = await captureWindow(tester, 'agent-starts.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages open on the desktop in the dark theme, its agent starting since 14:31, '
    'when its start has lasted 40 s and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showOnDesktop(tester, _firstStart(_starting()));

      await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));
      final size = await captureWindow(tester, 'agent-starts.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages open on the desktop in the light theme, its agent starting since 14:31, '
    'when the server calls it after 5 minutes and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = _firstStart(_starting());
      await showOnDesktop(tester, backend);
      await comeTo(tester, at(14, 36));

      await tellDesignPages(tester, backend, _called());
      final size = await captureWindow(tester, 'agent-start-called.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages open on the desktop in the dark theme, its agent starting since 14:31, '
    'when the server calls it after 5 minutes and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = _firstStart(_starting());
      await showOnDesktop(tester, backend);
      await comeTo(tester, at(14, 36));

      await tellDesignPages(tester, backend, _called());
      final size = await captureWindow(tester, 'agent-start-called.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages open on the phone in the light theme, its agent starting since 14:31, '
    'when its start has lasted 40 s and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showOnPhone(tester, _firstStart(_starting()));

      await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));
      final size = await captureWindow(tester, 'agent-starts-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone's Home in the dark theme, Design pages' agent starting since 14:31, "
    'when its start has lasted 40 s and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: _firstStart(_starting()));

      await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));
      final size = await captureWindow(tester, 'agent-starts-home.dark');

      expect(size, phoneDrawing);
    },
  );
}
