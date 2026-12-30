import 'package:markdown/markdown.dart' as md;
import 'package:ruddr_client/github_alerts.dart';
import 'package:ruddr_client/markdown_file.dart';
import 'package:ruddr_client/message_words.dart';
import 'package:test/test.dart';

/// Each quote at the top of [text] as a message reads it: the alert it is, null
/// for none, and its words.
List<(AlertKind?, String)> quotesIn(String text) => [
  for (final node in parseMessage(text))
    if (node case md.Element(tag: 'blockquote'))
      (alertOf(node), node.textContent),
];

/// GitHub's alerts, `> [!NOTE]`, as each place that draws Markdown reads them
/// (A714; docs.md, *You type into the page*).
void main() {
  test(
    'Given a message with a quote under each of the five markers, '
    'when it is read, '
    'then each is its kind, with its words and no marker.',
    () {
      const text = '''
> [!NOTE]
> The tide turns at four.

> [!TIP]
> Go at slack water.

> [!IMPORTANT]
> Tie up twice.

> [!WARNING]
> The pier is wet.

> [!CAUTION]
> Never moor at berth 5.
''';

      expect(quotesIn(text), [
        (AlertKind.note, 'The tide turns at four.'),
        (AlertKind.tip, 'Go at slack water.'),
        (AlertKind.important, 'Tie up twice.'),
        (AlertKind.warning, 'The pier is wet.'),
        (AlertKind.caution, 'Never moor at berth 5.'),
      ]);
    },
  );

  test(
    'Given a quote whose marker is in small letters, a blank line of it under that, '
    'when it is read, '
    'then it is that kind, with its words.',
    () {
      expect(quotesIn('> [!tip]\n>\n> Go at slack water.'), [
        (AlertKind.tip, 'Go at slack water.'),
      ]);
    },
  );

  test(
    'Given a quote with other words on its marker\'s line, '
    'when it is read, '
    'then it is a plain quote, its marker as written.',
    () {
      expect(quotesIn('> [!NOTE] Mind this.\n> The tide turns.'), [
        (null, '[!NOTE] Mind this.\nThe tide turns.'),
      ]);
    },
  );

  test(
    'Given a quote that is a marker with nothing under it, '
    'when it is read, '
    'then it is a plain quote, its marker as written.',
    () {
      expect(quotesIn('> [!NOTE]\n>\n\nThe tide turns.'), [(null, '[!NOTE]')]);
    },
  );

  test(
    'Given a quote with nothing but a link\'s definition under its marker, '
    'when it is read, '
    'then it is a plain quote, its marker as written.',
    () {
      expect(quotesIn('> [!NOTE]\n>\n> [chart]: https://example.invalid'), [
        (null, '[!NOTE]'),
      ]);
    },
  );

  test(
    'Given a footnote that holds a quote with a marker, and an alert after it, '
    'when they are read, '
    'then the footnote\'s is a plain quote, as on GitHub, and the other the alert it is.',
    () {
      const text = '''
[^tide]: As the chart says:

    > [!NOTE]
    > High at four.

> [!TIP]
> Go at slack water.

It turns twice a day.[^tide]
''';
      final quotes = <(AlertKind?, String)>[];
      void read(List<md.Node> nodes) {
        for (final node in nodes) {
          if (node is! md.Element) continue;
          if (node.tag == 'blockquote') {
            quotes.add((alertOf(node), node.textContent.split('\n').first));
          }
          read(node.children ?? const []);
        }
      }

      read(parseMessage(text));

      expect(quotes, [
        (AlertKind.tip, 'Go at slack water.'),
        (null, '[!NOTE]'),
      ]);
    },
  );

  test(
    'Given a quote that starts with a marker GitHub has no alert for, '
    'when it is read, '
    'then it is a plain quote, its marker as written.',
    () {
      expect(quotesIn('> [!FOO]\n> The tide turns.'), [
        (null, '[!FOO]\nThe tide turns.'),
      ]);
    },
  );

  test(
    'Given a quote in another that starts with a marker, '
    'when it is read, '
    'then it is a plain quote, as on GitHub, its marker as written.',
    () {
      final outer = parseMessage('> > [!NOTE]\n> > The tide turns.').single;
      final inner = (outer as md.Element).children!.single;

      expect(
        (alertOf(inner), inner.textContent),
        (null, '[!NOTE]\nThe tide turns.'),
      );
    },
  );

  test(
    'Given an alert that holds a paragraph, a list and code, '
    'when it is read, '
    'then it holds each as a block of its own.',
    () {
      const text = '''
> [!WARNING]
> Before you leave:
>
> - Shut the hatch
> - Tie up twice
>
> ```
> tide stop
> ```
''';
      final alert = parseMessage(text).single as md.Element;

      expect(alertOf(alert), AlertKind.warning);
      expect(
        [for (final block in alert.children!) (block as md.Element).tag],
        ['p', 'ul', 'pre'],
      );
    },
  );

  test(
    'Given words that open with an alert, '
    'when their first line is read, '
    'then it reads the alert\'s name, a colon and its first line.',
    () {
      expect(
        firstLineOf('> [!NOTE]\n> The tide **turns**\n> at four.\n\nGo.'),
        'Note: The tide turns',
      );
    },
  );

  test(
    'Given words with an alert that holds a list, a paragraph after it, '
    'when all their lines are read, '
    'then the alert\'s name stands before its first words alone.',
    () {
      expect(
        messageWordsOf('> [!TIP]\n> - Shut the hatch\n> - Tie up\n\nGo.'),
        'Tip: • Shut the hatch\n• Tie up\nGo.',
      );
    },
  );

  test(
    'Given a file with an alert that holds a paragraph and a list, a plain quote after it, '
    'when its blocks are read, '
    'then each stands on its own line, and the alert says its kind and its lines, from its marker\'s.',
    () {
      const file = '''
# Tides

> [!CAUTION]
> Never moor here.
>
> - Nor there

> Go at four.
''';

      expect(
        [
          for (final block in markdownBlocksOf(file).skip(1))
            (
              block.lines,
              switch (block.within.first) {
                MarkdownQuote(:final alert, :final lines) => (alert, lines),
                MarkdownItem() => null,
              },
            ),
        ],
        [
          (
            (first: 4, last: 4),
            (AlertKind.caution, (first: 3, last: 6)),
          ),
          (
            (first: 6, last: 6),
            (AlertKind.caution, (first: 3, last: 6)),
          ),
          ((first: 8, last: 8), (null, (first: 8, last: 8))),
        ],
      );
    },
  );
}
