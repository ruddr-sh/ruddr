import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/short_menu_fixtures.dart';
import '../support/system.dart';
import '../shell/pause_test.dart' show pauseButton;

// Design page 118's states for a chat's menu, six rows, and Pause asking
// first (small-r4/p2 A): menu-row, menu-right and menu-pause on the
// desktop, phone-sheet and phone-pause on the phone, each in both themes,
// beside the page's drawings.

/// Ruddr Coordinator open on the desktop, at the page's 10:16.
Future<void> showCoordinator(WidgetTester tester) => showAgentsPage(
  tester,
  ShortMenuPage.backend(),
  chat: ShortMenuPage.coordinator.id,
  at: ShortMenuPage.drawnAt,
);

/// The menu-row drawing: Ruddr Coordinator's head's ⋯ open.
Future<void> showMenuRow(WidgetTester tester) async {
  await showCoordinator(tester);
  await tester.tap(headerMenu);
  await settle(tester);
}

/// The menu-right drawing: Ruddr Coordinator's row right-clicked, its menu
/// under the pointer.
Future<void> showMenuRight(WidgetTester tester) async {
  await showCoordinator(tester);
  await rightClick(
    tester,
    railRowOf('Ruddr Coordinator'),
    at: const Offset(150, 20),
  );
  await settle(tester);
}

/// The menu-pause drawing: Ruddr Coordinator's head's Pause clicked, its
/// question under it.
Future<void> showMenuPause(WidgetTester tester) async {
  await showCoordinator(tester);
  await tester.tap(pauseButton);
  await settle(tester);
}

/// Ruddr Coordinator open on the phone, at the page's 10:16.
Future<void> showCoordinatorOnPhone(WidgetTester tester) =>
    showAgentsPageOnPhone(
      tester,
      ShortMenuPage.backend(),
      chat: ShortMenuPage.coordinator.id,
      at: ShortMenuPage.drawnAt,
    );

/// The phone-sheet drawing: Ruddr Coordinator's ⋮'s sheet up.
Future<void> showPhoneSheet(WidgetTester tester) async {
  await showCoordinatorOnPhone(tester);
  await tester.tap(headerMenu);
  await settle(tester);
}

/// The phone-pause drawing: Pause… chosen in that sheet, its question at
/// the screen's centre.
Future<void> showPhonePause(WidgetTester tester) async {
  await showPhoneSheet(tester);
  await tester.tap(menuItem('Pause…'));
  await settle(tester);
}

void main() {
  readsSemantics();

  testWidgets('Given the menu-row drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showMenuRow(tester);

    final size = await captureWindow(tester, 'menu-row.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the menu-row drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showMenuRow(tester);

    final size = await captureWindow(tester, 'menu-row.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the menu-right drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showMenuRight(tester);

    final size = await captureWindow(tester, 'menu-right.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the menu-right drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showMenuRight(tester);

    final size = await captureWindow(tester, 'menu-right.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the menu-pause drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showMenuPause(tester);

    final size = await captureWindow(tester, 'menu-pause.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the menu-pause drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showMenuPause(tester);

    final size = await captureWindow(tester, 'menu-pause.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the phone-sheet drawing in the light theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPhoneSheet(tester);

    final size = await captureWindow(tester, 'phone-sheet.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the phone-sheet drawing in the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPhoneSheet(tester);

    final size = await captureWindow(tester, 'phone-sheet.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the phone-pause drawing in the light theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPhonePause(tester);

    final size = await captureWindow(tester, 'phone-pause.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the phone-pause drawing in the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPhonePause(tester);

    final size = await captureWindow(tester, 'phone-pause.dark');

    expect(size, phoneDrawing);
  });
}
