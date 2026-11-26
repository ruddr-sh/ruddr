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
}
