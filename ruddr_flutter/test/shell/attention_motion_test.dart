import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/terminal.dart';
import '../support/system.dart';

Finder inThread(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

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
    'then the confirmation starts rising in the box\'s place and stands whole within the motion limit.',
    (tester) async {
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.retryFix.id);
      await tester.pump(motionLimit);
      await tester.tap(inThread('Open its terminal'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await clickIntoTerminal(tester, find.byType(ScreenView));

      await ctrlC(tester);
      await tester.pump(midMotion);
      final opening = drawnShareOf(tester, find.byType(AskCtrlCBox));
      await tester.pump(motionLimit - midMotion);

      expect(opening, inExclusiveRange(0, 1));
      expect(drawnShareOf(tester, find.byType(AskCtrlCBox)), 1);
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
    expect(inThread('Allowed'), findsOneWidget);
    expect(countsOn(tester, 'Retry fix'), '');
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets(
    'Given reduced motion and a Claude dialog in the open chat, '
    'when you deny it, '
    'then its card and the line above it give way to its line, Denied, without animation.',
    (tester) async {
      setReducedMotion(tester);
      final backend = FakeBackend(chats: [FailedState.blocked]);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.retryFix.id);

      await tester.tap(inThread('Deny'));
      await deliver(tester);

      expect(backend.answered, [('dialog', false)]);
      expect(inThread("Blocked at Claude's own dialog"), findsNothing);
      expect(inThread('Claude showed its own dialog'), findsNothing);
      expect(inThread('Denied'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    'Given reduced motion and an agent stopped on an error, '
    'when it starts running again, '
    "then its card becomes a line and its row's count goes without animation.",
    (tester) async {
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

      expect(inThread('Open its terminal'), findsNothing);
      expect(inThread('Stopped on an error'), findsOneWidget);
      expect(countsOn(tester, 'Search'), '');
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets('Given reduced motion and no blocking requests, '
      'when Retry fix asks for approval, '
      "then its row's gold count stands whole without animation.", (
    tester,
  ) async {
    setReducedMotion(tester);
    final backend = FakeBackend(chats: [ChatState.search]);
    await pumpApp(tester, backend: backend);

    backend.chats = [ChatState.search, FailedState.asking];
    await deliver(tester);

    expect(
      (
        count: countsOn(tester, 'Retry fix'),
        open: goldOpen(tester, 'Retry fix'),
        moving: tester.hasRunningAnimations,
      ),
      (count: 'gold 1', open: 1.0, moving: false),
    );
  });

  testWidgets('Given reduced motion and a dialog card in the open chat, '
      'when you open its screen, '
      'then the screen replaces the chat immediately.', (tester) async {
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [FailedState.blocked]));
    await showChat(tester, ChatState.retryFix.id);

    await tester.tap(inThread('Open its terminal'));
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
    await tester.tap(inThread('Open its terminal'));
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
    await tester.tap(inThread('Open its terminal'));
    await tester.pump();
    await tester.pump();
    await clickIntoTerminal(tester, find.byType(ScreenView));

    await ctrlC(tester);

    expect(find.text('Send Ctrl+C to the agent?'), findsOneWidget);
    expect(drawnShareOf(tester, find.byType(AskCtrlCBox)), 1);
    expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given reduced motion and the Ctrl+C confirmation open, '
      'when you cancel, '
      'then the box\'s sliver returns immediately.', (tester) async {
    setReducedMotion(tester);
    final backend = FakeBackend(chats: [FailedState.blocked])
      ..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.retryFix.id);
    await tester.tap(inThread('Open its terminal'));
    await tester.pump();
    await tester.pump();
    await clickIntoTerminal(tester, find.byType(ScreenView));
    await ctrlC(tester);

    await tester.tap(find.text('Cancel'));
    await tester.pump();

    expect(find.text('Send Ctrl+C to the agent?'), findsNothing);
    expect(drawnOpacity(tester, find.byType(BoxSliver)), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
