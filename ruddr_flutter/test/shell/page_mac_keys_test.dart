import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_script.dart' show hoverRest;
import 'package:ruddr_flutter/src/widgets/key_layout.dart';

import '../support/chromium.dart';
import '../support/key_layouts.dart' show frenchMac;
import '../support/page_outline.dart' show restPointer;
import 'page_hover_test.dart'
    show clicksCounted, countClicks, hearAsApp, notesHeard, threeRules;
import 'page_keys_test.dart' show countingKeys, hearKeysAsApp, heard;

// A page's view on a Mac (A123): the app's script takes ⌘ where it takes
// Ctrl on Windows, for the window's keys it hands the app and for a click
// held to note; Ctrl is the page's own there. In headless Chromium, with
// the script built as the app builds it for macOS.

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group(
    "Given an agent's page with the app's script for a Mac, its keys heard as the app hears them,",
    () {
      late ChromiumPage page;

      setUp(() async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        page = await chromium.show(countingKeys);
        await hearKeysAsApp(page);
      });

      tearDown(() => page.close());

      test(
        'when ⌘N is pressed in it, '
        "then the app hears the new chat's key, and the page none.",
        () async {
          await page.pressLetter('n', command: true);

          expect(await heard(page), {
            'app': ['n'],
            'page': 0,
          });
        },
      );

      test(
        'when ⌃^, the key left of 1 on a German keyboard, is pressed in it, '
        "then the app hears the agent's terminal's key, and the page none.",
        () async {
          await page.pressKey(
            '^',
            code: 'IntlBackslash',
            keyCode: 192,
            ctrl: true,
          );

          expect(await heard(page), {
            'app': ['terminal'],
            'page': 0,
          });
        },
      );

      test('when ⇧⌘7, which types / on a German keyboard, is pressed in it, '
          "then the app hears Keys' key, and the page none.", () async {
        await page.pressKey(
          '/',
          code: 'Digit7',
          keyCode: 55,
          command: true,
          shift: true,
        );

        expect(await heard(page), {
          'app': ['/'],
          'page': 0,
        });
      });

      test('when ⇧⌘N is pressed in it, '
          "then the app hears the note's key, and the page none.", () async {
        await page.pressKey(
          'N',
          code: 'KeyN',
          keyCode: 78,
          command: true,
          shift: true,
        );

        expect(await heard(page), {
          'app': ['note'],
          'page': 0,
        });
      });

      test('when Ctrl+N is pressed in it, '
          'then the app hears no key, and the page hears it.', () async {
        await page.pressLetter('n', ctrl: true);

        expect(await heard(page), {'app': <Object?>[], 'page': 1});
      });
    },
  );

  test(
    "Given an agent's page with the app's script for a Mac, typing on a French keyboard, "
    'when ⌃⇧`, whose key types £ with Shift, is pressed in it, '
    "then the app hears a new terminal's key, and the page none.",
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      KeyLayout.now.value = frenchMac;
      addTearDown(() => KeyLayout.now.value = KeyLayout.unread);
      final page = await chromium.show(countingKeys);
      addTearDown(page.close);
      await hearKeysAsApp(page);

      await page.pressKey(
        '£',
        code: 'Backslash',
        keyCode: 220,
        ctrl: true,
        shift: true,
      );

      expect(await heard(page), {
        'app': ['new terminal'],
        'page': 0,
      });
    },
  );

  group(
    "Given a page with the app's script for a Mac and Note off, the pointer resting over its first rule,",
    () {
      late ChromiumPage page;
      late Rect first;

      setUp(() async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        page = await chromium.show(threeRules, holdTimers: true);
        await page.evaluate('__ruddr.noting(false)');
        await hearAsApp(page);
        await countClicks(page, '#first');
        first = await page.rectOf('#first');
        await restPointer(page, first.center, hoverRest);
      });

      tearDown(() => page.close());

      group('when the rule is clicked with ⌘ held,', () {
        setUp(() async {
          await page.holdCommand();
          await page.click(first.center, command: true);
          await page.nextFrame();
        });

        test('then the app hears a note on the rule.', () async {
          expect(await notesHeard(page), ['#first']);
        });

        test("then the page's own script hears no click.", () async {
          expect(await clicksCounted(page), 0);
        });
      });

      group('when the rule is clicked with Ctrl held,', () {
        setUp(() async {
          await page.holdCtrl();
          await page.click(first.center, ctrl: true);
          await page.nextFrame();
        });

        test('then the app hears no note.', () async {
          expect(await notesHeard(page), isEmpty);
        });

        test("then the page's own script hears the click.", () async {
          expect(await clicksCounted(page), 1);
        });
      });
    },
  );
}
