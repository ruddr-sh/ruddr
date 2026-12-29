import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart'
    show SiteKey, siteKeysHandler;

import '../support/chromium.dart';

// The window's keys in a page's view (navigation.md, *Doors, menus and
// keys*, rule 5; live.md, *A new page*; A109, A112): the app's script hands
// them to the app, as a site's page hands it the head's keys, and the page
// never sees them; Escape goes to the app only once the page leaves it, and
// Ctrl+F stays the page's, and Ctrl+Enter too: no page hands the app Send
// notes, nor can its script raise it (A205). The script tells the app
// whether one of the page's fields has the cursor, which keeps Ctrl+Enter
// from the app's Send notes (L355). In headless Chromium, which
// runs the script as WebView2 does.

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

/// A page whose own script takes Escape, preventing its keydown.
const takingEscape = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Keys</title></head>
<body><p>Example page</p>
<script>
addEventListener('keydown', (e) => { if (e.key === 'Escape') e.preventDefault(); });
</script>
</body></html>
''';

/// A page whose own script opens something of its own on Ctrl+K, preventing
/// its keydown, and counts the times it did.
const takingCtrlK = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Keys</title></head>
<body><p>Example page</p>
<script>
window.keysHeard = 0;
document.addEventListener('keydown', (e) => {
  if (e.ctrlKey && e.key === 'k') { e.preventDefault(); window.keysHeard++; }
});
</script>
</body></html>
''';

/// A page whose own script takes Ctrl+K, stopping it there, and counts the
/// times it did.
const stoppingCtrlK = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Keys</title></head>
<body><p>Example page</p>
<script>
window.keysHeard = 0;
document.addEventListener('keydown', (e) => {
  if (e.ctrlKey && e.key === 'k') { e.stopPropagation(); window.keysHeard++; }
});
</script>
</body></html>
''';

/// A page with a dialog of its own open, modal, which Escape closes.
const withDialog = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Keys</title></head>
<body><dialog id="d"><p>Example dialog</p></dialog>
<script>document.getElementById('d').showModal();</script>
</body></html>
''';

/// A page with a textarea of its own, and a line of words beside it.
const withTextarea = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Keys</title></head>
<body><p id="words">Example page</p><textarea id="box"></textarea></body></html>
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

/// What the app and the page heard of the keys pressed.
Future<Map<String, Object?>> heard(ChromiumPage page) async => {
  'app': await keysHanded(page),
  'page': await keysHeardByPage(page),
};

/// Presses Ctrl+Enter in [page].
Future<void> pressCtrlEnter(ChromiumPage page) =>
    page.pressKey('Enter', code: 'Enter', keyCode: 13, ctrl: true);

/// Presses Ctrl+Shift+L in [page].
Future<void> pressCtrlShiftL(ChromiumPage page) =>
    page.pressKey('L', code: 'KeyL', keyCode: 76, ctrl: true, shift: true);

/// Presses Ctrl+/ in [page].
Future<void> pressCtrlSlash(ChromiumPage page) =>
    page.pressKey('/', code: 'Slash', keyCode: 191, ctrl: true);

