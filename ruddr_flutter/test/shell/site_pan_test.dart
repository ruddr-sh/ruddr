import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/chromium.dart';

// A touchpad's pan on a site, in headless Chromium, which runs it as
// WebView2 does: the function the app sends for each pan (sitePan), which
// tells where the scroller it moved is, and with that told back, moves the
// same one for the rest of the gesture, as Edge keeps a gesture's scroller
// until the fingers lift (L106).

/// A site with a box 200 points high that scrolls, 100 points from the
/// top of a page that scrolls too.
const site = '''
<!doctype html>
<body style="margin: 0">
  <div style="height: 3000px">
    <div id="box" style="margin-top: 100px; height: 200px; overflow: auto">
      <div style="height: 1000px"></div>
    </div>
  </div>
</body>
''';

/// Runs one pan of [dy] points down at [x], [y] in [page], as the app
/// calls the plugin's function, with [latched] what the gesture's pans
/// told so far; gives what the page tells back.
Future<Object?> pan(
  ChromiumPage page, {
  required double x,
  required double y,
  required double dy,
  required Map<String, Object?> latched,
}) => page.evaluate(
  '(async (x, y, dx, dy, latched) => {$sitePan})'
  '($x, $y, 0, $dy, ${jsonEncode(latched)})',
);

/// How far the box and the page have scrolled down.
Future<(num, num)> scrolledOf(ChromiumPage page) async {
  final read =
      await page.evaluate(
            '[document.getElementById("box").scrollTop, '
            'document.scrollingElement.scrollTop]',
          )
          as List<Object?>;
  return (read[0]! as num, read[1]! as num);
}

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

  tearDownAll(() => chromium.close());

  group('Given a site whose box under the fingers scrolls,', () {
    late ChromiumPage page;

    setUpAll(() async => page = await chromium.show(site));

    tearDownAll(() => page.close());

    group(
      "when a gesture's first pan of 50 points down comes over the box,",
      () {
        late Object? told;
        late (num, num) scrolled;

        setUpAll(() async {
          told = await pan(page, x: 400, y: 200, dy: 50, latched: {});
          scrolled = await scrolledOf(page);
        });

        test('then the box scrolls 50 points and the page none.', () {
          expect(scrolled, (50, 0));
        });

        test(
          "then the page tells where the box is, by its parents' children.",
          () {
            expect(told, {
              'y': [1, 0, 0],
            });
          },
        );
      },
    );
  });

  test('Given a site whose box a gesture scrolls, '
      "when the gesture's next pan of 30 points down comes over the page "
      'outside the box, with where the box is, '
      'then the box scrolls on and the page none.', () async {
    final page = await chromium.show(site);
    addTearDown(page.close);
    await pan(page, x: 400, y: 200, dy: 50, latched: {});

    await pan(
      page,
      x: 400,
      y: 500,
      dy: 30,
      latched: {
        'y': [1, 0, 0],
      },
    );

    expect(await scrolledOf(page), (80, 0));
  });
}
