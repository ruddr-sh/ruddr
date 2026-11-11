import 'package:flutter_test/flutter_test.dart';

import '../support/phone.dart';
import '../support/webview.dart';

// A page's view on Android's web view, as the plugin the app forks makes
// it on the phone (design page 9 v3, *Phone*, rule 1; L56): the page laid
// out at the view's own width, as WebView2 lays it out docked, never at a
// desktop's width zoomed out to fit, with pinch zoom kept.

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
  });
}
