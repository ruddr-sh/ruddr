import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show siteKeysHandler;

import '../support/chromium.dart';

// Ctrl+T in an agent's page (live.md, *A new page*; A109): the app's
// script hands it to the app, as a site's page hands it the head's keys,
// and the page never sees it. In headless Chromium, which runs the script
// as WebView2 does.

/// A page with a line of words, whose own script counts the keys it hears.
const countingKeys = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Keys</title></head>
<body><p>Example page</p>
<script>
window.keysHeard = 0;
addEventListener('keydown', () => { window.keysHeard++; });
</script>
</body></html>
''';

/// Takes the keys the page's script hands the app, in place of the app's
/// handler, for [keysHanded].
Future<void> hearKeysAsApp(ChromiumPage page) => page.evaluate('''(() => {
      window.handedKeys = [];
      window.flutter_inappwebview = {
        callHandler: (name, data) => { if (name === '$siteKeysHandler') window.handedKeys.push(data); },
      };
      return true;
    })()''');

/// The keys the app heard from the page, in turn.
Future<List<Object?>> keysHanded(ChromiumPage page) async =>
    await page.evaluate('window.handedKeys') as List<Object?>;

/// How many keys the page's own script heard.
Future<int> keysHeardByPage(ChromiumPage page) async =>
    await page.evaluate('window.keysHeard') as int;

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

  tearDownAll(() => chromium.close());

  group(
    "Given an agent's page with the app's script, its keys heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(countingKeys);
        await hearKeysAsApp(page);
      });

      tearDown(() => page.close());

      group('when Ctrl+T is pressed in it,', () {
        setUp(() => page.pressLetter('t', ctrl: true));

        test("then the app hears the new page's key.", () async {
          expect(await keysHanded(page), ['t']);
        });

        test("then the page's own script hears no key.", () async {
          expect(await keysHeardByPage(page), 0);
        });
      });

      group('when T is pressed in it without Ctrl,', () {
        setUp(() => page.pressLetter('t'));

        test('then the app hears no key.', () async {
          expect(await keysHanded(page), isEmpty);
        });

        test("then the page's own script hears it.", () async {
          expect(await keysHeardByPage(page), 1);
        });
      });
    },
  );
}
