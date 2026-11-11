import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// The shell page's chats with Search's thread, and [machine].
FakeBackend pageBackend(Machine machine) => FakeBackend(
  chats: ChatState.chats,
  threads: {ChatState.search.id: ChatState.searchThread},
  machine: machine,
);

/// Starts the app as a desktop drawing on the page's chats and [machine],
/// and opens Search, as the page's chat and machine states draw it.
Future<void> showSearchWithMachine(WidgetTester tester, Machine machine) async {
  await showDesktop(tester, pageBackend(machine));
  openChat(tester, ChatState.search.id);
  // Design pages' agent works and its avatar never comes to rest, so the
  // capture waits out the rest's motion instead.
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Starts the app at the phone drawing's size on the page's chats and
/// [machine], as the page's home draws it.
Future<void> showHomeWithMachine(WidgetTester tester, Machine machine) async {
  await showPhone(tester, pageBackend(machine));
  // The working avatar keeps moving; wait only for finite transitions.
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets(
    "Given Search's chat drawing with the page's machine in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, MachinePage.drawn);

      final size = await captureWindow(tester, 'machine-bar.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's chat drawing with the page's machine in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, MachinePage.drawn);

      final size = await captureWindow(tester, 'machine-bar.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the Machine panel open over Search's chat drawing in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, MachinePage.drawn);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      final size = await captureWindow(tester, 'machine-panel.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the Machine panel open over Search's chat drawing in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, MachinePage.drawn);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      final size = await captureWindow(tester, 'machine-panel.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the Machine panel open from Claude's figure over Search's chat drawing in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, MachinePage.drawn);
      await openMachinePanel(tester, findGlyph(Glyphs.claude));

      final size = await captureWindow(tester, 'machine-panel-left.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the Machine panel open from Claude's figure over Search's chat drawing in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, MachinePage.drawn);
      await openMachinePanel(tester, findGlyph(Glyphs.claude));

      final size = await captureWindow(tester, 'machine-panel-left.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the Machine panel open over Search's chat drawing, with WSL's disk under C:, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, MachinePage.withWslDisk);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      final size = await captureWindow(tester, 'machine-panel-wsl-disk.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the Machine panel open over Search's chat drawing, with WSL's disk under C:, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, MachinePage.withWslDisk);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      final size = await captureWindow(tester, 'machine-panel-wsl-disk.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Home with the drawing's chats and the page's machine in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showHomeWithMachine(tester, MachinePage.drawn);

      final size = await captureWindow(tester, 'phone-machine-home.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Home with the drawing's chats and the page's machine in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showHomeWithMachine(tester, MachinePage.drawn);

      final size = await captureWindow(tester, 'phone-machine-home.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets("Given the Machine panel's sheet over Home in the light theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showHomeWithMachine(tester, MachinePage.drawn);
    await openMachineSheet(tester);

    final size = await captureWindow(tester, 'phone-machine-sheet.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given the Machine panel's sheet over Home in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showHomeWithMachine(tester, MachinePage.drawn);
    await openMachineSheet(tester);

    final size = await captureWindow(tester, 'phone-machine-sheet.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given the Machine panel's sheet over Home, with WSL's disk under C:, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showHomeWithMachine(tester, MachinePage.withWslDisk);
      await openMachineSheet(tester);

      final size = await captureWindow(
        tester,
        'phone-machine-sheet-wsl-disk.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the Machine panel's sheet over Home, with WSL's disk under C:, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showHomeWithMachine(tester, MachinePage.withWslDisk);
      await openMachineSheet(tester);

      final size = await captureWindow(
        tester,
        'phone-machine-sheet-wsl-disk.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
