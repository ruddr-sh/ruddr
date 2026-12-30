import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart' show MarkdownChange;
import 'package:ruddr_server/src/machine/this_machine.dart' show Tool;
import 'package:ruddr_server/src/pages/headless_chromium.dart';
import 'package:ruddr_server/src/pages/markdown_page.dart';
import 'package:ruddr_server/src/pages/markdown_save.dart';
import 'package:test/test.dart';

import '../support/tools_here.dart';

/// What the page of [markdown] holds between its own `main`'s tags.
String drawnOf(String markdown) => RegExp(
  r'<main class="md">\n([\s\S]*)\n</main>',
).firstMatch(markdownPage(markdown))![1]!.trim();

/// Sled's readme, which brings a script in each way a page runs one, each
/// naming itself on the page's root as it runs, and one link to the web.
const bringsScripts = '''
# Sled </title><script>document.documentElement.dataset.title=1</script>

<script>document.documentElement.dataset.element=1</script>

<SCRIPT type="text/javascript"
>document.documentElement.dataset.capitals=1</SCRIPT>

<img src="data:," onerror="document.documentElement.dataset.handler=1">

<p><img src="data:,"onerror=document.documentElement.dataset.broken=1<b>Loose</b></p>

<svg onload="document.documentElement.dataset.drawing=1"><script>document.documentElement.dataset.drawn=1</script></svg>

<iframe srcdoc="<script>parent.document.documentElement.dataset.framed=1</script>"></iframe>

<object data="data:text/html,<script>1</script>"></object>

<form action="javascript:document.documentElement.dataset.form=1"><input autofocus onfocus="document.documentElement.dataset.field=1"></form>

<details open ontoggle="document.documentElement.dataset.fold=1"><summary>More</summary></details>

<style onload="document.documentElement.dataset.look=1">p { color: red }</style>

<a href="javascript:document.documentElement.dataset.link=1">One</a>
<a href="java&#115;cript&colon;document.documentElement.dataset.letters=1">two</a>
[three](javascript:document.documentElement.dataset.words=1)
[four](javascript&amp;colon;document.documentElement.dataset.twice=1)
<javascript:document.documentElement.dataset.bare=1>
[five](https://example.com/sled).
''';

/// What a browser made of the page it shows: what named itself as it ran, the
/// elements it holds, the handlers they have and where its links go.
const madeOfIt = '''
(() => {
  const all = [...document.querySelectorAll('*')];
  return {
    ran: Object.keys(document.documentElement.dataset),
    elements: [...new Set(all.map((e) => e.localName))],
    handlers: all.flatMap((e) => e.getAttributeNames())
      .filter((name) => name.startsWith('on')),
    links: [...document.links].map((a) => a.href),
    words: document.body.innerText,
  };
})()''';

/// [html] opened in this machine's Chromium, as [madeOfIt] reads it.
Future<Map<String, Object?>> openedInChromium(String html) async {
  final chromium = await HeadlessChromium.launch(
    toolHere(Tool.chromium)!,
    home: Platform.environment['HOME']!,
  );
  addTearDown(chromium.stop);
  final tab = await chromium.tab();
  await tab.open(
    Uri.dataFromString(html, mimeType: 'text/html', encoding: utf8),
    dark: false,
  );
  return (await tab.evaluate(madeOfIt))! as Map<String, Object?>;
}

