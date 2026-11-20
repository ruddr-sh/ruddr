import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/pages/headless_chromium.dart';
import 'package:ruddr_server/src/pages/markdown_page.dart';
import 'package:ruddr_server/src/machine/this_machine.dart' show Tool;
import 'package:test/test.dart';

import '../support/tools_here.dart';

/// The element a click on the middle of what [selector] finds lands on,
/// as the app's script takes a note's (`composedPath()[0]`): its tag and
/// its text.
String clickOn(String selector) =>
    '''
(() => {
  const r = document.querySelector(${jsonEncode(selector)}).getBoundingClientRect();
  const e = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
  return e.localName + ': ' + e.textContent.trim();
})()''';

/// A Markdown page in the app's engine (S93; pages.md, A Markdown file is
/// a page): a note's element is the line or block it's on.
void main() {
  group(
    'Given the page drawn of a Markdown file whose list item starts in bold, with a code block of two lines and a link, shown in this machine\'s Chromium,',
    () {
      late HeadlessChromium chromium;

      setUpAll(() async {
        chromium = await HeadlessChromium.launch(
          toolHere(Tool.chromium)!,
          home: Platform.environment['HOME']!,
        );
        addTearDown(chromium.stop);
        final page = markdownPage('''# Threads

- **A thread starts** from a message.

```sh
ruddr thread open
ruddr thread reply
```

See [the page](https://example.com/page).
''');
        await chromium.open(
          Uri.dataFromString(page, mimeType: 'text/html', encoding: utf8),
          dark: false,
        );
      });

      group(
        'when a click lands on its bold words, on its second code line and on its link,',
        () {
          late String bold;
          late String codeLine;
          late String link;

          setUpAll(() async {
            bold = await chromium.evaluate(clickOn('li strong')) as String;
            codeLine =
                await chromium.evaluate(clickOn('pre .ln:nth-child(2)'))
                    as String;
            link = await chromium.evaluate(clickOn('a')) as String;
          });

          test('then the bold words\' element is their list item.', () {
            expect(bold, 'li: A thread starts from a message.');
          });

          test('then the code line\'s element is that line alone.', () {
            expect(codeLine, 'span: ruddr thread reply');
          });

          test('then the link\'s element is the link, to follow.', () {
            expect(link, 'a: the page');
          });
        },
      );
    },
  );
}
