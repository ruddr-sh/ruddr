import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../phone/emergency_test.dart' as emergency;
import '../shell/leaving_chat_test.dart' as leaving;
import '../shell/queue_test.dart' as queue;

ProviderContainer storeOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(PhoneShell)));

void main() {
  testWidgets('Given Hello typed in Retry fix on the phone, '
      'when its screen opens and Ctrl+Enter is pressed before the next frame, '
      'then nothing is sent by its leaving composer.', (tester) async {
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(
      chats: [FailedState.blocked],
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await tester.tap(find.widgetWithText(ChatRow, 'Retry fix · pebble_sync'));
    await emergency.pumpThrough(tester);
    await tester.enterText(leaving.composerOf('Message Retry fix…'), 'Hello');
    await tester.pump();

    await tester.tap(find.text('Open screen'));
    await tester.idle();
    await ctrlEnter(tester);
    await emergency.pumpThrough(tester);

    expect(backend.sent, isEmpty);
  });

  testWidgets('Given Hello typed in Retry fix on the phone, '
      'when its screen opens while Send is held and the press ends before the next frame, '
      'then nothing is sent by its leaving composer.', (tester) async {
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(
      chats: [FailedState.blocked],
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await tester.tap(find.widgetWithText(ChatRow, 'Retry fix · pebble_sync'));
    await emergency.pumpThrough(tester);
    await tester.enterText(leaving.composerOf('Message Retry fix…'), 'Hello');
    await tester.pump();
    final press = await tester.startGesture(
      tester.getCenter(find.byType(SendButton)),
    );

    storeOf(
      tester,
    ).read(openScreenProvider.notifier).open(ChatState.retryFix.id);
    await tester.idle();
    await press.up();
    await emergency.pumpThrough(tester);

    expect(backend.sent, isEmpty);
  });

  testWidgets('Given a folder path typed in a new chat sheet on the phone, '
      'when another new chat opens and the keyboard submits the old field before the next frame, '
      'then the incoming chat keeps its own folder.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await chooseNewChat(tester);
    await settle(tester);
    await tester.tap(find.widgetWithText(HeaderChip, 'pebble_sync'));
    await settle(tester);
    await tester.tap(find.text('Another folder…'));
    await settle(tester);
    final path = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == "A folder's path, ~ for your home",
    );
    await tester.enterText(path, '/scratch/old-folder');
    await tester.pump();
    final store = storeOf(tester);

    store.read(openChatIdProvider.notifier).open(ChatState.search.id);
    store.read(newChatProvider.notifier).open();
    final folder = store.read(newChatProvider)!.folder;
    await tester.idle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    final after = store.read(newChatProvider)!.folder;
    await tester.pump();
    await tester.pump(motionLimit);

    expect(after, folder);
  });

  testWidgets('Given the phone screen view in a short window, its keys taken, '
      'when a keyboard leaves only 160 logical pixels for it, '
      'then its controls do not overflow under the keyboard.', (tester) async {
    setWindowSize(tester, const Size(412, 360));
    final backend = FakeBackend(
      chats: [FailedState.blocked],
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await tester.tap(find.widgetWithText(ChatRow, 'Retry fix · pebble_sync'));
    await emergency.pumpThrough(tester);
    await tester.tap(find.text('Open screen'));
    await emergency.pumpThrough(tester);
    await tester.tap(emergency.onScreen(find.text('Take the keys')));
    await emergency.pumpThrough(tester);

    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await tester.pump();
    final failure = tester.takeException();

    expect(failure, isNull);
    expect(
      tester.getRect(emergency.typeField).bottom,
      lessThanOrEqualTo(
        tester.view.physicalSize.height - tester.view.viewInsets.bottom,
      ),
    );
  });

  testWidgets('Given a message arriving behind the phone agent screen, '
      'when Back uncovers its chat, '
      'then the message is fully open as the screen slides away.', (
    tester,
  ) async {
    const words = 'The push went through.';
    final backend = FakeBackend(
      chats: [FailedState.blocked],
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: backend);
    await tester.tap(find.widgetWithText(ChatRow, 'Retry fix · pebble_sync'));
    await emergency.pumpThrough(tester);
    await tester.tap(find.text('Open screen'));
    await emergency.pumpThrough(tester);
    backend.write(ChatState.retryFix.id, [
      AgentMessage(id: 'm:9', at: DateTime(2026, 11, 6, 15, 29), text: words),
    ]);
    await deliver(tester);
    await tester.pump(motionLimit);

    await tester.tap(emergency.onScreen(findGlyph(Glyphs.back)));
    await tester.pump();
    await tester.pump(midMotion);
    final returning = queue.shownOf(tester, words);
    await tester.pump(motionLimit);

    expect(returning, queue.shownOf(tester, words));
  });

  testWidgets('Given a queued message taken behind the phone agent screen, '
      'when Back uncovers its chat, '
      'then its bubble is full and Queued is already gone.', (tester) async {
    const words = 'Push it again once the fix is in.';
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(
      chats: [FailedState.blocked],
      threads: {
        ChatState.retryFix.id: [
          ...FailedState.thread,
          queue.queued('live:q:1', words),
        ],
      },
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await tester.tap(find.widgetWithText(ChatRow, 'Retry fix · pebble_sync'));
    await emergency.pumpThrough(tester);
    await tester.tap(find.text('Open screen'));
    await emergency.pumpThrough(tester);
    backend.write(
      ChatState.retryFix.id,
      [queue.taken('m:1', words)],
      gone: ['live:q:1'],
    );
    await deliver(tester);
    await tester.pump(motionLimit);

    await tester.tap(emergency.onScreen(findGlyph(Glyphs.back)));
    await tester.pump();
    await tester.pump(midMotion);
    final returning = queue.shownOf(tester, words);
    final returningGround = queue.groundColour(tester, words);
    final queueLines = find.textContaining('Queued ·').evaluate().length;
    await tester.pump(motionLimit);

    expect(returning, queue.shownOf(tester, words));
    expect(returningGround, queue.groundColour(tester, words));
    expect(queueLines, 0);
  });
}
