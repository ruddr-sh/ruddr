import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/page_margin_test.dart' show p9Card;
import '../shell/page_one_margin_test.dart'
    show marginBackend, n1At, n4At, p9At, restOn;
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import 'doors_test.dart' show navigationDrawing;
import 'pages_test.dart' show drawPage, drawPhonePage, phoneRule;

// A page's questions among its threads, in one margin (A78), beside design
// page 14's v9, step 3, and v10's rule 3: the decisions page given the
// window, its threads beside it under their head, every card folded to its
// line, P10's at the top under the head and P9's unfolded as the pointer
// rests on it; and P9 whole in the phone's sheet under its head.

/// The decisions page given the window in [brightness], as wide as page 14
/// draws it, P9 and P10 open on it and your two notes, its threads beside
/// it, the pointer resting on P9's card, which unfolds over n1's.
Future<void> drawResting(WidgetTester tester, Brightness brightness) async {
  await drawPage(
    tester,
    brightness,
    backend: marginBackend(),
    window: navigationDrawing,
    notePlaces: {'n4': n4At, 'n1': n1At},
    questionPlaces: {'9': p9At},
  );
  await openThreads(tester);
  await restOn(tester, p9Card);
  await settle(tester);
}

/// The decisions page given the window in [brightness], as wide as page 14
/// draws it, its threads beside it, and P9, the question waiting on you,
/// opened from its card whole in the margin: the owner's case of L102,
/// where the line between the page and its margin went missing.
Future<void> drawQuestion(WidgetTester tester, Brightness brightness) async {
  await drawPage(
    tester,
    brightness,
    backend: marginBackend(),
    window: navigationDrawing,
    notePlaces: {'n4': n4At, 'n1': n1At},
    questionPlaces: {'9': p9At},
  );
  await openThreads(tester);
  await tester.tap(p9Card);
  await settle(tester);
}

/// The decisions page on the phone in [brightness], opened from its card
/// at P9, the question waiting on you, whole in the page's sheet under its
/// head.
Future<void> drawPhoneQuestion(
  WidgetTester tester,
  Brightness brightness,
) async {
  await drawPhonePage(
    tester,
    brightness,
    backend: marginBackend(),
    notePlaces: {'n4': phoneRule(0)},
    questionPlaces: {'9': phoneRule(2)},
  );
}

void main() {
  testWidgets(
    'Given the margin with the pointer resting on P9 in the light theme, '
    'when the window is captured, '
    "then the capture is the size of page 14's drawing.",
    (tester) async {
      await drawResting(tester, Brightness.light);

      final size = await captureWindow(tester, 'margin-rest.light');

      expect(size, navigationDrawing);
    },
  );

  testWidgets(
    'Given the margin with the pointer resting on P9 in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of page 14's drawing.",
    (tester) async {
      await drawResting(tester, Brightness.dark);

      final size = await captureWindow(tester, 'margin-rest.dark');

      expect(size, navigationDrawing);
    },
  );

  testWidgets("Given P9 whole in the phone's sheet in the light theme, "
      'when the window is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneQuestion(tester, Brightness.light);

    final size = await captureWindow(tester, 'margin-phone-question.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given P9 whole in the phone's sheet in the dark theme, "
      'when the window is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneQuestion(tester, Brightness.dark);

    final size = await captureWindow(tester, 'margin-phone-question.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given P9 whole in the margin in the light theme, '
      'when the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await drawQuestion(tester, Brightness.light);

    final size = await captureWindow(tester, 'margin-question.light');

    expect(size, navigationDrawing);
  });

  testWidgets('Given P9 whole in the margin in the dark theme, '
      'when the window is captured, '
      "then the capture is the size of page 14's drawing.", (tester) async {
    await drawQuestion(tester, Brightness.dark);

    final size = await captureWindow(tester, 'margin-question.dark');

    expect(size, navigationDrawing);
  });
}
