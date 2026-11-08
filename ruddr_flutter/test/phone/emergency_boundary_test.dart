import 'dart:async';

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

class PendingScreens extends FakeBackend {
  PendingScreens({super.chats});

  final reads = <Completer<ScreenText>>[];

  @override
  Future<ScreenText> screen(ChatId chat) {
    final read = Completer<ScreenText>();
    reads.add(read);
    return read.future;
  }
}

Finder onScreen(Finder finder) =>
    find.descendant(of: find.byType(EmergencyScreen), matching: finder);

Finder row(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(ChatRow));

Finder terminalText(String text) => onScreen(
  find.byWidgetPredicate(
    (widget) => widget is RichText && widget.text.toPlainText() == text,
  ),
);

void main() {
  testWidgets('Given reduced motion and an emergency screen over its chat, '
      'when Android Back is pressed, '
      'then one frame restores the chat with no animation.', (tester) async {
    setPhoneDrawingSize(tester);
    setReducedMotion(tester);
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await tester.tap(row('Retry fix · pebble_sync'));
    await tester.pump();
    await tester.tap(find.text('Open screen'));
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(find.byType(EmergencyScreen), findsNothing);
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets(
    'Given an emergency screen whose key notices are live only, '
    'when Esc and Tab are pressed and the returned chat\'s information run is opened, '
    'then the thread shows one information line for each press.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await tester.tap(row('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await settle(tester);

      await tester.tap(onScreen(find.text('Esc')));
      await tester.pump();
      await tester.tap(onScreen(find.text('Tab')));
      await tester.pump();
      await tester.tap(onScreen(findGlyph(Glyphs.back)));
      await settle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.text('You pressed Tab'),
        ),
      );
      await settle(tester);

      expect(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.text('You pressed Esc'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.text('You pressed Tab'),
        ),
        findsOneWidget,
      );
      expect(backend.pressed, [
        (ChatState.retryFix.id, 'esc'),
        (ChatState.retryFix.id, 'tab'),
      ]);
    },
  );

  testWidgets('Given an unsent terminal line under a Ctrl+C question, '
      'when Cancel is pressed and then Esc is tapped, '
      'then the line is retained and Esc works without sending Ctrl+C.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await tester.tap(row('Retry fix · pebble_sync'));
    await settle(tester);
    await tester.tap(find.text('Open screen'));
    await settle(tester);
    await tester.enterText(onScreen(find.byType(EditableText)), 'keep this');
    await tester.tap(onScreen(find.text('Ctrl+C')));
    await settle(tester);

    await tester.tap(onScreen(find.text('Cancel')));
    await settle(tester);
    await tester.tap(onScreen(find.text('Esc')));
    await tester.pump();

    expect(
      tester
          .widget<EditableText>(onScreen(find.byType(EditableText)))
          .controller
          .text,
      'keep this',
    );
    expect(backend.pressed, [(ChatState.retryFix.id, 'esc')]);
  });

  testWidgets('Given an agent screen containing eighty lines, '
      'when its text is dragged upwards, '
      'then the text scrolls vertically without sending a key.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    final text = [
      for (var index = 0; index < 80; index++) 'Line $index',
    ].join('\n');
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = text;
    await pumpApp(tester, backend: backend);
    await tester.tap(row('Retry fix · pebble_sync'));
    await settle(tester);
    await tester.tap(find.text('Open screen'));
    await settle(tester);
    final words = terminalText(text);
    final before = tester.getTopLeft(words);
    final viewport = onScreen(
      find.byWidgetPredicate(
        (widget) =>
            widget is SingleChildScrollView &&
            widget.scrollDirection == Axis.vertical,
      ),
    );

    await tester.drag(viewport, const Offset(0, -200));
    await settle(tester);

    expect(tester.getTopLeft(words).dy, lessThan(before.dy));
    expect(backend.pressed, isEmpty);
  });

  testWidgets(
    'Given an emergency screen with its controls below the text, '
    'when a keyboard takes 300 logical pixels, '
    'then only the text gives up height and the field rises with the keyboard.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await tester.tap(row('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await settle(tester);
      final viewport = onScreen(
        find.byWidgetPredicate(
          (widget) =>
              widget is SingleChildScrollView &&
              widget.scrollDirection == Axis.vertical,
        ),
      );
      final before = tester.getRect(viewport);
      final send = onScreen(find.byType(SendButton));
      final sendBefore = tester.getRect(send);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();

      final after = tester.getRect(viewport);
      expect(after.topLeft, before.topLeft);
      expect(after.height, moreOrLessEquals(before.height - 300));
      expect(tester.getRect(send).size, sendBefore.size);
      expect(
        tester.getRect(send).bottom,
        moreOrLessEquals(sendBefore.bottom - 300),
      );
    },
  );

  testWidgets('Given an emergency screen in a window 360 logical pixels tall, '
      'when a keyboard leaves it just the room it needs at the least, '
      'then its app bar and where you type both show whole.', (tester) async {
    setWindowSize(tester, const Size(412, 360));
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await tester.tap(row('Retry fix · pebble_sync'));
    await settle(tester);
    await tester.tap(find.text('Open screen'));
    await settle(tester);
    final bar = onScreen(find.byType(PhoneAppBar));
    final typing = onScreen(find.byType(EditableText));
    final beforeBar = tester.getRect(bar);
    final beforeTyping = tester.getSize(typing);
    final terminal = onScreen(
      find.byWidgetPredicate(
        (widget) =>
            widget is SingleChildScrollView &&
            widget.scrollDirection == Axis.vertical,
      ),
    );
    final terminalHeight = tester.getSize(terminal).height;

    // The keyboard takes exactly the room that the terminal can give up.
    tester.view.viewInsets = FakeViewPadding(bottom: terminalHeight);
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(tester.getRect(bar), beforeBar);
    expect(tester.getSize(typing), beforeTyping);
    expect(
      tester.getRect(typing).bottom,
      lessThanOrEqualTo(
        tester.view.physicalSize.height - tester.view.viewInsets.bottom,
      ),
    );
  });

  testWidgets('Given an emergency screen with its first read still pending, '
      'when it is closed before that read finishes, '
      'then the late read neither rebuilds the screen nor starts more reads.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    final backend = PendingScreens(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await tester.tap(row('Retry fix · pebble_sync'));
    await settle(tester);
    await tester.tap(find.text('Open screen'));
    await settle(tester);

    await tester.tap(onScreen(findGlyph(Glyphs.back)));
    await settle(tester);
    backend.reads.single.complete(
      ScreenText(text: 'The task is complete.', readAt: FailedState.drawnAt),
    );
    await tester.pump(const Duration(seconds: 3));

    expect(tester.takeException(), isNull);
    expect(find.byType(EmergencyScreen), findsNothing);
    expect(backend.reads, hasLength(1));
  });

  testWidgets(
    'Given unsent terminal text belonging to Retry fix, '
    'when another chat screen is visited before returning, '
    'then Retry fix retains its text without sharing it with the other chat.',
    (tester) async {
      setPhoneDrawingSize(tester);
      const other = Chat(
        id: ChatId(88),
        name: 'Other task',
        project: 'ruddr',
        state: AgentState.stopped,
        stop: AgentStop.ownDialog,
        agentId: 'fixture-t8',
      );
      final backend = FakeBackend(chats: [FailedState.blocked, other])
        ..screens[ChatState.retryFix.id] = FailedState.screen
        ..screens[other.id] = 'Waiting for an answer.';
      await pumpApp(tester, backend: backend);
      await tester.tap(row('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await settle(tester);
      await tester.enterText(
        onScreen(find.byType(EditableText)),
        'first draft',
      );

      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.tap(row('Other task · ruddr'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await settle(tester);
      final otherText = tester
          .widget<EditableText>(onScreen(find.byType(EditableText)))
          .controller
          .text;
      await tester.enterText(
        onScreen(find.byType(EditableText)),
        'second draft',
      );
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.tap(row('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await settle(tester);

      expect(otherText, isEmpty);
      expect(
        tester
            .widget<EditableText>(onScreen(find.byType(EditableText)))
            .controller
            .text,
        'first draft',
      );
      expect(backend.pressed, isEmpty);
    },
  );
}
