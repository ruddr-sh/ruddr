import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout, kPanSlop;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/terminal.dart';
import 'package:xterm2/xterm.dart' show TerminalThemes;

/// Finds what [finder] finds on the agent's screen pushed over its chat.
Finder onScreen(Finder finder) =>
    find.descendant(of: find.byType(EmergencyScreen), matching: finder);

/// The agent's screen pushed over its chat.
Finder get emergency => find.byType(EmergencyScreen);

/// Where you write in the chat's box at the screen's foot.
Finder get boxField => onScreen(
  find.descendant(
    of: find.byType(MessageBox),
    matching: find.byType(EditableText),
  ),
);

/// Where the phone's keyboard types into the terminal, which no one sees.
Finder get keyboardField => onScreen(
  find.descendant(
    of: find.byType(KeyboardKeys),
    matching: find.byType(EditableText),
  ),
);

/// The note on the terminal while the keyboard types into it.
Finder get keysNote => onScreen(
  find.text(
    'Your keys go to the terminal as you type.\n'
    'Tap the box to give the input back.',
  ),
);

/// The narrow line on the terminal, while it's narrower than the readers
/// need.
Finder get narrowLine => onScreen(
  find.text('A narrow terminal might lead Ruddr to miss a question'),
);

/// Taps the screen's terminal, which brings the keyboard up for it.
Future<void> tapTerminal(WidgetTester tester) async {
  await tester.tapAt(terminalShows(tester, emergency).center);
  await tester.pump(kDoubleTapTimeout);
}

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

/// Pumps the app on the phone on [backend], its clock at the failed
/// state's drawing, with [overrides], and pushes Retry fix's chat and then
/// its agent's screen, from Open its terminal on its card.
Future<void> pushRetryFixScreen(
  WidgetTester tester,
  FakeBackend backend, {
  List<Override> overrides = const [],
}) async {
  setPhoneDrawingSize(tester);
  final start = clock.now();
  await pumpApp(
    tester,
    backend: backend,
    clock: Clock(() => FailedState.drawnAt.add(clock.now().difference(start))),
    overrides: overrides,
  );
  await tester.tap(
    find.ancestor(
      of: find.text('Retry fix · pebble_sync'),
      matching: find.byType(ChatRow),
    ),
  );
  await pumpThrough(tester);
  await tester.tap(find.text('Open its terminal'));
  await pumpThrough(tester);
}

/// The stack on what's staged's tab, which shows while something is.
Finder get stagedStack => onScreen(findGlyph(Glyphs.stack));

/// What's staged, waiting in its tab on the box's top edge.
Finder get stagedTab =>
    find.ancestor(of: stagedStack, matching: find.byType(CustomPaint)).first;

/// The keys row's ⏎, at its end, over the box's end.
Finder get enterKey => find
    .ancestor(of: onScreen(find.text('⏎')), matching: find.byType(Container))
    .first;

/// The chat's box at the screen's foot.
Finder get box => onScreen(find.byType(MessageBox));

