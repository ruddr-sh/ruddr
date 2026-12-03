import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show siteLinksHandler;

import '../support/chromium.dart';

// A site's links' clicks (live.md, *Round 2: the head beside the page*;
// web-nav/p3 A): the head's keys' lines in a site's page hand the app a
// link clicked with the middle button, or with Shift, and its address, once
// the page leaves the click, none of its handlers preventing it, and the
// view then opens nothing of its own. In headless Chromium, which runs the
// lines as WebView2 does.

/// A site's page with one link, to example.com's next page, and a line of
/// words.
const withLink = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Links</title></head>
<body style="margin:0">
<a id="next" href="https://example.com/next" style="display:block;width:300px;height:60px">Next</a>
<p id="words" style="width:300px;height:60px">Example page</p>
</body></html>
''';

/// [withLink], its own script taking a Shift+click on its link, as a site's
/// own selection does, preventing it.
const takingShiftClick = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Links</title></head>
<body style="margin:0">
<a id="next" href="https://example.com/next" style="display:block;width:300px;height:60px">Next</a>
<script>
document.getElementById('next').addEventListener('click', (e) => {
  if (e.shiftKey) e.preventDefault();
});
</script>
</body></html>
''';

/// [withLink], its own script stopping its link's clicks and middle clicks
/// short of the window, as a site's handler on the link does, their default
/// left to them.
const stoppingClicks = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Links</title></head>
<body style="margin:0">
<a id="next" href="https://example.com/next" style="display:block;width:300px;height:60px">Next</a>
<script>
const next = document.getElementById('next');
for (const type of ['click', 'auxclick']) {
  next.addEventListener(type, (e) => e.stopPropagation());
}
</script>
</body></html>
''';

/// [withLink], its own script stopping its link's clicks short of the
/// window in one handler on the link, and taking a Shift+click in a second
/// one, preventing it.
const stoppingThenTakingShiftClick = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Links</title></head>
<body style="margin:0">
<a id="next" href="https://example.com/next" style="display:block;width:300px;height:60px">Next</a>
<script>
const next = document.getElementById('next');
next.addEventListener('click', (e) => e.stopPropagation());
next.addEventListener('click', (e) => { if (e.shiftKey) e.preventDefault(); });
</script>
</body></html>
''';

/// Takes the links the page's lines hand the app, in place of the app's
/// handler, for [linksHanded].
Future<void> hearLinksAsApp(ChromiumPage page) => page.evaluate('''(() => {
      window.handedLinks = [];
      window.flutter_inappwebview = {
        callHandler: (name, ...data) => { if (name === '$siteLinksHandler') window.handedLinks.push(data); },
      };
      return true;
    })()''');

/// The links the app heard from the page, each its way and address, in
/// turn.
Future<List<Object?>> linksHanded(ChromiumPage page) async =>
    await page.evaluate('window.handedLinks') as List<Object?>;

/// Where the page's element at [selector] has its middle.
Future<Offset> middleOf(ChromiumPage page, String selector) async =>
    (await page.rectOf(selector)).center;

/// What the app heard, where the page is, and how many tabs the browser
/// opened since it had [before].
Future<Map<String, Object?>> heard(ChromiumPage page, int before) async => {
  'app': await linksHanded(page),
  'page': await page.evaluate('location.protocol'),
  'tabs opened': await page.tabsOpen() - before,
};

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

  tearDownAll(() => chromium.close());

  group(
    "Given a site's page with a link, its links heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(withLink, site: true);
        await hearLinksAsApp(page);
      });

      tearDown(() => page.close());

      test(
        'when the link is middle-clicked, '
        'then the app hears it to open behind, and the page stays, opening no tab.',
        () async {
          final before = await page.tabsOpen();

          await page.middleClick(await middleOf(page, '#next'));
          await page.nextFrame();

          expect(await heard(page, before), {
            'app': [
              ['behind', 'https://example.com/next'],
            ],
            'page': 'data:',
            'tabs opened': 0,
          });
        },
      );

      test(
        'when the link is clicked with Shift, '
        'then the app hears it for a Glance, and the page stays, opening no window.',
        () async {
          final before = await page.tabsOpen();

          await page.click(await middleOf(page, '#next'), shift: true);
          await page.nextFrame();

          expect(await heard(page, before), {
            'app': [
              ['glance', 'https://example.com/next'],
            ],
            'page': 'data:',
            'tabs opened': 0,
          });
        },
      );

      test(
        'when the link is clicked, '
        'then the page goes to it, the lines leaving the click to it.',
        () async {
          final going = page.nextPage();

          await page.click(await middleOf(page, '#next'));
          final went = await going.timeout(const Duration(seconds: 10));

          expect(went, 'https://example.com/next');
        },
      );

      test('when its words, off the link, are middle-clicked, '
          'then the app hears nothing.', () async {
        await page.middleClick(await middleOf(page, '#words'));
        await page.nextFrame();

        expect(await linksHanded(page), isEmpty);
      });
    },
  );

  group(
    "Given a site's page whose own script takes a Shift+click on its link, its links heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(takingShiftClick, site: true);
        await hearLinksAsApp(page);
      });

      tearDown(() => page.close());

      test('when the link is clicked with Shift, '
          'then the app hears nothing, the page keeping the click.', () async {
        await page.click(await middleOf(page, '#next'), shift: true);
        await page.nextFrame();

        expect(await linksHanded(page), isEmpty);
      });
    },
  );

  group(
    "Given a site's page whose own script stops its link's clicks and middle clicks short of the window, its links heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(stoppingClicks, site: true);
        await hearLinksAsApp(page);
      });

      tearDown(() => page.close());

      test(
        'when the link is clicked with Shift, '
        'then the app hears nothing, and the browser opens its own tab.',
        () async {
          final before = await page.tabsOpen();

          await page.click(await middleOf(page, '#next'), shift: true);
          await page.nextFrame();

          expect(await heard(page, before), {
            'app': <Object?>[],
            'page': 'data:',
            'tabs opened': 1,
          });
        },
      );

      test(
        'when the link is middle-clicked, '
        'then the app hears nothing, and the browser opens its own tab.',
        () async {
          final before = await page.tabsOpen();

          await page.middleClick(await middleOf(page, '#next'));
          await page.nextFrame();

          expect(await heard(page, before), {
            'app': <Object?>[],
            'page': 'data:',
            'tabs opened': 1,
          });
        },
      );
    },
  );

  group(
    "Given a site's page whose own script stops its link's clicks short of the window in one handler, and takes a Shift+click in a second one, its links heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(stoppingThenTakingShiftClick, site: true);
        await hearLinksAsApp(page);
      });

      tearDown(() => page.close());

      test('when the link is clicked with Shift, '
          'then the app hears nothing, the page keeping the click.', () async {
        await page.click(await middleOf(page, '#next'), shift: true);
        await page.nextFrame();

        expect(await linksHanded(page), isEmpty);
      });
    },
  );
}
