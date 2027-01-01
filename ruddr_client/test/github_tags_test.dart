import 'package:markdown/markdown.dart' as md;
import 'package:ruddr_client/message_words.dart';
import 'package:test/test.dart';

/// What [text], said on GitHub, reads as: each element by its tag, around what it
/// holds.
String readOnGitHub(String text) => _read(
  parseMessage(text, onGitHub: true, repository: 'harbor-dev/harbor'),
);

/// The same, of words said to an agent or by one.
String readInAChat(String text) => _read(parseMessage(text));

String _read(List<md.Node> nodes) => [
  for (final node in nodes)
    switch (node) {
      md.Element(:final tag, :final children) => [
        '($tag',
        for (final name in const [
          'href',
          'src',
          'alt',
          'class',
          'start',
          'open',
          'dark',
          'light',
        ])
          if (node.attributes[name] case final value?) '$name=$value',
        '${_read(children ?? const [])})',
      ].join(' '),
      _ => '"${node.textContent}"',
    },
].join(' ');

/// The tags people write in their words on GitHub, as GitHub draws them (L772;
/// github.md, *GitHub's words*; design page 162's table).
void main() {
  test('Given words raised and lowered by their tags, '
      'when they are read, '
      'then each is raised or lowered among the others.', () {
    const text = 'H<sub>2</sub>O, 10<sup>3</sup> litres';

    expect(
      readOnGitHub(text),
      '(p "H" (sub "2") "O, 10" (sup "3") " litres")',
    );
  });

  test('Given two keys, '
      'when they are read, '
      'then each is a key, the room between them kept.', () {
    const text = 'Press <kbd>Ctrl</kbd> <kbd>K</kbd>';

    expect(readOnGitHub(text), '(p "Press " (kbd "Ctrl") " " (kbd "K"))');
  });

  test('Given bold, italic, code, struck words and a link, each by its tag, '
      'when they are read, '
      'then they read as the Markdown that says the same.', () {
    const tags =
        '<b>bold</b>, <strong>bold</strong>, <i>italic</i>, <em>italic</em>, '
        '<code>code</code>, <del>struck</del>, <s>struck</s>, '
        '<a href="https://example.com/?a=1&amp;b=2">a link</a>';
    const markdown =
        '**bold**, **bold**, *italic*, *italic*, `code`, ~~struck~~, '
        '~~struck~~, [a link](https://example.com/?a=1&b=2)';

    expect(readOnGitHub(tags), readOnGitHub(markdown));
  });

  test('Given a heading, a list and a numbered one from 3, by their tags, '
      'when they are read, '
      'then they read as the Markdown that says the same.', () {
    const tags =
        '<h3>Tides</h3>\n'
        '<ul>\n  <li>High <b>at nine</b></li>\n  <li>Low at three</li>\n</ul>\n'
        '<ol start="3">\n  <li>Moor</li>\n</ol>';
    const markdown =
        '### Tides\n\n- High **at nine**\n- Low at three\n\n3. Moor';

    expect(readOnGitHub(tags), readOnGitHub(markdown));
  });

  test('Given a table by its tags, '
      'when it is read, '
      'then it reads as the Markdown that says the same.', () {
    const tags =
        '<table>\n<tr><th>Berth</th><th>Depth</th></tr>\n'
        '<tr><td>4</td><td><b>9 m</b></td></tr>\n</table>';
    const markdown = '| Berth | Depth |\n|---|---|\n| 4 | **9 m** |';

    expect(readOnGitHub(tags), readOnGitHub(markdown));
  });

  test('Given a table whose cells take two columns, two rows and none, '
      'when it is read, '
      'then each of its rows has as many cells as the longest.', () {
    const text =
        '<table><tr><th>A</th><th>B</th><th>C</th></tr>'
        '<tr><td rowspan="2">1</td><td colspan="2">2</td></tr>'
        '<tr><td>3</td></tr></table>';

    expect(
      readOnGitHub(text),
      '(table (thead (tr (th "A") (th "B") (th "C"))) '
      '(tbody (tr (td "1") (td "2") (td "")) (tr (td "") (td "3") (td ""))))',
    );
  });

  test('Given a line broken by its tag, '
      'when it is read, '
      'then its words stand on two.', () {
    expect(
      messageWordsOf('High at nine.<br>Low at three.', onGitHub: true),
      'High at nine.\nLow at three.',
    );
  });

  test('Given words in a div, a paragraph, a span and a tag GitHub drops, '
      'when they are read, '
      'then the words alone are left, each block of them a paragraph.', () {
    const text =
        '<div align="center">The tide chart</div>\n\n'
        '<p align="center">of <span>berth 4</span></p>\n\n'
        '<center><font color="red">at nine</font></center>';

    expect(
      readOnGitHub(text),
      '(p "The tide chart") (p "of " "berth 4") (p "at nine")',
    );
  });

  test('Given a comment on lines of its own and one among words, '
      'when they are read, '
      'then neither says anything.', () {
    const text =
        '<!-- Say what you\n\nexpected -->\n\nThe tide<!-- high --> turns.';

    expect(readOnGitHub(text), '(p "The tide turns.")');
  });

  test("Given a template's comment alone, "
      'when its first line is read, '
      'then it is empty.', () {
    expect(firstLineOf('<!-- Say what you expected -->', onGitHub: true), '');
  });

  test('Given a fold with Markdown under its name, '
      'when it is read, '
      'then it holds the Markdown, and what follows it stands outside.', () {
    const text =
        '<details><summary>What <b>the log</b> says</summary>\n\n'
        '- One\n- Two\n\n</details>\n\nAfter it.';

    expect(
      readOnGitHub(text),
      '(details (summary "What " (strong "the log") " says") '
      '(ul (li "One") (li "Two"))) (p "After it.")',
    );
  });

  test('Given a fold in a fold, the outer open, '
      'when they are read, '
      'then the inner stands in the outer, which says it is open.', () {
    const text =
        '<details open>\n<summary>Outer</summary>\n\n'
        'Its words.\n\n'
        '<details>\n<summary>Inner</summary>\n\nDeeper.\n\n</details>\n\n'
        '</details>';

    expect(
      readOnGitHub(text),
      '(details open= (summary "Outer") (p "Its words.") '
      '(details (summary "Inner") (p "Deeper.")))',
    );
  });

  test('Given a fold with no name, '
      'when it is read, '
      'then it goes by Details.', () {
    expect(
      readOnGitHub('<details>\n\nThe log.\n\n</details>'),
      '(details (summary "Details") (p "The log."))',
    );
  });

  test('Given bold never closed, '
      'when it is read, '
      'then it ends with its paragraph.', () {
    expect(
      readOnGitHub('High <b>at nine.\n\nLow at three.'),
      '(p "High " (strong "at nine.")) (p "Low at three.")',
    );
  });

  test('Given tags closed that never opened, '
      'when they are read, '
      'then they leave the words as they are.', () {
    expect(readOnGitHub('High</b> at nine.</div>'), '(p "High" " at nine.")');
  });

  test('Given tags in code, in a line and in a block, '
      'when they are read, '
      'then they stand as written.', () {
    const text = 'Use `<sup>`:\n\n```html\n<div>a</div>\n```';

    expect(
      readOnGitHub(text),
      '(p "Use " (code "<sup>") ":") '
      '(pre (code class=language-html "<div>a</div>\n"))',
    );
  });

  test("Given what stands between < and > and is no tag of GitHub's, "
      'when it is read, '
      'then it stands as written.', () {
    const text = 'A List<String> of stations, a < b > c, and <Berth/>';

    expect(messageWordsOf(text, onGitHub: true), text);
  });

  test(
    "Given such words on a line of their own, which Markdown takes for a tag's, "
    'when they are read, '
    'then they stand as written.',
    () {
      expect(readOnGitHub('<String>'), '(p "<String>")');
    },
  );

  test('Given a number and a character by its name in a block of tags, '
      'when they are read, '
      'then the number is a link and the character itself.', () {
    expect(
      readOnGitHub('<div>See #12 &amp; moor</div>'),
      '(p "See " (a href=https://github.com/harbor-dev/harbor/issues/12 "#12") '
      '" & moor")',
    );
  });

  test('Given a picture by its tag, '
      'when it is read, '
      'then it is the picture its Markdown makes.', () {
    expect(
      readOnGitHub(
        '<img width="412" alt="The chart" src="https://a.example/c">',
      ),
      readOnGitHub('![The chart](https://a.example/c)'),
    );
  });

  group('Given a picture with one for each theme, the dark one in two sizes,', () {
    const picture =
        '<picture>\n'
        '<source media="(prefers-color-scheme: dark)" '
        'srcset="https://a.example/dark?w=1&amp;h=2 1x, https://a.example/dark2 2x">\n'
        '<source media="(prefers-color-scheme: light)" '
        'srcset="https://a.example/light">\n'
        '<img alt="The chart" src="https://a.example/c">\n'
        '</picture>';
    const drawn =
        '(img src=https://a.example/c alt=The chart '
        'dark=https://a.example/dark?w=1&h=2 light=https://a.example/light )';

    test('when it is read on lines of its own, '
        'then it is one picture, with the first address for each theme.', () {
      expect(readOnGitHub(picture), '(p $drawn)');
    });

    test(
      'when it is read among words, '
      'then it is one picture there, and the one after it has none of its themes.',
      () {
        expect(
          readOnGitHub(
            'See ${picture.replaceAll('\n', '')} and ![it](https://a.example/d).',
          ),
          '(p "See " $drawn " and " (img src=https://a.example/d alt=it ) ".")',
        );
      },
    );
  });

  test('Given a picture whose other source is for a narrow screen, '
      'when it is read, '
      'then it is the picture alone, for any theme.', () {
    expect(
      readOnGitHub(
        '<picture><source media="(max-width: 600px)" srcset="https://a.example/n">'
        '<img alt="The chart" src="https://a.example/c"></picture>',
      ),
      '(p (img src=https://a.example/c alt=The chart ))',
    );
  });

  test("Given an agent's words with tags among them, "
      'when they are read, '
      'then every tag stands as written.', () {
    const text = 'Wrap it in <kbd>K</kbd>, never <b>K</b>.';

    expect(readInAChat(text), '(p "$text")');
  });

  test('Given 10,000 folds, each opened in the last and none closed, '
      'when they are read, '
      'then they are read in a moment, as folds and not as written.', () {
    final text = '<details>word ' * 10000;
    final watch = Stopwatch()..start();

    final read = messageWordsOf(text, onGitHub: true);

    expect(
      (read.contains('<'), watch.elapsed < const Duration(seconds: 2)),
      (false, true),
    );
  });

  test('Given a bold tag left open in a div, and paragraphs under it, '
      'when they are read, '
      'then it ends with the block that opened it.', () {
    const text = '<div><b>First\n\nSecond\n\n</div>\n\nThird';

    expect(
      readOnGitHub(text),
      '(p (strong "First")) (p "Second") (p "Third")',
    );
  });

  test('Given a heading tag never closed, and a paragraph under it, '
      'when they are read, '
      'then the heading ends with the block that opened it.', () {
    const text = '<h3>First\n\nSecond';

    expect(readOnGitHub(text), '(h3 "First") (p "Second")');
  });

  test(
    'Given a quote, a list and a table never closed, a paragraph under each, '
    'when they are read, '
    'then each ends with the block that opened it.',
    () {
      const text =
          '<blockquote>Quoted\n\nOne\n\n<ul><li>Item\n\nTwo\n\n'
          '<table><tr><td>Cell\n\nThree';

      expect(
        readOnGitHub(text),
        '(blockquote (p "Quoted")) (p "One") (ul (li "Item")) (p "Two") '
        '(table (tbody (tr (td "Cell")))) (p "Three")',
      );
    },
  );

  test('Given a fold closed in a later block, in a div never closed, '
      'when they are read, '
      'then the fold still holds all up to its own end.', () {
    const text =
        '<div><details><summary>Its log</summary>\n\nAll quiet.\n\n'
        '</details>\n\nThird';

    expect(
      readOnGitHub(text),
      '(details (summary "Its log") (p "All quiet.")) (p "Third")',
    );
  });

  test('Given a list whose items close by the next, over several blocks, '
      'when it is read, '
      'then each item holds all up to the next.', () {
    const text = '<ul><li>One\n\nMore\n\n<li>Two\n\n</ul>\n\nThird';

    expect(
      readOnGitHub(text),
      '(ul (li (p "One") (p "More")) (li "Two")) (p "Third")',
    );
  });

  test('Given a bold tag that closes in a later block, '
      'when it is read, '
      'then all between the two is bold.', () {
    const text = '<b>\n\nFirst\n\nSecond\n\n</b>\n\nThird';

    expect(
      readOnGitHub(text),
      '(p (strong "First")) (p (strong "Second")) (p "Third")',
    );
  });

  test("Given a comment never closed among a paragraph's words, "
      'when they are read, '
      'then it stays as written.', () {
    const text = 'Mind <!-- the path\n\nIs it long?';

    expect(
      readOnGitHub(text),
      '(p "Mind <!-- the path") (p "Is it long?")',
    );
  });

  test('Given a comment never closed that starts a line, '
      'when it is read, '
      'then it shows nothing, nor does what follows it.', () {
    const text = 'Mind it.\n\n<!-- the path\n\nIs it long?';

    expect(readOnGitHub(text), '(p "Mind it.")');
  });

  test("Given a fold in a table's cell, "
      'when the table is read, '
      'then it folds there, under its name.', () {
    const text =
        '<table><tr><td>Linux <details><summary>Its log</summary>All quiet.'
        '</details></td></tr></table>';

    expect(
      readOnGitHub(text),
      '(table (tbody (tr (td "Linux" (br ) '
      '(details (summary "Its log") (p "All quiet."))))))',
    );
  });

  test('Given a fold among the words of a heading, '
      'when it is read, '
      'then it folds under the heading.', () {
    const text =
        '<h2>Linux <details><summary>Its log</summary>All quiet.</details></h2>';

    expect(
      readOnGitHub(text),
      '(h2 "Linux") (details (summary "Its log") (p "All quiet."))',
    );
  });

  test('Given a table of 5,000 rows of one cell under a head of 3,000, '
      'when it is read, '
      'then its rows are lines of words, with no blank cell made for any.', () {
    final text =
        '<table><tr>${'<th>h</th>' * 3000}</tr>'
        '${'<tr><td>quiet</td></tr>' * 5000}</table>';

    final read = parseMessage(text, onGitHub: true);

    expect(
      [for (final node in read.skip(1)) node.textContent],
      List.filled(5000, 'quiet'),
    );
  });
}
