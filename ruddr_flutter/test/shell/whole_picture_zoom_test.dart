import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart';

import '../fidelity/decisions_test.dart' show decodeCaptures;
import '../phone/images_test.dart' show pushSearch;
import '../phone/state_today_test.dart' show pinchOpen;
import '../support/app.dart' show composerField;
import '../support/captures.dart';
import '../support/edge_swipe.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'chip_words_test.dart' show attachInSearch, clickChip, wholeAndKeys;
import 'message_images_test.dart'
    show opened, openSearchWithShot, openWhole, shotOf;

Future<void> _openOnPhone(WidgetTester tester, Uint8List screen) async {
  await pushSearch(
    tester,
    FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThreadWithShot},
      images: {(ChatState.search.id, ChatState.searchShotId): screen},
    ),
    at: DateTime(2026, 11, 6, 14, 32),
  );
  await openWhole(tester, screen);
}

Future<void> _tapTwice(
  WidgetTester tester,
  Offset at, {
  PointerDeviceKind kind = PointerDeviceKind.touch,
  Duration gap = kDoubleTapMinTime,
  Duration held = Duration.zero,
}) async {
  await tester.tapAt(at, kind: kind);
  await tester.pump(gap);
  final second = await tester.startGesture(at, kind: kind);
  if (held > Duration.zero) await tester.pump(held);
  await second.up();
  await tester.pump();
  await tester.pump(motionLimit);
}

Future<TestGesture> _holdPan(
  WidgetTester tester,
  Offset at,
  Offset by, {
  PointerDeviceKind kind = PointerDeviceKind.touch,
}) async {
  final finger = await tester.startGesture(at, kind: kind);
  await finger.moveBy(by / 4);
  await finger.moveBy(by * .75);
  await tester.pump();
  return finger;
}

Rect _picture(WidgetTester tester) => tester.getRect(opened);

Rect _window(WidgetTester tester) =>
    Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio);

