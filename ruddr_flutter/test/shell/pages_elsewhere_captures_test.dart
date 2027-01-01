import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/linux_web_kit.dart';

import '../support/app.dart' show FakeFrame;
import '../support/captures.dart';
import '../support/links.dart';
import '../support/linux_web_kit.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';
import 'pages_elsewhere_test.dart' show site, ubuntu;
import 'waits_for_test.dart' show faceSays;

// Captures of a page's and a site's place on a Linux that has the app draw
// none (A485), for the coordinator to hold to design page 104, *On Linux*.

/// Starts the app on Design pages' chat in the [brightness] theme, on a Linux
/// that [refuses] a page.
Future<void> start(
  WidgetTester tester, {
  required Brightness brightness,
  required PagesRefused refuses,
}) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(
    tester,
    PagesPage.backend(view: PagesPage.v1),
    FakePageWeb(),
    frame: FakeFrame(),
    overrides: [
      linuxWebKitProvider.overrideWithValue(FakeLinuxWebKit(refuses: refuses)),
      OpenedLinks().override,
    ],
  );
}

void main() {
  testWidgets('Given an Ubuntu that refuses Ruddr a sandbox, '
      'when a page opens in the light theme and the window is captured, '
      'then the capture holds the words and the command in its place.', (
    tester,
  ) async {
    await start(tester, brightness: Brightness.light, refuses: ubuntu);

    await openPageIn(tester);
    await captureWindow(tester, 'page-elsewhere-ubuntu.light');

    expect(faceSays('Opened in your browser'), findsOneWidget);
  });

  testWidgets('Given an Ubuntu that refuses Ruddr a sandbox, '
      'when a page opens in the dark theme and the window is captured, '
      'then the capture holds the words and the command in its place.', (
    tester,
  ) async {
    await start(tester, brightness: Brightness.dark, refuses: ubuntu);

    await openPageIn(tester);
    await captureWindow(tester, 'page-elsewhere-ubuntu.dark');

    expect(faceSays('Opened in your browser'), findsOneWidget);
  });

  testWidgets('Given a Linux with neither bubblewrap nor xdg-dbus-proxy, '
      'when a site opens and the window is captured, '
      'then the capture holds both names in its place.', (tester) async {
    await start(
      tester,
      brightness: Brightness.light,
      refuses: const PagesLack([
        'bubblewrap',
        'xdg-dbus-proxy',
      ], command: 'sudo apt-get install bubblewrap xdg-dbus-proxy'),
    );

    await openLink(tester, site);
    await captureWindow(tester, 'site-elsewhere-lacks.light');

    expect(faceSays('Opened in your browser'), findsOneWidget);
  });

  testWidgets('Given a Linux that refuses the sandbox for no known reason, '
      'when a page opens and the window is captured, '
      'then the capture holds its words alone in its place.', (tester) async {
    await start(
      tester,
      brightness: Brightness.light,
      refuses: const PagesNotHere(),
    );

    await openPageIn(tester);
    await captureWindow(tester, 'page-elsewhere-refused.light');

    expect(faceSays('Opened in your browser'), findsOneWidget);
  });
}
