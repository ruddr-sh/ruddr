import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'push_test.dart' show onChat, rowOf;

void main() {
  testWidgets(
    'Given Retry fix\'s agent\'s screen sliding back to its chat, '
    'when Open its terminal is tapped before the slide ends, '
    'then one screen opens, and Back takes it back to its chat, with nothing thrown.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open its terminal'));
      await settle(tester);
      // Back reaches the phone's navigator a few microtasks after the
      // platform's pop is handled. A pump that elapses time, even none, lets
      // it in before the frame; a bare pump draws none unless one is due.
      await tester.binding.handlePopRoute();
      await tester.pump(Duration.zero);
      await tester.pump(midMotion);

      await tester.tap(onChat(find.text('Open its terminal')));
      await tester.pump();
      await tester.pump(motionLimit);
      final opened = find.byType(EmergencyScreen).evaluate().length;
      await tester.binding.handlePopRoute();
      await tester.pump(Duration.zero);
      await tester.pump(motionLimit);

      expect(opened, 1);
      expect(find.byType(EmergencyScreen), findsNothing);
      expect(find.byType(ChatScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given Search\'s chat sliding back to Home, '
    'when Retry fix\'s row is tapped before the slide ends, '
    'then Retry fix\'s chat opens, and Back takes it back to Home, with nothing thrown.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await tester.tap(rowOf('Search · Larch'));
      await settle(tester);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(midMotion);

      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      final opened = tester.widget<ChatScreen>(find.byType(ChatScreen)).chat;
      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(opened, ChatState.retryFix.id);
      expect(find.byType(ChatScreen), findsNothing);
      expect(find.byType(Home), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
