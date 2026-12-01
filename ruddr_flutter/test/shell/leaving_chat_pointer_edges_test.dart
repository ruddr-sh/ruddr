import 'package:ruddr_flutter/src/backend/backend.dart' show agentsProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/agents.dart' show agentOn;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/widgets/touch_target.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'agent_card_test.dart' show openAgents;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'chat_keyboard_races_test.dart' as races;
import 'leaving_chat_clicks_test.dart' as clicks;
import 'screen_lifecycle_test.dart' as screens;

/// Opens [chat]'s screen in the phone's frame, and slides its box up.
Future<void> showPhoneScreenWithBox(
  WidgetTester tester,
  FakeBackend backend, {
  required ChatId chat,
}) async {
  setPhoneDrawingSize(tester);
  await pumpFrame(tester, const Ground(child: ChatArea()), backend: backend);
  final store = ProviderScope.containerOf(
    tester.element(find.byType(ChatArea)),
  );
  store.read(openChatIdProvider.notifier).open(chat);
  store.read(openScreenProvider.notifier).open(chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await screens.raiseBox(tester);
}

/// A point in Send's enlarged touch area, outside its drawn disc.
Offset besideSend(WidgetTester tester) {
  final box = tester.getRect(clicks.screenSend);
  return box.centerRight + Offset((minTouch - box.width) / 4, 0);
}

void main() {
  testWidgets('Given ls written in a phone screen\'s box, slid up, '
      'when Send is pressed beside its disc and the screen closes before release, '
      'then nothing goes to the chat.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await showPhoneScreenWithBox(tester, backend, chat: ChatState.retryFix.id);
    await tester.enterText(screens.boxField, 'ls');
    await tester.pump();
    final store = ProviderScope.containerOf(
      tester.element(find.byType(ChatArea)),
    );

    final press = await tester.startGesture(besideSend(tester));
    store.read(openScreenProvider.notifier).close();
    await tester.idle();
    await press.up();
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.sent, isEmpty);
  });

  testWidgets('Given ls written in a phone screen\'s box, slid up, '
      'when Send is tapped beside its disc while the screen stays open, '
      'then ls goes to the chat.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await showPhoneScreenWithBox(tester, backend, chat: ChatState.retryFix.id);
    await tester.enterText(screens.boxField, 'ls');
    await tester.pump();

    await tester.tapAt(besideSend(tester));
    await tester.pump();

    expect(backend.sent, [(ChatState.retryFix.id, 'ls')]);
  });

  testWidgets('Given a new chat with its dropdown of agents open, '
      'when another new chat opens and Codex is clicked in the old dropdown before the next frame, '
      'then the coming chat keeps Claude.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await tapPlus(tester);
    await tester.pump(motionLimit);
    await tester.tap(newChatDoor);
    await tester.pump();
    await tester.pump(motionLimit);
    await openAgents(tester);
    final store = races.containerOf(tester);

    openChat(tester, ChatState.search.id);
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

  testWidgets('Given ls written in a phone screen\'s box, slid up, '
      'when Send is pressed beside its disc and released as the screen fades away, '
      'then nothing goes to the chat.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await showPhoneScreenWithBox(tester, backend, chat: ChatState.retryFix.id);
    await tester.enterText(screens.boxField, 'ls');
    await tester.pump();
    final store = ProviderScope.containerOf(
      tester.element(find.byType(ChatArea)),
    );

    final press = await tester.startGesture(besideSend(tester));
    store.read(openScreenProvider.notifier).close();
    await tester.pump();
    await tester.pump(midMotion);
    await press.up();
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.sent, isEmpty);
  });

  testWidgets('Given ls written in a phone screen\'s box, slid up, '
      'when its screen closes and Send is tapped beside its disc before the next frame, '
      'then nothing goes to the chat.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await showPhoneScreenWithBox(tester, backend, chat: ChatState.retryFix.id);
    await tester.enterText(screens.boxField, 'ls');
    await tester.pump();
    final point = besideSend(tester);
    final store = ProviderScope.containerOf(
      tester.element(find.byType(ChatArea)),
    );

    store.read(openScreenProvider.notifier).close();
    await tester.tapAt(point);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.sent, isEmpty);
  });

  testWidgets('Given a new chat with its dropdown of agents open, '
      'when another new chat opens and Codex is clicked in the old dropdown as its chat fades away, '
      'then the coming chat keeps Claude.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await tapPlus(tester);
    await tester.pump(motionLimit);
    await tester.tap(newChatDoor);
    await tester.pump();
    await tester.pump(motionLimit);
    await openAgents(tester);
    final store = races.containerOf(tester);

    openChat(tester, ChatState.search.id);
    store.read(newChatProvider.notifier).open();
    await tester.pump();
    await tester.pump(midMotion);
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

  testWidgets('Given Codex held down in the agents of a new chat, '
      'when another new chat opens before the press is released, '
      'then the coming chat keeps Claude.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await tapPlus(tester);
    await tester.pump(motionLimit);
    await tester.tap(newChatDoor);
    await tester.pump();
    await tester.pump(motionLimit);
    await openAgents(tester);
    final press = await tester.startGesture(
      tester.getCenter(find.text('Codex')),
    );
    final store = races.containerOf(tester);

    openChat(tester, ChatState.search.id);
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
  });
}
