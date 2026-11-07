import 'package:clock/clock.dart';
import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/phone/chat_screen.dart';
import 'package:command_flutter/src/phone/emergency_screen.dart';
import 'package:command_flutter/src/shell/chat_list.dart';
import 'package:command_flutter/src/shell/composer.dart';
import 'package:command_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// Finds what [finder] finds on the agent's screen pushed over its chat.
Finder onScreen(Finder finder) =>
    find.descendant(of: find.byType(EmergencyScreen), matching: finder);

/// The agent's screen as text, as the screen view shows it.
Finder get screenText => onScreen(
  find.byWidgetPredicate(
    (widget) =>
        widget is RichText &&
        widget.text.toPlainText().startsWith('⏺ The retry fix'),
  ),
);

/// The field where you type to the agent.
Finder get typeField => onScreen(find.byType(EditableText));

/// How opaque what [finder] finds is drawn, through every fade around it.
double shownOf(WidgetTester tester, Finder finder) {
  var opacity = 1.0;
  tester.element(finder).visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is Opacity) opacity *= widget.opacity;
    if (widget is FadeTransition) opacity *= widget.opacity.value;
    return true;
  });
  return opacity;
}

/// How far from the screen's left the agent's screen stands.
double screenLeft(WidgetTester tester) =>
    tester.getTopLeft(find.byType(EmergencyScreen)).dx;