void main() {
  readsSemantics();

  group(
    'Given Retry fix\'s chat pushed, with its agent stopped at Claude\'s dialog,',
    () {
      testWidgets(
        'when you tap Open its terminal on its card, '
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

          await tester.tap(find.text('Open its terminal'));
          await pumpThrough(tester);

          expect(terminalText(tester, emergency), FailedState.screen);
        },
      );

      testWidgets(
        'when you tap Open its terminal on its card, '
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

          await tester.tap(find.text('Open its terminal'));
          await pumpThrough(tester);

          expect(onScreen(find.text('Claude · terminal')), findsOneWidget);
          expect(
            onScreen(find.text('Retry fix · pebble_sync · blocked')),
            findsOneWidget,
          );
        },
      );

      testWidgets('when you tap Open its terminal on its card, '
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

        await tester.tap(find.text('Open its terminal'));
        await tester.pump();
        final moving = tester.hasRunningAnimations;
        await tester.pump(midMotion);

        expect(moving, isTrue);
        expect(screenLeft(tester), inExclusiveRange(0, phoneDrawing.width));
      });

      testWidgets('when you tap Open its terminal on its card, '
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

        await tester.tap(find.text('Open its terminal'));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(tester.hasRunningAnimations, isFalse);
        expect(screenLeft(tester), 0);
      });
    },
  );

  testWidgets(
    'Given reduced motion and Retry fix\'s chat pushed with its agent stopped at Claude\'s dialog, '
    'when you tap Open its terminal on its card, '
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

      await tester.tap(find.text('Open its terminal'));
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
      await tester.tap(find.text('Open its terminal'));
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
      await tester.tap(find.text('Open its terminal'));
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
      await tester.tap(find.text('Open its terminal'));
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
      await tester.tap(find.text('Open its terminal'));
      await pumpThrough(tester);

      await tester.tap(onScreen(findGlyph(Glyphs.back)));
      await pumpThrough(tester);

      expect(backend.watchingTerminal[ChatState.retryFix.id], 0);
    });

    testWidgets('when you tap ← and then Open its terminal again, '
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
      await tester.tap(find.text('Open its terminal'));
      await pumpThrough(tester);

      await tester.tap(onScreen(findGlyph(Glyphs.back)));
      await pumpThrough(tester);
      await tester.tap(find.text('Open its terminal'));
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
      await tester.tap(find.text('Open its terminal'));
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

    testWidgets('and its terminal held at 220 columns, wider than the phone, '
        'when you drag its terminal sideways, '
        'then its lines, which never wrap, pan along.', (tester) async {
      setPhoneDrawingSize(tester);
      final backend =
          FakeBackend(
              chats: FailedState.atRest(FailedState.blocked),
              threads: {ChatState.retryFix.id: FailedState.thread},
            )
            ..terminalSizes[ChatState.retryFix.id] = (220, 30)
            ..screens[ChatState.retryFix.id] = FailedState.screen;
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
      await tester.tap(find.text('Open its terminal'));
      await pumpThrough(tester);
      final before = terminalCell(tester, emergency, line: 0, column: 0).dx;

      await tester.dragFrom(
        terminalShows(tester, emergency).center,
        const Offset(-100, 0),
      );
      await tester.pump();

      expect(
        terminalCell(tester, emergency, line: 0, column: 0).dx,
        lessThan(before),
      );
    });

    testWidgets(
      'and its program on the alternate screen with mouse reporting on, '
      "when you drag up from its sixth row's second column, three rows' height past the drag's start, "
      "then the agent gets the wheel turned down three times, at the second column of the row under your finger as it goes.",
      (tester) async {
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = 'ready';
        await pushRetryFixScreen(tester, backend);
        backend.printOnTerminal(
          ChatState.retryFix.id,
          '\x1b[?1049h\x1b[?1000h\x1b[?1006h',
        );
        await tester.pump();
        await tester.pump();
        final sixth = terminalCell(tester, emergency, line: 5, column: 1);
        // A row's height on the phone's screen.
        final row =
            sixth.dy - terminalCell(tester, emergency, line: 4, column: 1).dy;

        // Its start, well past a drag's slop, moves nothing, and ends in
        // the sixth row's middle.
        final drag = await tester.startGesture(
          sixth + const Offset(0, kPanSlop * 3),
        );
        await drag.moveTo(sixth);
        for (var turn = 0; turn < 3; turn++) {
          await drag.moveBy(Offset(0, -row));
        }
        await drag.up();
        await tester.pump();

        expect(
          backend.typedIn(ChatState.retryFix.id),
          '\x1b[<65;2;5M\x1b[<65;2;4M\x1b[<65;2;3M',
        );
      },
    );

    testWidgets(
      'and its terminal held at 220 columns, wider than the phone, its program on the alternate screen with mouse reporting on, '
      'when you drag its terminal sideways, '
      'then its lines pan along, and nothing goes to the agent.',
      (tester) async {
        final backend =
            FakeBackend(
                chats: FailedState.atRest(FailedState.blocked),
                threads: {ChatState.retryFix.id: FailedState.thread},
              )
              ..terminalSizes[ChatState.retryFix.id] = (220, 30)
              ..screens[ChatState.retryFix.id] = 'ready';
        await pushRetryFixScreen(tester, backend);
        backend.printOnTerminal(
          ChatState.retryFix.id,
          '\x1b[?1049h\x1b[?1000h\x1b[?1006h',
        );
        await tester.pump();
        await tester.pump();
        final before = terminalCell(tester, emergency, line: 0, column: 0).dx;

        await tester.dragFrom(
          terminalShows(tester, emergency).center,
          const Offset(-100, 0),
        );
        await tester.pump();

        expect(
          (
            panned:
                terminalCell(tester, emergency, line: 0, column: 0).dx < before,
            typed: backend.typedIn(ChatState.retryFix.id),
          ),
          (panned: true, typed: ''),
        );
      },
    );

    testWidgets(
      'when you drag across its terminal and back to where you touched before lifting, '
      'then the keyboard stays down.',
      (tester) async {
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
        await pushRetryFixScreen(tester, backend);

        final drag = await tester.startGesture(
          terminalShows(tester, emergency).center,
        );
        await drag.moveBy(const Offset(120, 0));
        await tester.pump();
        await drag.moveBy(const Offset(-120, 0));
        await drag.up();
        await tester.pump();

        expect(tester.testTextInput.isVisible, isFalse);
      },
    );

    testWidgets('when you tap its terminal, '
        'then the keyboard comes up for it, and no key goes to the agent.', (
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
      await tester.tap(find.text('Open its terminal'));
      await pumpThrough(tester);

      await tapTerminal(tester);

      expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(
        tester.widget<EditableText>(keyboardField).focusNode.hasFocus,
        isTrue,
      );
    });

    testWidgets(
      'when it shows, '
      'then the keys a phone lacks stand in a row above the chat\'s box, with nothing to take the keys.',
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
        await tester.tap(find.text('Open its terminal'));
        await pumpThrough(tester);

        expect(onScreen(find.text('Take the keys')), findsNothing);
        expect(
          tester.getRect(onScreen(find.text('⏎'))).bottom,
          lessThan(tester.getRect(onScreen(find.byType(MessageBox))).top),
        );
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
      await tester.tap(find.text('Open its terminal'));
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
      'when it shows, '
      'then its eight keys stand in equal columns across the phone\'s width.',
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
        await tester.tap(find.text('Open its terminal'));
        await pumpThrough(tester);

        final keys = [
          for (final key in ['Esc', 'Tab', '↑', '↓', '←', '→', '^C', '⏎'])
            tester.getRect(
              find
                  .ancestor(
                    of: onScreen(find.text(key)),
                    matching: find.byType(Container),
                  )
                  .first,
            ),
        ];
        final screen = tester.getRect(emergency);

        for (final key in keys) {
          expect(key.width, moreOrLessEquals(keys.first.width, epsilon: 0.5));
        }
        for (final (index, key) in keys.indexed.skip(1)) {
          expect(key.left, greaterThan(keys[index - 1].right));
        }
        expect(
          keys.first.left - screen.left,
          moreOrLessEquals(screen.right - keys.last.right, epsilon: 0.5),
        );
      },
    );

    testWidgets(
      'when you tap its terminal, '
      'then the keys note says to tap the box to give the input back, at the terminal\'s top right.',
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
        await tester.tap(find.text('Open its terminal'));
        await pumpThrough(tester);

        await tapTerminal(tester);
        await settle(tester);

        final note = tester.getRect(keysNote);
        final terminal = terminalShows(tester, emergency);
        expect(drawnOpacityOf(tester, keysNote), 1);
        expect(terminal.contains(note.topLeft), isTrue);
        expect(terminal.contains(note.bottomRight), isTrue);
        expect(
          terminal.right - note.right,
          lessThan(note.left - terminal.left),
        );
        expect(note.bottom, lessThan(terminal.center.dy));
      },
    );

    testWidgets('when you tap its terminal and then the box, '
        'then the keyboard is the box\'s, and no longer the terminal\'s.', (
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
      await tester.tap(find.text('Open its terminal'));
      await pumpThrough(tester);

      await tapTerminal(tester);

      await tester.tap(boxField);
      await tester.pump();
      await settle(tester);

      expect(tester.widget<EditableText>(boxField).focusNode.hasFocus, isTrue);
      expect(
        tester.widget<EditableText>(keyboardField).focusNode.hasFocus,
        isFalse,
      );
      expect(keysNote, findsNothing);
    });

    testWidgets('when you tap its terminal and then the app bar\'s title, '
        'then the terminal no longer has the keyboard.', (tester) async {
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
      await tester.tap(find.text('Open its terminal'));
      await pumpThrough(tester);

      await tapTerminal(tester);

      await tester.tap(onScreen(find.text('Claude · terminal')));
      await tester.pump();

      expect(
        tester.widget<EditableText>(keyboardField).focusNode.hasFocus,
        isFalse,
      );
    });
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
      await tester.tap(find.text('Open its terminal'));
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
      "when you choose Agent's terminal in its ⋮, "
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

    await chooseInChatMenu(tester, "Agent's terminal");
    await pumpThrough(tester);

    expect(terminalText(tester, emergency), FailedState.screen);
  });

  group(
    'Given Retry fix\'s agent\'s screen pushed over its chat, its keys row under its terminal,',
    () {
      testWidgets('when you tap Esc, Tab, ⏎, ↑, ←, ↓ and → in turn, '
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
        await tester.tap(find.text('Open its terminal'));
        await pumpThrough(tester);

        for (final key in ['Esc', 'Tab', '⏎', '↑', '←', '↓', '→']) {
          await tester.tap(onScreen(find.text(key)));
          await tester.pump();
        }

        expect(
          backend.typedIn(ChatState.retryFix.id),
          keyBytes.esc +
              keyBytes.tab +
              keyBytes.enter +
              keyBytes.up +
              keyBytes.left +
              keyBytes.down +
              keyBytes.right,
        );
      });

      testWidgets('when you tap ^C, '
          'then it asks first in the box\'s place, pressing nothing.', (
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
        await tester.tap(find.text('Open its terminal'));
        await pumpThrough(tester);

        await tester.tap(onScreen(find.text('^C')));
        await pumpThrough(tester);

        expect(
          onScreen(find.text('Send Ctrl+C to the agent?')),
          findsOneWidget,
        );
        expect(boxField.hitTestable(), findsNothing);
        expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
      });

      testWidgets('when you tap ^C, '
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
        await tester.tap(find.text('Open its terminal'));
        await pumpThrough(tester);

        await tester.tap(onScreen(find.text('^C')));
        await tester.pump();
        final moving = tester.hasRunningAnimations;
        await tester.pump(midMotion);

        expect(moving, isTrue);
        expect(
          shownOf(tester, onScreen(find.text('Send Ctrl+C to the agent?'))),
          inExclusiveRange(0, 1),
        );
      });

      testWidgets('when you tap ^C, '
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
        await tester.tap(find.text('Open its terminal'));
        await pumpThrough(tester);

        await tester.tap(onScreen(find.text('^C')));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(tester.hasRunningAnimations, isFalse);
        expect(
          shownOf(tester, onScreen(find.text('Send Ctrl+C to the agent?'))),
          1,
        );
      });

      testWidgets('when you tap ^C and then Send, '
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
        await tester.tap(find.text('Open its terminal'));
        await pumpThrough(tester);
        await tester.tap(onScreen(find.text('^C')));
        await pumpThrough(tester);

        await tester.tap(onScreen(find.text('Send')));
        await pumpThrough(tester);

        expect(backend.typedIn(ChatState.retryFix.id), keyBytes.ctrlC);
      });

      testWidgets('when you tap ^C and then Cancel, '
          'then the agent gets nothing and the box is back.', (tester) async {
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
        await tester.tap(find.text('Open its terminal'));
        await pumpThrough(tester);
        await tester.tap(onScreen(find.text('^C')));
        await pumpThrough(tester);

        await tester.tap(onScreen(find.text('Cancel')));
        await pumpThrough(tester);

        expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
        expect(boxField.hitTestable(), findsOneWidget);
      });

      testWidgets('when you tap ^C and then Esc, '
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
        await tester.tap(find.text('Open its terminal'));
        await pumpThrough(tester);
        await tester.tap(onScreen(find.text('^C')));
        await pumpThrough(tester);

        await tester.tap(onScreen(find.text('Esc')), warnIfMissed: false);
        await pumpThrough(tester);

        expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
      });

      testWidgets('when you write y in the box and tap Send, '
          'then y goes to the chat, and no key to the agent.', (tester) async {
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
        await tester.tap(find.text('Open its terminal'));
        await pumpThrough(tester);

        await tester.enterText(boxField, 'y');
        await tester.tap(onScreen(find.byType(SendButton)));
        await tester.pump();

        expect(backend.sent, [(ChatState.retryFix.id, 'y')]);
        expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
      });

      testWidgets(
        'when you tap its terminal, type y on the keyboard and press its action key, '
        'then the agent gets y, then Enter.',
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
          await tester.tap(find.text('Open its terminal'));
          await pumpThrough(tester);

          await tapTerminal(tester);
          tester.testTextInput.enterText('  y');
          await tester.pump();
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pump();

          expect(backend.typedIn(ChatState.retryFix.id), 'y${keyBytes.enter}');
        },
      );

      testWidgets(
        'when you tap its terminal and press the keyboard\'s backspace, '
        'then the agent gets backspace.',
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
          await tester.tap(find.text('Open its terminal'));
          await pumpThrough(tester);

          await tapTerminal(tester);
          tester.testTextInput.enterText(' ');
          await tester.pump();

          expect(backend.typedIn(ChatState.retryFix.id), keyBytes.backspace);
        },
      );

      testWidgets('when you tap its terminal and type go? on the keyboard, '
          'then the agent gets go?, its question mark as typed.', (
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
        await tester.tap(find.text('Open its terminal'));
        await pumpThrough(tester);

        await tapTerminal(tester);
        tester.testTextInput.enterText('  go?');
        await tester.pump();

        expect(backend.typedIn(ChatState.retryFix.id), 'go?');
      });

      testWidgets('when the keyboard comes up, '
          'then the box stands on it.', (tester) async {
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
        await tester.tap(find.text('Open its terminal'));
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

  group(
    'Given Retry fix\'s agent\'s screen pushed over its chat, Run the tests. written in its box,',
    () {
      testWidgets('when you hold Send, '
          'then the box empties, and its words wait in the staged tab.', (
        tester,
      ) async {
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
        await pushRetryFixScreen(tester, backend);
        await tester.enterText(boxField, 'Run the tests.');
        await tester.pump();

        await tester.longPress(onScreen(find.byType(SendButton)));
        await settle(tester);

        expect(tester.widget<EditableText>(boxField).controller.text, '');
        expect(stagedStack, findsOneWidget);
      });

      testWidgets(
        'when you hold Send, '
        'then within motion.md\'s limit the staged tab stands on the box\'s top edge, the keys row lifted above it.',
        (tester) async {
          final backend = FakeBackend(
            chats: FailedState.atRest(FailedState.blocked),
            threads: {ChatState.retryFix.id: FailedState.thread},
          )..screens[ChatState.retryFix.id] = FailedState.screen;
          await pushRetryFixScreen(tester, backend);
          await tester.enterText(boxField, 'Run the tests.');
          await tester.pump();

          await tester.longPress(onScreen(find.byType(SendButton)));
          final moved = await settle(tester);

          final edge = tester.getRect(box);
          final tab = tester.getRect(stagedTab);
          expect(moved, lessThanOrEqualTo(motionLimit));
          expect(edge.top, inExclusiveRange(tab.top, tab.bottom));
          expect(tester.getRect(enterKey).bottom, lessThanOrEqualTo(tab.top));
        },
      );

      testWidgets(
        'when you hold Send, '
        'then the keys row glides up as the tab rises, part way at the middle of its motion.',
        (tester) async {
          final backend = FakeBackend(
            chats: FailedState.atRest(FailedState.blocked),
            threads: {ChatState.retryFix.id: FailedState.thread},
          )..screens[ChatState.retryFix.id] = FailedState.screen;
          await pushRetryFixScreen(tester, backend);
          await tester.enterText(boxField, 'Run the tests.');
          await tester.pump();
          final before = tester.getRect(enterKey).top;

          await tester.longPress(onScreen(find.byType(SendButton)));
          await tester.pump(Motion.full.medium ~/ 2);
          final midway = tester.getRect(enterKey).top;
          await settle(tester);
          final after = tester.getRect(enterKey).top;

          expect(midway, inExclusiveRange(after, before));
        },
      );

      testWidgets('when you hold Send and tap the staged tab, '
          'then the box holds Run the tests. again.', (tester) async {
        final backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
        await pushRetryFixScreen(tester, backend);
        await tester.enterText(boxField, 'Run the tests.');
        await tester.pump();

        await tester.longPress(onScreen(find.byType(SendButton)));
        await settle(tester);
        await tester.tap(stagedTab);
        await settle(tester);

        expect(
          tester.widget<EditableText>(boxField).controller.text,
          'Run the tests.',
        );
      });
    },
  );

  testWidgets(
    'Given reduced motion and Retry fix\'s agent\'s screen pushed over its chat, '
    'when you tap its terminal, '
    'then one frame shows the keys note, and nothing moves.',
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
      await tester.tap(find.text('Open its terminal'));
      await pumpThrough(tester);

      await tester.tapAt(terminalShows(tester, emergency).center);
      await tester.pump();
      final shown = drawnOpacityOf(tester, keysNote);
      final moving = tester.hasRunningAnimations;
      // Past the terminal's wait for a second tap.
      await tester.pump(kDoubleTapTimeout);

      expect(shown, 1);
      expect(moving, isFalse);
    },
  );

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
      await tester.tap(find.text('Open its terminal'));
      await pumpThrough(tester);

      await tester.tap(onScreen(find.text('^C')));
      await tester.pump();

      expect(
        shownOf(tester, onScreen(find.text('Send Ctrl+C to the agent?'))),
        1,
      );
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets("Given Retry fix's agent on the phone, "
      'when its screen is pushed over its chat, '
      "then its terminal spans the phone's width, edge to edge.", (
    tester,
  ) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;

    await pushRetryFixScreen(tester, backend);

    final room = terminalShows(tester, emergency);
    final screen = tester.getRect(emergency);
    expect(
      (left: room.left, right: room.right),
      (left: screen.left, right: screen.right),
    );
  });

  testWidgets(
    "Given Retry fix's agent on the phone, "
    'when its screen is pushed over its chat, '
    "then its terminal takes the phone's width, its last column in sight with nothing to pan.",
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;

      await pushRetryFixScreen(tester, backend);

      final last = terminalSize(tester, emergency).cols - 1;
      expect(
        terminalShows(
          tester,
          emergency,
        ).contains(terminalCell(tester, emergency, line: 0, column: last)),
        isTrue,
      );
    },
  );

  testWidgets(
    "Given Retry fix's screen pushed on the phone, its terminal sized by the phone's view, narrower than the readers need, "
    'when you tap its terminal, '
    'then the narrow line stands above the keys note, the two aligned at its right.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pushRetryFixScreen(tester, backend);

      await tapTerminal(tester);
      await pumpThrough(tester);

      final line = tester.getRect(narrowLine);
      final note = tester.getRect(keysNote);
      expect(
        (
          above: line.bottom <= note.top,
          alignedRight: (line.right - note.right).abs() < 0.5,
        ),
        (above: true, alignedRight: true),
      );
    },
  );
}
