import 'package:flutter_test/flutter_test.dart';

import '../support/chromium.dart';

// The wheel over a page's margin (the owner, 2026-11-14 00:35: "Scroll on
// the margin panel is slower than on the page; it should match speed.";
// L113), in headless Chromium, which runs the app's script as WebView2
// does: each notch the margin sends scrolls the page as far as Edge's does,
// a notch coming while the last still glides going on from where that one
// takes the page, as the wheel over the page does. A probe of WebView2 on
// Windows, at the owner's five lines a notch, found a notch over the page
// and one over the margin easing alike, 166 pixels in 177 ms, but five
// quick ones over the page went 834 pixels and over the margin 262 to 315.

/// A page 5,000 pixels tall.
const tall =
    '<!doctype html><body style="margin: 0">'
    '<div style="height: 5000px"></div></body>';

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

  tearDownAll(() => chromium.close());

  test('Given a page 5,000 pixels tall at its top, '
      'when the margin sends five notches of 166 pixels, 40 ms apart, '
      'then the page goes 830 pixels down once it stands.', () async {
    final page = await chromium.show(tall);
    addTearDown(page.close);

    await page.evaluate('''new Promise((done) => {
      let sent = 0;
      const notch = () => {
        __ruddr.scrollDown(166, true);
        if (++sent < 5) setTimeout(notch, 40);
        else setTimeout(done, 1500);
      };
      notch();
    })''');

    expect(await page.evaluate('scrollY'), 830);
  });
}
