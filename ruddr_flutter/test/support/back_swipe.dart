import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// A finger's swipe back on Android, by the system's own messages (A587),
// mechanics only: each test says from which edge, how far, and how it ends.

/// Sends the app [method] of Android's back gesture, the finger [across] of
/// the screen's width from its edge, the [left] one or the right, and [down]
/// logical px from where it came down.
Future<void> _tell(
  WidgetTester tester,
  String method, {
  required bool left,
  double across = 0,
  double down = 0,
}) {
  final size = tester.view.physicalSize;
  final x = size.width * across;
  return _send(
    tester,
    MethodCall(method, {
      'touchOffset': [
        left ? x : size.width - x,
        size.height / 2 + down * tester.view.devicePixelRatio,
      ],
      'progress': across,
      'swipeEdge': left ? 0 : 1,
    }),
  );
}

Future<void> _send(WidgetTester tester, MethodCall call) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.backGesture.name,
      SystemChannels.backGesture.codec.encodeMethodCall(call),
      (_) {},
    );

/// Swipes back from the screen's [left] edge, or its right, [across] of its
/// width and [down] logical px, frame by frame, and holds there.
Future<void> holdBack(
  WidgetTester tester, {
  required bool left,
  required double across,
  double down = 0,
}) async {
  await _tell(tester, 'startBackGesture', left: left);
  await _goOn(tester, left: left, across: (0, across), down: down);
}

/// Moves the finger that [holdBack] holds [from] so far across on, or back,
/// [to] there, frame by frame, and holds there.
Future<void> goOnBack(
  WidgetTester tester, {
  required bool left,
  required double from,
  required double to,
}) => _goOn(tester, left: left, across: (from, to));

Future<void> _goOn(
  WidgetTester tester, {
  required bool left,
  required (double, double) across,
  double down = 0,
}) async {
  final (from, to) = across;
  for (var step = 1; step <= 4; step++) {
    await _tell(
      tester,
      'updateBackGestureProgress',
      left: left,
      across: from + (to - from) * step / 4,
      down: down * step / 4,
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// The finger lets go where Back goes.
Future<void> letGoBack(WidgetTester tester) async {
  await _send(tester, const MethodCall('commitBackGesture'));
  await tester.pump();
}

/// The finger went back to its edge and lets go there: you stay.
Future<void> letGoToStay(WidgetTester tester) async {
  await _send(tester, const MethodCall('cancelBackGesture'));
  await tester.pump();
}

/// Each time the app told Android whether Back does something in it, from
/// now on.
List<bool> hearTakingBack(WidgetTester tester) {
  final told = <bool>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
      told.add(call.arguments as bool);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return told;
}
