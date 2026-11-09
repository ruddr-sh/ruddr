import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/shell/title_bar.dart';
import 'package:command_flutter/src/theme/palette.dart';
import 'package:command_flutter/src/widgets/glyph.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// Finds [text] in the title bar.
Finder inTitleBar(String text) =>
    find.descendant(of: find.byType(TitleBar), matching: find.text(text));

/// The colour the title bar's mark gives its dot.
Color? dotOf(WidgetTester tester) => tester
    .widget<Glyph>(
      find.descendant(
        of: find.byType(TitleBar),
        matching: findGlyph(Glyphs.mark),
      ),
    )
    .accent;

/// Every chat at rest with nothing waiting on you: Retry fix's push answered.
final nothingWaits = [
  for (final chat in ChatState.atRest) chat.copyWith(approvals: const []),
];

void main() {
  testWidgets('Given a desktop window with no chat open, '
      'when the app starts, '
      'then the title bar names the app alone.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
    );

    final titles = tester.widgetList<Text>(
      find.descendant(of: find.byType(TitleBar), matching: find.byType(Text)),
    );

    expect(titles.map((title) => title.data), ['Command']);
  });

  group('Given a desktop window,', () {
    testWidgets('when a chat opens, '
        'then the title bar names it and its project before the app.', (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      openChat(tester, ChatState.search.id);
      await tester.pumpAndSettle();

      final chat = tester.getTopLeft(inTitleBar('Search · Larch'));
      final app = tester.getTopLeft(inTitleBar('Command'));
      expect(chat.dx, lessThan(app.dx));
    });

    testWidgets('when a chat opens, '
        'then its title starts fading in.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      openChat(tester, ChatState.search.id);
      await tester.pump();
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(
        opacityOf(tester, inTitleBar('Search · Larch')),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets('when a chat opens, '
        'then its title is in full within motion.md\'s limit.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      openChat(tester, ChatState.search.id);
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(opacityOf(tester, inTitleBar('Search · Larch')), 1);
    });

    testWidgets('when the minimize button is pressed, '
        'then the title bar asks the window to minimize.', (tester) async {
      final frame = FakeFrame();
      await pumpApp(tester, frame: frame);

      await tester.tap(findGlyph(Glyphs.minimize));

      expect(frame.calls, [FrameCall.minimize]);
    });

    testWidgets('when the maximize button is pressed, '
        'then the title bar asks the window to maximize or restore.', (
      tester,
    ) async {
      final frame = FakeFrame();
      await pumpApp(tester, frame: frame);

      await tester.tap(findGlyph(Glyphs.maximize));

      expect(frame.calls, [FrameCall.toggleMaximized]);
    });

    testWidgets('when the close button is pressed, '
        'then the title bar asks the window to close.', (tester) async {
      final frame = FakeFrame();
      await pumpApp(tester, frame: frame);

      await tester.tap(findGlyph(Glyphs.close));

      expect(frame.calls, [FrameCall.close]);
    });

    testWidgets('when the title bar is dragged, '
        'then the title bar asks the window to follow the pointer.', (
      tester,
    ) async {
      final frame = FakeFrame();
      await pumpApp(tester, frame: frame);

      await tester.drag(inTitleBar('Command'), const Offset(120, 40));
      await tester.pumpAndSettle();

      expect(frame.calls, [FrameCall.startDragging]);
    });

    testWidgets('when the title bar is double-clicked, '
        'then the title bar asks the window to maximize or restore.', (
      tester,
    ) async {
      final frame = FakeFrame();
      await pumpApp(tester, frame: frame);

      await tester.tap(inTitleBar('Command'));
      await tester.pump(kDoubleTapMinTime);
      await tester.tap(inTitleBar('Command'));
      await tester.pumpAndSettle();

      expect(frame.calls, [FrameCall.toggleMaximized]);
    });
  });

  testWidgets('Given reduced motion and a desktop window, '
      'when a chat opens, '
      'then one frame shows its title in full and nothing moves.', (
    tester,
  ) async {
    setReducedMotion(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
    );

    openChat(tester, ChatState.search.id);
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(opacityOf(tester, inTitleBar('Search · Larch')), 1);
  });

  group('Given a desktop window and nothing waiting on you,', () {
    testWidgets('when the app starts, '
        'then the mark\'s dot takes the colour of its r.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: nothingWaits),
        frame: FakeFrame(),
      );

      expect(dotOf(tester), Palette.light.page);
    });

    testWidgets('when an agent starts waiting on you, '
        'then the mark\'s dot starts turning amber.', (tester) async {
      final backend = FakeBackend(chats: nothingWaits);
      await pumpApp(tester, backend: backend, frame: FakeFrame());

      backend.chats = ChatState.atRest;
      await deliver(tester);
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(
        dotOf(tester),
        isNot(anyOf(Palette.light.page, Palette.light.accent)),
      );
    });

    testWidgets('when an agent starts waiting on you, '
        'then the mark\'s dot is amber within motion.md\'s limit.', (
      tester,
    ) async {
      final backend = FakeBackend(chats: nothingWaits);
      await pumpApp(tester, backend: backend, frame: FakeFrame());

      backend.chats = ChatState.atRest;
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(dotOf(tester), Palette.light.accent);
    });
  });

  group('Given a desktop window and an agent waiting on you,', () {
    testWidgets('when the app starts, '
        'then the mark\'s dot is amber once the chats arrive.', (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await settle(tester);

      expect(dotOf(tester), Palette.light.accent);
    });

    testWidgets('when the last thing waiting on you is answered, '
        'then the mark\'s dot takes the colour of its r again.', (
      tester,
    ) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, frame: FakeFrame());

      backend.chats = nothingWaits;
      await deliver(tester);
      await settle(tester);

      expect(dotOf(tester), Palette.light.page);
    });
  });

  testWidgets('Given reduced motion, a desktop window and nothing '
      'waiting on you, '
      'when an agent starts waiting on you, '
      'then one frame turns the mark\'s dot amber and nothing moves.', (
    tester,
  ) async {
    setReducedMotion(tester);
    final backend = FakeBackend(chats: nothingWaits);
    await pumpApp(tester, backend: backend, frame: FakeFrame());

    backend.chats = ChatState.atRest;
    await deliver(tester);

    expect(tester.hasRunningAnimations, isFalse);
    expect(dotOf(tester), Palette.light.accent);
  });

  testWidgets('Given a window with no frame of its own, as on a phone, '
      'when the app starts, '
      'then it draws no title bar.', (tester) async {
    await pumpApp(tester);

    expect(find.byType(TitleBar), findsNothing);
  });
}
