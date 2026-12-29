import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_inappwebview_platform_interface/flutter_inappwebview_platform_interface.dart'
    show ActionModeMenuItem, UserScriptInjectionTime;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart'
    show WebSurface, formsByName, handedKeys, phoneViewport;

import '../support/phone.dart';
import '../support/webview.dart';

// A page's view on Android's web view, as the plugin the app forks makes
// it on the phone (design page 9 v3, *Phone*, rule 1; L56): the page laid
// out at the view's own width, as WebView2 lays it out docked, never at a
// desktop's width zoomed out to fit, with pinch zoom kept; and drawn into
// a texture in the app's frames, never by hybrid composition, which only
// Android reads, so that WebView2 and a Mac's view are made as before
// (A178). A load that fails paints no error page of WebView2's own before
// the app's, while Android keeps its own, its plugin's other way loading a
// blank page after the failure (L352). The menu of words selected in it
// offers no other app's text action (A372). It shows what its page draws once
// its platform says so: Android by its visual state callback, a Mac and an
// iPhone by WebKit's snapshot after its screen updates (L260). An iPhone's
// view lays its page out at its own width too, by the viewport it runs from
// the document's start, and a site's runs the phone's keys alone, as
// Android's does (S548).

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

    testWidgets('when it is made, '
        "then it keeps Android's own error page for a load that fails.", (
      tester,
    ) async {
      final view = AndroidWebViewCreation()..answer(tester);

      await showPageView(tester, size: phoneDrawing, zoom: 1);

      expect(view.settings['disableDefaultErrorPage'], false);
    });

    testWidgets(
      'when it is made, '
      "then the menu of words selected in it offers no other app's text action (A372).",
      (tester) async {
        final view = AndroidWebViewCreation()..answer(tester);

        await showPageView(tester, size: phoneDrawing, zoom: 1);

        expect(
          view.settings['disabledActionModeMenuItems'],
          ActionModeMenuItem.MENU_ITEM_PROCESS_TEXT.toNativeValue(),
        );
      },
    );
  });

  testWidgets(
    "Given a page's view on WebView2, "
    'when it is made, '
    "then it asks for no error page of WebView2's own for a load that fails.",
    (tester) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);

      await showPageView(tester, size: const Size(800, 600), zoom: 1);

      expect(
        (channels.made.single['initialSettings']!
            as Map)['disableDefaultErrorPage'],
        true,
      );
    },
  );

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

  testWidgets(
    "Given a page's view on Android's web view, its visual state callback coming a second after it's asked, "
    'when the app waits for it to show what its page draws, '
    "then the wait ends with Android's callback, not before.",
    (tester) async {
      final view = AndroidWebViewCreation()..answer(tester);
      final callback = Completer<void>();
      view.drawWaits.add(callback.future);
      late WebSurface surface;
      await showPageView(
        tester,
        size: phoneDrawing,
        zoom: 1,
        onSurface: (made) => surface = made,
      );

      var drawn = false;
      unawaited(surface.drawn().then((_) => drawn = true));
      await tester.pump(const Duration(seconds: 1));
      final before = drawn;
      callback.complete();
      await tester.pump();

      expect(
        (
          before: before,
          after: drawn,
          asked: [for (final call in view.drawCalls) call.method].join(', '),
        ),
        (before: false, after: true, asked: 'postVisualStateCallback'),
      );
    },
  );

  testWidgets(
    "Given a page's view on a Mac's WKWebView, its snapshot after the screen updates coming a second after it's asked, "
    'when the app waits for it to show what its page draws, '
    "then the wait ends with WebKit's snapshot, taken after its screen updates, not before.",
    (tester) async {
      final view = MacWebViewCreation()..answer(tester);
      final snapshot = Completer<void>();
      view.drawWaits.add(snapshot.future);
      late WebSurface surface;
      await showPageView(
        tester,
        size: const Size(800, 600),
        zoom: 1,
        onSurface: (made) => surface = made,
      );

      var drawn = false;
      unawaited(surface.drawn().then((_) => drawn = true));
      await tester.pump(const Duration(seconds: 1));
      final before = drawn;
      snapshot.complete();
      await tester.pump();

      expect(
        (
          before: before,
          after: drawn,
          asked: [
            for (final call in view.drawCalls)
              '${call.method} after screen updates: '
                  '${((call.arguments as Map)['screenshotConfiguration'] as Map)['afterScreenUpdates']}',
          ].join(', '),
        ),
        (
          before: false,
          after: true,
          asked: 'takeScreenshot after screen updates: true',
        ),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    "Given a page's view on an iPhone's WKWebView, as big as the phone's screen, "
    'when it is made, '
    "then it runs the phone's viewport from the document's start, which lays the page out at the view's own width (S548).",
    (tester) async {
      final view = IOSWebViewCreation()..answer(tester);

      await showPageView(tester, size: phoneDrawing, zoom: 1);

      expect(
        view.scripts,
        contains((
          source: phoneViewport,
          at: UserScriptInjectionTime.AT_DOCUMENT_START,
        )),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    "Given a site's view on an iPhone's WKWebView, as big as the phone's screen, "
    'when it is made, '
    "then its content rules let it load plain HTTP from the tailnet's *.ts.net, 127.0.0.1 and localhost alone, as Android's view does, whatever iOS's version (S548).",
    (tester) async {
      final view = IOSWebViewCreation()..answer(tester);

      await showPageView(tester, size: phoneDrawing, zoom: 1, site: true);

      expect(
        {
          for (final address in [
            'http://studio.local/',
            'http://192.168.1.23:8744/',
            'http://printer/',
            'http://pc.ts.net:word@studio.local/',
            'http://pc.ts.net.studio.local/',
            'http://pc.tail1a2b.ts.net/',
            'http://pc.tail1a2b.ts.net:8742/review',
            'http://127.0.0.1:8742/page',
            'http://localhost:3000/',
            'https://studio.local/',
          ])
            address: view.lets(address),
        },
        {
          'http://studio.local/': false,
          'http://192.168.1.23:8744/': false,
          'http://printer/': false,
          'http://pc.ts.net:word@studio.local/': false,
          'http://pc.ts.net.studio.local/': false,
          'http://pc.tail1a2b.ts.net/': true,
          'http://pc.tail1a2b.ts.net:8742/review': true,
          'http://127.0.0.1:8742/page': true,
          'http://localhost:3000/': true,
          'https://studio.local/': true,
        },
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    "Given a site's view on an iPhone's WKWebView, as big as the phone's screen, "
    'when it is made, '
    "then it runs the phone's keys alone, the phone's viewport, and what sends its forms to the PC by name (S548; L696).",
    (tester) async {
      final view = IOSWebViewCreation()..answer(tester);

      await showPageView(tester, size: phoneDrawing, zoom: 1, site: true);

      expect(view.scripts, [
        (
          source: handedKeys(head: true),
          at: UserScriptInjectionTime.AT_DOCUMENT_START,
        ),
        (source: phoneViewport, at: UserScriptInjectionTime.AT_DOCUMENT_START),
        (source: formsByName, at: UserScriptInjectionTime.AT_DOCUMENT_START),
      ]);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    "Given a page's view on an iPhone's WKWebView, its snapshot after the screen updates coming a second after it's asked, "
    'when the app waits for it to show what its page draws, '
    "then the wait ends with WebKit's snapshot, taken after its screen updates, not before (S548).",
    (tester) async {
      final view = IOSWebViewCreation()..answer(tester);
      final snapshot = Completer<void>();
      view.drawWaits.add(snapshot.future);
      late WebSurface surface;
      await showPageView(
        tester,
        size: phoneDrawing,
        zoom: 1,
        onSurface: (made) => surface = made,
      );

      var drawn = false;
      unawaited(surface.drawn().then((_) => drawn = true));
      await tester.pump(const Duration(seconds: 1));
      final before = drawn;
      snapshot.complete();
      await tester.pump();

      expect(
        (
          before: before,
          after: drawn,
          asked: [
            for (final call in view.drawCalls)
              '${call.method} after screen updates: '
                  '${((call.arguments as Map)['screenshotConfiguration'] as Map)['afterScreenUpdates']}',
          ].join(', '),
        ),
        (
          before: false,
          after: true,
          asked: 'takeScreenshot after screen updates: true',
        ),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
