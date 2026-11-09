import 'dart:async';

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

/// Presses Enter with Ctrl held, in the composer that has the keys.
Future<void> ctrlEnter(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
}

/// What the open chat's composer holds.
String written(WidgetTester tester) =>
    tester.widget<EditableText>(composerField).controller.text;

/// Your message [text] to Design pages' agent, waiting in its queue, or, if
/// [held], kept by the server until an agent is up.
YourMessage yours(String id, String text, {bool held = false}) => YourMessage(
  id: id,
  at: DateTime(2026, 11, 6, 14, 30),
  text: text,
  queued: true,
  held: held,
);

/// The chats with Design pages' agent at work and pausing.
final pausing = [
  for (final chat in ChatState.chats)
    chat.id == ChatState.designPages.id ? chat.copyWith(pausing: true) : chat,
];

/// A backend whose sends stay on their way until [through] completes: made
/// in the test that completes it, so that its completion runs in the test's
/// time.
class SlowSends extends FakeBackend {
  SlowSends({super.chats});

  final through = Completer<void>();

  @override
  Future<void> send(ChatId chat, String text) async {
    sent.add((chat, text));
    await through.future;
  }
}

/// A backend whose sends fail, as a server that is down does.
class FailingSends extends FakeBackend {
  FailingSends({super.chats});

  @override
  Future<void> send(ChatId chat, String text) async =>
      throw StateError('The server is down.');
}

void main() {
  group('Given Design pages open while its agent works,', () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(chats: ChatState.chats));

    testWidgets('when you write a message and press Ctrl+Enter, '
        'then it goes to the agent and its stop key is pressed.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      await writeInComposer(tester, 'And the same in dark theme.');
      await ctrlEnter(tester);
      await tester.pump();

      expect(backend.sent, [
        (ChatState.designPages.id, 'And the same in dark theme.'),
      ]);
      expect(backend.interrupted, [ChatState.designPages.id]);
    });

    testWidgets('when you write a message and press Enter, '
        'then it goes to the agent and its stop key stays unpressed.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      await writeInComposer(tester, 'And the same in dark theme.');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(backend.sent, [
        (ChatState.designPages.id, 'And the same in dark theme.'),
      ]);
      expect(backend.interrupted, isEmpty);
    });

    testWidgets('when a message of yours is queued and you press Ctrl+Enter '
        'with nothing written, '
        'then its stop key is pressed.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.write(ChatState.designPages.id, [
        yours('q', 'And the same in dark theme.'),
      ]);
      await deliver(tester);
      await tester.showKeyboard(composerField);
      await ctrlEnter(tester);
      await tester.pump();

      expect(backend.interrupted, [ChatState.designPages.id]);
    });

    testWidgets('when you press Ctrl+Enter with nothing written '
        'and nothing queued, '
        'then its stop key stays unpressed.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      await tester.showKeyboard(composerField);
      await ctrlEnter(tester);
      await tester.pump();

      expect(backend.interrupted, isEmpty);
    });

    testWidgets('when the server keeps a message of yours and you press '
        'Ctrl+Enter with nothing written, '
        'then its stop key stays unpressed.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.write(ChatState.designPages.id, [
        yours('held', 'And the same in dark theme.', held: true),
      ]);
      await deliver(tester);
      await tester.showKeyboard(composerField);
      await ctrlEnter(tester);
      await tester.pump();

      expect(backend.interrupted, isEmpty);
    });

    testWidgets('when a message of yours is queued, '
        'then its line names Ctrl+Enter after Interrupt and send.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.write(ChatState.designPages.id, [
        yours('q', 'And the same in dark theme.'),
      ]);
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(
        find.ancestor(
          of: find.text('Interrupt and send'),
          matching: find.textContaining('(Ctrl+Enter)'),
        ),
        findsOneWidget,
      );
    });
  });

  group('Given Design pages open while its agent works '
      'and a send still on its way,', () {
    testWidgets('when you write a message and press Ctrl+Enter, '
        'then its stop key waits for the send.', (tester) async {
      final backend = SlowSends(chats: ChatState.chats);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      await writeInComposer(tester, 'And the same in dark theme.');
      await ctrlEnter(tester);
      await tester.pump();

      expect(backend.interrupted, isEmpty);
    });

    testWidgets('when you write a message, press Ctrl+Enter '
        'and the send goes through, '
        'then its stop key is pressed.', (tester) async {
      final backend = SlowSends(chats: ChatState.chats);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      await writeInComposer(tester, 'And the same in dark theme.');
      await ctrlEnter(tester);
      await tester.pump();
      backend.through.complete();
      await tester.pump();

      expect(backend.interrupted, [ChatState.designPages.id]);
    });
  });

  testWidgets('Given Design pages open while its agent works '
      'and a server that is down, '
      'when you write a message and press Ctrl+Enter, '
      'then its stop key stays unpressed and what you wrote comes back.', (
    tester,
  ) async {
    final backend = FailingSends(chats: ChatState.chats);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    await writeInComposer(tester, 'And the same in dark theme.');
    await ctrlEnter(tester);
    await tester.pump();
    tester.takeException();

    expect(backend.interrupted, isEmpty);
    expect(written(tester), 'And the same in dark theme.');
  });

  testWidgets('Given Design pages open while its agent works and pauses, '
      'when you write a message and press Ctrl+Enter, '
      'then it goes to the server and its stop key stays unpressed.', (
    tester,
  ) async {
    final backend = FakeBackend(chats: pausing);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    await writeInComposer(tester, 'And the same in dark theme.');
    await ctrlEnter(tester);
    await tester.pump();

    expect(backend.sent, [
      (ChatState.designPages.id, 'And the same in dark theme.'),
    ]);
    expect(backend.interrupted, isEmpty);
  });

  testWidgets('Given Search open with its agent done, '
      'when you write a message and press Ctrl+Enter, '
      'then it goes to the agent and its stop key stays unpressed.', (
    tester,
  ) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);

    await writeInComposer(tester, 'B it is.');
    await ctrlEnter(tester);
    await tester.pump();

    expect(backend.sent, [(ChatState.search.id, 'B it is.')]);
    expect(backend.interrupted, isEmpty);
  });

  testWidgets('Given Design pages open on the phone while its agent works, '
      'when a message of yours is queued, '
      'then its line shows Interrupt and send without naming Ctrl+Enter.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(chats: ChatState.chats);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    backend.write(ChatState.designPages.id, [
      yours('q', 'And the same in dark theme.'),
    ]);
    await deliver(tester);
    await tester.pump(motionLimit);

    expect(find.text('Interrupt and send'), findsOneWidget);
    expect(find.textContaining('(Ctrl+Enter)'), findsNothing);
  });
}
