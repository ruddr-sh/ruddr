import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview_platform_interface/flutter_inappwebview_platform_interface.dart';
import 'package:flutter_inappwebview_windows/flutter_inappwebview_windows.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_life.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/webview.dart';

// What a page's script is answered as it calls the app from its view on
// WebView2 (A422): each call resolves, with null when the app has nothing to
// say, and a view kept alive as its pane went still speaks to the app, until
// the app lets it go. The plugin's Windows side, which hands the answer on,
// is C++ over WebView2, and isn't here.

/// The addresses in its page [events] tell of, in turn.
List<String> addressesIn(List<PageEvent> events) => [
  for (final event in events)
    if (event case PageAt(:final address)) address,
];

void main() {
  group("Given a page's view on WebView2,", () {
    testWidgets('when its page calls the app by a name nothing answers to, '
        'then its call resolves with null.', (tester) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);
      await showPageView(tester, size: const Size(600, 400), zoom: 1.1);

      final resolved = await channels.pageCalls(tester, 'harbor', {'ship': 1});

      expect(resolved, 'null');
    });

    testWidgets(
      'when its page tells the app where in it you are, '
      'then its surface tells of the address, and the call resolves with null.',
      (tester) async {
        final channels = WebViewChannels(wheelLines: 3)..answer(tester);
        final told = <PageEvent>[];
        await showPageView(
          tester,
          size: const Size(600, 400),
          zoom: 1.1,
          onPage: told.add,
        );

        final resolved = await channels.pageCalls(tester, 'ruddrAddress', {
          'address': '#tides',
        });
        await tester.pump();

        expect(addressesIn(told), ['#tides']);
        expect(resolved, 'null');
      },
    );
  });

  group("Given a page's view on WebView2, kept alive as its pane went,", () {
    testWidgets('when its page calls the app by a name nothing answers to, '
        'then its call resolves with null.', (tester) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);
      await showPageView(tester, size: const Size(600, 400), zoom: 1.1);
      await tester.pumpWidget(const SizedBox());

      final resolved = await channels.pageCalls(tester, 'harbor', {'ship': 1});

      expect(resolved, 'null');
    });

    testWidgets(
      'when its page tells the app where in it you are, '
      'then its surface tells of the address, and the call resolves with null.',
      (tester) async {
        final channels = WebViewChannels(wheelLines: 3)..answer(tester);
        final told = <PageEvent>[];
        await showPageView(
          tester,
          size: const Size(600, 400),
          zoom: 1.1,
          onPage: told.add,
        );
        await tester.pumpWidget(const SizedBox());

        final resolved = await channels.pageCalls(tester, 'ruddrAddress', {
          'address': '#tides',
        });
        await tester.pump();

        expect(addressesIn(told), ['#tides']);
        expect(resolved, 'null');
      },
    );

    testWidgets(
      'when the app gives its page new colours and a pane shows it again, '
      'then the page takes them.',
      (tester) async {
        final channels = WebViewChannels(wheelLines: 3)..answer(tester);
        late final PageSurface surface;
        await showPageView(
          tester,
          size: const Size(600, 400),
          zoom: 1.1,
          onSurface: (made) => surface = made as PageSurface,
        );
        await tester.pumpWidget(const SizedBox());

        unawaited(surface.theme({'well': '#0b1d2a'}));
        await tester.pump();
        await showSurface(tester, surface);

        expect(channels.pageCallsOf('theme'), [
          {
            'colors': {'well': '#0b1d2a'},
          },
        ]);
      },
    );
  });

  testWidgets(
    'Given a page on WebView2 whose pane went as it loaded, its view kept alive, '
    'when its script tells the app it is ready and a pane shows it again, '
    'then it shows its version, told whether Note is on as any page that opens is.',
    (tester) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);
      final web = WebPageWeb(FakeBackend(), windows: true);
      addTearDown(web.dispose);
      final life = AgentPageLife.at(
        web,
        (_, _, _) async => Uri.parse('https://harbor.test/tides.html'),
      );
      addTearDown(life.dispose);
      await showSurface(tester, life.surface);
      life.show((version: 1, file: 'tides.html'));
      await tester.pumpAndSettle();
      life.pause();
      await tester.pumpWidget(const SizedBox());

      await channels.pageCalls(tester, 'ruddrReady', {'address': ''});
      await tester.pumpAndSettle();
      life.resume();
      await showSurface(tester, life.surface);
      await tester.pumpAndSettle();

      expect((life.shown, life.failure), (1, null));
      expect(channels.pageCallsOf('noting'), [
        {'on': false},
      ]);
    },
  );

  testWidgets(
    'Given a view on WebView2 kept alive as its pane went, its page heard telling the app of the ship Reef, '
    'when the app lets the view go and its page tells of the ship Tide, '
    'then the app hears nothing of Tide.',
    (tester) async {
      WindowsInAppWebViewPlatform.registerWith();
      answerManager(tester);
      final keepAlive = InAppWebViewKeepAlive();
      final heard = <Object?>[];
      final view = WindowsInAppWebViewController(
        PlatformInAppWebViewControllerCreationParams(
          id: keepAlive.id,
          webviewParams: PlatformInAppWebViewWidgetCreationParams(
            keepAlive: keepAlive,
          ),
        ),
      )..addJavaScriptHandler(handlerName: 'ship', callback: heard.addAll);
      view.dispose(isKeepAlive: true);
      await tellOfShip(tester, keepAlive, 'Reef');

      await view.disposeKeepAlive(keepAlive);
      await tellOfShip(tester, keepAlive, 'Tide');

      expect(heard, ['Reef']);
    },
  );
}

/// Has the page in the view [keepAlive] keeps call the app's `ship` with
/// [name], whether or not anything hears it.
Future<void> tellOfShip(
  WidgetTester tester,
  InAppWebViewKeepAlive keepAlive,
  String name,
) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    viewChannelOf(keepAlive.id),
    const StandardMethodCodec().encodeMethodCall(
      MethodCall('onCallJsHandler', {
        'handlerName': 'ship',
        'args': jsonEncode([name]),
      }),
    ),
    null,
  );
  await tester.pump();
}
