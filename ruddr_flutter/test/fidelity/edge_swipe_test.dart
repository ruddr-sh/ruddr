import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/edge_swipe.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// A chat swiped from an iPhone's edge, 40% of the way back to Home (A560;
// motion.md's Phone row): it stands under the finger, Home in sight beside
// it as when it slides out.

void main() {
  /// Holds Search's chat 40% across, over Home.
  Future<TestGesture> hold(WidgetTester tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
    );
    await showChat(tester, ChatState.search.id);
    return holdFromEdge(tester, from: 6, across: .4);
  }

  testWidgets("Given Search's chat over Home on an iPhone, in the light theme, "
      'when it is swiped 40% across from the edge and the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    final finger = await hold(tester);

    final size = await captureWindow(tester, 'phone-edge-swipe.light');
    await finger.up();
    await settle(tester);

    expect(size, phoneDrawing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets("Given Search's chat over Home on an iPhone, in the dark theme, "
      'when it is swiped 40% across from the edge and the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    final finger = await hold(tester);

    final size = await captureWindow(tester, 'phone-edge-swipe.dark');
    await finger.up();
    await settle(tester);

    expect(size, phoneDrawing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
