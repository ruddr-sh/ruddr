import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/captures.dart';
import '../support/long_turn.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/system.dart';

// A thread that scrolls up while there's more (L104), on the phone: Retry
// fix in a turn of yours whose calls fill 25 pages, read as far as the fill
// reads, what it draws fitting the screen, dragged down while the page
// before comes.

/// Opens Retry fix on the phone, its 21st page before the newest on its
/// way, lets it read as far as it reads, and drags its thread down, letting
/// the line where its history will stand open in.
Future<void> dragLongTurn(WidgetTester tester) async {
  setWindowSize(tester, phoneScreen);
  final api = longTurn(pages: 25, lead: inYourTurn)..heldPages.add((1, 'p21'));
  await openRetryFix(tester, api);
  await readOn(tester);
  await tester.drag(find.byType(ThreadView), const Offset(0, 200));
  await readOn(tester);
}

void main() {
  testWidgets(
    'Given Retry fix in a long turn on the phone in the light theme, dragged '
    'down, '
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await dragLongTurn(tester);

      final size = await captureWindow(tester, 'more-above.phone-up.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given Retry fix in a long turn on the phone in the dark theme, dragged '
    'down, '
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await dragLongTurn(tester);

      final size = await captureWindow(tester, 'more-above.phone-up.dark');

      expect(size, phoneScreen);
    },
  );
}
