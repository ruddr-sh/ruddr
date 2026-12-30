import 'package:ruddr_server/src/word_list.dart';
import 'package:test/test.dart';

/// A list in a sentence reads the same wherever the server writes one (L721).
void main() {
  test(
    'Given the units S1, S2 and S3, '
    'when a sentence lists them, '
    'then one "and" stands before the last.',
    () {
      final listed = wordList(['S1', 'S2', 'S3']);

      expect(listed, 'S1, S2 and S3');
    },
  );

  test(
    'Given the units S1 and S2, '
    'when a sentence lists them, '
    'then "and" stands between them.',
    () {
      final listed = wordList(['S1', 'S2']);

      expect(listed, 'S1 and S2');
    },
  );

  test(
    'Given the agents claude, codex and grok, one of which to pick, '
    'when a sentence lists them, '
    'then "or" stands before the last.',
    () {
      final listed = wordList(['claude', 'codex', 'grok'], last: 'or');

      expect(listed, 'claude, codex or grok');
    },
  );
}
