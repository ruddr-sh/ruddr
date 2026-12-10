import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_language_test.dart' show openPicker;
import 'review_popups_test.dart' show line43, pickerBackend;

// Captures of a peek that finds nothing (A251; L373), for the coordinator
// to hold to loading.md's failed reading: Ruddr's still face over "state
// has no definition", in the definition's card, with no Try again.

/// The picker's definition card of state on line 43, which has none.
Future<void> showNone(WidgetTester tester) async {
  await openPicker(tester, pickerBackend());
  await ctrlClickWord(tester, line43, 'state');
}

void main() {
  testWidgets(
    "Given state's definition card on the picker's line 43, which has none, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNone(tester);

      final size = await captureWindow(tester, 'review-peek-none.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given state's definition card on the picker's line 43, which has none, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNone(tester);

      final size = await captureWindow(tester, 'review-peek-none.dark');

      expect(size, desktopDrawing);
    },
  );
}
