import 'dart:async';

import 'package:clock/clock.dart';
import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/model/thread.dart';
import 'package:command_flutter/src/shell/screen_view.dart';
import 'package:command_flutter/src/shell/thread_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';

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

class PendingKey extends FakeBackend {
  PendingKey({super.chats});

  final first = Completer<void>();

  @override
  Future<void> keys(ChatId chat, String key) async {
    pressed.add((chat, key));
    if (pressed.length == 1) await first.future;
  }
}

class UnavailableScreen extends FakeBackend {
  UnavailableScreen({super.chats, required this.lastRead});

  final ScreenText lastRead;

  @override
  Future<ScreenText> screen(ChatId chat) async {
    screenReads++;
    if (screenReads == 1) return lastRead;
    throw StateError('screen unavailable');
  }
}

/// Screen presses follow SPEC §12.3: only current watchers receive them.
class LiveKeys extends FakeBackend {
  LiveKeys({super.chats});

  final notices = StreamController<ThreadChange>.broadcast();

  @override
  Stream<ThreadChange> watchThread(ChatId chat) => notices.stream;

  @override
  Future<void> keys(ChatId chat, String key) async {
    pressed.add((chat, key));
    notices.add(
      ThreadChange(
        items: [
          Notice(
            id: 'live:key:${pressed.length}',
            at: FailedState.drawnAt,
            text: 'You pressed Esc',
            live: true,
          ),
        ],
      ),
    );
  }
}

Finder screenWords(String text) => find.descendant(
  of: find.byType(ScreenView),
  matching: find.text(text, findRichText: true),
);

Finder get typingField => find.descendant(
  of: find.byType(ScreenView),
  matching: find.byType(EditableText),
);

