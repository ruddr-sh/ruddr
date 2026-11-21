import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../shell/leaving_chat_test.dart' as leaving;
import 'emergency_test.dart' as emergency;

void main() {
  testWidgets('Given Hello typed in Search on the phone, '
      'when Search leaves the list and Send is tapped before the next frame, '
      'then nothing is sent to the departed chat.', (tester) async {
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await tester.tap(find.widgetWithText(ChatRow, 'Search · Larch'));
    await settle(tester);
    await tester.enterText(leaving.composerOf('Message Search…'), 'Hello');
    await tester.pump();

    backend.chats = [
      for (final chat in ChatState.atRest)
        if (chat.id != ChatState.search.id) chat,
    ];
    await tester.idle();
    await tester.tap(find.byType(SendButton));
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.sent, isEmpty);
  });

  testWidgets(
    'Given Retry fix has its emergency screen open on the phone, its keys taken, '
    'when Retry fix leaves the list and Esc is tapped before the next frame, '
    'then no key reaches the departed agent.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: [FailedState.blocked],
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await tester.tap(
        find.widgetWithText(ChatRow, 'Retry fix · pebble_sync'),
      );
      await emergency.pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await emergency.pumpThrough(tester);
      await tester.tap(emergency.onScreen(find.text('Take the keys')));
      await emergency.pumpThrough(tester);

      backend.chats = [];
      await tester.idle();
      await tester.tap(emergency.onScreen(find.text('Esc')));
      await emergency.pumpThrough(tester);

      expect(backend.pressed, isEmpty);
    },
  );
}
