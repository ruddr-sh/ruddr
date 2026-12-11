import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../phone/renderer_gone_test.dart' show UnservedPageWeb;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/webview.dart';

// WebView2 ready with the app (chat/p1 B, the page's half): its
// environment is made as the app starts, once its first frame is drawn, so
// that a run's first page loses its wait and opens as fast as the next;
// nothing changes away from Windows.

void main() {
  group(
    'Given the app on Windows, its pages on WebView2, the decisions page in Design pages, on the desktop,',
    () {
      testWidgets(
        'when it starts, '
        "then WebView2's environment is made once, after its first frame is drawn, before any page opens.",
        (tester) async {
          final channels = WebViewChannels(wheelLines: 3)..answer(tester);
          final backend = PagesPage.backend();
          final web = UnservedPageWeb(backend, windows: true);
          addTearDown(web.dispose);

          await startWithPage(tester, backend, web);

          expect(
            [for (final made in channels.environments) made.drawn],
            [true],
          );
          expect(channels.made, isEmpty);
        },
      );

      testWidgets(
        'when it starts and the decisions page opens, '
        "then the page's view takes the environment made at the start, and no other is made.",
        (tester) async {
          final channels = WebViewChannels(wheelLines: 3)..answer(tester);
          final backend = PagesPage.backend();
          final web = UnservedPageWeb(backend, windows: true);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);

          await openPageIn(tester);

          expect(
            (
              environments: channels.environments.length,
              taken: channels.made.single['webViewEnvironmentId'],
            ),
            (environments: 1, taken: channels.environments.single.made['id']),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the app on Windows, its pages on WebView2, Windows listing Portuguese (Brazil) then English (US), on the desktop, '
    'when it starts, '
    "then WebView2's environment takes English as its language, which its spelling follows, and no switch telling sites another first (pages/p6 A).",
    (tester) async {
      tester.platformDispatcher.localesTestValue = const [
        Locale('pt', 'BR'),
        Locale('en', 'US'),
      ];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);
      final backend = PagesPage.backend();
      final web = UnservedPageWeb(backend, windows: true);
      addTearDown(web.dispose);

      await startWithPage(tester, backend, web);

      final settings =
          channels.environments.single.made['settings']!
              as Map<Object?, Object?>;
      expect(
        (
          language: settings['language'],
          arguments: settings['additionalBrowserArguments'],
        ),
        (language: 'en-US', arguments: null),
      );
    },
  );

  testWidgets(
    'Given the app on Windows, its pages on WebView2, the decisions page in Design pages, WebView2 refusing its first two environments, as while the run before an update still holds their folder with other settings, on the desktop, '
    'when it starts and the decisions page opens once WebView2 was asked again, '
    "then the page's view takes the environment made at the third ask, and none of its own (S415).",
    (tester) async {
      final channels = WebViewChannels(wheelLines: 3, refusals: 2)
        ..answer(tester);
      final backend = PagesPage.backend();
      final web = UnservedPageWeb(backend, windows: true);
      addTearDown(web.dispose);

      await startWithPage(tester, backend, web);
      await tester.pump(WebPageWeb.environmentAgain);
      await tester.pump(WebPageWeb.environmentAgain);
      await openPageIn(tester);

      expect(
        [for (final asked in channels.environments) asked.refused],
        [true, true, false],
      );
      expect(
        channels.made.single['webViewEnvironmentId'],
        channels.environments.last.made['id'],
      );
    },
  );

  testWidgets(
    'Given the app on Windows, its pages on WebView2, the decisions page in Design pages, WebView2 refusing every environment its start asks for, on the desktop, '
    'when it starts, is refused each time, and the decisions page opens, '
    "then the page asks WebView2 again and its view takes the environment made then (S415).",
    (tester) async {
      final channels = WebViewChannels(
        wheelLines: 3,
        refusals: WebPageWeb.environmentTries,
      )..answer(tester);
      final backend = PagesPage.backend();
      final web = UnservedPageWeb(backend, windows: true);
      addTearDown(web.dispose);

      await startWithPage(tester, backend, web);
      for (var asked = 1; asked < WebPageWeb.environmentTries; asked++) {
        await tester.pump(WebPageWeb.environmentAgain);
      }
      await openPageIn(tester);

      expect(
        (
          asked: channels.environments.length,
          taken: channels.made.single['webViewEnvironmentId'],
        ),
        (
          asked: WebPageWeb.environmentTries + 1,
          taken: channels.environments.last.made['id'],
        ),
      );
    },
  );

  testWidgets(
    "Given a page's view on Windows, WebView2 refusing every environment, "
    'when it is shown and WebView2 was asked as many times as the app asks, '
    'then no web view is made, as one of no environment would sit outside the app\'s folder (S415).',
    (tester) async {
      final channels = WebViewChannels(
        wheelLines: 3,
        refusals: WebPageWeb.environmentTries,
      )..answer(tester);
      final web = WebPageWeb(FakeBackend(), windows: true);
      addTearDown(web.dispose);

      await showPageView(tester, size: const Size(600, 400), zoom: 1, web: web);
      for (var asked = 1; asked < WebPageWeb.environmentTries; asked++) {
        await tester.pump(WebPageWeb.environmentAgain);
      }
      await tester.pump();

      expect(
        (asked: channels.environments.length, made: channels.made.length),
        (asked: WebPageWeb.environmentTries, made: 0),
      );
    },
  );

  testWidgets(
    "Given a site's view on Windows, WebView2 refusing every environment, "
    'when it is shown and WebView2 was asked as many times as the app asks, '
    'then no web view is made, so the site never opens outside its sign-in (S415).',
    (tester) async {
      final channels = WebViewChannels(
        wheelLines: 3,
        refusals: WebPageWeb.environmentTries,
      )..answer(tester);
      final web = WebPageWeb(FakeBackend(), windows: true);
      addTearDown(web.dispose);

      await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1,
        web: web,
        site: true,
      );
      for (var asked = 1; asked < WebPageWeb.environmentTries; asked++) {
        await tester.pump(WebPageWeb.environmentAgain);
      }
      await tester.pump();

      expect(
        (asked: channels.environments.length, made: channels.made.length),
        (asked: WebPageWeb.environmentTries, made: 0),
      );
    },
  );

  testWidgets(
    'Given the app away from Windows, its pages on the plugin, on the desktop, '
    'when it starts, '
    'then no WebView2 environment is made.',
    (tester) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);
      final backend = PagesPage.backend();
      final web = UnservedPageWeb(backend, windows: false);
      addTearDown(web.dispose);

      await startWithPage(tester, backend, web);

      expect(channels.environments, isEmpty);
    },
  );
}
