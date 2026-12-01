import 'package:ruddr_flutter/src/backend/backend.dart' show agentsProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/agents.dart' show agentOn;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'agent_card_test.dart' show openAgents;
import '../support/app.dart' show openRunsOn;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

/// The phone frame around the chat area, with Back above it.
Widget chatAreaUnderBack({required VoidCallback onBack}) => Ground(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onBack,
        child: const SizedBox(height: 48, child: Text('Back')),
      ),
      const Expanded(child: ChatArea()),
    ],
  ),
);

/// What the chat area reads its chats and new chat from.
ProviderContainer storeOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(ChatArea)));

void main() {
  testWidgets(
    'Given Back held while a new chat\'s card goes down on the phone, '
    'when Retry fix opens before Back is released, '
    'then releasing Back still taps it.',
    (tester) async {
      setPhoneDrawingSize(tester);
      var backs = 0;
      await pumpFrame(
        tester,
        chatAreaUnderBack(onBack: () => backs++),
        backend: FakeBackend(chats: ChatState.atRest),
      );
      final store = storeOf(tester);
      store.read(newChatProvider.notifier).open();
      await tester.pump();
      await tester.pump();
      await tester.pump(motionLimit);
      await openRunsOn(tester);
      await tester.tapAt(const Offset(200, 300));
      await tester.pump();
      final back = await tester.startGesture(
        tester.getCenter(find.text('Back')),
      );

      store.read(openChatIdProvider.notifier).open(ChatState.retryFix.id);
      await tester.idle();
      await back.up();
      await tester.pump();

      expect(backs, 1);
    },
  );

  testWidgets('Given Back held over a new chat with no sheet on the phone, '
      'when Retry fix opens before Back is released, '
      'then releasing Back still taps it.', (tester) async {
    setPhoneDrawingSize(tester);
    var backs = 0;
    await pumpFrame(
      tester,
      chatAreaUnderBack(onBack: () => backs++),
      backend: FakeBackend(chats: ChatState.atRest),
    );
    final store = storeOf(tester);
    store.read(newChatProvider.notifier).open();
    await tester.pump();
    await tester.pump();
    await tester.pump(motionLimit);
    final back = await tester.startGesture(tester.getCenter(find.text('Back')));

    store.read(openChatIdProvider.notifier).open(ChatState.retryFix.id);
    await tester.idle();
    await back.up();
    await tester.pump();

    expect(backs, 1);
  });

  testWidgets(
    'Given Codex held down in a new chat\'s sheet of agents on the phone, '
    'when another new chat opens before the press is released, '
    'then the coming chat keeps Claude.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpFrame(
        tester,
        const Ground(child: ChatArea()),
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      final store = storeOf(tester);
      store.read(openChatIdProvider.notifier).open(ChatState.search.id);
      await tester.pump();
      await tester.pump(motionLimit);
      store.read(newChatProvider.notifier).open();
      await tester.pump();
      await tester.pump();
      await tester.pump(motionLimit);
      await openRunsOn(tester);
      await openAgents(tester);
      final press = await tester.startGesture(
        tester.getCenter(find.text('Codex')),
      );

      store.read(openChatIdProvider.notifier).open(ChatState.search.id);
      store.read(newChatProvider.notifier).open();
      await tester.idle();
      await press.up();
      await tester.pump();
      await tester.pump(motionLimit);

      // The agent it stands on: none picked, the registry's default.
      expect(
        agentOn(
          store.read(newChatProvider)!.kind,
          store.read(agentsProvider).value,
        ),
        AgentKind.claude,
      );
    },
  );

  testWidgets('Given a new chat\'s sheet of agents up on the phone, '
      'when another new chat opens and Codex is tapped in the old sheet before the next frame, '
      'then the coming chat keeps Claude.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpFrame(
      tester,
      const Ground(child: ChatArea()),
      backend: FakeBackend(chats: ChatState.atRest),
      seeds: () => 'as56',
    );
    final store = storeOf(tester);
    store.read(openChatIdProvider.notifier).open(ChatState.search.id);
    await tester.pump();
    await tester.pump(motionLimit);
    store.read(newChatProvider.notifier).open();
    await tester.pump();
    await tester.pump();
    await tester.pump(motionLimit);
    await openRunsOn(tester);
    await openAgents(tester);

    store.read(openChatIdProvider.notifier).open(ChatState.search.id);
    store.read(newChatProvider.notifier).open();
    await tester.tap(find.text('Codex'), warnIfMissed: false);
    await tester.pump();
    await tester.pump(motionLimit);

    // The agent it stands on: none picked, the registry's default.
    expect(
      agentOn(
        store.read(newChatProvider)!.kind,
        store.read(agentsProvider).value,
      ),
      AgentKind.claude,
    );
  });
}
