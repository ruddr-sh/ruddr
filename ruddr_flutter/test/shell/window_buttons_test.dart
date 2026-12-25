import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/window_bar.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/keys.dart' show findTip;
import '../support/semantics.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;

/// The window's button that draws [glyph].
Finder buttonOf(GlyphData glyph) =>
    find.descendant(of: find.byType(WindowButtons), matching: findGlyph(glyph));

/// The ground the window's button that draws [glyph] is on.
Color groundOf(WidgetTester tester, GlyphData glyph) => tester
    .widget<ColoredBox>(
      find.descendant(
        of: find.ancestor(of: buttonOf(glyph), matching: find.byType(Tip)),
        matching: find.byType(ColoredBox),
      ),
    )
    .color;

/// Whether the window's button that draws [glyph] has [tip] as its tip.
Finder tipOf(GlyphData glyph, String tip) =>
    find.ancestor(of: buttonOf(glyph), matching: findTip(tip));

/// What a screen reader hears of the window's three buttons.
List<String> buttonsHeard(WidgetTester tester) => [
  for (final glyph
      in find
          .descendant(
            of: find.byType(WindowButtons),
            matching: find.byType(Glyph),
          )
          .evaluate())
    tester.getSemantics(find.byWidget(glyph.widget)).label,
];

/// Brings a mouse onto what [finder] finds, and rests it there.
Future<TestGesture> restMouseOn(WidgetTester tester, Finder finder) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(finder));
  return mouse;
}

void main() {
  readsSemantics();

  group('Given a desktop window that is not maximized,', () {
    testWidgets(
      'when the app starts, '
      'then a screen reader hears its buttons as Minimize, Maximize and Close.',
      (tester) async {
        setDesktopDrawingSize(tester);

        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          frame: FakeFrame(),
        );

        expect(buttonsHeard(tester), ['Minimize', 'Maximize', 'Close']);
      },
    );

    testWidgets('when the app starts, '
        "then minimize's tip says Minimize.", (tester) async {
      setDesktopDrawingSize(tester);

      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      expect(tipOf(Glyphs.minimize, 'Minimize'), findsOneWidget);
    });

    testWidgets('when the app starts, '
        "then maximize's tip says Maximize.", (tester) async {
      setDesktopDrawingSize(tester);

      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      expect(tipOf(Glyphs.maximize, 'Maximize'), findsOneWidget);
    });

    testWidgets('when the app starts, '
        "then close's tip says Close.", (tester) async {
      setDesktopDrawingSize(tester);

      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      expect(tipOf(Glyphs.close, 'Close'), findsOneWidget);
    });

    testWidgets('when the window maximizes, '
        "then maximize's tip says Restore down.", (tester) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: frame,
      );

      frame.maximized.value = true;
      await tester.pump();

      expect(tipOf(Glyphs.restore, 'Restore down'), findsOneWidget);
    });

    testWidgets('when the window maximizes, '
        'then maximize starts cross-fading its square into Restore down.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: frame,
      );

      frame.maximized.value = true;
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        opacityOf(tester, buttonOf(Glyphs.maximize)),
        inExclusiveRange(0, 1),
      );
      expect(
        opacityOf(tester, buttonOf(Glyphs.restore)),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets('when the window maximizes, '
        "then maximize draws Restore down alone within motion.md's limit.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: frame,
      );

      frame.maximized.value = true;
      await tester.pump();
      await tester.pump(motionLimit);

      expect(buttonOf(Glyphs.restore), findsOneWidget);
      expect(buttonOf(Glyphs.maximize), findsNothing);
    });
  });

  group('Given a maximized desktop window,', () {
    testWidgets('when the app starts, '
        'then maximize draws Restore down.', (tester) async {
      setDesktopDrawingSize(tester);

      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(maximized: true),
      );

      expect(buttonOf(Glyphs.restore), findsOneWidget);
      expect(buttonOf(Glyphs.maximize), findsNothing);
    });

    testWidgets('when the window restores, '
        "then maximize draws its square alone within motion.md's limit.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame(maximized: true);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: frame,
      );

      frame.maximized.value = false;
      await tester.pump();
      await tester.pump(motionLimit);

      expect(buttonOf(Glyphs.maximize), findsOneWidget);
      expect(buttonOf(Glyphs.restore), findsNothing);
    });

    testWidgets('when the app starts, '
        "then maximize's tip says Restore down.", (tester) async {
      setDesktopDrawingSize(tester);

      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(maximized: true),
      );

      expect(tipOf(Glyphs.restore, 'Restore down'), findsOneWidget);
    });

    testWidgets('when the window restores, '
        "then maximize's tip says Maximize.", (tester) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame(maximized: true);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: frame,
      );

      frame.maximized.value = false;
      await tester.pump();

      expect(tipOf(Glyphs.maximize, 'Maximize'), findsOneWidget);
    });
  });

  group('Given a desktop window,', () {
    testWidgets('when the app starts, '
        'then minimize has no ground.', (tester) async {
      setDesktopDrawingSize(tester);

      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      expect(groundOf(tester, Glyphs.minimize).a, 0);
    });

    testWidgets('when the mouse rests on minimize, '
        'then its ground starts fading in.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      await restMouseOn(tester, buttonOf(Glyphs.minimize));
      await tester.pump();
      await tester.pump(midMotion);

      expect(groundOf(tester, Glyphs.minimize).a, inExclusiveRange(0, 1));
    });

    testWidgets('when the mouse rests on minimize, '
        "then its ground is in full within motion.md's limit.", (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      await restMouseOn(tester, buttonOf(Glyphs.minimize));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(groundOf(tester, Glyphs.minimize).a, 1);
    });

    testWidgets('when the mouse rests on close, '
        "then its ground is in full within motion.md's limit.", (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      await restMouseOn(tester, buttonOf(Glyphs.close));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(groundOf(tester, Glyphs.close).a, 1);
    });
  });

  group('Given a desktop window with the mouse resting on minimize,', () {
    testWidgets('when the mouse leaves it, '
        'then its ground starts fading out.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      final mouse = await restMouseOn(tester, buttonOf(Glyphs.minimize));
      await settle(tester);

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      await tester.pump(midMotion);

      expect(groundOf(tester, Glyphs.minimize).a, inExclusiveRange(0, 1));
    });

    testWidgets('when the mouse leaves it, '
        "then its ground is gone within motion.md's limit.", (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      final mouse = await restMouseOn(tester, buttonOf(Glyphs.minimize));
      await settle(tester);

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(groundOf(tester, Glyphs.minimize).a, 0);
    });

    testWidgets('when it is pressed and held, '
        'then its ground is darker than under the mouse alone.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      final mouse = await restMouseOn(tester, buttonOf(Glyphs.minimize));
      await settle(tester);
      final hovered = groundOf(tester, Glyphs.minimize);

      await mouse.down(tester.getCenter(buttonOf(Glyphs.minimize)));
      await settle(tester);

      expect(
        groundOf(tester, Glyphs.minimize).computeLuminance(),
        lessThan(hovered.computeLuminance()),
      );
    });
  });
}
