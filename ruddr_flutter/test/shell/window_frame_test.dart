import 'dart:async';

import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/shell/window_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The channel window_manager drives the desktop window through.
const windowChannel = MethodChannel('window_manager');

/// The channel screen_retriever reads the screens through.
const screenChannel = MethodChannel('dev.leanflutter.plugins/screen_retriever');

/// One screen, its taskbar at the top, as screen_retriever reports it.
const _screen = {
  'id': '1',
  'name': 'Screen',
  'size': {'width': 1920.0, 'height': 1080.0},
  'visiblePosition': {'dx': 0.0, 'dy': 48.0},
  'visibleSize': {'width': 1920.0, 'height': 1032.0},
  'scaleFactor': 1.0,
};

/// [_screen] as Windows' runner has it.
const _screenOnWindows = {
  'id': '1',
  'x': 0,
  'y': 0,
  'scale': 1.0,
  'room': [-8, 48, 1928, 1088],
  'primary': true,
};

/// Answers screen_retriever, and Windows' runner, with [_screen] alone until
/// the test ends: a channel nobody answers in a test never answers, and the
/// window waits for its screens before it opens.
void answerScreens(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    WindowsWindow.channel,
    (call) async => switch (call.method) {
      'screens' => [_screenOnWindows],
      _ => null,
    },
  );
  messenger.setMockMethodCallHandler(
    screenChannel,
    (call) async => switch (call.method) {
      'getAllDisplays' => {
        'displays': [_screen],
      },
      'getPrimaryDisplay' => _screen,
      _ => null,
    },
  );
  addTearDown(
    () => messenger
      ..setMockMethodCallHandler(WindowsWindow.channel, null)
      ..setMockMethodCallHandler(screenChannel, null),
  );
}

/// Answers window_manager as a window at rest would, no to whatever it is
/// asked, until the test ends.
void answerWindow(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(windowChannel, (call) async => false);
  addTearDown(() => messenger.setMockMethodCallHandler(windowChannel, null));
}

/// Has window_manager tell its listeners of [event], as the window does.
Future<void> reportWindow(WidgetTester tester, String event) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      windowChannel.name,
      windowChannel.codec.encodeMethodCall(
        MethodCall('onEvent', {'eventName': event}),
      ),
      (_) {},
    );

void main() {
  testWidgets('Given a desktop window that opened restored, '
      'when it maximizes, '
      'then its frame tells it is maximized.', (tester) async {
    answerWindow(tester);
    answerScreens(tester);
    final frame = await DesktopFrame.start();

    await reportWindow(tester, 'maximize');

    expect(frame.maximized.value, isTrue);
  });

  testWidgets('Given a desktop window that maximized, '
      'when it restores, '
      'then its frame tells it is not maximized.', (tester) async {
    answerWindow(tester);
    answerScreens(tester);
    final frame = await DesktopFrame.start();
    await reportWindow(tester, 'maximize');

    await reportWindow(tester, 'unmaximize');

    expect(frame.maximized.value, isFalse);
  });

  testWidgets('Given a desktop window that answers slowly, '
      'when maximize is toggled twice before its first answer, '
      'then the window ends restored, as it began.', (tester) async {
    var maximized = false;
    Completer<void>? answer;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(windowChannel, (call) async {
      switch (call.method) {
        case 'isMaximized':
          final state = maximized;
          await answer?.future;
          return state;
        case 'maximize':
          maximized = true;
        case 'unmaximize':
          maximized = false;
      }
      // What else it is asked, such as whether it is full screen: it is not.
      return false;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(windowChannel, null));
    answerScreens(tester);
    final frame = await DesktopFrame.start();
    answer = Completer<void>();

    final toggles = [frame.toggleMaximized(), frame.toggleMaximized()];
    answer.complete();
    await Future.wait(toggles);

    expect(maximized, isFalse);
  });
}
