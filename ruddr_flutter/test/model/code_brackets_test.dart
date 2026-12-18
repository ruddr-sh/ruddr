import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/code_brackets.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';

// A text's brackets by depth (A152; review.md, *Round 4*): read over its
// whole text, those of its strings and comments left out, each closing
// bracket of its opening one's depth, and the pair and block around a
// caret.

/// Each bracket of [brackets]'s line [line], as its character and depth,
/// `-` for none.
List<String> depthsOn(CodeBrackets brackets, List<String> lines, int line) => [
  for (final bracket in brackets.on(line))
    '${lines[line - 1][bracket.offset]}${bracket.depth ?? '-'}',
];

void main() {
  group(
    'Given the brackets read of a text whose brackets nest over its lines,',
    () {
      const lines = ['void main() {', '  run([1, (2)]);', '}'];
      late CodeBrackets brackets;

      setUpAll(() => brackets = bracketsOf(lines, const {}));

      test(
        "when each line's are listed, "
        "then each stands at its depth, its closing one at its opening one's.",
        () {
          expect(
            [
              for (var line = 1; line <= 3; line++)
                depthsOn(brackets, lines, line),
            ],
            [
              ['(0', ')0', '{0'],
              ['(1', '[2', '(3', ')3', ']2', ')1'],
              ['}0'],
            ],
          );
        },
      );

      test('when the pair around a caret in the parentheses of 2 is asked, '
          'then it is those parentheses, on line 2.', () {
        final pair = brackets.pairs[brackets.around(2, 11)!];

        expect(
          (
            open: (pair.openLine, pair.open),
            close: (pair.closeLine, pair.close),
          ),
          (open: (2, 10), close: (2, 12)),
        );
      });

      test('when the block around that caret is asked, '
          "then it is main's braces, the pair on lines apart.", () {
        final pair = brackets.pairs[brackets.blockAround(2, 11)!];

        expect(
          (
            open: (pair.openLine, pair.open),
            close: (pair.closeLine, pair.close),
          ),
          (open: (1, 12), close: (3, 0)),
        );
      });
    },
  );

  test('Given a line whose string holds a bracket, '
      "when its brackets are read with its grammar's tokens, "
      "then the string's is left out.", () {
    const lines = ["log('(kept');"];

    final brackets = bracketsOf(lines, const {
      1: [CodeToken(4, 7, CodeKind.string)],
    });

    expect(depthsOn(brackets, lines, 1), ['(0', ')0']);
  });

  test(
    'Given a closing bracket that closes none, '
    'when its brackets are read, '
    'then it has no depth, and the parenthesis open before it still closes.',
    () {
      const lines = ['f(a]);'];

      final brackets = bracketsOf(lines, const {});

      expect(depthsOn(brackets, lines, 1), ['(0', ']-', ')0']);
    },
  );

  test(
    'Given an if whose condition wraps onto a second line, its opening brace ending that line, '
    "when its block's guide's column is asked, "
    "then it is its closing brace's column (A355).",
    () {
      const lines = ['  if (first ||', '      second) {', '    work();', '  }'];
      final brackets = bracketsOf(lines, const {});

      final column = brackets.blockColumnOf(brackets.blockAround(3, 4)!);

      expect(column, 2);
    },
  );

  test(
    'Given a call whose arguments run over lines, its closing parenthesis after the last, '
    "when its guide's column is asked, "
    'then it is where its arguments start their words (A355).',
    () {
      const lines = ['  foo(', '    a,', '    b);'];
      final brackets = bracketsOf(lines, const {});

      final column = brackets.blockColumnOf(brackets.blockAround(2, 4)!);

      expect(column, 4);
    },
  );

  test(
    'Given a block whose body holds an empty line, its words further in than its closing brace, '
    "when its guide's column is asked, "
    "then the empty line is left out, the column its closing brace's (A355).",
    () {
      const lines = ['  if (ready) {', '', '    work();', '  }'];
      final brackets = bracketsOf(lines, const {});

      final column = brackets.blockColumnOf(brackets.blockAround(3, 4)!);

      expect(column, 2);
    },
  );

  test(
    'Given a call inside another, both opening on one line and closing after their last argument, '
    "when the guides down the inner call's first argument are asked with the inner call left out, "
    "then the outer call's guide stands at their opening line's column (A355).",
    () {
      const lines = ['  outer(inner(', '    first,', '    second));'];
      final brackets = bracketsOf(lines, const {});
      int pairOpenedAt(int offset) => brackets.pairs.indexWhere(
        (pair) => pair.openLine == 1 && pair.open == offset,
      );
      final outer = pairOpenedAt(lines[0].indexOf('('));
      final inner = pairOpenedAt(lines[0].lastIndexOf('('));

      final guides = brackets.guidesOn(2, without: inner);

      expect(
        [for (final guide in guides) (column: guide.column, pair: guide.pair)],
        [(column: 2, pair: outer)],
      );
    },
  );
}