/// Waits out a push or a pop. The screen is read every second while it
/// shows, so the window never settles of itself.
Future<void> pumpThrough(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  group(
    'Given Retry fix\'s chat pushed, with its agent stopped at Claude\'s dialog,',
    () {
      testWidgets('when you tap Open screen on its card, '
          'then its agent\'s screen is pushed, holding the screen as text.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
        final start = clock.now();
        await pumpApp(
          tester,
          backend: backend,
          clock: Clock(
            () => FailedState.drawnAt.add(clock.now().difference(start)),
          ),
        );
        await tester.tap(
          find.ancestor(
            of: find.text('Retry fix · pebble_sync'),
            matching: find.byType(ChatRow),
          ),
        );
        await pumpThrough(tester);

        await tester.tap(find.text('Open screen'));
        await pumpThrough(tester);

        expect(
          tester.widget<RichText>(screenText).text.toPlainText(),
          FailedState.screen,
        );
      });

      testWidgets(
        'when you tap Open screen on its card, '
        'then the screen\'s app bar names the agent\'s kind over the chat, its project, the agent\'s word and how long ago the screen was read.',
        (tester) async {
          setPhoneDrawingSize(tester);
          final backend = FakeBackend(
            chats: FailedState.atRest(FailedState.blocked),
            threads: {ChatState.retryFix.id: FailedState.thread},
          )..screens[ChatState.retryFix.id] = FailedState.screen;
          final start = clock.now();
          await pumpApp(
            tester,
            backend: backend,
            clock: Clock(
              () => FailedState.drawnAt.add(clock.now().difference(start)),
            ),
          );
          await tester.tap(
            find.ancestor(
              of: find.text('Retry fix · pebble_sync'),
              matching: find.byType(ChatRow),
            ),
          );
          await pumpThrough(tester);

          await tester.tap(find.text('Open screen'));
          await pumpThrough(tester);

          expect(onScreen(find.text('Claude · screen')), findsOneWidget);
          expect(
            onScreen(find.text('Retry fix · pebble_sync · blocked · 1 s ago')),
            findsOneWidget,
          );
        },
      );

      testWidgets('when you tap Open screen on its card, '
          'then the screen starts sliding in from the right.', (tester) async {
        setPhoneDrawingSize(tester);
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
        final start = clock.now();
        await pumpApp(
          tester,
          backend: backend,
          clock: Clock(
            () => FailedState.drawnAt.add(clock.now().difference(start)),
          ),
        );
        await tester.tap(
          find.ancestor(
            of: find.text('Retry fix · pebble_sync'),
            matching: find.byType(ChatRow),
          ),
        );
        await pumpThrough(tester);

        await tester.tap(find.text('Open screen'));
        await tester.pump();
        final moving = tester.hasRunningAnimations;
        await tester.pump(midMotion);

        expect(moving, isTrue);
        expect(screenLeft(tester), inExclusiveRange(0, phoneDrawing.width));
      });

      testWidgets('when you tap Open screen on its card, '
          'then the screen is in place within motion.md\'s limit.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
        final start = clock.now();
        await pumpApp(
          tester,
          backend: backend,
          clock: Clock(
            () => FailedState.drawnAt.add(clock.now().difference(start)),
          ),
        );
        await tester.tap(
          find.ancestor(
            of: find.text('Retry fix · pebble_sync'),
            matching: find.byType(ChatRow),
          ),
        );
        await pumpThrough(tester);

        await tester.tap(find.text('Open screen'));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(tester.hasRunningAnimations, isFalse);
        expect(screenLeft(tester), 0);
      });
    },
  );

  testWidgets(
    'Given reduced motion and Retry fix\'s chat pushed with its agent stopped at Claude\'s dialog, '
    'when you tap Open screen on its card, '
    'then one frame pushes the screen and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);

      await tester.tap(find.text('Open screen'));
      await tester.pump();

      expect(screenLeft(tester), 0);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  group('Given Retry fix\'s agent\'s screen pushed over its chat,', () {
    testWidgets('when you tap ←, '
        'then the screen starts sliding back out to the right.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.tap(onScreen(findGlyph(Glyphs.back)));
      await tester.pump();
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(screenLeft(tester), inExclusiveRange(0, phoneDrawing.width));
    });

    testWidgets('when you tap ←, '
        'then its chat is back within motion.md\'s limit.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.tap(onScreen(findGlyph(Glyphs.back)));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(tester.hasRunningAnimations, isFalse);
      expect(find.byType(EmergencyScreen), findsNothing);
      expect(find.byType(ChatScreen), findsOneWidget);
    });

    testWidgets('when Android\'s back is pressed, '
        'then its chat is back.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(find.byType(EmergencyScreen), findsNothing);
      expect(find.byType(ChatScreen), findsOneWidget);
    });

    testWidgets('when you tap ←, '
        'then its screen is read no more.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.tap(onScreen(findGlyph(Glyphs.back)));
      await pumpThrough(tester);
      final reads = backend.screenReads;
      await tester.pump(const Duration(seconds: 3));

      expect(backend.screenReads, reads);
    });

    testWidgets('when you tap ← and then Open screen again, '
        'then the screen is pushed again.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.tap(onScreen(findGlyph(Glyphs.back)));
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      expect(find.byType(EmergencyScreen), findsOneWidget);
    });

    testWidgets('when the agent\'s screen changes, '
        'then within a second it shows the new text.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      backend.screens[ChatState.retryFix.id] = '⏺ The retry fix is pushed.';
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();

      expect(
        onScreen(find.text('⏺ The retry fix is pushed.', findRichText: true)),
        findsOneWidget,
      );
    });

    testWidgets('when you drag its text sideways, '
        'then its lines, which never wrap, scroll along.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);
      final before = tester.getTopLeft(screenText).dx;

      await tester.drag(screenText, const Offset(-100, 0));
      await tester.pump();

      expect(tester.getTopLeft(screenText).dx, lessThan(before));
    });

    testWidgets('when you tap its text, '
        'then no key goes to the agent and the keyboard stays down.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.tap(screenText);
      await tester.pump();

      expect(backend.pressed, isEmpty);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('when you tap Esc, Tab, Enter, ↑, ←, ↓ and → in turn, '
        'then the agent gets each of those keys once, in that order.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      for (final key in ['Esc', 'Tab', 'Enter', '↑', '←', '↓', '→']) {
        await tester.tap(onScreen(find.text(key)));
        await tester.pump();
      }

      expect(backend.pressed, [
        (ChatState.retryFix.id, 'esc'),
        (ChatState.retryFix.id, 'tab'),
        (ChatState.retryFix.id, 'enter'),
        (ChatState.retryFix.id, 'up'),
        (ChatState.retryFix.id, 'left'),
        (ChatState.retryFix.id, 'down'),
        (ChatState.retryFix.id, 'right'),
      ]);
    });

    testWidgets('when you tap Ctrl+C, '
        'then it asks first in the place where you type, pressing nothing.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.tap(onScreen(find.text('Ctrl+C')));
      await pumpThrough(tester);

      expect(onScreen(find.text('Send Ctrl+C to the agent?')), findsOneWidget);
      expect(typeField.hitTestable(), findsNothing);
      expect(backend.pressed, isEmpty);
    });

    testWidgets('when you tap Ctrl+C, '
        'then its question starts fading in.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.tap(onScreen(find.text('Ctrl+C')));
      await tester.pump();
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(
        shownOf(tester, onScreen(find.text('Send Ctrl+C to the agent?'))),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets('when you tap Ctrl+C, '
        'then its question is in place within motion.md\'s limit.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.tap(onScreen(find.text('Ctrl+C')));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(tester.hasRunningAnimations, isFalse);
      expect(
        shownOf(tester, onScreen(find.text('Send Ctrl+C to the agent?'))),
        1,
      );
    });

    testWidgets('when you tap Ctrl+C and then Send, '
        'then the agent gets Ctrl+C.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);
      await tester.tap(onScreen(find.text('Ctrl+C')));
      await pumpThrough(tester);

      await tester.tap(onScreen(find.text('Send')));
      await pumpThrough(tester);

      expect(backend.pressed, [(ChatState.retryFix.id, 'ctrl+c')]);
    });

    testWidgets('when you tap Ctrl+C and then Cancel, '
        'then the agent gets nothing and where you type is back.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);
      await tester.tap(onScreen(find.text('Ctrl+C')));
      await pumpThrough(tester);

      await tester.tap(onScreen(find.text('Cancel')));
      await pumpThrough(tester);

      expect(backend.pressed, isEmpty);
      expect(typeField.hitTestable(), findsOneWidget);
    });

    testWidgets('when you tap Ctrl+C and then Esc, '
        'then Esc waits for your answer, and the agent gets nothing.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);
      await tester.tap(onScreen(find.text('Ctrl+C')));
      await pumpThrough(tester);

      await tester.tap(onScreen(find.text('Esc')), warnIfMissed: false);
      await pumpThrough(tester);

      expect(backend.pressed, isEmpty);
    });

    testWidgets('when you type a line and tap Send, '
        'then the agent gets its characters, then Enter.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.enterText(typeField, 'y');
      await tester.tap(onScreen(find.byType(SendButton)));
      await tester.pump();

      expect(backend.pressed, [
        (ChatState.retryFix.id, 'y'),
        (ChatState.retryFix.id, 'enter'),
      ]);
    });

    testWidgets('when you type a line and press the keyboard\'s action key, '
        'then the agent gets its characters, then Enter.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.showKeyboard(typeField);
      await tester.enterText(typeField, 'y');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(backend.pressed, [
        (ChatState.retryFix.id, 'y'),
        (ChatState.retryFix.id, 'enter'),
      ]);
    });

    testWidgets('when you type a character the terminal can\'t press, '
        'then where you type leaves it out.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.enterText(typeField, 'go?');
      await tester.pump();

      expect(tester.widget<EditableText>(typeField).controller.text, 'go');
    });

    testWidgets('when the keyboard comes up, '
        'then where you type stands on it.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();

      expect(
        tester.getRect(onScreen(find.byType(SendButton))).bottom,
        lessThanOrEqualTo(phoneDrawing.height - 300),
      );
    });
  });

  testWidgets(
    'Given reduced motion and Retry fix\'s agent\'s screen pushed over its chat, '
    'when you tap Ctrl+C, '
    'then one frame shows its question and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.tap(onScreen(find.text('Ctrl+C')));
      await tester.pump();

      expect(
        shownOf(tester, onScreen(find.text('Send Ctrl+C to the agent?'))),
        1,
      );
      expect(tester.hasRunningAnimations, isFalse);
    },
  );
}
