import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/chromium.dart';
import 'site_links_test.dart' show hearLinksAsApp, heard, linksHanded, middleOf;

// A link on a page of Ruddr's (live.md, *A link on a page*; A727): the page's
// script hands the app a click on it, a middle click and a Shift+click, once
// the page and a note leave them, and the page stays, its own parts reached in
// it as before. A form that sends elsewhere asks for a window of its own. In
// headless Chromium, which runs the script as WebView2 does.

/// A page of an agent's: a link to example.com's next page, the same asking
/// for a window, one to a part of it, a word off any link, and a form that
/// sends to example.com.
const agentsPage = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Boats</title></head>
<body style="margin:0">
<a id="next" href="https://example.com/next" style="display:block;width:300px;height:60px">Next</a>
<a id="apart" target="_blank" href="https://example.com/apart" style="display:block;width:300px;height:60px">Apart</a>
<a id="part" href="#timetable" style="display:block;width:300px;height:60px">Timetable</a>
<form id="form" action="https://example.com/search" method="post">
<button id="send" name="q" value="boats" style="width:300px;height:60px">Send</button>
</form>
</body></html>
''';

/// [agentsPage]'s link to the next page, its own script taking its clicks, as
/// a page that shows it itself does, preventing them.
const takingClicks = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Boats</title></head>
<body style="margin:0">
<a id="next" href="https://example.com/next" style="display:block;width:300px;height:60px">Next</a>
<script>
document.getElementById('next').addEventListener('click', (e) => e.preventDefault());
</script>
</body></html>
''';

void main() {
  late Chromium chromium;

  setUpAll(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    chromium = await Chromium.start(pixelRatio: 1);
  });

  tearDownAll(() => debugDefaultTargetPlatformOverride = null);

  group(
    "Given an agent's page on the desktop, its links heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(agentsPage);
        await hearLinksAsApp(page);
      });

      tearDown(() => page.close());

      test(
        'when its link is clicked, '
        'then the app hears it to open in front, and the page stays.',
        () async {
          final before = await page.tabsOpen();

          await page.click(await middleOf(page, '#next'));
          await page.nextFrame();

          expect(await heard(page, before), {
            'app': [
              ['front', 'https://example.com/next'],
            ],
            'page': 'data:',
            'tabs opened': 0,
          });
        },
      );

      test(
        'when its link is middle-clicked, '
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
        'when its link is clicked with Shift, '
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
        'when its link is clicked with Ctrl, '
        'then the app hears no link, the click a note, and the page stays.',
        () async {
          final before = await page.tabsOpen();

          await page.click(await middleOf(page, '#next'), ctrl: true);
          await page.nextFrame();

          expect(await heard(page, before), {
            'app': <Object?>[],
            'page': 'data:',
            'tabs opened': 0,
          });
        },
      );

      test(
        'when its link to _blank is clicked, '
        'then the app hears no link, the page asking for a window of its own.',
        () async {
          final before = await page.tabsOpen();
          final opening = page.nextTab();

          await page.click(await middleOf(page, '#apart'));
          await opening.timeout(const Duration(seconds: 10));

          expect(await heard(page, before), {
            'app': <Object?>[],
            'page': 'data:',
            'tabs opened': 1,
          });
        },
      );

      test('when its form that sends elsewhere is sent by its button, '
          'then it goes in a window of its own, and the page stays.', () async {
        final before = await page.tabsOpen();
        final opening = page.nextTab();

        await page.click(await middleOf(page, '#send'));
        await opening.timeout(const Duration(seconds: 10));

        expect(await heard(page, before), {
          'app': <Object?>[],
          'page': 'data:',
          'tabs opened': 1,
        });
      });

      test('when its script clicks its link itself, '
          "then the app hears nothing from the page's lines.", () async {
        final handed = await page.evaluate(
          "(() => { document.getElementById('next').click(); return window.handedLinks.length; })()",
        );

        expect(handed, 0);
      });
    },
  );

  group(
    "Given an agent's page on the desktop, served from its address as the app serves it, its links heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(agentsPage, served: true);
        await hearLinksAsApp(page);
      });

      tearDown(() => page.close());

      test(
        'when its link to a part of it is clicked, '
        'then the page goes to that part, and the app hears no link.',
        () async {
          await page.click(await middleOf(page, '#part'));
          await page.nextFrame();

          expect(
            (
              at: await page.evaluate('location.hash'),
              app: (await linksHanded(page)).length,
            ),
            (at: '#timetable', app: 0),
          );
        },
      );
    },
  );

  group(
    "Given an agent's page on the desktop whose own script takes its link's clicks,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(takingClicks);
        await hearLinksAsApp(page);
      });

      tearDown(() => page.close());

      test('when the link is clicked, '
          'then the app hears nothing, the page keeping the click.', () async {
        await page.click(await middleOf(page, '#next'));
        await page.nextFrame();

        expect(await linksHanded(page), isEmpty);
      });
    },
  );

  group(
    "Given an agent's page on an iPhone, whose WebKit can't say whether a press began a move, its links heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        page = await chromium.show(agentsPage, mobile: true);
        await hearLinksAsApp(page);
      });

      tearDown(() async {
        await page.close();
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      });

      test('when its script clicks its link itself, '
          'then the app hears nothing, and the page stays.', () async {
        final before = await page.tabsOpen();

        await page.evaluate(
          "(() => { document.getElementById('next').click(); return true; })()",
        );
        await page.nextFrame();

        expect(await heard(page, before), {
          'app': <Object?>[],
          'page': 'data:',
          'tabs opened': 0,
        });
      });

      test(
        'when its link is clicked, '
        'then the app hears it to open in front, and the page stays.',
        () async {
          final before = await page.tabsOpen();

          await page.click(await middleOf(page, '#next'));
          await page.nextFrame();

          expect(await heard(page, before), {
            'app': [
              ['front', 'https://example.com/next'],
            ],
            'page': 'data:',
            'tabs opened': 0,
          });
        },
      );
    },
  );

  group(
    "Given an agent's page on the phone, its links heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        page = await chromium.show(agentsPage, mobile: true);
        await hearLinksAsApp(page);
      });

      tearDown(() async {
        await page.close();
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      });

      test('when its link to _blank is clicked, '
          'then the app hears it to open in front, the phone giving no windows, '
          'and the page stays.', () async {
        final before = await page.tabsOpen();

        await page.click(await middleOf(page, '#apart'));
        await page.nextFrame();

        expect(await heard(page, before), {
          'app': [
            ['front', 'https://example.com/apart'],
          ],
          'page': 'data:',
          'tabs opened': 0,
        });
      });

      test('when its form that posts elsewhere is sent by its button, '
          'then it goes nowhere, and the page stays.', () async {
        final before = await page.tabsOpen();

        await page.click(await middleOf(page, '#send'));
        await page.nextFrame();

        expect(await heard(page, before), {
          'app': <Object?>[],
          'page': 'data:',
          'tabs opened': 0,
        });
      });
    },
  );
}
