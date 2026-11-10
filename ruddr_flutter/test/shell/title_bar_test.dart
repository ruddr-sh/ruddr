import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart';
import 'package:ruddr_flutter/src/shell/title_bar.dart';
import 'package:ruddr_flutter/src/shell/window_bar.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// Finds [text] in the title bar.
Finder inTitleBar(String text) =>
    find.descendant(of: find.byType(TitleBar), matching: find.text(text));

/// A desktop window narrow enough for the phone's layout, under which it
/// keeps its title bar.
const narrowWindow = Size(500, 800);

void main() {
  testWidgets("Given a desktop window narrow enough for the phone's layout, "
      'with no chat open, '
      'when the app starts, '
      'then the title bar names the app alone.', (tester) async {
    setWindowSize(tester, narrowWindow);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
    );

    final titles = tester.widgetList<Text>(
      find.descendant(of: find.byType(TitleBar), matching: find.byType(Text)),
    );

    expect(titles.map((title) => title.data), ['Ruddr']);
  });

  group("Given a desktop window narrow enough for the phone's layout,", () {
    testWidgets('when the app starts, '
        "then the window's buttons stand at its top right, "
        "at Windows' size in the window's pixels.", (tester) async {
      setWindowSize(tester, narrowWindow);

      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      expect(
        tester.getRect(find.byType(WindowButtons)),
        Offset(narrowWindow.width - WindowButtons.size.width, 0) &
            WindowButtons.size,
      );
    });

    testWidgets('when a chat opens, '
        'then the title bar names it and its project before the app.', (
      tester,
    ) async {
      setWindowSize(tester, narrowWindow);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      openChat(tester, ChatState.search.id);
      await tester.pumpAndSettle();

      final chat = tester.getTopLeft(inTitleBar('Search · Larch'));
      final app = tester.getTopLeft(inTitleBar('Ruddr'));
      expect(chat.dx, lessThan(app.dx));
    });

    testWidgets('when a chat opens, '
        'then its title starts fading in.', (tester) async {
      setWindowSize(tester, narrowWindow);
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
      setWindowSize(tester, narrowWindow);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      openChat(tester, ChatState.search.id);
      await tester.pump();
      // More moves as the phone's chat comes in over Home; the title is in
      // full by motion.md's limit.
      await tester.pump(motionLimit);

      expect(opacityOf(tester, inTitleBar('Search · Larch')), 1);
    });

    testWidgets('when the title bar is double-clicked, '
        'then the title bar asks the window to maximize or restore.', (
      tester,
    ) async {
      setWindowSize(tester, narrowWindow);
      final frame = FakeFrame();
      await pumpApp(tester, frame: frame);

      await tester.tap(inTitleBar('Ruddr'));
      await tester.pump(kDoubleTapMinTime);
      await tester.tap(inTitleBar('Ruddr'));
      await tester.pumpAndSettle();

      expect(frame.calls, [FrameCall.toggleMaximized]);
    });
  });

  testWidgets(
    "Given reduced motion and a desktop window narrow enough for the phone's layout, "
    'when a chat opens, '
    'then one frame shows its title in full and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      setWindowSize(tester, narrowWindow);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      openChat(tester, ChatState.search.id);
      await tester.pump();

      expect(tester.hasRunningAnimations, isFalse);
      expect(opacityOf(tester, inTitleBar('Search · Larch')), 1);
    },
  );

  testWidgets("Given a desktop window narrow enough for the phone's layout "
      'and an agent waiting on you, '
      'when the app starts, '
      "then the title bar's mark's dot is amber once the chats arrive.", (
    tester,
  ) async {
    setWindowSize(tester, narrowWindow);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
    );
    await settle(tester);

    expect(
      tester
          .widget<Glyph>(
            find.descendant(
              of: find.byType(TitleBar),
              matching: findGlyph(Glyphs.mark),
            ),
          )
          .accent,
      Palette.light.accent,
    );
  });

  testWidgets("Given a desktop window narrow enough for the phone's layout, "
      'running one build with another installed, '
      'when the app starts, '
      "then the title bar shows Reopen just before the window's buttons, "
      'level with them.', (tester) async {
    setWindowSize(tester, narrowWindow);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
      overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
    );
    await settle(tester);

    final reopen = tester.getRect(
      find.descendant(
        of: find.byType(TitleBar),
        matching: find.byType(ReopenButton),
      ),
    );
    final buttons = tester.getRect(find.byType(WindowButtons));
    expect((reopen.right, reopen.center.dy), (buttons.left, buttons.center.dy));
  });

  testWidgets('Given a window with no frame of its own, as on a phone, '
      'when the app starts, '
      'then it draws no title bar.', (tester) async {
    await pumpApp(tester);

    expect(find.byType(TitleBar), findsNothing);
  });
}
