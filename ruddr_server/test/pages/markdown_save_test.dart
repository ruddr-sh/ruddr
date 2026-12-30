import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pages/markdown_save.dart';
import 'package:test/test.dart';

/// What a save of your changes does to a Markdown file as it stands (S408;
/// docs.md, Build notes): a change whose lines its agent changed since
/// doesn't save, nor one adding lines where its agent added one; nothing is
/// overwritten. A change's lines end as the file's do.
void main() {
  group('Given the text you edited, its lines "a", "b", "c" and "d",', () {
    const edited = 'a\nb\nc\nd\n';

    test(
      'when its agent added "b2" after "b" since, and you change lines 2-3 to "B", '
      'then your change doesn\'t save, and the file stands as its agent left it.',
      () {
        const now = 'a\nb\nb2\nc\nd\n';

        final result = savedOn(
          edited: edited,
          now: now,
          changes: [
            MarkdownChange(from: 2, to: 3, lines: ['B']),
          ],
        );

        expect(
          [
            result.saved,
            [
              for (final change in result.refused) [change.from, change.was],
            ],
            result.text,
          ],
          [
            isEmpty,
            [
              [
                2,
                ['b', 'c'],
              ],
            ],
            now,
          ],
        );
      },
    );

    test(
      'when its agent added "x" after "b" since, and you add "y" after line 2, '
      'then your line doesn\'t save.',
      () {
        final result = savedOn(
          edited: edited,
          now: 'a\nb\nx\nc\nd\n',
          changes: [
            MarkdownChange(from: 3, to: 2, lines: ['y']),
          ],
        );

        expect([for (final change in result.refused) change.from], [3]);
      },
    );

    test(
      'when its agent changed nothing, and you add "y" after line 4, its last, '
      'then your line comes last, at line 5.',
      () {
        final result = savedOn(
          edited: edited,
          now: edited,
          changes: [
            MarkdownChange(from: 5, to: 4, lines: ['y']),
          ],
        );

        expect(
          [
            result.text,
            [for (final change in result.saved) change.at],
          ],
          [
            'a\nb\nc\nd\ny\n',
            [5],
          ],
        );
      },
    );

    test(
      'when you change line 3, then line 2, '
      'then the save is refused: changes come in order.',
      () {
        expect(
          () => savedOn(
            edited: edited,
            now: edited,
            changes: [
              MarkdownChange(from: 3, to: 3, lines: ['C']),
              MarkdownChange(from: 2, to: 2, lines: ['B']),
            ],
          ),
          throwsFormatException,
        );
      },
    );
  });

  test(
    'Given the text you edited, its lines "a" and "b" each ending in "\\r\\n", unchanged since, '
    'when you change line 2 to "B", '
    'then your line ends in "\\r\\n" too.',
    () {
      const edited = 'a\r\nb\r\n';

      final result = savedOn(
        edited: edited,
        now: edited,
        changes: [
          MarkdownChange(from: 2, to: 2, lines: ['B']),
        ],
      );

      expect(result.text, 'a\r\nB\r\n');
    },
  );

  test(
    'Given the text you edited, its lines "a" and "b" each ending in "\\n", unchanged since, '
    'when you take both out, '
    'then nothing is left in the file, no line end either (A758).',
    () {
      const edited = 'a\nb\n';

      final result = savedOn(
        edited: edited,
        now: edited,
        changes: [MarkdownChange(from: 1, to: 2, lines: [])],
      );

      expect(result.text, '');
    },
  );

  test(
    'Given the text you edited, its lines "a" and "b" each ending in "\\r\\n", unchanged since, '
    'when you take both out, '
    'then nothing is left in the file, no line end either (A758).',
    () {
      const edited = 'a\r\nb\r\n';

      final result = savedOn(
        edited: edited,
        now: edited,
        changes: [MarkdownChange(from: 1, to: 2, lines: [])],
      );

      expect(result.text, '');
    },
  );

  group(
    'Given the text you edited, its lines "a" and "b", "a" ending in "\\r\\n" and "b" the file\'s last, ending in nothing, unchanged since,',
    () {
      const edited = 'a\r\nb';

      test(
        'when you change line 2 to "B", '
        'then the file ends with "B", as it ended with "b".',
        () {
          final result = savedOn(
            edited: edited,
            now: edited,
            changes: [
              MarkdownChange(from: 2, to: 2, lines: ['B']),
            ],
          );

          expect(result.text, 'a\r\nB');
        },
      );

      test(
        'when you add "c" after line 2, '
        'then "b" ends in "\\r\\n" as "a" does, and the file ends with "c".',
        () {
          final result = savedOn(
            edited: edited,
            now: edited,
            changes: [
              MarkdownChange(from: 3, to: 2, lines: ['c']),
            ],
          );

          expect(result.text, 'a\r\nb\r\nc');
        },
      );
    },
  );

  test(
    'Given the text you edited, "# Notes", a blank line and "On ice.", its lines ending in "\\r\\n" but its last, and its agent having since added a blank line and "Speed after." below it, '
    'when you change line 3 to "On snow.", '
    'then your line saves, ending in "\\r\\n" now, and its agent\'s lines stay below it.',
    () {
      const edited = '# Notes\r\n\r\nOn ice.';

      final result = savedOn(
        edited: edited,
        now: '$edited\r\n\r\nSpeed after.',
        changes: [
          MarkdownChange(from: 3, to: 3, lines: ['On snow.']),
        ],
      );

      expect(
        [result.refused, result.text],
        [isEmpty, '# Notes\r\n\r\nOn snow.\r\n\r\nSpeed after.'],
      );
    },
  );
}
