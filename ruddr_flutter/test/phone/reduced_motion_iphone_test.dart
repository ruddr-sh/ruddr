import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// An iPhone's Reduce Motion holds in Ruddr, which Flutter tells by a flag of
// its own, beside Android's and Linux's (motion.md, *The rules*; L694). By
// itself: the app keeps the platform it first drew on. Windows' and a Mac's
// are in ../theme/reduced_motion_test.dart.

const onAnIPhone = TargetPlatformVariant({TargetPlatform.iOS});

/// Starts Ruddr on an iPhone, on Home, which lists Retry fix alone.
Future<void> start(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: FakeBackend(chats: [ChatState.retryFix]));
}

/// Taps Retry fix's row, and draws the frame its screen comes in.
Future<void> tapRetryFix(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(ChatRow, 'Retry fix · pebble_sync'));
  await tester.pump();
}

/// Where the chat's screen stands, from the phone's left edge.
double chatLeft(WidgetTester tester) =>
    tester.getTopLeft(find.byType(ChatScreen)).dx;

void main() {
  group('Given an iPhone with Reduce Motion on as Ruddr opens,', () {
    testWidgets("when Retry fix's row is tapped, "
        'then the next frame has its screen in its place.', (tester) async {
      setReduceMotionOnIPhone(tester);
      await start(tester);

      await tapRetryFix(tester);

      expect(chatLeft(tester), 0);
    }, variant: onAnIPhone);

    testWidgets("when you turn it off and Retry fix's row is tapped, "
        'then midway its screen is sliding in from the right.', (tester) async {
      setReduceMotionOnIPhone(tester);
      await start(tester);

      setMotionBackOn(tester);
      await tester.pump();
      await tapRetryFix(tester);
      await tester.pump(midMotion);

      expect(chatLeft(tester), inExclusiveRange(0, phoneDrawing.width));
    }, variant: onAnIPhone);
  });

  testWidgets('Given Ruddr open on an iPhone, its Reduce Motion off, '
      "when you turn it on and Retry fix's row is tapped, "
      'then the next frame has its screen in its place.', (tester) async {
    await start(tester);

    setReduceMotionOnIPhone(tester);
    await tester.pump();
    await tapRetryFix(tester);

    expect(chatLeft(tester), 0);
  }, variant: onAnIPhone);
}
