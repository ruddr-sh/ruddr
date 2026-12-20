import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/theme_choice.dart';

import '../shell/theme_choice_test.dart'
    show pressThemeKey, startDesktopKeeping;
import '../shell/window_keys_test.dart' show narrowTo500;
import '../support/captures.dart';
import '../support/system.dart';

// Captures of the window's foot saying the theme Ctrl+Shift+L turned to
// (navigation.md, *Ctrl+Shift+L turns the theme*; A371), light and dark,
// at the desktop drawing's size, for the coordinator to hold to the bar's
// start, where it says what's out of reach (loading.md); and the app's
// toast saying it in a window narrowed to the phone's frame (the
// coordinator on A371, B).

void main() {
  testWidgets('Given the desktop under a light system, its theme Auto, '
      'when Ctrl+Shift+L is pressed, "Light theme" at the foot, and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startDesktopKeeping(tester, kept: ThemeChoice.auto);

    await pressThemeKey(tester, times: 1);
    final size = await captureWindow(tester, 'a371/theme-word.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the desktop under a light system, its theme Auto, '
      'when Ctrl+Shift+L is pressed twice, "Dark theme" at the foot, and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startDesktopKeeping(tester, kept: ThemeChoice.auto);

    await pressThemeKey(tester, times: 2);
    final size = await captureWindow(tester, 'a371/theme-word.dark');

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
      final size = await captureWindow(tester, 'a371/theme-toast-narrow.light');

      expect(size, const Size(500, 800));
    },
  );
}
