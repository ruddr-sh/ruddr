import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/webview.dart';

// A page's view on WebView2, as the plugin the app forks draws it and
// scrolls it (L45).

void main() {
  group("Given a page's view 600 by 400 points under the app's zoom of 1.1, "
      'on a screen of a pixel a point,', () {
    testWidgets('when it is laid out, '
        'then it asks WebView2 to draw it at 1.1 pixels a point.', (
      tester,
    ) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);

      await showPageView(tester, size: const Size(600, 400), zoom: 1.1);

      expect(channels.argumentsOf('setSize').last, [600.0, 400.0, 1.1]);
    });

    testWidgets('when it is laid out, '
        'then it draws its texture unscaled from its top left, '
        'at the size of the canvas it asked its frames to be copied into.', (
      tester,
    ) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);

      await showPageView(tester, size: const Size(600, 400), zoom: 1.1);

      final canvas = channels.argumentsOf('setCanvasSize').last! as List;
      // In the window's points, a pixel each.
      expect(
        tester.getRect(find.byType(Texture)),
        rectMoreOrLessEquals(
          Rect.fromLTWH(
            0,
            0,
            (canvas[0] as int).toDouble(),
            (canvas[1] as int).toDouble(),
          ),
        ),
      );
    });
  });

  group("Given a page's view 600 by 400 points under the app's zoom of 1.1, "
      'on a screen of a pixel a point, '
      "its top left half a pixel between the screen's pixels across and "
      "down, as the margin of a page's threads beside it puts it,", () {
    // In the window's pixels: 807.5 across, as the owner's window put the
    // page beside its threads (L65).
    const place = Offset(807.5, 92.5);

    testWidgets('when it is laid out, '
        'then it draws its texture from a whole pixel of the screen, '
        "less than half a pixel from the view's top left.", (tester) async {
      WebViewChannels(wheelLines: 3).answer(tester);
      final at = ValueNotifier(place / 1.1);
      addTearDown(at.dispose);

      await showPageView(tester, size: const Size(600, 400), zoom: 1.1, at: at);

      final texture = tester.getRect(find.byType(Texture)).topLeft;
      expect(texture.dx, moreOrLessEquals(texture.dx.roundToDouble()));
      expect(texture.dy, moreOrLessEquals(texture.dy.roundToDouble()));
      expect((texture.dx - place.dx).abs(), lessThanOrEqualTo(.5));
      expect((texture.dy - place.dy).abs(), lessThanOrEqualTo(.5));
    });
  });

  group("Given a page's view 600 by 400 points under the app's zoom of 1.1, "
      'on a screen of a pixel a point, '
      "at the window's top left,", () {
    testWidgets("when it moves to half a pixel between the screen's pixels "
        'across and down, as the panel widens by the margin of its '
        'threads, '
        'then it draws its texture from a whole pixel of the screen again.', (
      tester,
    ) async {
      WebViewChannels(wheelLines: 3).answer(tester);
      final at = ValueNotifier(Offset.zero);
      addTearDown(at.dispose);
      await showPageView(tester, size: const Size(600, 400), zoom: 1.1, at: at);

      at.value = const Offset(807.5, 92.5) / 1.1;
      await tester.pump();

      final texture = tester.getRect(find.byType(Texture)).topLeft;
      expect(texture.dx, moreOrLessEquals(texture.dx.roundToDouble()));
      expect(texture.dy, moreOrLessEquals(texture.dy.roundToDouble()));
    });
  });

  group("Given a page's view under the app's zoom of 1.1, "
      'on a screen of a pixel a point, '
      'with Windows at five lines a notch,', () {
    testWidgets('when the wheel turns a notch down over it, '
        "as Flutter's embedder makes it (166 points), "
        "then WebView2 scrolls a notch down: 120 of the wheel's units.", (
      tester,
    ) async {
      final channels = WebViewChannels(wheelLines: 5)..answer(tester);
      final middle = await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1.1,
      );

      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(mouse.hover(middle));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 166)));
      await tester.pump();

      expect(channels.argumentsOf('setScrollDelta'), [
        [0.0, -120.0],
      ]);
    });
  });

  group("Given a page's view under the app's zoom of 1.1, "
      'on a screen of a pixel a point, '
      'with Windows at three lines a notch,', () {
    testWidgets('when the wheel turns a notch up over it, '
        "as Flutter's embedder makes it (100 points), "
        "then WebView2 scrolls a notch up: 120 of the wheel's units.", (
      tester,
    ) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);
      final middle = await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1.1,
      );

      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(mouse.hover(middle));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -100)));
      await tester.pump();

      expect(channels.argumentsOf('setScrollDelta'), [
        [0.0, 120.0],
      ]);
    });
  });

  group("Given a page's view under the app's zoom of 1.1, "
      'on a screen of a pixel a point,', () {
    testWidgets("when a touchpad's fingers move 44 points up over it, "
        "then the page's script scrolls what is under them 40 of the page's "
        "points down, and WebView2's wheel scrolls none.", (tester) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);
      final middle = await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1.1,
      );

      final pad = TestPointer(2, PointerDeviceKind.trackpad);
      await tester.sendEventToBinding(pad.panZoomStart(middle));
      await tester.sendEventToBinding(
        pad.panZoomUpdate(middle, pan: const Offset(0, -44)),
      );
      await tester.sendEventToBinding(pad.panZoomEnd());
      await tester.pump();

      expect(channels.pageCallsOf('pan'), [
        {
          'x': closeTo(300, 1e-9),
          'y': closeTo(200, 1e-9),
          'dx': 0,
          'dy': closeTo(40, 1e-9),
        },
      ]);
      expect(channels.argumentsOf('setScrollDelta'), isEmpty);
    });
  });
}