void main() {
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);

  testWidgets('Given a screenshot opened at fit on a phone, '
      'when two fingers spread apart and then pinch together, '
      'then the screenshot gets larger and returns to its fitted place.', (
    tester,
  ) async {
    await _openOnPhone(tester, searchScreen(width: 1600, height: 1200));
    final fit = _picture(tester);

    await pinchOpen(tester, fit.center, from: 54, to: 190);
    final closer = _picture(tester);
    await pinchOpen(tester, fit.center, from: 190, to: 30);
    final further = _picture(tester);

    expect(closer.width, greaterThan(fit.width));
    expect(further, fit);
  });

  testWidgets(
    'Given a wide screenshot with more than four fitted widths of pixels on a phone, '
    'when two nearby fingers spread as far as the screen allows, '
    'then the screenshot reaches its native pixel width.',
    (tester) async {
      const width = 1800;
      await _openOnPhone(tester, searchScreen(width: width, height: 750));
      final fit = _picture(tester);

      await pinchOpen(tester, fit.center, from: 20, to: fit.width - 10);

      expect(_picture(tester).width, moreOrLessEquals(width.toDouble()));
    },
  );

  testWidgets('Given a picture with fewer pixels than the width of a phone, '
      'when two nearby fingers spread as far as the screen allows, '
      'then it can zoom to four times its fitted width.', (tester) async {
    await _openOnPhone(tester, searchScreen(width: 120, height: 90));
    final fit = _picture(tester);

    await pinchOpen(tester, fit.center, from: 20, to: fit.width - 10);

    expect(_picture(tester).width / fit.width, moreOrLessEquals(4));
  });

  testWidgets(
    'Given a screenshot opened at fit on a phone, '
    'when its upper right corner is double tapped twice, '
    'then that corner stays under the tap as the screenshot gets closer and the second pair returns to fit.',
    (tester) async {
      await _openOnPhone(tester, searchScreen(width: 1600, height: 2300));
      final fit = _picture(tester);
      final at = fit.topRight + Offset(-fit.width / 5, fit.height / 5);

      await _tapTwice(tester, at);
      final closer = _picture(tester);
      await decodeCaptures(tester);
      await captureWindow(tester, 'whole-picture-zoom-phone');
      await _tapTwice(tester, at);
      final back = _picture(tester);

      expect(closer.width / fit.width, moreOrLessEquals(2.5));
      expect(
        closer.topRight - at,
        offsetMoreOrLessEquals((fit.topRight - at) * 2.5),
      );
      expect(back, fit);
    },
  );

  testWidgets('Given a picture at fit on a phone, '
      'when the second tap lands inside the double-tap window and lifts after it, '
      'then the picture stays open and gets closer.', (tester) async {
    await _openOnPhone(tester, searchScreen(width: 1600, height: 1200));
    final fit = _picture(tester);

    await _tapTwice(
      tester,
      fit.center,
      gap: const Duration(milliseconds: 230),
      held: const Duration(milliseconds: 90),
    );

    expect(find.byType(WholeImage), findsOneWidget);
    expect(_picture(tester).width, greaterThan(fit.width));
  });

  testWidgets('Given a zoomed picture on a phone, '
      'when the second tap lands inside the double-tap window and lifts after it, '
      'then the picture stays open and returns to fit.', (tester) async {
    await _openOnPhone(tester, searchScreen(width: 1600, height: 1200));
    final fit = _picture(tester);
    await _tapTwice(tester, fit.center);
    final closer = _picture(tester);

    await _tapTwice(
      tester,
      fit.center,
      gap: const Duration(milliseconds: 230),
      held: const Duration(milliseconds: 90),
    );

    expect(closer.width, greaterThan(fit.width));
    expect(find.byType(WholeImage), findsOneWidget);
    expect(_picture(tester), fit);
  });

  testWidgets(
    'Given a zoomed picture on a phone, '
    'when a second touch lands in the double-tap window but slides away before lifting, '
    'then the picture stays open at the same zoom and position.',
    (tester) async {
      await _openOnPhone(tester, searchScreen(width: 1600, height: 1200));
      final fit = _picture(tester);
      await _tapTwice(tester, fit.center);
      final closer = _picture(tester);

      await tester.tapAt(fit.center);
      await tester.pump(const Duration(milliseconds: 230));
      final second = await _holdPan(tester, fit.center, const Offset(-120, 90));
      await tester.pump(const Duration(milliseconds: 90));
      await second.up();
      await tester.pump();
      await tester.pump(motionLimit);

      expect(closer.width, greaterThan(fit.width));
      expect(find.byType(WholeImage), findsOneWidget);
      expect(_picture(tester), closer);
    },
  );

  testWidgets(
    'Given a zoomed wide picture that still fits vertically on a phone, '
    'when a finger drags the picture diagonally and releases it, '
    'then the picture moves across and stays centred vertically throughout.',
    (tester) async {
      await _openOnPhone(tester, searchScreen(width: 1600, height: 500));
      final window = _window(tester);
      await _tapTwice(tester, window.center);
      final before = _picture(tester);

      final finger = await _holdPan(
        tester,
        window.center,
        const Offset(-110, -190),
      );
      final whileDragging = _picture(tester);
      await finger.up();
      await tester.pump();
      await tester.pump(motionLimit);
      final after = _picture(tester);

      expect(before.height, lessThan(window.height));
      expect(after.left, lessThan(before.left));
      expect(whileDragging.center.dy, moreOrLessEquals(window.center.dy));
      expect(after.center.dy, moreOrLessEquals(window.center.dy));
    },
  );

  testWidgets('Given a screenshot opened at fit on a phone, '
      'when it is single tapped, '
      'then it starts folding before the second tap could arrive.', (
    tester,
  ) async {
    await _openOnPhone(tester, searchScreen(width: 1200, height: 800));
    final fit = _picture(tester);

    await tester.tapAt(fit.center);
    await tester.pump();
    await tester.pump(midMotion);
    final folding = _picture(tester);
    await tester.pump(kDoubleTapTimeout);
    await tester.pump();

    expect(folding.width, lessThan(fit.width));
    expect(find.byType(WholeImage), findsNothing);
  });

  testWidgets(
    'Given a screenshot already zoomed on a phone, '
    'when it is single tapped, '
    'then it waits for a second tap before folding back toward its message.',
    (tester) async {
      final screen = searchScreen(width: 1600, height: 1200);
      await _openOnPhone(tester, screen);
      await _tapTwice(tester, _picture(tester).center);
      final zoomed = _picture(tester);
      final thumbnail = tester.getRect(shotOf(screen));

      await tester.tapAt(_window(tester).center);
      await tester.pump(midMotion);
      final waiting = _picture(tester);
      await tester.pump(kDoubleTapTimeout - midMotion);
      await tester.pump(midMotion);
      final folding = _picture(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(waiting, zoomed);
      expect(folding.width, inExclusiveRange(thumbnail.width, zoomed.width));
      expect(
        (folding.center - thumbnail.center).distance,
        lessThan((zoomed.center - thumbnail.center).distance),
      );
      expect(find.byType(WholeImage), findsNothing);
      expect(tester.getRect(shotOf(screen)), thumbnail);
    },
  );

  testWidgets(
    'Given a zoomed square screenshot larger than the phone on both axes, '
    'when a finger pulls it past its edges and lets go, '
    'then it glides back to each edge within the motion limit.',
    (tester) async {
      await _openOnPhone(tester, searchScreen(width: 1200, height: 1200));
      final window = _window(tester);
      await _tapTwice(tester, window.center);

      final downRight = await _holdPan(
        tester,
        window.center,
        window.size.bottomRight(Offset.zero) * 2,
      );
      final before = _picture(tester);
      await downRight.up();
      await tester.pump();
      final running = tester.hasRunningAnimations;
      await tester.pump(midMotion);
      final during = _picture(tester);
      await tester.pump(motionLimit - midMotion);
      final after = _picture(tester);
      await tester.pump(motionLimit);
      final settled = _picture(tester);

      final upLeft = await _holdPan(
        tester,
        window.center,
        -window.size.bottomRight(Offset.zero) * 2,
      );
      await upLeft.up();
      await tester.pump();
      await tester.pump(motionLimit);
      final opposite = _picture(tester);

      expect(running, isTrue);
      expect(during.left, inExclusiveRange(window.left, before.left));
      expect(during.top, inExclusiveRange(window.top, before.top));
      expect(after.topLeft, offsetMoreOrLessEquals(window.topLeft));
      expect(opposite.bottomRight, offsetMoreOrLessEquals(window.bottomRight));
      expect(settled, after);
    },
  );

  testWidgets('Given reduced motion and a zoomed screenshot on a phone, '
      'when a finger pulls it past its left edge and lifts, '
      'then that edge returns in one frame.', (tester) async {
    setReducedMotion(tester);
    await _openOnPhone(tester, searchScreen(width: 1200, height: 1200));
    final window = _window(tester);
    await _tapTwice(tester, window.center);

    final finger = await _holdPan(
      tester,
      window.center,
      Offset(window.width * 2, 0),
    );
    await tester.pump(kDoubleTapMinTime);
    final over = _picture(tester);
    await finger.up();
    await tester.pump();
    final recovered = _picture(tester);

    expect(over.left, greaterThan(window.left));
    expect(recovered.left, moreOrLessEquals(window.left));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given a screenshot zoomed at an off-centre point on a phone, '
      'when the phone is turned sideways, '
      'then the picture stays zoomed around the same part of the screenshot.', (
    tester,
  ) async {
    await _openOnPhone(tester, searchScreen(width: 1700, height: 1200));
    final portrait = _window(tester);
    await _tapTwice(tester, portrait.center + const Offset(42, 25));
    final before = _picture(tester);
    final centreInPicture = (portrait.center - before.topLeft).scale(
      1 / before.width,
      1 / before.height,
    );

    tester.view.physicalSize = portrait.size.flipped;
    await tester.pump();
    final landscape = _window(tester);
    final after = _picture(tester);

    expect(after.width / landscape.width, greaterThan(1));
    expect(
      (landscape.center - after.topLeft).scale(
        1 / after.width,
        1 / after.height,
      ),
      offsetMoreOrLessEquals(centreInPicture),
    );
  });

  testWidgets('Given a picture at fit on the desktop, '
      'when the second click lands inside the double-click window and lifts after it, '
      'then the picture stays open and gets closer.', (tester) async {
    final screen = searchScreen(width: 1000, height: 700);
    await openSearchWithShot(tester, screen);
    await openWhole(tester, screen);
    final fit = _picture(tester);

    await _tapTwice(
      tester,
      fit.center,
      kind: PointerDeviceKind.mouse,
      gap: const Duration(milliseconds: 230),
      held: const Duration(milliseconds: 90),
    );

    expect(find.byType(WholeImage), findsOneWidget);
    expect(_picture(tester).width, greaterThan(fit.width));
  }, variant: windows);

  testWidgets(
    'Given a picture is open from a chip in the focused desktop composer, '
    'when you double-click the picture, '
    'then it gets closer while the composer keeps the keys.',
    (tester) async {
      await attachInSearch(
        tester,
        words: 'Compare this ',
        after: 'Compare this ',
      );
      await tester.tap(composerField, kind: PointerDeviceKind.mouse);
      await keyboardPutsCaretAfter(tester, composerField, 'Compare');
      await clickChip(tester);
      final fit = _picture(tester);
      final before = wholeAndKeys(tester, composerField);

      await _tapTwice(tester, fit.center, kind: PointerDeviceKind.mouse);

      expect(_picture(tester).width, greaterThan(fit.width));
      expect(before, (1, true));
      expect(wholeAndKeys(tester, composerField), (1, true));
    },
    variant: windows,
  );

  testWidgets('Given a screenshot smaller than a desktop window opened at fit, '
      'when it is double clicked, '
      'then it enlarges beyond its own size.', (tester) async {
    final screen = searchScreen(width: 300, height: 160);
    await openSearchWithShot(tester, screen);
    await openWhole(tester, screen);
    final fit = _picture(tester);

    await _tapTwice(tester, fit.center, kind: PointerDeviceKind.mouse);

    expect(_picture(tester).width / fit.width, moreOrLessEquals(2.5));
  }, variant: windows);

  testWidgets('Given a screenshot opened at fit on desktop, '
      'when the wheel scrolls over a point with Ctrl held, '
      'then it enlarges with that point still under the pointer.', (
    tester,
  ) async {
    final screen = searchScreen(width: 1000, height: 700);
    await openSearchWithShot(tester, screen);
    await openWhole(tester, screen);
    final fit = _picture(tester);
    final at = fit.center + const Offset(70, 30);
    final scroll = PointerScrollEvent(
      position: at,
      scrollDelta: const Offset(0, -120),
    );

    await tester.sendEventToBinding(scroll);
    await tester.pump();
    final noModifier = _picture(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendEventToBinding(scroll);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    final zoomed = _picture(tester);

    expect(noModifier, fit);
    expect(zoomed.width, greaterThan(fit.width));
    expect(
      zoomed.topLeft - at,
      offsetMoreOrLessEquals((fit.topLeft - at) * (zoomed.width / fit.width)),
    );
  }, variant: windows);

  testWidgets('Given a screenshot opened at fit on desktop, '
      'when the trackpad pinches and the mouse drags the screenshot, '
      'then the enlarged screenshot follows the drag.', (tester) async {
    final screen = searchScreen(width: 1500, height: 1000);
    await openSearchWithShot(tester, screen);
    await openWhole(tester, screen);
    final fit = _picture(tester);
    final pad = await tester.createGesture(kind: PointerDeviceKind.trackpad);

    await pad.panZoomStart(fit.center);
    await pad.panZoomUpdate(fit.center, scale: 1.4);
    await pad.panZoomUpdate(fit.center, scale: 2);
    await pad.panZoomEnd();
    await tester.pump();
    final closer = _picture(tester);
    final drag = await _holdPan(
      tester,
      fit.center,
      const Offset(-90, -55),
      kind: PointerDeviceKind.mouse,
    );
    await drag.up();
    await tester.pump();
    await tester.pump(motionLimit);
    final moved = _picture(tester);

    expect(closer.width, greaterThan(fit.width));
    expect(moved.width, moreOrLessEquals(closer.width));
    expect(moved.left, lessThan(closer.left));
    expect(moved.top, lessThan(closer.top));
  }, variant: windows);

  testWidgets('Given a zoomed screenshot over a message, '
      'when Escape is pressed, '
      'then the screenshot closes to its message.', (tester) async {
    final screen = searchScreen(width: 1500, height: 1000);
    await openSearchWithShot(tester, screen);
    await openWhole(tester, screen);
    final fit = _picture(tester);
    await _tapTwice(tester, fit.center, kind: PointerDeviceKind.mouse);
    final zoomed = _picture(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    expect(zoomed.width, greaterThan(fit.width));
    expect(find.byType(WholeImage), findsNothing);
    expect(shotOf(screen), findsOneWidget);
  }, variant: windows);

  testWidgets('Given a zoomed screenshot over a phone chat, '
      'when Back is pressed, '
      'then the screenshot closes to its message.', (tester) async {
    final screen = searchScreen(width: 1500, height: 1000);
    await _openOnPhone(tester, screen);
    final fit = _picture(tester);
    await _tapTwice(tester, fit.center);
    final zoomed = _picture(tester);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    expect(zoomed.width, greaterThan(fit.width));
    expect(find.byType(WholeImage), findsNothing);
    expect(shotOf(screen), findsOneWidget);
  });

  testWidgets('Given a fitted screenshot covering the width of an iPhone, '
      'when you swipe in from the edge, '
      'then the picture closes and its message stays open.', (tester) async {
    final screen = searchScreen(width: 1200, height: 850);
    await _openOnPhone(tester, screen);

    final finger = await holdFromEdge(tester, from: 4, across: .65);
    await finger.up();
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    expect(find.byType(WholeImage), findsNothing);
    expect(shotOf(screen), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets(
    'Given a bright tall screenshot fitted on a dark phone between the system bars, '
    'when it is zoomed until it reaches past those bars, '
    'then the time and battery stay light over the viewer’s scrim.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      const bars = FakeViewPadding(top: 44, bottom: 30);
      tester.view.padding = bars;
      tester.view.viewPadding = bars;
      await _openOnPhone(tester, searchScreen(width: 650, height: 1900));

      await _tapTwice(tester, _picture(tester).center);
      final drawn = _picture(tester);
      final visible = uncutOf(tester, opened).intersect(drawn);
      final icons = SystemChrome.latestStyle!;

      expect(drawn.top, lessThan(visible.top));
      expect(visible.top, bars.top);
      expect(visible.bottom, _window(tester).bottom - bars.bottom);
      expect(icons.statusBarIconBrightness, Brightness.light);
      expect(icons.statusBarBrightness, Brightness.dark);
    },
    variant: TargetPlatformVariant(const {
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('Given a screenshot zoomed beyond the width of an iPhone, '
      'when you swipe in from the edge, '
      'then the picture pans and stays open.', (tester) async {
    await _openOnPhone(tester, searchScreen(width: 1400, height: 1100));
    await _tapTwice(tester, _picture(tester).center);
    final zoomed = _picture(tester);

    final finger = await holdFromEdge(tester, from: 4, across: .65);
    await finger.up();
    await tester.pump();
    await tester.pump(motionLimit);

    expect(_picture(tester).width, moreOrLessEquals(zoomed.width));
    expect(_picture(tester).left, greaterThan(zoomed.left));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
