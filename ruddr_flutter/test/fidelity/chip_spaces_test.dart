import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/chip_spaces_test.dart' show pickReviewer;
import '../shell/mention_picker_test.dart' show press;
import '../support/captures.dart';
import '../support/images.dart';
import '../support/mention_fixtures.dart';
import '../support/system.dart';

// Captures of a chip with a question mark right against it (A698), for the
// coordinator to see that nothing Ruddr keeps beside a chip takes room.

/// Design pages' box in [brightness], app-reviewer picked after 'Ask ', and,
/// its space deleted, '?' written against its chip.
Future<void> _draw(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  setDesktopDrawingSize(tester);
  await pickReviewer(tester, MentionsPage.backend(), words: 'Ask @app-r');
  await press(tester, LogicalKeyboardKey.backspace);
  await typeInComposer(tester, '?');
}

void main() {
  testWidgets(
    "Given a question mark right against app-reviewer's chip, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _draw(tester, Brightness.light);

      final size = await captureWindow(tester, 'a698/chip-spaces.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a question mark right against app-reviewer's chip, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _draw(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a698/chip-spaces.dark');

      expect(size, desktopDrawing);
    },
  );
}
