import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/services.dart' show MethodCall;
import 'package:flutter/widgets.dart' show Size, SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart'
    show PageSurface, siteKeysHandler;

import '../phone/renderer_gone_test.dart' show UnservedPageWeb;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/webview.dart';
import 'page_notes_test.dart' show sendNotes, waitingBackend;

// Ctrl+Enter inside a page's own view (navigation.md, *Keys for what's
// used most*; small/p1 A; L355): on Windows the view's host reads it from
// WebView2's own key event, which no page's script can raise, and the app
// sends the page's notes as its Send notes does (A205), while any waits,
// the page never seeing the key then. A page with none waiting, and a
// site, leave it to the page. Over the plugin's channels, as the app forks
// it, with the page's version never served: its view is made, and loads
// nothing. On a Mac, ⌘+Enter, which the app's own runner reads from the key
// itself, beside the plugin as pub has it (L356).

/// The page's script telling the app whether one of the page's fields has
/// the cursor, as the focus moves ([box]).
MethodCall boxHasCursor(bool box) => MethodCall('onCallJsHandler', {
  'handlerName': 'ruddrBox',
  'args': '[{"box": $box}]',
});

void main() {
  group(
    'Given the app on Windows, its pages on WebView2, the decisions page going together with n4 and your write in it waiting, beside Design pages,',
    () {
      testWidgets('when it opens docked, '
          "then its view asks its host to take Ctrl+Enter from the page.", (
        tester,
      ) async {
        final channels = WebViewChannels(wheelLines: 3)..answer(tester);
        final backend = waitingBackend();
        final web = UnservedPageWeb(backend, windows: true);
        addTearDown(web.dispose);
        await startWithPage(tester, backend, web);

        await openPageIn(tester);

        expect(channels.argumentsOf('setTakesSendKey'), [true]);
      });

      testWidgets(
        "when it opens docked and its host reads Ctrl+Enter from WebView2's own key event, "
        "then the server sends the page's notes.",
        (tester) async {
          final channels = WebViewChannels(wheelLines: 3)..answer(tester);
          final backend = waitingBackend();
          final web = UnservedPageWeb(backend, windows: true);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);
          await openPageIn(tester);

          channels.hostTells({'type': 'sendKey'});
          await letPageSettle(tester);

          expect(backend.notesSent, [PagesPage.id]);
        },
      );

      testWidgets(
        'when it opens docked and Send notes is tapped, '
        'then its view asks its host to leave Ctrl+Enter to the page again.',
        (tester) async {
          final channels = WebViewChannels(wheelLines: 3)..answer(tester);
          final backend = waitingBackend();
          final web = UnservedPageWeb(backend, windows: true);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);
          await openPageIn(tester);

          await tester.tap(sendNotes);
          await letPageSettle(tester);

          expect(channels.argumentsOf('setTakesSendKey'), [true, false]);
        },
      );

      testWidgets(
        "when it opens docked and a textarea of the page's takes the cursor, "
        'then its view asks its host to leave Ctrl+Enter to the page, as a box keeps it.',
        (tester) async {
          final channels = WebViewChannels(wheelLines: 3)..answer(tester);
          final backend = waitingBackend();
          final web = UnservedPageWeb(backend, windows: true);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);
          await openPageIn(tester);

          await channels.tells(tester, boxHasCursor(true));
          await letPageSettle(tester);

          expect(channels.argumentsOf('setTakesSendKey'), [true, false]);
        },
      );

      testWidgets(
        "when it opens docked and a textarea of the page's takes the cursor and gives it up, "
        'then its view asks its host to take Ctrl+Enter from the page again.',
        (tester) async {
          final channels = WebViewChannels(wheelLines: 3)..answer(tester);
          final backend = waitingBackend();
          final web = UnservedPageWeb(backend, windows: true);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);
          await openPageIn(tester);

          await channels.tells(tester, boxHasCursor(true));
          await letPageSettle(tester);
          await channels.tells(tester, boxHasCursor(false));
          await letPageSettle(tester);

          expect(channels.argumentsOf('setTakesSendKey'), [true, false, true]);
        },
      );

      testWidgets(
        "when it opens docked, a textarea of the page's takes the cursor and gives it up, and its host reads Ctrl+Enter from WebView2's own key event, "
        "then the server sends the page's notes.",
        (tester) async {
          final channels = WebViewChannels(wheelLines: 3)..answer(tester);
          final backend = waitingBackend();
          final web = UnservedPageWeb(backend, windows: true);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);
          await openPageIn(tester);
          await channels.tells(tester, boxHasCursor(true));
          await letPageSettle(tester);
          await channels.tells(tester, boxHasCursor(false));
          await letPageSettle(tester);

          channels.hostTells({'type': 'sendKey'});
          await letPageSettle(tester);

          expect(backend.notesSent, [PagesPage.id]);
        },
      );

      testWidgets(
        "when it opens docked and its page's script hands the app Ctrl+Enter's code, "
        'then the server sends no notes.',
        (tester) async {
          final channels = WebViewChannels(wheelLines: 3)..answer(tester);
          final backend = waitingBackend();
          final web = UnservedPageWeb(backend, windows: true);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);
          await openPageIn(tester);

          await channels.tells(
            tester,
            const MethodCall('onCallJsHandler', {
              'handlerName': siteKeysHandler,
              'args': '["enter"]',
            }),
          );
          await letPageSettle(tester);

          expect(backend.notesSent, isEmpty);
        },
      );
    },
  );

  group(
    'Given the app on Windows, its pages on WebView2, the decisions page going together with none of your notes waiting, beside Design pages,',
    () {
      testWidgets(
        'when it opens docked, '
        'then its view never asks its host to take Ctrl+Enter, leaving it to the page.',
        (tester) async {
          final channels = WebViewChannels(wheelLines: 3)..answer(tester);
          final backend = PagesPage.backend(row: PagesPage.together);
          final web = UnservedPageWeb(backend, windows: true);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);

          await openPageIn(tester);

          expect(
            channels.argumentsOf('setTakesSendKey'),
            isNot(contains(true)),
          );
        },
      );

      testWidgets(
        'when it opens docked and its host tells Ctrl+Enter all the same, as a press that crossed the change, '
        'then the server sends no notes.',
        (tester) async {
          final channels = WebViewChannels(wheelLines: 3)..answer(tester);
          final backend = PagesPage.backend(row: PagesPage.together);
          final web = UnservedPageWeb(backend, windows: true);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);
          await openPageIn(tester);

          channels.hostTells({'type': 'sendKey'});
          await letPageSettle(tester);

          expect(backend.notesSent, isEmpty);
        },
      );
    },
  );

  testWidgets(
    "Given a site's view on WebView2, "
    'when it shows, '
    'then it never asks its host to take Ctrl+Enter, leaving it to the site.',
    (tester) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);

      await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1.1,
        site: true,
      );

      expect(channels.argumentsOf('setTakesSendKey'), isEmpty);
    },
  );

  testWidgets(
    "Given a page's view on WebView2 that takes Ctrl+Enter but for a textarea of its page's with the cursor, kept alive as its pane went, "
    'when the textarea gives the cursor up and the view shows again, '
    'then it asks its host to take Ctrl+Enter from the page again.',
    (tester) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);
      late final PageSurface surface;
      await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1.1,
        onSurface: (made) => surface = made as PageSurface,
      );
      await surface.sendKey(true);
      await channels.pageCalls(tester, 'ruddrBox', {'box': true});
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      await channels.pageCalls(tester, 'ruddrBox', {'box': false});
      await tester.pump();
      // Only what it asks as it shows again counts: its new host is made
      // not taking the key, whatever the one before was told as it went.
      channels.calls.clear();
      await showSurface(tester, surface);

      expect(channels.argumentsOf('setTakesSendKey'), [true]);
    },
  );

  group(
    'Given the app on a Mac, its pages on WKWebView, the decisions page going together with n4 and your write in it waiting, beside Design pages,',
    () {
      testWidgets(
        'when it opens docked, '
        "then its view asks the app's runner to take ⌘+Enter from the page.",
        (tester) async {
          final view = MacWebViewCreation()..answer(tester);
          final backend = waitingBackend();
          final web = UnservedPageWeb(backend);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);

          await openPageIn(tester);

          expect(view.takesSendKey, [true]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );

      testWidgets(
        "when it opens docked and the app's runner reads ⌘+Enter in it from the key itself, "
        "then the server sends the page's notes.",
        (tester) async {
          final view = MacWebViewCreation()..answer(tester);
          final backend = waitingBackend();
          final web = UnservedPageWeb(backend);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);
          await openPageIn(tester);

          await view.runnerReadsSendKey(tester);
          await letPageSettle(tester);

          expect(backend.notesSent, [PagesPage.id]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );

      testWidgets(
        'when it opens docked and Send notes is tapped, '
        "then its view asks the app's runner to leave ⌘+Enter to the page again.",
        (tester) async {
          final view = MacWebViewCreation()..answer(tester);
          final backend = waitingBackend();
          final web = UnservedPageWeb(backend);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);
          await openPageIn(tester);

          await tester.tap(sendNotes);
          await letPageSettle(tester);

          expect(view.takesSendKey, [true, false]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );

      testWidgets(
        "when it opens docked and a textarea of the page's takes the cursor, "
        "then its view asks the app's runner to leave ⌘+Enter to the page, as a box keeps it.",
        (tester) async {
          final view = MacWebViewCreation()..answer(tester);
          final backend = waitingBackend();
          final web = UnservedPageWeb(backend);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);
          await openPageIn(tester);

          await view.tells(tester, boxHasCursor(true));
          await letPageSettle(tester);

          expect(view.takesSendKey, [true, false]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );

      testWidgets(
        'when it opens docked and the app goes from the window, '
        "then its view asks the app's runner to leave ⌘+Enter to the page, as the view goes.",
        (tester) async {
          final view = MacWebViewCreation()..answer(tester);
          final backend = waitingBackend();
          final web = UnservedPageWeb(backend);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);
          await openPageIn(tester);

          await tester.pumpWidget(const SizedBox());
          await letPageSettle(tester);

          expect(view.takesSendKey, [true, false]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    },
  );

  group(
    'Given the app on a Mac, its pages on WKWebView, the decisions page going together with none of your notes waiting, beside Design pages,',
    () {
      testWidgets(
        'when it opens docked, '
        "then its view never asks the app's runner to take ⌘+Enter, leaving it to the page.",
        (tester) async {
          final view = MacWebViewCreation()..answer(tester);
          final backend = PagesPage.backend(row: PagesPage.together);
          final web = UnservedPageWeb(backend);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);

          await openPageIn(tester);

          expect(view.takesSendKey, isNot(contains(true)));
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );

      testWidgets(
        "when it opens docked and the app's runner tells ⌘+Enter all the same, as a press that crossed the change, "
        'then the server sends no notes.',
        (tester) async {
          final view = MacWebViewCreation()..answer(tester);
          final backend = PagesPage.backend(row: PagesPage.together);
          final web = UnservedPageWeb(backend);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);
          await openPageIn(tester);

          await view.runnerReadsSendKey(tester);
          await letPageSettle(tester);

          expect(backend.notesSent, isEmpty);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    },
  );

  testWidgets(
    "Given a site's view on a Mac's WKWebView, "
    'when it shows, '
    "then it never asks the app's runner to take ⌘+Enter, leaving it to the site.",
    (tester) async {
      final view = MacWebViewCreation()..answer(tester);

      await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1.1,
        site: true,
      );

      expect(view.takesSendKey, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
