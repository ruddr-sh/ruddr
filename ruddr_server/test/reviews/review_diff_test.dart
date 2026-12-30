import 'dart:convert';

import 'package:ruddr_server/src/reviews/review_diff.dart';
import 'package:test/test.dart';

/// A patch's blocks read as git prints them (S202; [PatchBlocks]): each
/// file's block held while the text of its lines is within the bound, each
/// line's with its newline, never its sign nor a head; one past it cut, none
/// of its bytes held past the bound, wherever git's output breaks.
void main() {
  /// [patch]'s blocks as [PatchBlocks] reads them, at most [most] bytes of
  /// one's text held, given in pieces of [piece] bytes: each block's text,
  /// or null for one cut.
  List<String?> blocksOf(String patch, {required int most, int? piece}) {
    final bytes = utf8.encode(patch);
    final blocks = PatchBlocks(most: most);
    final size = piece ?? bytes.length;
    for (var at = 0; at < bytes.length; at += size) {
      blocks.add(bytes.sublist(at, (at + size).clamp(0, bytes.length)));
    }
    return [
      for (final block in blocks.close())
        block == null ? null : utf8.decode(block),
    ];
  }

  const first =
      'diff --git a/a.txt b/a.txt\n'
      'new file mode 100644\n'
      '--- /dev/null\n'
      '+++ b/a.txt\n'
      '@@ -0,0 +1 @@\n'
      '+a\n';
  const second =
      'diff --git a/b.txt b/b.txt\n'
      'new file mode 100644\n'
      '--- /dev/null\n'
      '+++ b/b.txt\n'
      '@@ -0,0 +1,2 @@\n'
      '+é diff --git x\n'
      '+bb\n';
  const third =
      'diff --git a/c.txt b/c.txt\n'
      'index 1111111..2222222 100644\n'
      '--- a/c.txt\n'
      '+++ b/c.txt\n'
      '@@ -1 +1 @@\n'
      '-c\n'
      '+d\n'
      '\\ No newline at end of file\n';

  group(
    'Given a patch of a.txt, b.txt and c.txt, whose b.txt\'s lines hold 19 bytes of text, "é diff --git x" and "bb" with their newlines, in a block of 111 bytes,',
    () {
      test(
        'when it\'s read whole with a bound of 19 bytes, '
        'then each block comes as git printed it.',
        () {
          expect(blocksOf(first + second + third, most: 19), [
            first,
            second,
            third,
          ]);
        },
      );

      test(
        'when it\'s read a byte at a time with a bound of 19 bytes, '
        'then each block comes as git printed it.',
        () {
          expect(blocksOf(first + second + third, most: 19, piece: 1), [
            first,
            second,
            third,
          ]);
        },
      );

      test(
        'when it\'s read a byte at a time with a bound of 18 bytes, '
        'then b.txt\'s block is cut, and a.txt\'s and c.txt\'s come whole.',
        () {
          expect(blocksOf(first + second + third, most: 18, piece: 1), [
            first,
            null,
            third,
          ]);
        },
      );

      test(
        'when it\'s read in pieces of 7 bytes with a bound of 18 bytes, '
        'then b.txt\'s block is cut, and a.txt\'s and c.txt\'s come whole.',
        () {
          expect(blocksOf(first + second + third, most: 18, piece: 7), [
            first,
            null,
            third,
          ]);
        },
      );
    },
  );

  test(
    'Given c.txt\'s block, its lines "c" and "d" 4 bytes of text with their newlines, under heads of 123 bytes and a line saying it has no newline at its end, '
    'when it\'s read with a bound of 4 bytes, '
    'then it comes whole.',
    () {
      expect(blocksOf(third, most: 4, piece: 3), [third]);
    },
  );

  test(
    'Given a patch whose one block ends with no newline, '
    'when it\'s read a byte at a time with a bound past its text, '
    'then it comes whole.',
    () {
      const block = 'diff --git a/a.txt b/a.txt\n@@ -0,0 +1 @@\n+a';

      expect(blocksOf(block, most: 1000, piece: 1), [block]);
    },
  );

  test(
    'Given a patch of two files, a line of the second reading as a block\'s start, '
    'when it is read for its hunks\' heads alone, a byte at a time, '
    'then each block holds its header and where its hunk stands, and none of its lines (A723).',
    () {
      final blocks = PatchBlocks.heads();
      for (final byte in utf8.encode('$first$second')) {
        blocks.add([byte]);
      }

      final read = [for (final block in blocks.close()) utf8.decode(block!)];

      expect(read, [
        'diff --git a/a.txt b/a.txt\n'
            'new file mode 100644\n'
            '--- /dev/null\n'
            '+++ b/a.txt\n'
            '@@ -0,0 +1 @@\n',
        'diff --git a/b.txt b/b.txt\n'
            'new file mode 100644\n'
            '--- /dev/null\n'
            '+++ b/b.txt\n'
            '@@ -0,0 +1,2 @@\n',
      ]);
    },
  );
}
