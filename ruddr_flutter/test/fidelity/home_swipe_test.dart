import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phone/home_swipe_test.dart' show holdAcross, startOnHome;
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';

// The phone's Home mid-swipe from All to Focus (design page 51, *The
// phone's Home*, state sw; phone.md, *A swipe across Home's list moves to
// the next view*): the lens's raised ground a third of the way to Focus,
// following the finger, the one list as it was.

void main() {
  testWidgets("Given the phone's Home on All, in the light theme, "
      'when its list is held a third of the screen to the left and the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHome(tester);
    final finger = await holdAcross(tester, -1 / 3);

    final size = await captureWindow(tester, 'phone-home-swipe.light');
    await finger.up();
    await settle(tester);

    expect(size, phoneDrawing);
  });

  testWidgets("Given the phone's Home on All, in the dark theme, "
      'when its list is held a third of the screen to the left and the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHome(tester);
    final finger = await holdAcross(tester, -1 / 3);

    final size = await captureWindow(tester, 'phone-home-swipe.dark');
    await finger.up();
    await settle(tester);

    expect(size, phoneDrawing);
  });
}
