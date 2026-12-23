import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/webview.dart';

// A page you leave while it loads (A436): the time its script has to say
// it's ready runs only while the page is in the window, so it's still
// loading when you come back, however long you were away.

/// The tides page's address on the app's server, as its view loads it.
final tides = Uri.parse('https://harbor.test/tides.html');

/// How many times the app had the view load a page.
int loadsOn(WebViewChannels channels) =>
    channels.scripts.where((call) => call.method == 'loadUrl').length;

void main() {
  group('Given a page on WebView2 that you left as it loaded,', () {
    testWidgets('when you come back a minute later, '
        'then it is still loading.', (tester) async {
      WebViewChannels(wheelLines: 3).answer(tester);
      final page = await loadPage(tester, url: tides, version: 1);
      await leavePage(tester, page);

      await tester.pump(const Duration(minutes: 1));
      await returnToPage(tester, page);

      expect((page.opening, page.failure), (true, null));
    });

    testWidgets(
      'when you come back a minute later and its script then says it is ready, '
      'then it shows.',
      (tester) async {
        final channels = WebViewChannels(wheelLines: 3)..answer(tester);
        final page = await loadPage(tester, url: tides, version: 1);
        await leavePage(tester, page);

        await tester.pump(const Duration(minutes: 1));
        await returnToPage(tester, page);
        await channels.pageCalls(tester, 'ruddrReady', {'address': ''});
        await tester.pumpAndSettle();

        expect((page.shown, page.failure), (1, null));
      },
    );

    testWidgets(
      'when its script says it is ready a minute later and you come back, '
      'then it shows at once, loaded only as you opened it.',
      (tester) async {
        final channels = WebViewChannels(wheelLines: 3)..answer(tester);
        final page = await loadPage(tester, url: tides, version: 1);
        await leavePage(tester, page);

        await tester.pump(const Duration(minutes: 1));
        await channels.pageCalls(tester, 'ruddrReady', {'address': ''});
        await returnToPage(tester, page);

        expect((page.shown, page.failure), (1, null));
        expect(loadsOn(channels), 1);
      },
    );

    testWidgets('when the app lets its view go, '
        'then its load ends there.', (tester) async {
      WebViewChannels(wheelLines: 3).answer(tester);
      final web = WebPageWeb(FakeBackend(), windows: true);
      addTearDown(web.dispose);
      final surface = web.surface();
      Object? ended;
      await showSurface(tester, surface);
      unawaited(
        surface.load(tides).catchError((Object error) {
          ended = error;
        }),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());

      surface.dispose();
      await tester.pump();

      expect(ended, isStateError);
    });
  });

  group(
    'Given a page on WebView2 that loaded for 20 s before you left it for a minute,',
    () {
      testWidgets('when you come back and 9 s pass with no word of its script, '
          'then it is still loading.', (tester) async {
        WebViewChannels(wheelLines: 3).answer(tester);
        final page = await loadPage(tester, url: tides, version: 1);
        await tester.pump(const Duration(seconds: 20));
        await leavePage(tester, page);
        await tester.pump(const Duration(minutes: 1));

        await returnToPage(tester, page);
        await tester.pump(const Duration(seconds: 9));

        expect((page.opening, page.failure), (true, null));
      });

      testWidgets(
        'when you come back and 10 s pass with no word of its script, '
        'then it fails, out of time.',
        (tester) async {
          WebViewChannels(wheelLines: 3).answer(tester);
          final page = await loadPage(tester, url: tides, version: 1);
          await tester.pump(const Duration(seconds: 20));
          await leavePage(tester, page);
          await tester.pump(const Duration(minutes: 1));

          await returnToPage(tester, page);
          await tester.pump(const Duration(seconds: 10));

          expect(page.failure, isA<TimeoutException>());
        },
      );
    },
  );

  testWidgets('Given a page on WebView2 loading in the window, '
      'when 30 s pass with no word of its script, '
      'then it fails, out of time.', (tester) async {
    WebViewChannels(wheelLines: 3).answer(tester);
    final page = await loadPage(tester, url: tides, version: 1);

    await tester.pump(const Duration(seconds: 30));

    expect(page.failure, isA<TimeoutException>());
  });
}
