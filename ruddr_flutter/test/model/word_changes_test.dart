import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/word_changes.dart';

// The words a change's lines change (A136), as the review's first design
// compares a run of removed and added lines: past the diff's reach, which of
// them match isn't known, and none is marked. Each run's are read as a line of
// it is drawn (A164), and a run that only adds or only removes lines has none.

/// The words each line of [change] changes, as each is drawn, by its line;
/// none for a line that changes none.
Map<ReviewLine, List<WordRange>> changedWordsOf(ReviewChange change) => {
  for (final line in change.lines)
    if (changedWordsOn(change, line) case final words when words.isNotEmpty)
      line: words,
};

void main() {
  test(
    'Given a change that replaces a line of 1600 words with a line of 1600 others, the word survives standing between them on both, '
    'when the words it changes are worked out, '
    'then none is marked, the surviving word with the rest.',
    () {
      final change = ReviewChange(
        id: 'c1',
        lines: [
          ReviewLine(
            kind: ReviewLineKind.removed,
            oldLine: 1,
            text: [
              for (var at = 0; at < 800; at++) 'gone$at',
              'survives',
              for (var at = 800; at < 1600; at++) 'gone$at',
            ].join(' '),
          ),
          ReviewLine(
            kind: ReviewLineKind.added,
            newLine: 1,
            text: [
              for (var at = 0; at < 800; at++) 'came$at',
              'survives',
              for (var at = 800; at < 1600; at++) 'came$at',
            ].join(' '),
          ),
        ],
      );

      final changed = changedWordsOf(change);

      expect(changed, isEmpty);
    },
  );

  test(
    'Given a change that replaces "final a = 1;" with "final a = 2;", then, past a line around them, adds "final b = 3;", '
    'when the words its replacing line and the line it adds change are read, each as it is drawn, '
    'then its replacing line changes the 2, and the line it adds none.',
    () {
      const replacing = ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 1,
        text: 'final a = 2;',
      );
      const adds = ReviewLine(
        kind: ReviewLineKind.added,
        newLine: 3,
        text: 'final b = 3;',
      );
      const change = ReviewChange(
        id: 'c1',
        lines: [
          ReviewLine(
            kind: ReviewLineKind.removed,
            oldLine: 1,
            text: 'final a = 1;',
          ),
          replacing,
          ReviewLine(
            kind: ReviewLineKind.context,
            oldLine: 2,
            newLine: 2,
            text: '',
          ),
          adds,
        ],
      );

      final changed = [
        changedWordsOn(change, replacing),
        changedWordsOn(change, adds),
      ];

      expect(changed, [
        [(start: 10, end: 11)],
        <WordRange>[],
      ]);
    },
  );
}
