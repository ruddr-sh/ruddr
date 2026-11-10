import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/title_bar.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

void main() {
  testWidgets('Given a window 599 px wide, '
      'when the app starts, '
      'then it shows Home, not the desktop\'s rail.', (tester) async {
    setWindowSize(tester, const Size(599, 800));

    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    expect(find.byType(Home), findsOneWidget);
    expect(find.byType(Rail), findsNothing);
  });

  testWidgets('Given the app in a window 600 px wide, '
      'when the window narrows to 599 px, '
      'then Home takes the rail\'s place.', (tester) async {
    setWindowSize(tester, const Size(600, 800));
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    tester.view.physicalSize = const Size(599, 800);
    await tester.pump();

    expect(find.byType(Home), findsOneWidget);
    expect(find.byType(Rail), findsNothing);
  });

  testWidgets(
    'Given Android\'s status bar 24 px tall and its navigation bar 16 px tall, '
    'when Home shows, '
    'then it lies between them.',
    (tester) async {
      setPhoneDrawingSize(tester);
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);

      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      expect(
        tester.getRect(find.byType(Home)),
        rectMoreOrLessEquals(
          Rect.fromLTRB(0, 24, phoneDrawing.width, phoneDrawing.height - 16),
        ),
      );
    },
  );

  testWidgets('Given the light theme and previously light system bar icons, '
      'when Home shows, '
      'then Android\'s bars draw their icons dark.', (tester) async {
    setPhoneDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
    await tester.pump();

    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    final style = SystemChrome.latestStyle!;
    expect(
      (style.statusBarIconBrightness, style.systemNavigationBarIconBrightness),
      (Brightness.dark, Brightness.dark),
    );
  });

  testWidgets('Given the dark theme and previously dark system bar icons, '
      'when Home shows, '
      'then Android\'s bars draw their icons light.', (tester) async {
    setPhoneDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );
    await tester.pump();

    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    final style = SystemChrome.latestStyle!;
    expect(
      (style.statusBarIconBrightness, style.systemNavigationBarIconBrightness),
      (Brightness.light, Brightness.light),
    );
  });

  testWidgets('Given a desktop window 500 px wide, '
      'when the app starts, '
      'then the window\'s title bar stays above Home.', (tester) async {
    setWindowSize(tester, const Size(500, 800));

    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
    );

    expect(
      tester.getRect(find.byType(TitleBar)).bottom,
      tester.getRect(find.byType(Home)).top,
    );
  });

  testWidgets(
    'Given a phone with three physical pixels per logical pixel and insets on every side, '
    'when Home shows, '
    'then it reserves each inset once in logical pixels.',
    (tester) async {
      setPhoneDrawingSize(tester);
      const ratio = 3.0;
      const padding = FakeViewPadding(left: 30, top: 72, right: 18, bottom: 48);
      tester.view.devicePixelRatio = ratio;
      tester.view.physicalSize = phoneDrawing * ratio;
      tester.view.padding = padding;
      tester.view.viewPadding = padding;

      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      expect(
        tester.getRect(find.byType(Home)),
        rectMoreOrLessEquals(
          Rect.fromLTRB(
            padding.left / ratio,
            padding.top / ratio,
            phoneDrawing.width - padding.right / ratio,
            phoneDrawing.height - padding.bottom / ratio,
          ),
        ),
      );
    },
  );

  testWidgets('Given Home between the phone\'s system bars, '
      'when the system changes the safe insets, '
      'then Home follows the new safe area.', (tester) async {
    setPhoneDrawingSize(tester);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    const padding = FakeViewPadding(left: 30, right: 12, bottom: 24);

    tester.view.padding = padding;
    tester.view.viewPadding = padding;
    await tester.pump();

    expect(
      tester.getRect(find.byType(Home)),
      rectMoreOrLessEquals(
        Rect.fromLTRB(
          padding.left,
          padding.top,
          phoneDrawing.width - padding.right,
          phoneDrawing.height - padding.bottom,
        ),
      ),
    );
  });

  testWidgets('Given Home in the light theme, '
      'when the system switches to the dark theme, '
      'then both system bars switch to light icons.', (tester) async {
    setPhoneDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();

    final style = SystemChrome.latestStyle!;
    expect(
      (style.statusBarIconBrightness, style.systemNavigationBarIconBrightness),
      (Brightness.light, Brightness.light),
    );
  });

  testWidgets('Given a phone without a desktop window frame, '
      'when Home shows, '
      'then it draws no desktop title bar.', (tester) async {
    setPhoneDrawingSize(tester);

    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    expect(find.byType(Home), findsOneWidget);
    expect(find.byType(TitleBar), findsNothing);
  });

  testWidgets('Given Home in a narrow desktop window, '
      'when the window widens to the desktop breakpoint, '
      'then the rail returns beneath the title bar.', (tester) async {
    setWindowSize(tester, const Size(599, 800));
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
    );
    final titleBar = tester.getRect(find.byType(TitleBar));

    tester.view.physicalSize = const Size(600, 800);
    await tester.pumpAndSettle();

    expect(find.byType(Home), findsNothing);
    expect(find.byType(Rail), findsOneWidget);
    final widenedTitleBar = tester.getRect(find.byType(TitleBar));
    expect(widenedTitleBar.topLeft, titleBar.topLeft);
    // The desktop's window draws it the zoom's times as tall, on a whole
    // pixel.
    expect(widenedTitleBar.height, closeTo(titleBar.height * Shell.zoom, .5));
    expect(tester.getRect(find.byType(Rail)).top, widenedTitleBar.bottom);
  });

  group('Given Home in a narrow desktop window with its own frame,', () {
    testWidgets('when you press Minimize, '
        'then the window is asked to minimize.', (tester) async {
      setWindowSize(tester, const Size(500, 800));
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: []),
        frame: frame,
      );

      await tester.tap(findGlyph(Glyphs.minimize));

      expect(frame.calls, [FrameCall.minimize]);
    });

    testWidgets('when you press Maximize, '
        'then the window is asked to toggle maximization.', (tester) async {
      setWindowSize(tester, const Size(500, 800));
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: []),
        frame: frame,
      );

      await tester.tap(findGlyph(Glyphs.maximize));

      expect(frame.calls, [FrameCall.toggleMaximized]);
    });

    testWidgets('when you press Close, '
        'then the window is asked to close.', (tester) async {
      setWindowSize(tester, const Size(500, 800));
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: []),
        frame: frame,
      );

      await tester.tap(findGlyph(Glyphs.close));

      expect(frame.calls, [FrameCall.close]);
    });

    testWidgets('when you drag its title bar, '
        'then the window is asked to follow the pointer.', (tester) async {
      setWindowSize(tester, const Size(500, 800));
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: []),
        frame: frame,
      );
      final title = find.descendant(
        of: find.byType(TitleBar),
        matching: find.text('Ruddr'),
      );

      await tester.drag(title, const Offset(100, 30));
      await settle(tester);

      expect(frame.calls, [FrameCall.startDragging]);
    });
  });
}
