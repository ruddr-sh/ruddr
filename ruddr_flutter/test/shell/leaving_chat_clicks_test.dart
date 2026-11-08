import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/shell/composer.dart';
import 'package:command_flutter/src/shell/new_chat.dart';
import 'package:command_flutter/src/shell/screen_view.dart';
import 'package:command_flutter/src/widgets/glyph.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'chat_keyboard_races_test.dart' as races;
import 'leaving_chat_test.dart' as leaving;
import 'queue_test.dart' as queue;
import 'screen_lifecycle_test.dart' as screens;

/// Send in the composer whose empty field says [hint].
Finder sendOf(String hint) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is Composer && widget.hint == hint,
  ),
  matching: find.byType(SendButton),
);

/// Send in the agent's screen, under the line typed to it.
Finder get screenSend => find.descendant(
  of: find.byType(ScreenView),
  matching: find.byType(SendButton),
);

void main() {
  testWidgets('Given you are writing in Search\'s composer, '
      'when you open Retry fix and click Send before the next frame, '
      'then nothing goes to Search.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    await tester.enterText(leaving.composerOf('Message Search…'), 'Hello');
    await tester.pump();

    openChat(tester, ChatState.retryFix.id);
    await tester.tap(sendOf('Message Search…'), warnIfMissed: false);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.sent, isEmpty);
  });

  testWidgets('Given you are writing in Search\'s composer, '
      'when you start a new chat with + and click Send before the next frame, '
      'then nothing goes to Search.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    await tester.enterText(leaving.composerOf('Message Search…'), 'Hello');
    await tester.pump();

    await tester.tap(findGlyph(Glyphs.plus));
    await tester.tap(sendOf('Message Search…'), warnIfMissed: false);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.sent, isEmpty);
  });

  testWidgets('Given you are writing in Search\'s composer, '
      'when Search goes from the list and you click Send before the next frame, '
      'then nothing goes to Search.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    await tester.enterText(leaving.composerOf('Message Search…'), 'Hello');
    await tester.pump();

    backend.chats = [
      for (final chat in ChatState.atRest)
        if (chat.id != ChatState.search.id) chat,
    ];
    await tester.idle();
    await tester.tap(sendOf('Message Search…'), warnIfMissed: false);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.sent, isEmpty);
  });

  testWidgets('Given you are writing in Search\'s composer, '
      'when Search takes a new chat\'s key and you click Send before the next frame, '
      'then nothing goes to Search.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    await tester.enterText(leaving.composerOf('Message Search…'), 'Hello');
    await tester.pump();

    races
        .containerOf(tester)
        .read(chatKeysProvider.notifier)
        .keep(ChatState.search.id, Object());
    await tester.tap(sendOf('Message Search…'), warnIfMissed: false);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.sent, isEmpty);
  });

  testWidgets('Given you are writing in Retry fix\'s composer, '
      'when you open its agent\'s screen and click Send before the next frame, '
      'then nothing goes to Retry fix.', (tester) async {
    final backend = FakeBackend(
      chats: [FailedState.blocked],
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.retryFix.id);
    await tester.enterText(leaving.composerOf('Message Retry fix…'), 'Hello');
    await tester.pump();

    await tester.tap(find.text('Open screen'));
    await tester.tap(sendOf('Message Retry fix…'), warnIfMissed: false);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.sent, isEmpty);
  });

  testWidgets('Given ls typed in Retry fix\'s screen, '
      'when you go back to the chat and click the screen\'s Send before the next frame, '
      'then nothing goes to its agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await screens.showScreen(tester, ChatState.retryFix.id);
    await tester.enterText(screens.typingField, 'ls');
    await tester.pump();

    await tester.tap(screens.screenWords('Chat'));
    await tester.tap(screenSend, warnIfMissed: false);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.pressed, isEmpty);
  });

  testWidgets('Given you are writing in Search\'s composer, '
      'when Search goes from the list and you click Send as it fades out, '
      'then nothing goes to Search.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    await tester.enterText(leaving.composerOf('Message Search…'), 'Hello');
    await tester.pump();

    backend.chats = [
      for (final chat in ChatState.atRest)
        if (chat.id != ChatState.search.id) chat,
    ];
    await deliver(tester);
    await tester.pump(midMotion);
    await tester.tap(sendOf('Message Search…'), warnIfMissed: false);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.sent, isEmpty);
  });

  testWidgets('Given you are pressing Send in Search\'s composer, '
      'when Search goes from the list before you let go, '
      'then nothing goes to Search.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    await tester.enterText(leaving.composerOf('Message Search…'), 'Hello');
    await tester.pump();
    final press = await tester.startGesture(
      tester.getCenter(sendOf('Message Search…')),
    );

    backend.chats = [
      for (final chat in ChatState.atRest)
        if (chat.id != ChatState.search.id) chat,
    ];
    await deliver(tester);
    await press.up();
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.sent, isEmpty);
  });

  testWidgets('Given you are pressing Send in Search\'s composer, '
      'when Retry fix\'s row changes before you let go, '
      'then Hello goes to Search.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    await tester.enterText(leaving.composerOf('Message Search…'), 'Hello');
    await tester.pump();
    final press = await tester.startGesture(
      tester.getCenter(sendOf('Message Search…')),
    );

    backend.chats = [
      for (final chat in ChatState.atRest)
        chat.id == ChatState.retryFix.id
            ? chat.copyWith(latest: 'The push went through.')
            : chat,
    ];
    await deliver(tester);
    await press.up();
    await tester.pump();

    expect(backend.sent, [(ChatState.search.id, 'Hello')]);
  });

  testWidgets('Given Hello written in Retry fix\'s composer, and Search open, '
      'when you open Retry fix and click Send as Search fades out, '
      'then Hello goes to Retry fix.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.retryFix.id);
    await tester.enterText(leaving.composerOf('Message Retry fix…'), 'Hello');
    await queue.showChat(tester, ChatState.search.id);

    openChat(tester, ChatState.retryFix.id);
    await tester.pump();
    await tester.pump(midMotion);
    await tester.tap(sendOf('Message Retry fix…'));
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.sent, [(ChatState.retryFix.id, 'Hello')]);
  });
}
