import 'package:ruddr_client/message_words.dart';
import 'package:test/test.dart';

// An issue's or a pull request's title as GitHub reads one: its code spans,
// their backticks off, and every other character as typed. A chat started
// on one is named by its words.

/// The runs of [title], each its words and whether it's code.
List<(String, {bool code})> runsOf(String title) => [
  for (final run in titleRunsOf(title)) (run.words, code: run.marks.code),
];

void main() {
  test('Given a title with two code spans, '
      'when its runs are read, '
      'then each span is code without its backticks, and the rest is not.', () {
    const title = 'Rename `berth` to `dock` everywhere';

    final runs = runsOf(title);

    expect(runs, [
      ('Rename ', code: false),
      ('berth', code: true),
      (' to ', code: false),
      ('dock', code: true),
      (' everywhere', code: false),
    ]);
  });

  test('Given a title that is one code span alone, '
      'when its runs are read, '
      'then its one run is the span\'s text, as code.', () {
    const title = '`moor()`';

    final runs = runsOf(title);

    expect(runs, [('moor()', code: true)]);
  });

  test('Given a title with __init__ in it, outside a code span, '
      'when its runs are read, '
      'then it stands as typed.', () {
    const title = 'Fix __init__.py';

    final runs = runsOf(title);

    expect(runs, [('Fix __init__.py', code: false)]);
  });

  test('Given a title with *args and **kwargs in it, '
      'when its runs are read, '
      'then their asterisks stand as typed.', () {
    const title = 'Pass *args and **kwargs** on';

    final runs = runsOf(title);

    expect(runs, [('Pass *args and **kwargs** on', code: false)]);
  });

  test('Given a title written as a link, [harbor](x), '
      'when its runs are read, '
      'then its brackets and its address stand as typed.', () {
    const title = '[harbor](x) Fix the dock';

    final runs = runsOf(title);

    expect(runs, [('[harbor](x) Fix the dock', code: false)]);
  });

  test('Given a title with an entity, a backslash and a tag in it, '
      'when its runs are read, '
      'then they stand as typed.', () {
    const title = r'Escape &amp; and \_ in <b>';

    final runs = runsOf(title);

    expect(runs, [(r'Escape &amp; and \_ in <b>', code: false)]);
  });

  test('Given a title with a backtick that nothing closes, '
      'when its runs are read, '
      'then the backtick stands as typed.', () {
    const title = 'Drop the ` in names';

    final runs = runsOf(title);

    expect(runs, [('Drop the ` in names', code: false)]);
  });

  test('Given a title with a code span and __init__ in it, '
      'when the chat started on it is named, '
      'then the name loses the span\'s backticks alone.', () {
    const title = 'The CLI forgets `--berth` in __init__';

    final name = startedNameOf(title);

    expect(name, 'The CLI forgets --berth in __init__');
  });

  test('Given a title with a code span in it, '
      'when what a Find looks in is read, '
      "then it's the title without the span's backticks, and as typed.", () {
    const title = 'The CLI forgets `--berth` on restart';

    final texts = titleTextsOf(title);

    expect(texts, [
      'The CLI forgets --berth on restart',
      'The CLI forgets `--berth` on restart',
    ]);
  });
}
