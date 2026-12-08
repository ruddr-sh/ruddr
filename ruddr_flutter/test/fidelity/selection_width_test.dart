import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/selection_width_test.dart' show pressSelectAll;
import '../support/captures.dart';
import 'message_boxes_test.dart' show drawChat;

// The box's selection over lines of their own widths paints each line's text
// only, never on to the box's edge (L367), light and dark.

void main() {
  testWidgets(
    'Given Search in the light theme, three lines in its composer, all selected, '
    'when the window is captured, '
    'then the capture is the size of the desktop drawing.',
    (tester) async {
      await drawChat(tester, Brightness.light);
      await pressSelectAll(tester);

      final size = await captureWindow(tester, 'l367/box-selected.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search in the dark theme, three lines in its composer, all selected, '
    'when the window is captured, '
    'then the capture is the size of the desktop drawing.',
    (tester) async {
      await drawChat(tester, Brightness.dark);
      await pressSelectAll(tester);

      final size = await captureWindow(tester, 'l367/box-selected.dark');

      expect(size, desktopDrawing);
    },
  );
}
