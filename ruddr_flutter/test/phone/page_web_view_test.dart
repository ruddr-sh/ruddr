import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';

import '../support/phone.dart';
import '../support/webview.dart';

// A page's view on Android's web view, as the plugin the app forks makes
// it on the phone (design page 9 v3, *Phone*, rule 1; L56): the page laid
// out at the view's own width, as WebView2 lays it out docked, never at a
// desktop's width zoomed out to fit, with pinch zoom kept; and drawn into
// a texture in the app's frames, never by hybrid composition, which only
// Android reads, so that WebView2 and a Mac's view are made as before
// (A178).

void main() {
  group("Given a page's view on Android's web view, as big as the phone's "
      'screen,', () {
    testWidgets('when it is made, '
        "then it lays the page out at the view's own width, with no wide "
        'viewport and no zooming out to fit.', (tester) async {
      final view = AndroidWebViewCreation()..answer(tester);

      await showPageView(tester, size: phoneDrawing, zoom: 1);

      expect(
        (
          view.settings['useWideViewPort'],
          view.settings['loadWithOverviewMode'],
        ),
        (false, false),
      );
    });

    testWidgets('when it is made, '
        'then it keeps pinch zoom, with no zoom buttons over the page.', (
      tester,
    ) async {
      final view = AndroidWebViewCreation()..answer(tester);

      await showPageView(tester, size: phoneDrawing, zoom: 1);

      expect(
        (
          view.settings['supportZoom'],
          view.settings['builtInZoomControls'],
          view.settings['displayZoomControls'],
        ),
        (true, true, false),
      );
    });

    testWidgets(
      'when it is made, '
      "then it draws into a texture in the app's frames, with hybrid composition off.",
      (tester) async {
        final view = AndroidWebViewCreation()..answer(tester);

        await showPageView(tester, size: phoneDrawing, zoom: 1);

        expect(
          (view.settings['useHybridComposition'], view.hybrid),
          (false, false),
        );
      },
    );
  });

  testWidgets("Given a page's view on WebView2, "
      'when it is made, '
      "then its hybrid composition is the plugin's default, as before.", (
    tester,
  ) async {
    final channels = WebViewChannels(wheelLines: 3)..answer(tester);

    await showPageView(tester, size: const Size(800, 600), zoom: 1);

    expect(
      (channels.made.single['initialSettings']! as Map)['useHybridComposition'],
      true,
    );
  });

  testWidgets("Given a page's view on a Mac's WKWebView, "
      'when it is made, '
      "then its hybrid composition is the plugin's default, as before.", (
    tester,
  ) async {
    final view = MacWebViewCreation()..answer(tester);

    await showPageView(tester, size: const Size(800, 600), zoom: 1);

    expect(view.settings['useHybridComposition'], true);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
