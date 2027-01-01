import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/theme_choice.dart';

import '../support/app.dart' show FakeFrame;
import '../support/page_fixtures.dart';
import '../support/pages.dart' show artifactBackend, openLink, startWithPage;
import '../support/system.dart';
import '../support/webview.dart';

// A page's and a site's view on WebView2 draw in the app's theme, not the
// system's (navigation.md, *Ctrl+Shift+L turns the theme*; A371): told the
// app's scheme, each asks WebView2's DevTools to emulate its
// `prefers-color-scheme`, and loads its page only once WebView2 has it.

/// What each view asked of WebView2's DevTools, in turn: each method, with
/// its parameters as JSON gives them.
List<Map<String, Object?>> devToolsCalls(WebViewChannels channels) => [
  for (final call in channels.scripts)
    if (call.method == 'callDevToolsProtocolMethod')
      {
        'method': (call.arguments as Map)['methodName'],
        'parameters': jsonDecode(
          (call.arguments as Map)['parametersAsJson'] as String,
        ),
      },
];

/// How many loads each view asked of WebView2.
int loadsAsked(WebViewChannels channels) =>
    channels.scripts.where((call) => call.method == 'loadUrl').length;

void main() {
  testWidgets("Given a page's view on WebView2, "
      "when it's told the dark theme's scheme, "
      "then it asks WebView2's DevTools for the dark prefers-color-scheme.", (
    tester,
  ) async {
    final channels = WebViewChannels(wheelLines: 3)..answer(tester);
    late WebSurface view;
    await showPageView(
      tester,
      size: const Size(600, 400),
      zoom: 1,
      onSurface: (surface) => view = surface,
    );

    await view.scheme(Brightness.dark);

    expect(devToolsCalls(channels), [
      {
        'method': 'Emulation.setEmulatedMedia',
        'parameters': {
          'features': [
            {'name': 'prefers-color-scheme', 'value': 'dark'},
          ],
        },
      },
    ]);
  });

  testWidgets("Given a site's view on WebView2, "
      "when it's told the light theme's scheme, "
      "then it asks WebView2's DevTools for the light prefers-color-scheme.", (
    tester,
  ) async {
    final channels = WebViewChannels(wheelLines: 3)..answer(tester);
    late WebSurface view;
    await showPageView(
      tester,
      size: const Size(600, 400),
      zoom: 1,
      site: true,
      onSurface: (surface) => view = surface,
    );

    await view.scheme(Brightness.light);

    expect(devToolsCalls(channels), [
      {
        'method': 'Emulation.setEmulatedMedia',
        'parameters': {
          'features': [
            {'name': 'prefers-color-scheme', 'value': 'light'},
          ],
        },
      },
    ]);
  });

  testWidgets(
    'Given a light Windows system, the device keeping the dark theme, '
    "and WebView2's DevTools slow to answer, "
    "when the artifact's site opens in Design pages' panel, its DevTools answer still on its way, "
    'then its view has asked for the dark scheme and loads nothing yet.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final answer = Completer<String?>();
      addTearDown(() => answer.complete('{}'));
      final channels = WebViewChannels(
        wheelLines: 3,
        page: (call) async =>
            call.method == 'callDevToolsProtocolMethod' ? answer.future : null,
      )..answer(tester);
      final backend = artifactBackend();
      final web = WebPageWeb(backend, windows: true);
      addTearDown(web.dispose);
      await startWithPage(
        tester,
        backend,
        web,
        frame: FakeFrame(),
        overrides: [
          themeChoiceAtStartProvider.overrideWithValue(ThemeChoice.dark),
        ],
      );

      await openLink(tester, ClaudeArtifact.url);

      expect(
        {'asked': devToolsCalls(channels), 'loads': loadsAsked(channels)},
        {
          'asked': [
            {
              'method': 'Emulation.setEmulatedMedia',
              'parameters': {
                'features': [
                  {'name': 'prefers-color-scheme', 'value': 'dark'},
                ],
              },
            },
          ],
          'loads': 0,
        },
      );
    },
  );
}
