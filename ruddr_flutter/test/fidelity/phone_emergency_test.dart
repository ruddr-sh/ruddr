import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/system.dart';

void main() {
  testWidgets('Given the emergency drawing on the phone in the light theme, '
      'when the screen is captured, '
      'then the capture is the size of the phone\'s screen.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    setWindowSize(tester, phoneScreen);
    var now = FailedState.askedAt;
    final backend = FakeBackend(
      chats: FailedState.chats(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend, clock: Clock(() => now));
    await tester.tap(
      find.ancestor(
        of: find.text('Retry fix · pebble_sync'),
        matching: find.byType(ChatRow),
      ),
    );
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();
    now = FailedState.drawnAt;
    backend.chats = FailedState.chats(FailedState.blocked);
    await deliver(tester);
    await tester.pump(motionLimit);
    await tester.pump();
    await tester.tap(find.text('Open its terminal'));
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'emergency.phone.light');

    expect(size, phoneScreen);
  });

  testWidgets('Given the emergency drawing on the phone in the dark theme, '
      'when the screen is captured, '
      'then the capture is the size of the phone\'s screen.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    setWindowSize(tester, phoneScreen);
    var now = FailedState.askedAt;
    final backend = FakeBackend(
      chats: FailedState.chats(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend, clock: Clock(() => now));
    await tester.tap(
      find.ancestor(
        of: find.text('Retry fix · pebble_sync'),
        matching: find.byType(ChatRow),
      ),
    );
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();
    now = FailedState.drawnAt;
    backend.chats = FailedState.chats(FailedState.blocked);
    await deliver(tester);
    await tester.pump(motionLimit);
    await tester.pump();
    await tester.tap(find.text('Open its terminal'));
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'emergency.phone.dark');

    expect(size, phoneScreen);
  });
}
