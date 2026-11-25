import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell.dart';

import '../support/chromium.dart';
import 'page_hover_test.dart' show threeRules;

// A note on any element is the page's, a question's element included, open
// or settled (the owner, 2026-11-25; decisions.md, A note on any element
// starts its own thread): the page's script tells the app of the note on
// its element alone, naming no question, in headless Chromium, which runs
// the script as WebView2 and Android's web view do.

/// Takes the notes the page's script tells the app of, in place of the
/// app's handlers, for [notesHeard].
Future<void> hearNotes(ChromiumPage page) => page.evaluate('''(() => {
      window.heardNotes = [];
      window.flutter_inappwebview = {
        callHandler: (name, data) => {
          if (name === 'ruddrNote') {
            window.heardNotes.push({ path: data.path, question: data.question ?? null });
          }
        },
      };
      return true;
    })()''');

/// Each note the app heard, in turn: the path of its element, and the
/// question it named, null for none.
Future<List<Object?>> notesHeard(ChromiumPage page) async =>
    await page.evaluate('window.heardNotes') as List<Object?>;

void main() {
  group(
    "Given a page at the app's zoom with Note on, P9's element its first rule and P10's its next,",
    () {
      late Chromium chromium;
      late ChromiumPage page;

      setUpAll(
        () async => chromium = await Chromium.start(pixelRatio: Shell.zoom),
      );

      tearDownAll(() => chromium.close());

      setUp(() async {
        page = await chromium.show(threeRules);
        await page.evaluate('__ruddr.noting(true)');
        await page.evaluate(
          "__ruddr.layer({ questions: [{ id: '9', on: '#first' }, "
          "{ id: '209', on: '#next' }] })",
        );
        await hearNotes(page);
      });

      tearDown(() => page.close());

      test('when its first rule is clicked, '
          "then the note is the page's, on the rule, not P9's.", () async {
        await page.click((await page.rectOf('#first')).center);
        await page.nextFrame();

        expect(await notesHeard(page), [
          {'path': '#first', 'question': null},
        ]);
      });

      test('when its next rule is clicked, '
          "then the note is the page's, on the rule, not P10's.", () async {
        await page.click((await page.rectOf('#next')).center);
        await page.nextFrame();

        expect(await notesHeard(page), [
          {'path': '#next', 'question': null},
        ]);
      });
    },
  );
}
