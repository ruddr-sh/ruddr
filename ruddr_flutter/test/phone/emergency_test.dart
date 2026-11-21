import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../support/terminal.dart';
import 'package:xterm/xterm.dart' show TerminalThemes;

/// Finds what [finder] finds on the agent's screen pushed over its chat.
Finder onScreen(Finder finder) =>
    find.descendant(of: find.byType(EmergencyScreen), matching: finder);

/// The agent's screen pushed over its chat.
Finder get emergency => find.byType(EmergencyScreen);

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

/// Waits out a push or a pop, or the keys opening in.
Future<void> pumpThrough(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  group(
    'Given Retry fix\'s chat pushed, with its agent stopped at Claude\'s dialog,',
    () {
      testWidgets(
        'when you tap Open screen on its card, '
        'then its agent\'s screen is pushed, its live terminal showing the screen.',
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

          expect(terminalText(tester, emergency), FailedState.screen);
        },
      );

      testWidgets(
        'when you tap Open screen on its card, '
        'then the screen\'s app bar names the agent\'s kind over the chat, its project and the agent\'s word.',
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
            onScreen(find.text('Retry fix · pebble_sync · blocked')),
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
        'then its terminal is watched no more.', (tester) async {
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

      expect(backend.watchingTerminal[ChatState.retryFix.id], 0);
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

    testWidgets('when its agent prints a line on its terminal, '
        'then its terminal shows the line under its screen.', (tester) async {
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

      backend.printOnTerminal(
        ChatState.retryFix.id,
        '\r\n⏺ The retry fix is pushed.',
      );
      await tester.pump();
      await tester.pump();

      expect(
        terminalText(tester, emergency),
        '${FailedState.screen}\n⏺ The retry fix is pushed.',
      );
    });

    testWidgets('when you drag its terminal sideways, '
        'then its lines, which never wrap, pan along.', (tester) async {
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
      final before = terminalCell(tester, emergency, line: 0, column: 0).dx;

      await tester.drag(terminalIn(emergency), const Offset(-100, 0));
      await tester.pump();

      expect(
        terminalCell(tester, emergency, line: 0, column: 0).dx,
        lessThan(before),
      );
    });

    testWidgets('when you tap its terminal, '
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

      await tester.tap(terminalIn(emergency));
      await tester.pump(kDoubleTapTimeout);

      expect(backend.pressed, isEmpty);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets(
      'when it shows, '
      'then it watches only: Take the keys stands at its foot, with no keys and nowhere to type.',
      (tester) async {
        setPhoneDrawingSize(tester);
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
        await pumpApp(tester, backend: backend);
        await tester.tap(
          find.ancestor(
            of: find.text('Retry fix · pebble_sync'),
            matching: find.byType(ChatRow),
          ),
        );
        await pumpThrough(tester);
        await tester.tap(find.text('Open screen'));
        await pumpThrough(tester);

        expect(onScreen(find.text('Take the keys')), findsOneWidget);
        expect(onScreen(find.text('Esc')), findsNothing);
        expect(typeField, findsNothing);
      },
    );

    testWidgets('when its agent prints a block in red on its last row, '
        "then its terminal draws the terminal's red there.", (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      backend.printOnTerminal(ChatState.retryFix.id, '\x1b[30;1H\x1b[31m█');
      await tester.pump();
      await tester.pump();
      final painted = await paintWindow(tester);

      expect(
        painted.at(terminalCell(tester, emergency, line: 29, column: 0)),
        TerminalThemes.defaultTheme.red,
      );
    });

    testWidgets(
      'when you tap Take the keys, '
      'then the keys start opening in over where you type, as the terminal gives them room.',
      (tester) async {
        setPhoneDrawingSize(tester);
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
        await pumpApp(tester, backend: backend);
        await tester.tap(
          find.ancestor(
            of: find.text('Retry fix · pebble_sync'),
            matching: find.byType(ChatRow),
          ),
        );
        await pumpThrough(tester);
        await tester.tap(find.text('Open screen'));
        await pumpThrough(tester);

        final watching = terminalShows(tester, emergency).height;
        await tester.tap(onScreen(find.text('Take the keys')));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = terminalShows(tester, emergency).height;
        final shown = drawnOpacityOf(tester, typeField);
        await settle(tester);
        final opened = terminalShows(tester, emergency).height;

        expect(midway, lessThan(watching));
        expect(midway, greaterThan(opened));
        expect(shown, inExclusiveRange(0, 1));
      },
    );

    testWidgets(
      'when you tap Take the keys, '
      'then within motion.md\'s limit the keys and where you type are in place.',
      (tester) async {
        setPhoneDrawingSize(tester);
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
        await pumpApp(tester, backend: backend);
        await tester.tap(
          find.ancestor(
            of: find.text('Retry fix · pebble_sync'),
            matching: find.byType(ChatRow),
          ),
        );
        await pumpThrough(tester);
        await tester.tap(find.text('Open screen'));
        await pumpThrough(tester);

        await tester.tap(onScreen(find.text('Take the keys')));
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(drawnOpacityOf(tester, typeField), 1);
        expect(
          tester.getRect(onScreen(find.text('Enter'))).bottom,
          lessThan(tester.getRect(typeField).top),
        );
        expect(onScreen(find.text('Take the keys')), findsNothing);
      },
    );
  });

  testWidgets(
    "Given Retry fix's terminal 220 columns wide, wider than the phone, a red block at the end of its first line and 80 more lines after it, and its screen pushed over its chat, "
    'when you drag it left and down at once, '
    'then the end of its first line comes into sight, its red block drawn.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend =
          FakeBackend(
              chats: FailedState.atRest(FailedState.blocked),
              threads: {ChatState.retryFix.id: FailedState.thread},
            )
            ..terminalSizes[ChatState.retryFix.id] = (220, 30)
            ..screens[ChatState.retryFix.id] = [
              'The retry fix is in.${' ' * 199}\x1b[31m█\x1b[0m',
              for (var line = 1; line <= 80; line++) 'Line $line.',
            ].join('\n');
      await pumpApp(tester, backend: backend);
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.dragFrom(
        terminalShows(tester, emergency).center,
        const Offset(-3000, 3000),
      );
      await settle(tester);
      final end = terminalCell(tester, emergency, line: 0, column: 219);
      final painted = await paintWindow(tester);

      expect(
        (
          inSight: terminalShows(tester, emergency).contains(end),
          // Out of sight, it isn't drawn in the window to read.
          drawn: terminalShows(tester, emergency).contains(end)
              ? painted.at(end)
              : null,
        ),
        (inSight: true, drawn: TerminalThemes.defaultTheme.red),
      );
    },
  );

  testWidgets("Given Retry fix's chat pushed, its agent in t7, "
      'when you choose Terminal in its ⋮, '
      'then its live terminal is pushed over it, showing its screen.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await tester.tap(
      find.ancestor(
        of: find.text('Retry fix · pebble_sync'),
        matching: find.byType(ChatRow),
      ),
    );
    await pumpThrough(tester);

    await chooseInChatMenu(tester, 'Terminal');
    await pumpThrough(tester);

    expect(terminalText(tester, emergency), FailedState.screen);
  });

  group(
    'Given Retry fix\'s agent\'s screen pushed over its chat, its keys taken,',
    () {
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
        await takeTheKeys(tester);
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
        await takeTheKeys(tester);
        await pumpThrough(tester);

        await tester.tap(onScreen(find.text('Ctrl+C')));
        await pumpThrough(tester);

        expect(
          onScreen(find.text('Send Ctrl+C to the agent?')),
          findsOneWidget,
        );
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
        await takeTheKeys(tester);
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
        await takeTheKeys(tester);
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
        await takeTheKeys(tester);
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
        await takeTheKeys(tester);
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
        await takeTheKeys(tester);
        await pumpThrough(tester);
        await tester.tap(onScreen(find.text('Ctrl+C')));
        await pumpThrough(tester);

        await tester.tap(onScreen(find.text('Esc')), warnIfMissed: false);
        await pumpThrough(tester);

        expect(backend.pressed, isEmpty);
      });

      testWidgets('when you type a line and tap Send, '
          'then the agent gets its characters and Enter after them.', (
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
        await takeTheKeys(tester);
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
          'then the agent gets its characters and Enter after them.', (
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
        await takeTheKeys(tester);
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
        await takeTheKeys(tester);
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
        await takeTheKeys(tester);
        await pumpThrough(tester);

        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pump();

        expect(
          tester.getRect(onScreen(find.byType(SendButton))).bottom,
          lessThanOrEqualTo(phoneDrawing.height - 300),
        );
      });
    },
  );

  testWidgets(
    'Given reduced motion and Retry fix\'s agent\'s screen pushed over its chat, '
    'when you tap Take the keys, '
    'then one frame puts the keys and where you type in place, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await tester.tap(
        find.ancestor(
          of: find.text('Retry fix · pebble_sync'),
          matching: find.byType(ChatRow),
        ),
      );
      await pumpThrough(tester);
      await tester.tap(find.text('Open screen'));
      await pumpThrough(tester);

      await tester.tap(onScreen(find.text('Take the keys')));
      await tester.pump();

      expect(drawnOpacityOf(tester, typeField), 1);
      expect(
        tester.getRect(onScreen(find.text('Enter'))).bottom,
        lessThan(tester.getRect(typeField).top),
      );
      expect(onScreen(find.text('Take the keys')), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    'Given reduced motion and Retry fix\'s agent\'s screen pushed over its chat, its keys taken, '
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
      await takeTheKeys(tester);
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
