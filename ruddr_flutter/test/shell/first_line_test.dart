import 'package:ruddr_flutter/src/shell/message_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Given words that open with bold, a code span and a link, '
      'when their first line is read, '
      'then it reads their words without the marks.', () {
    const text =
        '**B** holds: run `flutter test` as [the page](https://example.com) '
        'says.';

    final line = firstLineOf(text);

    expect(line, 'B holds: run flutter test as the page says.');
  });

  test('Given words whose first line is a bold word and a code span alone, '
      'when their first line is read, '
      'then it reads the words of both.', () {
    const text = '**Approved:** `18083b0a`';

    final line = firstLineOf(text);

    expect(line, 'Approved: 18083b0a');
  });

  test('Given words that open with a list whose first item holds a list, '
      'when their first line is read, '
      'then it reads the first item\'s own words.', () {
    const text = '- S24 lands first:\n  - its server unit\n- S25 follows it.';

    final line = firstLineOf(text);

    expect(line, 'S24 lands first:');
  });

  test('Given words of two paragraphs, '
      'when their first line is read, '
      'then it reads the first paragraph alone.', () {
    const text = 'A24 is approved.\n\nIt lands with S24.';

    final line = firstLineOf(text);

    expect(line, 'A24 is approved.');
  });

  test('Given a paragraph written on two lines, '
      'when its first line is read, '
      'then it reads up to the line break.', () {
    const text = 'A24 is approved\nand lands with S24.';

    final line = firstLineOf(text);

    expect(line, 'A24 is approved');
  });

  test('Given words that open with a heading, '
      'when their first line is read, '
      'then it reads the heading\'s words.', () {
    const text = '## Round 2\n\nS24 is in its last review.';

    final line = firstLineOf(text);

    expect(line, 'Round 2');
  });

  test('Given words that open with a list, '
      'when their first line is read, '
      'then it reads its first item.', () {
    const text = '- **S24** lands first.\n- S25 follows it.';

    final line = firstLineOf(text);

    expect(line, 'S24 lands first.');
  });

  test('Given words that open with a code block, '
      'when their first line is read, '
      'then it reads the code\'s first line.', () {
    const text = '```\nflutter test test/shell\nflutter analyze\n```';

    final line = firstLineOf(text);

    expect(line, 'flutter test test/shell');
  });

  test('Given words that are an image alone, '
      'when their first line is read, '
      "then it reads the image's words, as its bubble shows them.", () {
    const text = '![The empty state](empty.png)';

    final line = firstLineOf(text);

    expect(line, 'The empty state');
  });
}
