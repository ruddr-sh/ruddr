import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phone/page_sheet_test.dart' show sheetGrab;
import '../phone/sheet_pulls_up_test.dart'
    show pullAndLet, tenNotesBackend, toTheTop;
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import 'pages_test.dart' show drawPhonePage, phoneRule, putThreadsAway;

// Design page 21's sheet that pulls up (A96): A page's threads, the
// decisions page with your ten notes, its threads resting on the page's
// lower half, their list fading at its foot; and Pulled up, the sheet
// taking the page under its app bar; on the phone in both themes, beside
// the page's drawings.

/// The decisions page full screen on the phone in [brightness], your ten
/// notes on it, its threads up in the sheet.
Future<void> drawTenThreads(WidgetTester tester, Brightness brightness) async {
  await drawPhonePage(
    tester,
    brightness,
    backend: tenNotesBackend(),
    notePlaces: {'n4': phoneRule(0), 'n1': phoneRule(2)},
    questionPlaces: {'9': phoneRule(2)},
  );
  await putThreadsAway(tester);
  await openThreads(tester);
}

/// As [drawTenThreads], the sheet then pulled up by its grab.
Future<void> drawPulledUp(WidgetTester tester, Brightness brightness) async {
  await drawTenThreads(tester, brightness);
  await pullAndLet(tester, sheetGrab, toTheTop(tester));
  await settle(tester);
}

void main() {
  readsSemantics();

  testWidgets("Given the page's threads drawing in the light theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawTenThreads(tester, Brightness.light);

    final size = await captureWindow(tester, 'phone-sheet-rests.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given the page's threads drawing in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawTenThreads(tester, Brightness.dark);

    final size = await captureWindow(tester, 'phone-sheet-rests.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the pulled up drawing in the light theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPulledUp(tester, Brightness.light);

    final size = await captureWindow(tester, 'phone-sheet-pulled.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the pulled up drawing in the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPulledUp(tester, Brightness.dark);

    final size = await captureWindow(tester, 'phone-sheet-pulled.dark');

    expect(size, phoneDrawing);
  });
}
