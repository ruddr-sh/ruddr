import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decision_text.dart';

import '../support/marks.dart';
import '../support/moment.dart';

void main() {
  test(
    "Given a context of words with .wslconfig's lines 1 to 2 on a line of their own after them, "
    'when its parts are read, '
    'then they are its words followed by the reference.',
    () {
      final parts = decisionPartsOf(
        'Its disk is a file on C:.\n\n[[%UserProfile%\\.wslconfig:1-2]]',
      );

      expect(parts, const [
        MarkdownPart('Its disk is a file on C:.'),
        CodeReferencePart(r'%UserProfile%\.wslconfig:1-2'),
      ]);
    },
  );

  test("Given a sentence naming PROTOTYPES.md's lines 113 to 116 within it, "
      'when its parts are read, '
      'then the reference stays in the sentence, as code with a dash.', () {
    expect(decisionPartsOf('As [[PROTOTYPES.md:113-116]] says.'), const [
      MarkdownPart('As `PROTOTYPES.md:113–116` says.'),
    ]);
  });

  test('Given a fenced block holding a reference on a line of its own, '
      'when its parts are read, '
      'then the block keeps the reference as it is written.', () {
    const fenced = '```\n[[PROTOTYPES.md:113-116]]\n```';

    expect(decisionPartsOf(fenced), const [MarkdownPart(fenced)]);
  });

  test("Given a table of Windows' and WSL's figures between two sentences, "
      'when its parts are read, '
      'then the table stands between them, its cells as written.', () {
    final parts = decisionPartsOf(
      'The figures:\n'
      '\n'
      '| | Windows | WSL |\n'
      '|---|---|---|\n'
      '| RAM in use | **53 of 80 GB** | 13 of 58.9 GB |\n'
      '\n'
      'Windows is the limit.',
    );

    expect(parts, const [
      MarkdownPart('The figures:'),
      TablePart(
        head: ['', 'Windows', 'WSL'],
        rows: [
          ['RAM in use', '**53 of 80 GB**', '13 of 58.9 GB'],
        ],
      ),
      MarkdownPart('Windows is the limit.'),
    ]);
  });

  test('Given a table whose cell holds a pattern with an escaped pipe, '
      'when its parts are read, '
      'then the pipe stays in its cell and the next cell keeps its words.', () {
    final parts = decisionPartsOf(
      '| Pattern | Meaning |\n'
      '| --- | --- |\n'
      r'| `yes\|no` | Either answer |',
    );

    expect(parts, const [
      TablePart(
        head: ['Pattern', 'Meaning'],
        rows: [
          ['`yes|no`', 'Either answer'],
        ],
      ),
    ]);
  });

  test(
    'Given a table whose first cell ends with an escaped backslash before its separator, '
    'when its parts are read, '
    'then the backslash stays in its cell as written and the next cell keeps its words.',
    () {
      final parts = decisionPartsOf(
        '| Path | State |\n'
        '| --- | --- |\n'
        r'| C:\\| ready |',
      );

      expect(parts, const [
        TablePart(
          head: ['Path', 'State'],
          rows: [
            [r'C:\\', 'ready'],
          ],
        ),
      ]);
    },
  );

  testWidgets(
    'Given a table whose first cell ends with an escaped backslash before its separator, '
    'when the decision draws it, '
    'then its first cell reads the backslash and the next cell its words.',
    (tester) async {
      await showLine(
        tester,
        const DecisionText(
          '| Path | State |\n'
          '| --- | --- |\n'
          r'| C:\\| ready |',
        ),
      );

      expect(drawnMarks(tester, find.byType(DecisionTable)), [
        'Path',
        'State',
        r'C:\',
        'ready',
      ]);
    },
  );

  test(
    'Given a table whose last row is followed at once by a line without pipes, with a blank line and a sentence after it, '
    'when its parts are read, '
    "then that line is the table's last row, as GitHub reads it, and the sentence follows the table.",
    () {
      final parts = decisionPartsOf(
        '| Drive | Free |\n'
        '|---|---|\n'
        '| C: | 113 GB |\n'
        'G:\n'
        '\n'
        'G: is the backup drive.',
      );

      expect(parts, const [
        TablePart(
          head: ['Drive', 'Free'],
          rows: [
            ['C:', '113 GB'],
            ['G:', ''],
          ],
        ),
        MarkdownPart('G: is the backup drive.'),
      ]);
    },
  );

  test('Given a table row with fewer cells than its heading, '
      'when its parts are read, '
      'then the row is filled out with empty cells.', () {
    final parts = decisionPartsOf('| a | b | c |\n|---|---|---|\n| 1 |');

    expect(parts, const [
      TablePart(
        head: ['a', 'b', 'c'],
        rows: [
          ['1', '', ''],
        ],
      ),
    ]);
  });

  test('Given a reference to a single line, '
      'when the panel shows it, '
      'then it reads as written.', () {
    expect(referenceLabel('lib/main.dart:12'), 'lib/main.dart:12');
  });

  test('Given a context of 65,000 opening brackets, '
      'when its parts are read, '
      'then they are the brackets as written, read in a moment.', () {
    final text = '[' * 65000;
    final clock = Stopwatch()..start();

    final parts = decisionPartsOf(text);

    final took = clock.elapsed;
    expect((parts.single, took < aMoment), (MarkdownPart(text), true));
  });

  test(
    'Given a context of a line with a pipe over one of 65,000 spaces and a word, '
    'when its parts are read, '
    'then they are the two lines as written, no table, read in a moment.',
    () {
      final text = 'Tide | berth\n${' ' * 65000}harbor';
      final clock = Stopwatch()..start();

      final parts = decisionPartsOf(text);

      final took = clock.elapsed;
      expect((parts.single, took < aMoment), (MarkdownPart(text), true));
    },
  );

  test(
    'Given a sentence with brackets opened and left open before a reference on the next line, '
    'when its parts are read, '
    'then the brackets stay as written and the reference is code with a dash.',
    () {
      expect(
        decisionPartsOf('The berth [[harbor\nis in [[tide.dart:3-4]] alone.'),
        const [
          MarkdownPart('The berth [[harbor\nis in `tide.dart:3–4` alone.'),
        ],
      );
    },
  );
}
