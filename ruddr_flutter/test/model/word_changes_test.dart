import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/word_changes.dart';

// The words a change's lines change (A136), as the first design compares a run of
// removed and added lines: past the diff's reach, which of them match
// isn't known, and none is marked.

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
}
