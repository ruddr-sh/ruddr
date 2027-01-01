import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/theme_choice.dart';

import '../shell/theme_choice_test.dart'
    show pressThemeKey, startDesktopKeeping;
import '../shell/window_keys_test.dart' show narrowTo500;
import '../support/captures.dart';
import '../support/system.dart';

// Captures of the app's toast saying the theme Ctrl+Shift+L turned to
// (navigation.md, *Ctrl+Shift+L turns the theme*; L766), light and dark: at
// the desktop drawing's size, at the window's bottom right, and in a window
// narrowed to the phone's frame.

void main() {
  testWidgets('Given the desktop under a light system, its theme Auto, '
      'when Ctrl+Shift+L is pressed, "Light theme" in the toast at the bottom right, and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startDesktopKeeping(tester, kept: ThemeChoice.auto);

    await pressThemeKey(tester, times: 1);
    final size = await captureWindow(tester, 'l766/theme-toast.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the desktop under a light system, its theme Auto, '
      'when Ctrl+Shift+L is pressed twice, "Dark theme" in the toast at the bottom right, and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startDesktopKeeping(tester, kept: ThemeChoice.auto);

    await pressThemeKey(tester, times: 2);
    final size = await captureWindow(tester, 'l766/theme-toast.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given the desktop's window narrowed to the phone's frame, under a dark system, its theme Auto, "
    'when Ctrl+Shift+L is pressed, "Light theme" in the toast, and the window is captured, '
    'then the capture is the size of the narrowed window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startDesktopKeeping(tester, kept: ThemeChoice.auto);
      await narrowTo500(tester);

      await pressThemeKey(tester, times: 1);
      final size = await captureWindow(tester, 'l766/theme-toast-narrow.light');

      expect(size, const Size(500, 800));
    },
  );

  testWidgets(
    "Given the desktop's window narrowed to the phone's frame, the device keeping the light theme, "
    'when Ctrl+Shift+L is pressed, "Dark theme" in the toast, and the window is captured, '
    'then the capture is the size of the narrowed window.',
    (tester) async {
      await startDesktopKeeping(tester, kept: ThemeChoice.light);
      await narrowTo500(tester);

      await pressThemeKey(tester, times: 1);
      final size = await captureWindow(tester, 'l766/theme-toast-narrow.dark');

      expect(size, const Size(500, 800));
    },
  );
}
