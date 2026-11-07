import 'dart:async';

import 'package:command_flutter/src/shell/window_frame.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The channel window_manager drives the desktop window through.
const windowChannel = MethodChannel('window_manager');

void main() {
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
    final frame = await DesktopFrame.start();
    answer = Completer<void>();

    final toggles = [frame.toggleMaximized(), frame.toggleMaximized()];
    answer.complete();
    await Future.wait(toggles);

    expect(maximized, isFalse);
  });
}
