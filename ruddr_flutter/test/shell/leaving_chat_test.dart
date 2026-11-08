import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/shell/composer.dart';
import 'package:command_flutter/src/widgets/glyph.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'chat_list_test.dart' as rail;
import 'queue_test.dart' as queue;

/// The field of the composer whose empty field says [hint].
Finder composerOf(String hint) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is Composer && widget.hint == hint,
  ),
  matching: find.byType(EditableText),
);

/// Whether the field [field] finds has the keyboard.
bool hasKeyboard(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).focusNode.hasFocus;

void main() {
  testWidgets('Given you are writing in Search\'s composer, '
      'when you open Retry fix and press Enter as Search fades out, '
      'then nothing goes to Search.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    await tester.enterText(composerOf('Message Search…'), 'Hello');
    await tester.pump();

    openChat(tester, ChatState.retryFix.id);
    await tester.pump();
    await tester.pump(midMotion);
    final fading = composerOf('Message Search…').evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final sent = [...backend.sent];
    await tester.pump(motionLimit);

    expect(fading, 1);
    expect(sent, isEmpty);
  });

  testWidgets('Given you are writing in Search\'s composer, '
      'when Enter follows your tap on Retry fix\'s row before the next frame, '
      'then nothing goes to Search.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    await tester.enterText(composerOf('Message Search…'), 'Hello');
    await tester.pump();

    await tester.tap(rail.rowOf('Retry fix · pebble_sync'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final sent = [...backend.sent];
    await tester.pump(motionLimit);

    expect(sent, isEmpty);
  });

  testWidgets('Given you are writing in Search\'s composer, '
      'when you start a new chat with + and press Enter as Search fades out, '
      'then nothing goes to Search.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    await tester.enterText(composerOf('Message Search…'), 'Hello');
    await tester.pump();

    await tester.tap(findGlyph(Glyphs.plus));
    await tester.pump();
    await tester.pump(midMotion);
    final fading = composerOf('Message Search…').evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final sent = [...backend.sent];
    await tester.pump(motionLimit);

    expect(fading, 1);
    expect(sent, isEmpty);
  });

  testWidgets('Given you are writing in Search\'s composer, '
      'when you start a new chat with +, '
      'then the new chat\'s composer takes the keyboard.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
    );
    await queue.showChat(tester, ChatState.search.id);
    await tester.enterText(composerOf('Message Search…'), 'Hello');
    await tester.pump();

    await tapPlus(tester);

    expect(
      hasKeyboard(tester, composerOf('What should this chat work on?')),
      isTrue,
    );
  });

  testWidgets('Given you are writing in Retry fix\'s composer, '
      'when you open its agent\'s screen and press Enter as the chat fades out, '
      'then nothing goes to Retry fix.', (tester) async {
    final backend = FakeBackend(
      chats: [FailedState.blocked],
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.retryFix.id);
    await tester.enterText(composerOf('Message Retry fix…'), 'Hello');
    await tester.pump();

    await tester.tap(find.text('Open screen'));
    await tester.pump();
    await tester.pump(midMotion);
    final fading = composerOf('Message Retry fix…').evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final sent = [...backend.sent];
    await tester.pump(motionLimit);

    expect(fading, 1);
    expect(sent, isEmpty);
  });

  testWidgets('Given you are writing in Search\'s composer, '
      'when Search goes from the list and you press Enter as it fades out, '
      'then nothing goes to Search.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    await tester.enterText(composerOf('Message Search…'), 'Hello');
    await tester.pump();

    backend.chats = [
      for (final chat in ChatState.atRest)
        if (chat.id != ChatState.search.id) chat,
    ];
    await deliver(tester);
    await tester.pump(midMotion);
    final fading = composerOf('Message Search…').evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final sent = [...backend.sent];
    await tester.pump(motionLimit);

    expect(fading, 1);
    expect(sent, isEmpty);
  });

  testWidgets(
    'Given what you wrote in Search\'s composer, and Search fading out as it goes from the list, '
    'when you click its composer and press Enter, '
    'then nothing goes to Search.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.search.id);
      await tester.enterText(composerOf('Message Search…'), 'Hello');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      backend.chats = [
        for (final chat in ChatState.atRest)
          if (chat.id != ChatState.search.id) chat,
      ];
      await deliver(tester);

      await tester.tap(composerOf('Message Search…'));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      final sent = [...backend.sent];
      await tester.pump(motionLimit);

      expect(sent, isEmpty);
    },
  );

  testWidgets('Given you are writing in a new chat\'s composer, '
      'when you open Search, '
      'then the new chat\'s composer has no keyboard as it fades out.', (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
    );
    await tapPlus(tester);
    await tester.pump(motionLimit);
    await tester.enterText(
      composerOf('What should this chat work on?'),
      'Draw the Projects view.',
    );
    await tester.pump();

    openChat(tester, ChatState.search.id);
    await tester.pump();
    await tester.pump(midMotion);
    final fading = composerOf('What should this chat work on?');

    expect(fading, findsOneWidget);
    expect(hasKeyboard(tester, fading), isFalse);
  });

  testWidgets('Given you sent a new chat\'s first message from its composer, '
      'when its chat comes into the list in its place, '
      'then its composer keeps the keyboard.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
    );
    await tapPlus(tester);
    await tester.enterText(
      composerOf('What should this chat work on?'),
      'Draw the Projects view.',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);

    await deliver(tester);
    await tester.pump(motionLimit);
    await tester.pump();

    expect(hasKeyboard(tester, composerOf('Message New chat…')), isTrue);
  });
}
