import 'package:flutter_test/flutter_test.dart';

import '../support/chromium.dart';

// A page's title comes from its document (L286): the app's script tells
// the app the document's own title once its head is in, and again as it
// changes, and nothing before it. The view's own title, which WebView2 and
// Android give as the page's address until the document has a title, is
// never read for a page of Ruddr's. In headless Chromium, which runs the
// script as WebView2 does.

/// A page titled [title], with a tab for its state at `#head-a`, as design
/// pages draw them.
String titled(String title) =>
    '''
<!doctype html>
<html><head><meta charset="utf-8"><title>$title</title></head>
<body><div role="tablist"><a role="tab" href="#head-a">Head A</a></div>
<p>Example page</p></body></html>
''';

/// A page with no `<title>`.
const untitled = '''
<!doctype html>
<html><head><meta charset="utf-8"></head>
<body><p>Example page</p></body></html>
''';

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

  tearDownAll(() => chromium.close());

  group(
    "Given the app's script on an agent's page, the app's bridge ready at the document's start, before its head is in, as WebView2 readies it,",
    () {
      late ChromiumPage page;

      tearDown(() => page.close());

      test('when a page titled Web pages, round 2 loads, '
          'then the script tells the app that title alone.', () async {
        page = await chromium.show(titled('Web pages, round 2'), bridged: true);

        expect(await page.sent('ruddrTitle'), [
          {'title': 'Web pages, round 2'},
        ]);
      });

      test(
        "when a page titled Web pages, round 2 loads at its state's anchor, #head-a, "
        'then the script tells the app that title alone.',
        () async {
          page = await chromium.show(
            titled('Web pages, round 2'),
            bridged: true,
            at: '#head-a',
          );

          expect(await page.sent('ruddrTitle'), [
            {'title': 'Web pages, round 2'},
          ]);
        },
      );

      test(
        'when a page with no title loads, '
        "then the script tells the app an empty title alone, never the page's address.",
        () async {
          page = await chromium.show(untitled, bridged: true);

          expect(await page.sent('ruddrTitle'), [
            {'title': ''},
          ]);
        },
      );

      test(
        "when a page titled Web pages, round 2 loads and its own script titles it Web pages, round 3, "
        'then the script tells the app the first title, then the new one.',
        () async {
          page = await chromium.show(
            titled('Web pages, round 2'),
            bridged: true,
          );
          await page.evaluate("document.title = 'Web pages, round 3'");
          await page.nextFrame();

          expect(await page.sent('ruddrTitle'), [
            {'title': 'Web pages, round 2'},
            {'title': 'Web pages, round 3'},
          ]);
        },
      );
    },
  );

  group(
    "Given the app's script on an agent's page titled Web pages, round 2, loaded before the app's bridge is ready,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(titled('Web pages, round 2'));
      });

      tearDown(() => page.close());

      test('when the bridge is ready, '
          'then the script tells the app that title alone.', () async {
        await page.bridge();

        expect(await page.sent('ruddrTitle'), [
          {'title': 'Web pages, round 2'},
        ]);
      });
    },
  );
}
