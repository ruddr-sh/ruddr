import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The modes the app sets the phone's own bars to from now until the test
/// ends, in order, as `SystemChrome.setEnabledSystemUIMode` sends them to
/// the system: immersive as they hide, edge to edge as they come back.
List<SystemUiMode> systemUiModes(WidgetTester tester) {
  final modes = <SystemUiMode>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'SystemChrome.setEnabledSystemUIMode') {
      modes.add(
        SystemUiMode.values.firstWhere(
          (mode) => mode.toString() == call.arguments,
        ),
      );
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return modes;
}

/// Sets the system's theme, which the app follows, until the test ends.
void setSystemBrightness(WidgetTester tester, Brightness brightness) {
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
}

/// Turns the system's animations off until the test ends, as Windows'
/// animation effects or Android's Remove animations do.
void setReducedMotion(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// Turns the system's animations back on, as Windows' animation effects or
/// Android's animations do once switched on again.
void setMotionBackOn(WidgetTester tester) =>
    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
