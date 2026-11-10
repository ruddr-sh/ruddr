import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/window_buttons_test.dart' show buttonOf, restMouseOn;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// Opens Search in a desktop window as wide as a drawing, framed by
/// [frame], its header row on the page under the window's buttons.
Future<void> openSearch(WidgetTester tester, FakeFrame frame) async {
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.chats,
      threads: {ChatState.search.id: ChatState.searchThread},
    ),
    frame: frame,
  );
  await showChat(tester, ChatState.search.id);
  // Design pages' agent works and its avatar never comes to rest, so the
  // capture waits out the rest's motion instead.
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Opens P8 in the side panel beside Design pages, in a desktop window as
/// wide as a drawing, the panel's head on the surface under the window's
/// buttons.
Future<void> openP8(WidgetTester tester) async {
  await pumpApp(tester, backend: DecisionsPage.backend(), frame: FakeFrame());
  await readDecisions(tester);
  await showChat(tester, DecisionsPage.designPages.id);
  openDecision(tester, DecisionsPage.p8.id);
  await tester.pump();
  await settle(tester);
}

void main() {
  testWidgets(
    'Given the mouse resting on minimize over a chat in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openSearch(tester, FakeFrame());
      await restMouseOn(tester, buttonOf(Glyphs.minimize));
      await settle(tester);

      final size = await captureWindow(tester, 'buttons-hover.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the mouse resting on minimize over a chat in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openSearch(tester, FakeFrame());
      await restMouseOn(tester, buttonOf(Glyphs.minimize));
      await settle(tester);

      final size = await captureWindow(tester, 'buttons-hover.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the mouse resting on close over a chat in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openSearch(tester, FakeFrame());
      await restMouseOn(tester, buttonOf(Glyphs.close));
      await settle(tester);

      final size = await captureWindow(tester, 'buttons-close.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given the mouse resting on close over a chat in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await openSearch(tester, FakeFrame());
    await restMouseOn(tester, buttonOf(Glyphs.close));
    await settle(tester);

    final size = await captureWindow(tester, 'buttons-close.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given close pressed and held over a chat in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await openSearch(tester, FakeFrame());
    final mouse = await restMouseOn(tester, buttonOf(Glyphs.close));
    await mouse.down(tester.getCenter(buttonOf(Glyphs.close)));
    await settle(tester);

    final size = await captureWindow(tester, 'buttons-pressed.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given close pressed and held over a chat in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await openSearch(tester, FakeFrame());
    final mouse = await restMouseOn(tester, buttonOf(Glyphs.close));
    await mouse.down(tester.getCenter(buttonOf(Glyphs.close)));
    await settle(tester);

    final size = await captureWindow(tester, 'buttons-pressed.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given the mouse resting on maximize over the side panel in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openP8(tester);
      await restMouseOn(tester, buttonOf(Glyphs.maximize));
      await settle(tester);

      final size = await captureWindow(tester, 'buttons-panel.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the mouse resting on maximize over the side panel in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openP8(tester);
      await restMouseOn(tester, buttonOf(Glyphs.maximize));
      await settle(tester);

      final size = await captureWindow(tester, 'buttons-panel.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given a maximized window over a chat in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await openSearch(tester, FakeFrame(maximized: true));

    final size = await captureWindow(tester, 'buttons-restore.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a maximized window over a chat in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await openSearch(tester, FakeFrame(maximized: true));

    final size = await captureWindow(tester, 'buttons-restore.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given the mouse resting on close in a window narrow enough for the phone's layout, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      const window = Size(500, 800);
      setWindowSize(tester, window);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await restMouseOn(tester, buttonOf(Glyphs.close));
      await settle(tester);

      final size = await captureWindow(tester, 'buttons-narrow.light');

      expect(size, window);
    },
  );

  testWidgets(
    "Given the mouse resting on close in a window narrow enough for the phone's layout, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      const window = Size(500, 800);
      setWindowSize(tester, window);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await restMouseOn(tester, buttonOf(Glyphs.close));
      await settle(tester);

      final size = await captureWindow(tester, 'buttons-narrow.dark');

      expect(size, window);
    },
  );
}
