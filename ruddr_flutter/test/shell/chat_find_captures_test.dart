import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/chat_find.dart';
import '../support/chat_menu.dart' show headerMenu;
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// Captures of Find in a chat, for the coordinator's check against page 129's
// four states (`#find-chat`, `#find-menu`, `#phone-find`, `#phone-at`; A550).

/// Design pages with its Find open on *context*, six found so far, on the
/// newest of them.
Future<void> showFound(WidgetTester tester) async {
  final backend = Threaded.backend();
  await startThreaded(tester, backend);
  await openChatFind(tester);
  await lookInChat(tester, 'context');
  await tellFound(tester, backend, ContextFound.soFar);
  await pressKey(tester, LogicalKeyboardKey.arrowDown);
  await settle(tester);
}

/// The menu of Design pages.
Future<void> showMenu(WidgetTester tester) async {
  await startThreaded(tester, Threaded.backend());
  await tester.tap(headerMenu);
  await settle(tester);
}

/// Design pages on the phone with its Find open on *context*, six found so
/// far.
Future<void> showPhoneFound(WidgetTester tester) async {
  final backend = Threaded.backend();
  await startThreadedPhone(tester, backend);
  await chooseChatFind(tester);
  await lookInChat(tester, 'context');
  await tellFound(tester, backend, ContextFound.soFar);
}

/// Design pages on a phone newer than its PC's Ruddr, which lacks Find, open
/// on *context*.
Future<void> showPhoneOlder(WidgetTester tester) async {
  await startThreadedPhone(tester, Threaded.backend()..lacks.add('chat.find'));
  await chooseChatFind(tester);
  await lookInChat(tester, 'context');
  await settle(tester);
}

/// The phone's Design pages at the newest of them.
Future<void> showPhoneAtFound(WidgetTester tester) async {
  await showPhoneFound(tester);
  await tester.tap(foundRow(ContextFound.question.text));
  await settle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    'Given Design pages at the newest its Find found, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFound(tester);

      final size = await captureWindow(tester, 'find-chat.light');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    'Given Design pages at the newest its Find found, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFound(tester);

      final size = await captureWindow(tester, 'find-chat.dark');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets("Given Design pages' menu open, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showMenu(tester);

    final size = await captureWindow(tester, 'find-menu.light');

    expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
  });

  testWidgets("Given Design pages' menu open, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showMenu(tester);

    final size = await captureWindow(tester, 'find-menu.dark');

    expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
  });

  testWidgets(
    "Given what Design pages' Find found on the phone, in the light theme, "
    'when the screen is captured, '
    'then the capture is the size of the screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneFound(tester);

      final size = await captureWindow(tester, 'phone-find.light');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given what Design pages' Find found on the phone, in the dark theme, "
    'when the screen is captured, '
    'then the capture is the size of the screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneFound(tester);

      final size = await captureWindow(tester, 'phone-find.dark');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given the phone's Design pages at the newest its Find found, in the light theme, "
    'when the screen is captured, '
    'then the capture is the size of the screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneAtFound(tester);

      final size = await captureWindow(tester, 'phone-at.light');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given the phone's Design pages at the newest its Find found, in the dark theme, "
    'when the screen is captured, '
    'then the capture is the size of the screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneAtFound(tester);

      final size = await captureWindow(tester, 'phone-at.dark');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given Find in Design pages on a phone newer than its PC's Ruddr, in the light theme, "
    'when the screen is captured, '
    'then the capture is the size of the screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneOlder(tester);

      final size = await captureWindow(tester, 'phone-find-older.light');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given Find in Design pages on a phone newer than its PC's Ruddr, in the dark theme, "
    'when the screen is captured, '
    'then the capture is the size of the screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneOlder(tester);

      final size = await captureWindow(tester, 'phone-find-older.dark');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );
}