/// The HTML a Markdown file brings, on the page drawn of it (S959; pages.md, *A
/// Markdown file is a page*): what stands in the file is shown, and never run.
void main() {
  group(
    'Given the page of a readme that brings a script in each way a page runs one, with its policy taken out,',
    () {
      late String page;

      setUpAll(() {
        page = markdownPage(bringsScripts).replaceFirst(
          RegExp('<meta http-equiv="Content-Security-Policy"[^>]*>\n'),
          '',
        );
      });

      group('when Chromium opens it,', () {
        late Map<String, Object?> made;

        setUpAll(() async {
          made = await openedInChromium(page);
        });

        test('then none of the scripts runs.', () {
          expect(made['ran'], isEmpty);
        });

        test('then no script, drawing, frame, object or form is there.', () {
          final elements = {...made['elements']! as List<Object?>};

          expect(
            elements.intersection({
              'script',
              'svg',
              'iframe',
              'object',
              'form',
              'input',
            }),
            isEmpty,
          );
        });

        test('then nothing on it has a handler.', () {
          expect(made['handlers'], isEmpty);
        });

        test('then its one link is the one to the web.', () {
          expect(made['links'], ['https://example.com/sled']);
        });

        test('then the words of the links left out are there.', () {
          expect(
            made['words'],
            allOf(contains('One'), contains('two'), contains('three')),
          );
        });
      });
    },
  );

  group(
    'Given a readme\'s page with a script, a handler and a frame put in it, as if its drawing had missed them,',
    () {
      late String page;

      setUpAll(() {
        page = markdownPage('# Sled\n').replaceFirst(
          '</main>',
          '<script>document.documentElement.dataset.element=1</script>'
              '<img src="data:," '
              'onerror="document.documentElement.dataset.handler=1">'
              '<iframe srcdoc="<script>'
              'parent.document.documentElement.dataset.framed=1</script>">'
              '</iframe></main>',
        );
      });

      test(
        'when Chromium opens it, '
        'then the page\'s policy lets none of them run.',
        () async {
          final made = await openedInChromium(page);

          expect(made['elements'], contains('script'));
          expect(made['ran'], isEmpty);
        },
      );
    },
  );

  test(
    'Given a Markdown file with a script between two paragraphs, '
    'when its page is drawn, '
    'then the paragraphs stand, on their own lines, and the script doesn\'t.',
    () {
      expect(
        drawnOf('Before.\n\n<script>\nsled();\n</script>\n\nAfter.\n'),
        matches(
          RegExp(
            r'^<p data-lines="1-1">Before\.</p>\s*'
            r'<p data-lines="7-7">After\.</p>$',
          ),
        ),
      );
    },
  );

  test(
    'Given a Markdown file whose sentence names a <script> tag and closes none, '
    'when its page is drawn, '
    'then the sentence reads as it\'s written.',
    () {
      expect(
        drawnOf('Load it with a <script> of your own.\n'),
        '<p data-lines="1-1">Load it with a &lt;script> of your own.</p>',
      );
    },
  );

  test(
    'Given a Markdown file whose <img> tag doesn\'t end before a blank line, '
    'when its page is drawn, '
    'then it reads as it\'s written, and the paragraph after it stands.',
    () {
      expect(
        drawnOf('<div><img src="sled.png" onerror="go()"\n\nAfter.\n'),
        matches(
          RegExp(
            r'^<div>&lt;img src="sled\.png" onerror="go\(\)"\s*'
            r'<p data-lines="3-3">After\.</p>$',
          ),
        ),
      );
    },
  );

  test(
    'Given a Markdown file with a form, '
    'when its page is drawn, '
    'then its words stand, with no field and no button.',
    () {
      expect(
        drawnOf(
          '<form action="https://example.com"><label>Name '
          '<input name="who"></label><button>Send</button></form>\n',
        ),
        'Name Send',
      );
    },
  );

  test(
    'Given a Markdown file with a stylesheet, its own and one from the web, '
    'when its page is drawn, '
    'then nothing of it is there.',
    () {
      expect(
        drawnOf(
          '<style>\n@import url(https://example.com/sled.css);\n</style>\n\n'
          '<link rel="stylesheet" href="https://example.com/sled.css">\n',
        ),
        isEmpty,
      );
    },
  );

  test(
    'Given a Markdown file whose paragraph\'s style loads a picture and stands over the page, '
    'when its page is drawn, '
    'then only its own width stands.',
    () {
      expect(
        drawnOf(
          '<p style="width: 50%; background: url(https://example.com/a.png); '
          'position: fixed; margin-top: -40px">Loose</p>\n',
        ),
        '<p style="width: 50%">Loose</p>',
      );
    },
  );

  test(
    'Given a Markdown file whose own HTML says it is the file\'s line 9, '
    'when its page is drawn, '
    'then it names no lines, which Edit would open.',
    () {
      expect(
        drawnOf('<p data-lines="9-9">Loose</p>\n'),
        '<p>Loose</p>',
      );
    },
  );

  test(
    'Given a Markdown file whose heading holds a picture whose words would end the page\'s title, '
    'when its page is drawn, '
    'then the page has the one title, and no script after it.',
    () {
      final page = markdownPage(
        '# Sled <img alt="</title><script>go()</script>">\n',
      );

      expect('</title>'.allMatches(page), hasLength(1));
      expect(page, isNot(contains('<script>')));
    },
  );

  test(
    'Given a Markdown file with a picture for each theme, '
    'when its page is drawn, '
    'then both stand as they\'re written.',
    () {
      const picture =
          '<picture>\n'
          '  <source media="(prefers-color-scheme: dark)" srcset="dark.webp">\n'
          '  <img src="light.webp" alt="The sled" width="400">\n'
          '</picture>';

      expect(drawnOf('$picture\n'), picture);
    },
  );

  test(
    'Given a Markdown file with an open fold and Markdown in it, '
    'when its page is drawn, '
    'then the fold, open, stands round what the Markdown draws.',
    () {
      expect(
        drawnOf(
          '<details open>\n<summary>More</summary>\n\n'
          'It **slows** down.\n\n</details>\n',
        ),
        matches(
          RegExp(
            r'^<details open>\n<summary>More</summary>\s*'
            r'<p data-lines="4-4">It <strong>slows</strong> down\.</p>\s*'
            r'</details>$',
          ),
        ),
      );
    },
  );

  test(
    'Given a Markdown file with a table in HTML, '
    'when its page is drawn, '
    'then its cells stand with their places and their sizes.',
    () {
      const table =
          '<table>\n'
          '<tr><th align="left">Size</th><td colspan="2">3 m</td></tr>\n'
          '</table>';

      expect(drawnOf('$table\n'), table);
    },
  );

  test(
    'Given a Markdown file whose sentence holds a key, a small figure, an anchor and a line\'s break in HTML, '
    'when its page is drawn, '
    'then each stands where it\'s written.',
    () {
      const sentence =
          'Press <kbd>S</kbd> for H<sub>2</sub>O, or '
          '<a name="here"></a>here.<br>Then go.';

      expect(
        drawnOf('$sentence\n'),
        '<p data-lines="1-1">$sentence</p>',
      );
    },
  );

  test(
    'Given a Markdown file that links the web, a mail, a file beside it and a heading, '
    'when its page is drawn, '
    'then each link goes where it\'s written.',
    () {
      final drawn = drawnOf(
        '[Web](https://example.com/sled?a=1) [mail](mailto:crew@example.com) '
        '[file](docs/guide.md) [heading](#grip)\n',
      );

      expect(
        [
          for (final link in RegExp('href="([^"]*)"').allMatches(drawn))
            link[1],
        ],
        [
          'https://example.com/sled?a=1',
          'mailto:crew@example.com',
          'docs/guide.md',
          '#grip',
        ],
      );
    },
  );

  test(
    'Given a Markdown file whose picture is written in its own address, '
    'when its page is drawn, '
    'then it loads from there.',
    () {
      expect(
        drawnOf('![Dot](data:image/gif;base64,R0lGODlhAQABAAAAACw=)\n'),
        contains('src="data:image/gif;base64,R0lGODlhAQABAAAAACw="'),
      );
    },
  );

  group(
    'Given a file with a script on line 1 and a paragraph on line 3,',
    () {
      const file = '<script>go()</script>\n\nIt slows down.\n';

      group(
        'when you change the paragraph, to words with a handler on them,',
        () {
          late String saved;
          late String? block;

          setUpAll(() {
            saved = savedOn(
              edited: file,
              now: file,
              changes: [
                MarkdownChange(
                  from: 3,
                  to: 3,
                  lines: ['It <b onclick="go()">slows</b> down.'],
                ),
              ],
            ).text;
            block = markdownBlock(saved, from: 3, to: 3, item: false);
          });

          test('then the file has them as you wrote them, and its script.', () {
            expect(
              saved,
              '<script>go()</script>\n\n'
              'It <b onclick="go()">slows</b> down.\n',
            );
          });

          test('then the paragraph is drawn again with no handler.', () {
            expect(
              block,
              '<p data-lines="3-3">It <b>slows</b> down.</p>',
            );
          });
        },
      );
    },
  );
}
