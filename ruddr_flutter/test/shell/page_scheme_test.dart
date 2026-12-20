import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';

import '../support/chromium.dart';

// A page's view draws in the app's theme, not the system's (navigation.md,
// *Ctrl+Shift+L turns the theme*; A371): on WebView2, DevTools' emulated
// media, as the app puts it on the view. In headless Chromium, which
// WebView2 is.

/// A page whose ground follows `prefers-color-scheme`, as the kit's does.
const followsTheScheme = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Scheme</title>
<style>
:root { background: rgb(255, 255, 255); }
@media (prefers-color-scheme: dark) { :root { background: rgb(0, 0, 0); } }
</style></head>
<body><p>Example page</p></body></html>
''';

/// The page's ground, as CSS computes it.
Future<Object?> groundOf(ChromiumPage page) =>
    page.evaluate('getComputedStyle(document.documentElement).backgroundColor');

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

  tearDownAll(() => chromium.close());

  group(
    'Given a page whose ground follows its scheme, shown under a light system,',
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(followsTheScheme);
      });

      tearDown(() => page.close());

      test("when the dark theme's scheme is put on its view, "
          'then the page draws its dark ground.', () async {
        await page.takeScheme(Brightness.dark);

        expect(await groundOf(page), 'rgb(0, 0, 0)');
      });
    },
  );

  group(
    'Given a page whose ground follows its scheme, shown under a dark system,',
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(followsTheScheme, dark: true);
      });

      tearDown(() => page.close());

      test("when the light theme's scheme is put on its view, "
          'then the page draws its light ground.', () async {
        await page.takeScheme(Brightness.light);

        expect(await groundOf(page), 'rgb(255, 255, 255)');
      });
    },
  );
}