Future<void> showScreen(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(find.text('Open screen'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

Future<void> typeLine(WidgetTester tester, String text) async {
  await tester.enterText(typingField, text);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

void main() {
  testWidgets('Given the agent screen is open and key notices are live only, '
      'when you press Esc and return to the chat, '
      'then the thread shows the line for that press.', (tester) async {
    final backend = LiveKeys(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    addTearDown(backend.notices.close);
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);
    await tester.tap(screenWords(FailedState.screen));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.tap(screenWords('Chat'));
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.text('You pressed Esc'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Given two screen reads still pending, '
      'when the newer read completes before the older one, '
      'then the view keeps the newer screen.', (tester) async {
    final backend = PendingScreens(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);
    await tester.pump(const Duration(seconds: 1));

    backend.reads[1].complete(
      ScreenText(text: 'The tests pass.', readAt: FailedState.drawnAt),
    );
    await tester.pump();
    backend.reads[0].complete(
      ScreenText(text: 'Running tests.', readAt: FailedState.askedAt),
    );
    await tester.pump();

    expect(screenWords('The tests pass.'), findsOneWidget);
    expect(screenWords('Running tests.'), findsNothing);
  });

  testWidgets('Given a screen read at 15:28 followed by failed reads, '
      'when five seconds pass, '
      'then the header says the retained text is five seconds old.', (
    tester,
  ) async {
    final start = clock.now();
    final backend = UnavailableScreen(
      chats: [FailedState.blocked],
      lastRead: ScreenText(
        text: FailedState.screen,
        readAt: FailedState.drawnAt,
      ),
    );
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock(
        () => FailedState.drawnAt.add(clock.now().difference(start)),
      ),
    );
    await showScreen(tester, ChatState.retryFix.id);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump();

    expect(
      screenWords(
        'Retry fix · pebble_sync · blocked · screen text from 5 s ago',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Given the first key of ab is still being sent, '
      'when you submit cd before that key returns, '
      'then each line reaches the terminal intact and in order.', (
    tester,
  ) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);
    await typeLine(tester, 'ab');

    await typeLine(tester, 'cd');
    backend.first.complete();
    await tester.pump();

    expect(backend.pressed.map((press) => press.$2), [
      'a',
      'b',
      'enter',
      'c',
      'd',
      'enter',
    ]);
  });

  testWidgets('Given the first key of no is still being sent, '
      'when that key fails, '
      'then the remainder and Enter are not sent as a different command.', (
    tester,
  ) async {
    final backend = PendingKey(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);
    await typeLine(tester, 'no');

    backend.first.completeError(StateError('terminal disconnected'));
    await tester.pump();
    final error = tester.takeException();

    expect(error, isA<StateError>());
    expect(backend.pressed.map((press) => press.$2), ['n']);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when you press Alt and Down together, '
      'then that unsupported combination sends nothing.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);
    await tester.tap(screenWords(FailedState.screen));
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();

    expect(backend.pressed, isEmpty);
  });

  testWidgets('Given a screen read that is still pending, '
      'when you close the view before the read finishes, '
      'then it neither rebuilds a closed screen nor schedules more reads.', (
    tester,
  ) async {
    final backend = PendingScreens(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);

    await tester.tap(screenWords('Chat'));
    await tester.pump();
    await tester.pump(motionLimit);
    backend.reads.single.complete(
      ScreenText(text: 'The tests pass.', readAt: FailedState.drawnAt),
    );
    await tester.pump(const Duration(seconds: 3));

    expect(tester.takeException(), isNull);
    expect(find.byType(ScreenView), findsNothing);
    expect(backend.reads, hasLength(1));
  });

  testWidgets('Given the screen has keyboard focus, '
      'when you go back to Chat and press Enter while the screen fades out, '
      'then no key goes to the agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);
    await tester.tap(screenWords(FailedState.screen));
    await tester.pump();

    await tester.tap(screenWords('Chat'));
    await tester.pump();
    await tester.pump(midMotion);
    final fading = find.byType(ScreenView).evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(fading, 1);
    expect(backend.pressed, isEmpty);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when you open another chat and press Enter while the screen fades out, '
      'then no key goes to the agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked, ChatState.search])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);
    await tester.tap(screenWords(FailedState.screen));
    await tester.pump();

    openChat(tester, ChatState.search.id);
    await tester.pump();
    await tester.pump(midMotion);
    final fading = find.byType(ScreenView).evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(fading, 1);
    expect(backend.pressed, isEmpty);
  });

  testWidgets('Given you typed in the screen\'s field, '
      'when you go back to Chat, '
      'then the field has no keyboard while the screen fades out.', (
    tester,
  ) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);
    await tester.enterText(typingField, 'yes');
    await tester.pump();

    await tester.tap(screenWords('Chat'));
    await tester.pump();
    await tester.pump(midMotion);

    expect(find.byType(ScreenView), findsOneWidget);
    expect(
      tester.widget<EditableText>(typingField).focusNode.hasFocus,
      isFalse,
    );
  });

  testWidgets('Given the screen has keyboard focus, '
      'when its chat disappears from the list and Enter is pressed during its fade, '
      'then no key goes to the departing agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);
    await tester.tap(screenWords(FailedState.screen));
    await tester.pump();

    backend.chats = [];
    await deliver(tester);
    await tester.pump(midMotion);
    final fading = find.byType(ScreenView).evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final pressed = [...backend.pressed];
    await tester.pump(motionLimit);

    expect(fading, 1);
    expect(pressed, isEmpty);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when a new chat opens and Enter is pressed during the screen fade, '
      'then no key goes to the departing agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);
    await tester.tap(screenWords(FailedState.screen));
    await tester.pump();

    await tapPlus(tester);
    await tester.pump(midMotion);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final pressed = [...backend.pressed];
    await tester.pump(motionLimit);

    expect(pressed, isEmpty);
  });

  testWidgets('Given the screen has keyboard focus, '
      'when Enter follows the Chat tap before the next frame, '
      'then no key goes to the departing agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);
    await tester.tap(screenWords(FailedState.screen));
    await tester.pump();

    await tester.tap(screenWords('Chat'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.pressed, isEmpty);
  });

  testWidgets(
    'Given the screen accepts only characters hc can press, '
    'when mixed supported characters, Unicode and unsupported punctuation are pasted and sent, '
    'then only supported characters go to the agent in their order followed by Enter.',
    (tester) async {
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await showScreen(tester, ChatState.retryFix.id);
      const supported = "aZ09 -.,/';=[]`\\";

      await tester.enterText(typingField, '$supportedé🙂!_\n\t');
      final filtered = tester.widget<EditableText>(typingField).controller.text;
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(filtered, supported);
      expect(backend.pressed, [
        for (final character in supported.split(''))
          (ChatState.retryFix.id, character),
        (ChatState.retryFix.id, 'enter'),
      ]);
    },
  );

  testWidgets('Given the screen has keyboard focus, '
      'when its chat\'s row changes in the list, '
      'then the key you press next goes to its agent.', (tester) async {
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);
    await tester.tap(screenWords(FailedState.screen));
    await tester.pump();

    backend.chats = [
      FailedState.blocked.copyWith(
        latestAt: FailedState.drawnAt.add(const Duration(minutes: 1)),
      ),
    ];
    await deliver(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(backend.pressed, [(ChatState.retryFix.id, 'enter')]);
  });

  testWidgets('Given the screen fades out as its chat left the list, '
      'when a read draws its text and you click it and press Enter, '
      'then no key goes to its agent.', (tester) async {
    final backend = PendingScreens(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showScreen(tester, ChatState.retryFix.id);
    backend.chats = [];
    await deliver(tester);

    backend.reads.first.complete(
      ScreenText(text: FailedState.screen, readAt: FailedState.drawnAt),
    );
    await tester.pump();
    final fading = find.byType(ScreenView).evaluate().length;
    await tester.tap(screenWords(FailedState.screen));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final pressed = [...backend.pressed];
    await tester.pump(motionLimit);

    expect(fading, 1);
    expect(pressed, isEmpty);
  });
}
