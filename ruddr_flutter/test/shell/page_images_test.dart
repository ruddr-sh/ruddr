import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell.dart';

import '../support/chromium.dart';

// An agent's page's images load as the page does, never lazily as you
// scroll near them (L177): one with no size given, loaded mid-scroll, moved
// all under it by its height, the margin's cards with it. In headless
// Chromium, which runs the app's script as WebView2 does.

/// A tall capture, 400 by 2600, as the page's image.
final tallCapture = base64Encode(
  utf8.encode(
    '<svg xmlns="http://www.w3.org/2000/svg" width="400" height="2600">'
    '<rect width="400" height="2600" fill="#ddd"/></svg>',
  ),
);

/// A page whose capture, lazy and with no size given, stands far under its
/// first window, and a paragraph under it.
final lazyCapturePage =
    '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Captures</title></head>
<body>
<p>The first screen of the page, all words.</p>
<div style="height: 5000px"></div>
<img id="capture" loading="lazy" src="data:image/svg+xml;base64,$tallCapture" alt="">
<p id="under">What the capture shows.</p>
</body></html>
''';

/// The height the page's capture stands at, once it loaded or a second
/// passed without.
Future<Object?> captureHeight(ChromiumPage page) => page.evaluate('''(() => {
      const img = document.getElementById('capture');
      if (img.complete && img.naturalWidth > 0) return img.getBoundingClientRect().height;
      return new Promise((done) => {
        img.addEventListener('load', () => done(img.getBoundingClientRect().height));
        setTimeout(() => done(img.getBoundingClientRect().height), 1000);
      });
    })()''');

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: Shell.zoom));

  tearDownAll(() => chromium.close());

  group(
    'Given a page whose capture, lazy and with no size given, stands far under its first window,',
    () {
      late ChromiumPage page;

      setUp(() async => page = await chromium.show(lazyCapturePage));

      tearDown(() => page.close());

      test('when the page has loaded, with nothing scrolled, '
          'then its capture stands at its full height, 2600.', () async {
        final height = await captureHeight(page);

        expect(height, 2600);
      });
    },
  );
}
