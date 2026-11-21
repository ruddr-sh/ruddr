import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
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
import '../support/terminal.dart';

Finder onScreen(Finder finder) =>
    find.descendant(of: find.byType(EmergencyScreen), matching: finder);

Finder row(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(ChatRow));

/// The agent's screen pushed over its chat.
Finder get emergency => find.byType(EmergencyScreen);

/// Takes the keys of the agent's screen and lets them come in.
Future<void> takeKeys(WidgetTester tester) async {
  await tester.tap(onScreen(find.text('Take the keys')));
  await settle(tester);
}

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

  testWidgets("Given Retry fix's emergency screen open on the phone, "
      'when the server tells it that a second agent was stopped and you go back to the chat, '
      'then its thread shows that line, which no page holds.', (tester) async {
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await tester.tap(row('Retry fix · pebble_sync'));
    await settle(tester);
    await tester.tap(find.text('Open screen'));
    await settle(tester);

    backend.write(ChatState.retryFix.id, [
      Notice(
        id: 'live:second:1',
        at: FailedState.drawnAt,
        text: LiveLines.secondStopped,
        live: true,
      ),
    ]);
    await deliver(tester);
    await tester.tap(onScreen(findGlyph(Glyphs.back)));
    await settle(tester);

    expect(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.text(LiveLines.secondStopped),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'Given an unsent terminal line under a Ctrl+C question, its keys taken, '
    'when Cancel is pressed and then Esc is tapped, '
    'then the line is retained and Esc works without sending Ctrl+C.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await tester.tap(row('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await settle(tester);
      await takeKeys(tester);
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
    },
  );

  testWidgets('Given an agent screen containing eighty lines, '
      'when its terminal is dragged downwards, '
      'then it scrolls back through its earlier lines without sending a key.', (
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
    final before = terminalCell(tester, emergency, line: 0, column: 0).dy;

    await tester.drag(terminalIn(emergency), const Offset(0, 200));
    await settle(tester);

    expect(
      terminalCell(tester, emergency, line: 0, column: 0).dy,
      greaterThan(before),
    );
    expect(backend.pressed, isEmpty);
  });

  testWidgets(
    'Given an emergency screen, its keys taken, with its controls below its terminal, '
    'when a keyboard takes 300 logical pixels, '
    'then only the terminal gives up height and the field rises with the keyboard.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await tester.tap(row('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await settle(tester);
      await takeKeys(tester);
      final before = terminalShows(tester, emergency);
      final send = onScreen(find.byType(SendButton));
      final sendBefore = tester.getRect(send);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();

      final after = terminalShows(tester, emergency);
      expect(after.topLeft, before.topLeft);
      expect(after.height, moreOrLessEquals(before.height - 300));
      expect(tester.getRect(send).size, sendBefore.size);
      expect(
        tester.getRect(send).bottom,
        moreOrLessEquals(sendBefore.bottom - 300),
      );
    },
  );

  testWidgets(
    'Given an emergency screen, its keys taken, in a window 360 logical pixels tall, '
    'when a keyboard leaves it just the room it needs at the least, '
    'then its app bar and where you type both show whole.',
    (tester) async {
      setWindowSize(tester, const Size(412, 360));
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await tester.tap(row('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await settle(tester);
      await takeKeys(tester);
      final bar = onScreen(find.byType(PhoneAppBar));
      final typing = onScreen(find.byType(EditableText));
      final beforeBar = tester.getRect(bar);
      final beforeTyping = tester.getSize(typing);
      final terminalHeight = terminalShows(tester, emergency).height;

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
    },
  );

  testWidgets('Given an emergency screen over its chat, '
      'when it is closed and its agent prints on its terminal after, '
      'then nothing breaks, and its terminal is watched no more.', (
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

    await tester.tap(onScreen(findGlyph(Glyphs.back)));
    await settle(tester);
    backend.printOnTerminal(ChatState.retryFix.id, '\r\nThe task is complete.');
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(EmergencyScreen), findsNothing);
    expect(backend.watchingTerminal[ChatState.retryFix.id], 0);
  });

  testWidgets(
    'Given unsent terminal text belonging to Retry fix, typed once its keys were taken, '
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
      await takeKeys(tester);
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
      await takeKeys(tester);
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
      await takeKeys(tester);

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
