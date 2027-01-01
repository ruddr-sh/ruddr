import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart' show Brightness;
import 'package:ruddr_flutter/src/shell/page_web.dart' show siteGround;

import '../support/chromium.dart';

// What a page tells of its ground (L765; motion.md, *Side panel*): the one
// colour its document paints behind all it holds, in a browser, as WebView2
// runs the app's script. What the panel does with it is page_ground_test's.

/// A page whose own styles are [css], a line of words on it.
String _page(String css) =>
    '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Tides</title><style>$css</style></head>
<body><p>High water at 14:31.</p></body></html>
''';

/// The grounds [page] told the app, in turn: each its red, green and blue.
Future<List<Object?>> _told(ChromiumPage page) async => [
  for (final told in await page.sent('ruddrGround'))
    (told! as Map<String, Object?>)['ground'],
];

/// Waits until [page] has told [times] grounds.
Future<void> _untilTold(ChromiumPage page, {required int times}) => page.until(
  'window.__sent.filter(([name]) => name === "ruddrGround").length >= $times',
  what: 'its ground told $times times',
);

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

  test('Given a page whose root is painted navy, and its body white, '
      'when it is in, '
      "then it tells navy, as a browser takes the root's.", () async {
    final page = await chromium.show(
      _page('html { background: #123456 } body { background: #ffffff }'),
      bridged: true,
    );
    await _untilTold(page, times: 1);

    expect(await _told(page), [
      [0x12, 0x34, 0x56],
    ]);
  });

  test('Given a page whose body alone is painted navy, '
      'when it is in, '
      'then it tells navy.', () async {
    final page = await chromium.show(
      _page('body { background: rgb(18 52 86) }'),
      bridged: true,
    );
    await _untilTold(page, times: 1);

    expect(await _told(page), [
      [0x12, 0x34, 0x56],
    ]);
  });

  test('Given a page that paints no ground, '
      'when it is in, '
      'then it tells that it has none.', () async {
    final page = await chromium.show(_page(''), bridged: true);
    await _untilTold(page, times: 1);

    expect(await _told(page), [null]);
  });

  test('Given a page whose body is painted from navy to white, '
      'when it is in, '
      'then it tells that it has none.', () async {
    final page = await chromium.show(
      _page('body { background: linear-gradient(#123456, #ffffff) }'),
      bridged: true,
    );
    await _untilTold(page, times: 1);

    expect(await _told(page), [null]);
  });

  test('Given a page that fades from white to navy as its theme turns dark, '
      'when it takes the dark theme, '
      'then it tells navy last, once it has faded.', () async {
    final page = await chromium.show(
      _page('''
body { background: #ffffff; transition: background-color 200ms }
@media (prefers-color-scheme: dark) { body { background: #123456 } }
'''),
      bridged: true,
    );
    await _untilTold(page, times: 1);

    await page.takeScheme(Brightness.dark);
    await _untilTold(page, times: 2);

    expect(await _told(page), [
      [0xff, 0xff, 0xff],
      [0x12, 0x34, 0x56],
    ]);
  });

  test('Given a page with a switch of its own for its dark theme, '
      'when it is switched, '
      'then it tells its dark ground.', () async {
    final page = await chromium.show(
      _page('''
body { background: #ffffff }
[data-theme=dark] body { background: #123456 }
'''),
      bridged: true,
    );
    await _untilTold(page, times: 1);

    await page.evaluate('document.documentElement.dataset.theme = "dark"');
    await _untilTold(page, times: 2);

    expect(await _told(page), [
      [0xff, 0xff, 0xff],
      [0x12, 0x34, 0x56],
    ]);
  });

  test("Given a site's page whose body is painted navy, "
      'when the app reads its ground, '
      'then it is navy.', () async {
    final page = await chromium.show(
      _page('body { background: #123456 }'),
      site: true,
    );

    final read = await page.evaluate(
      '(async (turned) => { $siteGround })(false)',
    );

    expect(read, [0x12, 0x34, 0x56]);
  });
}
