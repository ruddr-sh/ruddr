import 'dart:ui' show AppLifecycleState;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/reduced_motion.dart' show SystemMotion;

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

/// Turns the system's animations off until the test ends, as Android's Remove
/// animations and Linux's own setting do, by Flutter's own flag.
void setReducedMotion(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// Turns the system's animations back on, as Android's animations or an
/// iPhone's motion do once switched on again.
void setMotionBackOn(WidgetTester tester) =>
    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();

/// Moves the app's life cycle to [state] as a device does: the state sent
/// on the system's lifecycle channel, as Android and the desktop send it,
/// so that the binding steps through each state between, as every
/// listener, a text field's among them, expects. An app the test hasn't
/// moved yet stands in front first, where a device starts it.
Future<void> moveAppTo(WidgetTester tester, AppLifecycleState state) async {
  Future<void> send(AppLifecycleState state) =>
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.lifecycle.name,
        SystemChannels.lifecycle.codec.encodeMessage(state.toString()),
        (_) {},
      );
  if (tester.binding.lifecycleState == null) {
    await send(AppLifecycleState.resumed);
  }
  await send(state);
}

/// Answers the app as Windows' and a Mac's runner does, whose system asks for
/// less motion or doesn't, as [reduced] says, until the test ends.
void answerSystemMotion(WidgetTester tester, {required bool reduced}) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    SystemMotion.channel,
    (call) async => call.method == 'reduced' ? reduced : null,
  );
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemMotion.channel, null),
  );
}

/// Has that runner tell the app that its system asks for less motion from now
/// on, or no more, as [reduced] says.
Future<void> tellSystemMotion(WidgetTester tester, {required bool reduced}) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemMotion.channel.name,
      SystemMotion.channel.codec.encodeMethodCall(
        MethodCall('reduced', reduced),
      ),
      (_) {},
    );

/// Turns an iPhone's Reduce Motion on, until the test ends or it's turned off
/// ([setMotionBackOn]).
void setReduceMotionOnIPhone(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(reduceMotion: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}
