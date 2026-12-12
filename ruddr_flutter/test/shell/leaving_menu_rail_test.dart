import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'agent_card_test.dart' show openAgents;
import 'chat_keyboard_races_test.dart' as races;
import 'leaving_chat_test.dart' as leaving;

void main() {
  testWidgets(
    "Given Search held down on the rail beside a new chat with the agents on its card open, "
    'when another finger opens Retry fix before Search is released, '
    'then releasing Search still opens it.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await openAgents(tester);
      final store = races.containerOf(tester);
      final search = await tester.startGesture(
        tester.getCenter(
          find.byWidgetPredicate(
            (widget) =>
                widget is ChatRow && widget.chat.id == ChatState.search.id,
          ),
        ),
        pointer: 1,
      );

      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is ChatRow && widget.chat.id == ChatState.retryFix.id,
        ),
        pointer: 2,
      );
      await tester.idle();
      await search.up();
      await tester.pump();
      await tester.pump(motionLimit);

      expect(store.read(openChatIdProvider), ChatState.search.id);
      expect(leaving.composerOf('Message Search…'), findsOneWidget);
    },
  );

  testWidgets(
    'Given Search held down on the rail beside a new chat with no menu open, '
    'when another finger opens Retry fix before Search is released, '
    'then releasing Search still opens it.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await tapPlus(tester);
      await tester.pump(motionLimit);
      final store = races.containerOf(tester);
      final search = await tester.startGesture(
        tester.getCenter(
          find.byWidgetPredicate(
            (widget) =>
                widget is ChatRow && widget.chat.id == ChatState.search.id,
          ),
        ),
        pointer: 1,
      );

      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is ChatRow && widget.chat.id == ChatState.retryFix.id,
        ),
        pointer: 2,
      );
      await tester.idle();
      await search.up();
      await tester.pump();
      await tester.pump(motionLimit);

      expect(store.read(openChatIdProvider), ChatState.search.id);
      expect(leaving.composerOf('Message Search…'), findsOneWidget);
    },
  );
}