/// Presses Escape in [page], and waits for the page to have had it.
Future<void> pressEscape(ChromiumPage page) async {
  await page.pressKey('Escape', code: 'Escape', keyCode: 27);
  await page.nextFrame();
}

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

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

      test('when Ctrl+Shift+N is pressed in it, '
          "then the app hears the note's key, and the page none.", () async {
        await page.pressKey(
          'N',
          code: 'KeyN',
          keyCode: 78,
          ctrl: true,
          shift: true,
        );

        expect(await heard(page), {
          'app': ['note'],
          'page': 0,
        });
      });

      test(
        'when Ctrl+Shift+` is pressed in it, '
        "then the app hears the new terminal's key, and the page none (terminal/p5 D).",
        () async {
          await page.pressKey(
            '~',
            code: 'Backquote',
            keyCode: 192,
            ctrl: true,
            shift: true,
          );

          expect(await heard(page), {
            'app': ['new terminal'],
            'page': 0,
          });
        },
      );

      test(
        'when Ctrl+` is pressed in it, '
        "then the app hears the agent's terminal's key, and the page none (terminal/p5 D).",
        () async {
          await page.pressKey('`', code: 'Backquote', keyCode: 192, ctrl: true);

          expect(await heard(page), {
            'app': ['terminal'],
            'page': 0,
          });
        },
      );

      test(
        'when Ctrl+N is pressed in it, '
        "then the app hears the new chat's key, and the page none.",
        () async {
          await page.pressLetter('n', ctrl: true);

          expect(await heard(page), {
            'app': ['n'],
            'page': 0,
          });
        },
      );

      test(
        'when Ctrl+K is pressed in it, '
        "then the app hears Find a chat's key, and the page none (small-r7/p2 A).",
        () async {
          await page.pressLetter('k', ctrl: true);

          expect(await heard(page), {
            'app': ['k'],
            'page': 0,
          });
        },
      );

      test('when F2 is pressed in it, '
          "then the app hears Rename's key, and the page none.", () async {
        await page.pressKey('F2', code: 'F2', keyCode: 113);

        expect(await heard(page), {
          'app': ['f2'],
          'page': 0,
        });
      });

      test(
        'when Ctrl+1 is pressed in it, '
        "then the app hears the Pages door's key, and the page none.",
        () async {
          await page.pressKey('1', code: 'Digit1', keyCode: 49, ctrl: true);

          expect(await heard(page), {
            'app': ['1'],
            'page': 0,
          });
        },
      );

      test("when the page's own script raises Ctrl+Enter, "
          'then the app hears no key.', () async {
        await page.evaluate(
          "dispatchEvent(new KeyboardEvent('keydown', "
          "{key: 'Enter', code: 'Enter', ctrlKey: true, bubbles: true})), true",
        );

        expect(await keysHanded(page), isEmpty);
      });

      test('when Ctrl+F is pressed in it, '
          'then the page hears it, and the app none.', () async {
        await page.pressLetter('f', ctrl: true);

        expect(await heard(page), {'app': <Object?>[], 'page': 1});
      });

      test('when Ctrl+Enter is pressed in it, '
          'then the page hears it, and the app none.', () async {
        await pressCtrlEnter(page);

        expect(await heard(page), {'app': <Object?>[], 'page': 1});
      });

      test(
        'when Escape is pressed in it, '
        'then the page hears it, and the app too, the page leaving it.',
        () async {
          await pressEscape(page);

          expect(await heard(page), {
            'app': ['escape'],
            'page': 1,
          });
        },
      );
    },
  );

  group(
    "Given an agent's page with the app's script on Windows, its keys heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        page = await chromium.show(countingKeys);
        await hearKeysAsApp(page);
      });

      tearDown(() async {
        debugDefaultTargetPlatformOverride = null;
        await page.close();
      });

      test(
        "when Ctrl+' is pressed in it, the key left of 1 on a Brazilian keyboard, "
        "then the app hears the agent's terminal's key, and the page none.",
        () async {
          await page.pressKey("'", code: 'Backquote', keyCode: 192, ctrl: true);

          expect(await heard(page), {
            'app': ['terminal'],
            'page': 0,
          });
        },
      );

      test(
        'when Ctrl+/ is pressed in it on a Brazilian keyboard, whose / is beside the right Shift, '
        "then the app hears Keys' key, and the page none.",
        () async {
          await page.pressKey('/', code: 'IntlRo', keyCode: 193, ctrl: true);

          expect(await heard(page), {
            'app': ['/'],
            'page': 0,
          });
        },
      );

      test(
        'when Ctrl+Shift+7, which types / on a German keyboard, is pressed in it, '
        "then the app hears Keys' key, and the page none.",
        () async {
          await page.pressKey(
            '/',
            code: 'Digit7',
            keyCode: 55,
            ctrl: true,
            shift: true,
          );

          expect(await heard(page), {
            'app': ['/'],
            'page': 0,
          });
        },
      );

      test('when Ctrl+Shift+/, which types ?, is pressed in it, '
          "then the app hears Keys' key, and the page none.", () async {
        await page.pressKey(
          '?',
          code: 'Slash',
          keyCode: 191,
          ctrl: true,
          shift: true,
        );

        expect(await heard(page), {
          'app': ['/'],
          'page': 0,
        });
      });

      test(
        'when Ctrl+Shift+L is pressed in it, '
        "then the app hears the theme's key, and the page none (navigation.md, *Ctrl+Shift+L turns the theme*).",
        () async {
          await pressCtrlShiftL(page);

          expect(await heard(page), {
            'app': ['theme'],
            'page': 0,
          });
        },
      );

      test('when Ctrl+/ is pressed in it, '
          "then the app hears Keys' key, and the page none (A394).", () async {
        await pressCtrlSlash(page);

        expect(await heard(page), {
          'app': ['/'],
          'page': 0,
        });
      });
    },
  );

  group(
    "Given an agent's page with the app's script on Android, its keys heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        page = await chromium.show(countingKeys);
        await hearKeysAsApp(page);
      });

      tearDown(() async {
        debugDefaultTargetPlatformOverride = null;
        await page.close();
      });

      test(
        'when Ctrl+Shift+L is pressed in it, '
        "then the page hears it, and the app no key, Android's theme being the system's.",
        () async {
          await pressCtrlShiftL(page);

          expect(await heard(page), {'app': <Object?>[], 'page': 1});
        },
      );

      test(
        'when Ctrl+/ is pressed in it, '
        "then the page hears it, and the app no key, the phone's app having no Keys (A394).",
        () async {
          await pressCtrlSlash(page);

          expect(await heard(page), {'app': <Object?>[], 'page': 1});
        },
      );
    },
  );

  test(
    "Given the keys a page's script can hand the app by their codes, "
    "when it hands 'enter', as Ctrl+Enter's would be, "
    'then the app reads no key in it, Send notes being no key of a page.',
    () {
      expect(SiteKey.of('enter'), isNull);
    },
  );

  group(
    "Given an agent's page that takes Escape itself, its keys heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(takingEscape);
        await hearKeysAsApp(page);
      });

      tearDown(() => page.close());

      test('when Escape is pressed in it, '
          'then the app hears no key.', () async {
        await pressEscape(page);

        expect(await keysHanded(page), isEmpty);
      });
    },
  );

  group(
    "Given a site's page with its own dialog open, the window's keys heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(withDialog, site: true);
        await hearKeysAsApp(page);
      });

      tearDown(() => page.close());

      test('when Escape is pressed in it, '
          'then its dialog closes, and the app hears no key.', () async {
        await pressEscape(page);

        expect(
          {
            'open': await page.evaluate("document.getElementById('d').open"),
            'app': await keysHanded(page),
          },
          {'open': false, 'app': <Object?>[]},
        );
      });
    },
  );

  group(
    "Given a site's page, the window's keys heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(countingKeys, site: true);
        await hearKeysAsApp(page);
      });

      tearDown(() => page.close());

      test(
        'when Ctrl+L and Ctrl+W are pressed in it, '
        "then the app hears its head's two keys, and the page none.",
        () async {
          await page.pressLetter('l', ctrl: true);
          await page.pressLetter('w', ctrl: true);

          expect(await heard(page), {
            'app': ['l', 'w'],
            'page': 0,
          });
        },
      );

      test(
        'when Ctrl+K is pressed in it, '
        "then the page hears it, and the app Find a chat's key, the page leaving it (small-r7/p2 A).",
        () async {
          await page.pressLetter('k', ctrl: true);

          expect(await heard(page), {
            'app': ['k'],
            'page': 1,
          });
        },
      );

      test('when K is pressed in it without Ctrl, '
          'then the page hears it, and the app none.', () async {
        await page.pressLetter('k');

        expect(await heard(page), {'app': <Object?>[], 'page': 1});
      });

      test('when Escape is pressed in it, '
          'then the app hears it, the page leaving it.', () async {
        await pressEscape(page);

        expect(await keysHanded(page), ['escape']);
      });

      test('when Ctrl+Enter is pressed in it, '
          'then the page hears it, and the app none.', () async {
        await pressCtrlEnter(page);

        expect(await heard(page), {'app': <Object?>[], 'page': 1});
      });
    },
  );

  test(
    "Given a site that opens something of its own on Ctrl+K, the window's keys heard as the app hears them, "
    'when Ctrl+K is pressed in it, '
    'then the site keeps it, and the app hears none.',
    () async {
      final page = await chromium.show(takingCtrlK, site: true);
      addTearDown(page.close);
      await hearKeysAsApp(page);

      await page.pressLetter('k', ctrl: true);
      await page.nextFrame();

      expect(await heard(page), {'app': <Object?>[], 'page': 1});
    },
  );

  test(
    "Given a site that takes Ctrl+K and stops it there, the window's keys heard as the app hears them, "
    'when Ctrl+K is pressed in it, '
    'then the site keeps it, and the app hears none.',
    () async {
      final page = await chromium.show(stoppingCtrlK, site: true);
      addTearDown(page.close);
      await hearKeysAsApp(page);

      await page.pressLetter('k', ctrl: true);
      await page.nextFrame();

      expect(await heard(page), {'app': <Object?>[], 'page': 1});
    },
  );

  group(
    "Given an agent's page with the app's script for Windows, its keys heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        page = await chromium.show(countingKeys);
        await hearKeysAsApp(page);
      });

      tearDown(() {
        debugDefaultTargetPlatformOverride = null;
        return page.close();
      });

      test(
        'when Ctrl+Tab is pressed in it, '
        "then the app hears Ctrl down anew, then the key back through the chats opened, and the page none (A370).",
        () async {
          await page.pressKey('Tab', code: 'Tab', keyCode: 9, ctrl: true);

          expect(await heard(page), {
            'app': ['ctrl down', 'ctrl tab'],
            'page': 0,
          });
        },
      );

      test(
        'when Ctrl is held and Tab pressed twice in it, '
        "then the app hears Ctrl down anew once, then the key back through the chats opened twice (A370).",
        () async {
          await page.holdCtrl();
          await page.pressKey('Tab', code: 'Tab', keyCode: 9, ctrl: true);
          await page.pressKey('Tab', code: 'Tab', keyCode: 9, ctrl: true);

          expect(await keysHanded(page), ['ctrl down', 'ctrl tab', 'ctrl tab']);
        },
      );

      test(
        'when Ctrl+Shift+Tab is pressed in it, '
        "then the app hears Ctrl down anew, then the key forth through the chats opened, and the page none (A370).",
        () async {
          await page.pressKey(
            'Tab',
            code: 'Tab',
            keyCode: 9,
            ctrl: true,
            shift: true,
          );

          expect(await heard(page), {
            'app': ['ctrl down', 'ctrl shift tab'],
            'page': 0,
          });
        },
      );
    },
  );

  group(
    "Given a site's page with the app's script for Windows, its keys heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        page = await chromium.show(countingKeys, site: true);
        await hearKeysAsApp(page);
      });

      tearDown(() {
        debugDefaultTargetPlatformOverride = null;
        return page.close();
      });

      test(
        'when Ctrl is held and Tab and Shift+Tab pressed in it, '
        "then the app hears Ctrl down anew, then the keys back and forth through the chats opened, and the page none but Ctrl (A370).",
        () async {
          await page.holdCtrl();
          await page.pressKey('Tab', code: 'Tab', keyCode: 9, ctrl: true);
          await page.pressKey(
            'Tab',
            code: 'Tab',
            keyCode: 9,
            ctrl: true,
            shift: true,
          );

          expect(await heard(page), {
            'app': ['ctrl down', 'ctrl tab', 'ctrl shift tab'],
            'page': 1,
          });
        },
      );
    },
  );

  test(
    "Given a site's page with the app's script for the phone's app, its keys heard as the app hears them, "
    'when Ctrl+Tab and Ctrl+Shift+Tab are pressed in it, '
    "then the page hears both, and the app none, the keys being the desktop's (A370).",
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final page = await chromium.show(countingKeys, site: true);
      addTearDown(page.close);
      await hearKeysAsApp(page);

      await page.pressKey('Tab', code: 'Tab', keyCode: 9, ctrl: true);
      await page.pressKey(
        'Tab',
        code: 'Tab',
        keyCode: 9,
        ctrl: true,
        shift: true,
      );

      expect(await heard(page), {'app': <Object?>[], 'page': 2});
    },
  );

  group(
    "Given an agent's page with a textarea, the app's script on it, its bridge ready,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(withTextarea, bridged: true);
      });

      tearDown(() => page.close());

      test(
        'when the textarea is clicked, '
        'then the script tells the app a box has the cursor, after none did.',
        () async {
          await page.click((await page.rectOf('#box')).center);
          await page.nextFrame();

          expect(await page.sent('ruddrBox'), [
            {'box': false},
            {'box': true},
          ]);
        },
      );

      test('when the textarea is clicked and the words beside it after, '
          'then the script tells the app none has the cursor again.', () async {
        await page.click((await page.rectOf('#box')).center);
        await page.nextFrame();
        await page.click((await page.rectOf('#words')).center);
        await page.nextFrame();

        expect(await page.sent('ruddrBox'), [
          {'box': false},
          {'box': true},
          {'box': false},
        ]);
      });
    },
  );
}
