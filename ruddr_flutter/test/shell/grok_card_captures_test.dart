import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/picker_fixtures.dart';
import '../support/system.dart';
import 'agent_card_models_test.dart' show backendOn, grokBeyondItsTabs;
import 'agent_card_test.dart' show openCard, openDesignPages;

// Captures of Grok's card (L383), for the coordinator to hold to picker.md's
// *Model*: Design pages on Grok 4.7 · high, its card open, its tabs Grok's
// own models, Composer, Grok 4.6 and Grok 4.7, then ⋯.

void main() {
  testWidgets(
    "Given Design pages open at rest on Grok 4.7 · high, its card open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await openDesignPages(
        tester,
        backendOn(PickerPage.onGrok, const [grokBeyondItsTabs]),
      );
      await openCard(tester);

      final size = await captureWindow(tester, 'grok-card.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages open at rest on Grok 4.7 · high, its card open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setDesktopDrawingSize(tester);
      await openDesignPages(
        tester,
        backendOn(PickerPage.onGrok, const [grokBeyondItsTabs]),
      );
      await openCard(tester);

      final size = await captureWindow(tester, 'grok-card.dark');

      expect(size, desktopDrawing);
    },
  );
}
