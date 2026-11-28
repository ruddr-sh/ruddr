import 'package:ruddr_flutter/src/backend/backend.dart' show agentsProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/agents.dart' show agentOn;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/leaving_chat_test.dart' as leaving;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'emergency_test.dart' as emergency;

/// What the phone's frame reads what it shows from.
ProviderContainer storeOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(PhoneShell)));

void main() {
  group('Given Hello typed in Search on the phone,', () {
    testWidgets(
      'when Retry fix opens and Send is tapped before the next frame, '
      'then nothing is sent to Search.',
      (tester) async {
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
        final store = storeOf(tester);

        store.read(openChatIdProvider.notifier).open(ChatState.retryFix.id);
        await tester.tap(find.byType(SendButton), warnIfMissed: false);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(backend.sent, isEmpty);
      },
    );

    testWidgets(
      'when a new chat opens and Send is tapped before the next frame, '
      'then nothing is sent to Search.',
      (tester) async {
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

        storeOf(tester).read(newChatProvider.notifier).open();
        await tester.tap(find.byType(SendButton), warnIfMissed: false);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(backend.sent, isEmpty);
      },
    );

    testWidgets(
      'when Search leaves the list and Ctrl+Enter is pressed before the next frame, '
      'then nothing is sent to Search.',
      (tester) async {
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
        await ctrlEnter(tester);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(backend.sent, isEmpty);
      },
    );

    testWidgets(
      'when Search leaves the list while Send is held down, and Send is let go, '
      'then nothing is sent to Search.',
      (tester) async {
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

        final press = await tester.startGesture(
          tester.getCenter(find.byType(SendButton)),
        );
        backend.chats = [
          for (final chat in ChatState.atRest)
            if (chat.id != ChatState.search.id) chat,
        ];
        await tester.idle();
        await press.up();
        await tester.pump();
        await tester.pump(motionLimit);

        expect(backend.sent, isEmpty);
      },
    );
  });

  group(
    'Given Retry fix\'s agent\'s screen open on the phone, its keys taken,',
    () {
      testWidgets(
        'when its screen closes and Esc is tapped before the next frame, '
        'then no key reaches its agent.',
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

          storeOf(tester).read(openScreenProvider.notifier).close();
          await tester.tap(
            emergency.onScreen(find.text('Esc')),
            warnIfMissed: false,
          );
          await emergency.pumpThrough(tester);

          expect(backend.pressed, isEmpty);
        },
      );

      testWidgets('and ls typed where you type, '
          'when Retry fix leaves the list and the keyboard\'s action key is pressed before the next frame, '
          'then no key reaches its agent.', (tester) async {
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
        await tester.enterText(emergency.typeField, 'ls');
        await tester.pump();

        backend.chats = [];
        await tester.idle();
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await emergency.pumpThrough(tester);

        expect(backend.pressed, isEmpty);
      });
    },
  );

  testWidgets(
    'Given Retry fix started from a new chat on the phone, with its agent\'s screen open and its keys taken, '
    'when you tap Esc, '
    'then its agent gets Esc.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: [FailedState.blocked],
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      final keys = storeOf(tester).read(chatKeysProvider.notifier);
      // The key its new chat had, which its chat keeps once it starts.
      keys.keep(ChatState.retryFix.id, Object());
      await tester.tap(
        find.widgetWithText(ChatRow, 'Retry fix · pebble_sync'),
      );
      await emergency.pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await emergency.pumpThrough(tester);
      await tester.tap(emergency.onScreen(find.text('Take the keys')));
      await emergency.pumpThrough(tester);

      await tester.tap(emergency.onScreen(find.text('Esc')));
      await emergency.pumpThrough(tester);

      expect(backend.pressed, [(ChatState.retryFix.id, 'esc')]);
    },
  );

  testWidgets(
    'Given Retry fix pushed on the phone, with the keyboard in its composer, '
    'when you open its agent\'s screen and go back, '
    'then its composer has the keyboard again.',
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
      final composer = leaving.composerOf('Message Retry fix…');
      await tester.showKeyboard(composer);
      await tester.pump();

      await tester.tap(find.text('Open screen'));
      await emergency.pumpThrough(tester);
      await tester.tap(emergency.onScreen(findGlyph(Glyphs.back)));
      await emergency.pumpThrough(tester);

      expect(leaving.hasKeyboard(tester, composer), isTrue);
    },
  );

  testWidgets('Given Retry fix\'s agent\'s screen open on the phone, '
      'with the keyboard in its composer as the screen opened, '
      'when Retry fix closes along with its screen, '
      'then its composer does not take the keyboard back.', (tester) async {
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(
      chats: [FailedState.blocked],
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await tester.tap(find.widgetWithText(ChatRow, 'Retry fix · pebble_sync'));
    await emergency.pumpThrough(tester);
    final composer = leaving.composerOf('Message Retry fix…');
    await tester.showKeyboard(composer);
    await tester.pump();
    final keyboard = tester.widget<EditableText>(composer).focusNode;
    await tester.tap(find.text('Open screen'));
    await emergency.pumpThrough(tester);

    // Its screen first, and then the chat, at once.
    storeOf(tester).read(openChatIdProvider.notifier).close();
    await tester.idle();

    expect(keyboard.hasFocus, isFalse);
  });

  testWidgets('Given a new chat\'s Runs on sheet up on the phone, '
      'when another new chat opens and Codex is tapped in the old sheet before the next frame, '
      'then the new chat that comes still runs on Claude.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      seeds: () => 'as56',
    );
    await chooseNewChat(tester);
    await settle(tester);
    await tester.tap(runsOnChip);
    await settle(tester);
    final store = storeOf(tester);

    store.read(openChatIdProvider.notifier).open(ChatState.search.id);
    store.read(newChatProvider.notifier).open();
    await tester.tap(find.text('Codex'), warnIfMissed: false);
    await tester.pump();
    await tester.pump(motionLimit);

    // The agent it stands on: none picked, the registry's default.
    expect(
      agentOn(
        store.read(newChatProvider)?.kind,
        store.read(agentsProvider).value,
      ),
      AgentKind.claude,
    );
  });
}
