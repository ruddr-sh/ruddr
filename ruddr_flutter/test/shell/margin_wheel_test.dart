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
//
// A flick over the margin flies the page on after it, until the page's own
// next touch or wheel, which only the page hears (A694).

/// A page 5,000 pixels tall.
const tall =
    '<!doctype html><body style="margin: 0">'
    '<div style="height: 5000px"></div></body>';

/// Where on [page] its reader's hand is.
const hand = Offset(400, 300);

/// Flies [page], at its top, on 3,000 pixels down, as a flick over the margin
/// does, and waits until it's under way; from then on, the page tells where it
/// stood as [event] next came to it, as `cameAt`.
Future<void> flies(ChromiumPage page, {required String event}) async {
  await page.evaluate('''(() => {
    addEventListener('$event', () => { window.cameAt = scrollY; }, { once: true, passive: true });
    __ruddr.flyOn(3000, 2000);
  })()''');
  await page.until('scrollY > 100', what: 'the page to fly on');
}

/// How far down [page] stands, once it has stood ten frames.
Future<num> stands(ChromiumPage page) async =>
    await page.evaluate('''new Promise((done) => {
      let at = scrollY, still = 0;
      const look = () => {
        still = scrollY === at ? still + 1 : 0;
        at = scrollY;
        still < 10 ? requestAnimationFrame(look) : done(at);
      };
      requestAnimationFrame(look);
    })''')
        as num;

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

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

  test('Given a page 5,000 pixels tall at its top, '
      'when a flick over the margin flies it on 3,000 pixels, '
      'then it stands 3,000 pixels down.', () async {
    final page = await chromium.show(tall);
    addTearDown(page.close);

    await flies(page, event: 'pointerdown');
    final at = await stands(page);

    expect(at, 3000);
  });

  test('Given a page 5,000 pixels tall that a flick over the margin flies on, '
      'when a finger comes down on it, '
      'then it stands where the finger met it.', () async {
    final page = await chromium.show(tall);
    addTearDown(page.close);
    await flies(page, event: 'pointerdown');

    await page.fingerDown(hand);
    final at = await stands(page);

    expect(at, await page.evaluate('cameAt'));
  });

  test('Given a page 5,000 pixels tall that a flick over the margin flies on, '
      'when the wheel turns back up over the page, '
      'then it goes back up from where the wheel met it.', () async {
    final page = await chromium.show(tall);
    addTearDown(page.close);
    await flies(page, event: 'wheel');

    await page.turnWheel(hand, -100);
    await page.until('window.cameAt > scrollY', what: 'the wheel to turn it');
    final at = await stands(page);

    expect(at, lessThan(await page.evaluate('cameAt') as num));
  });
}
