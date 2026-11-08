import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/shell/composer.dart';
import 'package:command_flutter/src/shell/needs_you.dart';
import 'package:command_flutter/src/shell/screen_view.dart';
import 'package:command_flutter/src/shell/thread_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

Finder inThread(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

Finder inComposer(String text) =>
    find.descendant(of: find.byType(Composer), matching: find.text(text));

double drawnOpacity(WidgetTester tester, Finder finder) {
  var opacity = opacityOf(tester, finder);
  tester.element(finder).visitAncestorElements((element) {
    if (element.widget case Opacity(opacity: final value)) opacity *= value;
    return true;
  });
  return opacity;
}

Future<void> showChat(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump();
}

Future<void> ctrlC(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

void main() {
  testWidgets(
    'Given the screen has keyboard focus, '
    'when you press Ctrl+C, '
    'then the confirmation starts fading in and settles within the motion limit.',
    (tester) async {
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.retryFix.id);
      await tester.pump(motionLimit);
      await tester.tap(inThread('Open screen'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(find.text(FailedState.screen, findRichText: true));
      await tester.pump();

      await ctrlC(tester);
      await tester.pump(midMotion);
      final opening = drawnOpacity(
        tester,
        find.text('Send Ctrl+C to the agent?'),
      );
      await tester.pump(motionLimit - midMotion);

      expect(opening, inExclusiveRange(0, 1));
      expect(drawnOpacity(tester, find.text('Send Ctrl+C to the agent?')), 1);
    },
  );

  testWidgets('Given reduced motion and a hook Allow? in the open chat, '
      'when you allow it, '
      'then the card becomes its line without animation.', (tester) async {
    setReducedMotion(tester);
    final backend = FakeBackend(chats: [FailedState.asking]);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.retryFix.id);

    await tester.tap(inThread('Allow'));
    await deliver(tester);

    expect(inThread('Allow'), findsNothing);
    expect(inThread('Allow? sent to you'), findsOneWidget);
    expect(find.byType(NeedRow), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given reduced motion and a Claude dialog in the open chat, '
      'when you deny it, '
      'then its card disappears and its line remains without animation.', (
    tester,
  ) async {
    setReducedMotion(tester);
    final backend = FakeBackend(chats: [FailedState.blocked]);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.retryFix.id);

    await tester.tap(inThread('Deny'));
    await deliver(tester);

    expect(backend.answered, [('dialog', false)]);
    expect(inThread("Blocked at Claude's own dialog"), findsNothing);
    expect(inThread('Claude showed its own dialog'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given reduced motion and an agent stopped on an error, '
      'when it starts running again, '
      'then its card becomes a line and leaves Needs you without animation.', (
    tester,
  ) async {
    setReducedMotion(tester);
    final stopped = ChatState.search.copyWith(
      state: AgentState.stopped,
      stop: AgentStop.error,
    );
    final backend = FakeBackend(chats: [stopped]);
    await pumpApp(tester, backend: backend);
    await showChat(tester, stopped.id);

    backend.chats = [stopped.resumed()];
    await deliver(tester);

    expect(inThread('Open screen'), findsNothing);
    expect(inThread('Stopped on an error'), findsOneWidget);
    expect(find.byType(NeedRow), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given reduced motion and no blocking requests, '
      'when Retry fix asks for approval, '
      'then its Needs you row opens completely without animation.', (
    tester,
  ) async {
    setReducedMotion(tester);
    final backend = FakeBackend(chats: [ChatState.search]);
    await pumpApp(tester, backend: backend);

    backend.chats = [ChatState.search, FailedState.asking];
    await deliver(tester);

    expect(find.byType(NeedRow), findsOneWidget);
    expect(tester.getSize(find.byType(NeedRow)).height, greaterThan(0));
    expect(opacityOf(tester, find.byType(NeedRow)), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given reduced motion and a dialog card in the open chat, '
      'when you open its screen, '
      'then the screen replaces the chat immediately.', (tester) async {
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [FailedState.blocked]));
    await showChat(tester, ChatState.retryFix.id);

    await tester.tap(inThread('Open screen'));
    await tester.pump();

    expect(find.byType(ThreadView), findsNothing);
    expect(find.byType(ScreenView), findsOneWidget);
    expect(opacityOf(tester, find.byType(ScreenView)), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given reduced motion and an open screen, '
      'when you return to the chat, '
      'then the chat replaces the screen immediately.', (tester) async {
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [FailedState.blocked]));
    await showChat(tester, ChatState.retryFix.id);
    await tester.tap(inThread('Open screen'));
    await tester.pump();

    await tester.tap(find.text('Chat'));
    await tester.pump();

    expect(find.byType(ScreenView), findsNothing);
    expect(find.byType(ThreadView), findsOneWidget);
    expect(opacityOf(tester, find.byType(ThreadView)), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given reduced motion and the screen has keyboard focus, '
      'when you press Ctrl+C, '
      'then the confirmation is fully visible immediately.', (tester) async {
    setReducedMotion(tester);
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.retryFix.id);
    await tester.tap(inThread('Open screen'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text(FailedState.screen, findRichText: true));
    await tester.pump();

    await ctrlC(tester);

    expect(find.text('Send Ctrl+C to the agent?'), findsOneWidget);
    expect(drawnOpacity(tester, find.text('Send Ctrl+C to the agent?')), 1);
    expect(backend.pressed, isEmpty);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given reduced motion and the Ctrl+C confirmation open, '
      'when you cancel, '
      'then the text field returns immediately.', (tester) async {
    setReducedMotion(tester);
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.retryFix.id);
    await tester.tap(inThread('Open screen'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text(FailedState.screen, findRichText: true));
    await tester.pump();
    await ctrlC(tester);

    await tester.tap(find.text('Cancel'));
    await tester.pump();

    expect(find.text('Send Ctrl+C to the agent?'), findsNothing);
    expect(find.byType(EditableText), findsOneWidget);
    expect(drawnOpacity(tester, find.byType(EditableText)), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given reduced motion and Design pages idle, '
      'when its agent starts working with a status message, '
      'then the status line opens without animation.', (tester) async {
    setReducedMotion(tester);
    final backend = FakeBackend(
      chats: [ChatState.designPages.copyWith(state: AgentState.idle)],
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    backend.chats = [
      ChatState.designPages.copyWith(status: 'Drawing the Projects view'),
    ];
    await deliver(tester);

    expect(
      inComposer('Claude is working: Drawing the Projects view'),
      findsOneWidget,
    );
    expect(
      opacityOf(
        tester,
        inComposer('Claude is working: Drawing the Projects view'),
      ),
      1,
    );
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets(
    'Given reduced motion and Design pages working with a status message, '
    'when its agent finishes, '
    'then the status line folds away without animation.',
    (tester) async {
      setReducedMotion(tester);
      final working = ChatState.designPages.copyWith(
        status: 'Drawing the Projects view',
      );
      final backend = FakeBackend(chats: [working]);
      await pumpApp(tester, backend: backend);
      await showChat(tester, working.id);

      backend.chats = [working.copyWith(state: AgentState.idle)];
      await deliver(tester);

      expect(
        inComposer('Claude is working: Drawing the Projects view'),
        findsNothing,
      );
      expect(tester.hasRunningAnimations, isFalse);
    },
  );
}
