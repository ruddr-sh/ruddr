import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell.dart';

import '../support/chromium.dart';
import 'page_hover_test.dart' show threeRules;

// The page's script reads a settled question's place, for its card under
// Resolved, but a note on its element is the page's (L135): only an open
// question takes the notes on its element, in headless Chromium, which runs
// the script as WebView2 and Android's web view do.

/// Takes the notes the page's script tells the app of, in place of the
/// app's handlers, for [questionsHeard].
Future<void> hearQuestions(ChromiumPage page) => page.evaluate('''(() => {
      window.heardQuestions = [];
      window.flutter_inappwebview = {
        callHandler: (name, data) => {
          if (name === 'ruddrNote') window.heardQuestions.push(data.question);
        },
      };
      return true;
    })()''');

/// The question each note the app heard went to, in turn; null for one on
/// the page.
Future<List<Object?>> questionsHeard(ChromiumPage page) async =>
    await page.evaluate('window.heardQuestions') as List<Object?>;

void main() {
  group(
    "Given a page at the app's zoom with Note on, P9 open on its first rule and P10 settled on its next,",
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
          "{ id: '209', on: '#next', settled: true }] })",
        );
        await hearQuestions(page);
      });

      tearDown(() => page.close());

      test('when its first rule is clicked, '
          'then the note goes to P9.', () async {
        await page.click((await page.rectOf('#first')).center);
        await page.nextFrame();

        expect(await questionsHeard(page), ['9']);
      });

      test('when its next rule is clicked, '
          "then the note is the page's, not P10's.", () async {
        await page.click((await page.rectOf('#next')).center);
        await page.nextFrame();

        expect(await questionsHeard(page), [null]);
      });
    },
  );
}
