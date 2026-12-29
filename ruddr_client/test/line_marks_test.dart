import 'package:ruddr_client/line_marks.dart';
import 'package:test/test.dart';

/// What finds a text's lines again in what it reads later (A617).
void main() {
  group('Given lines 3 to 4 of a text of six, "c" and "d",', () {
    final text = lineMarksOf(['a', 'b', 'c', 'd', 'e', 'f']);

    ({int first, int last})? standing(List<String> now) =>
        linesStanding(['c', 'd'], first: 3, marks: text, now: now);

    test('when the text is the same, then they stand at 3 to 4.', () {
      expect(standing(['a', 'b', 'c', 'd', 'e', 'f']), (first: 3, last: 4));
    });

    test('when two lines come above them, '
        'then they stand at 5 to 6.', () {
      expect(standing(['x', 'a', 'y', 'b', 'c', 'd', 'e', 'f']), (
        first: 5,
        last: 6,
      ));
    });

    test('when a line above them goes, '
        'then they stand at 2 to 3.', () {
      expect(standing(['b', 'c', 'd', 'e', 'f']), (first: 2, last: 3));
    });

    test('when one of them is rewritten, '
        'then they stand nowhere.', () {
      expect(standing(['a', 'b', 'c', 'D', 'e', 'f']), isNull);
    });

    test('when a line comes between them, '
        'then they stand nowhere.', () {
      expect(standing(['a', 'b', 'c', 'x', 'd', 'e', 'f']), isNull);
    });

    test('when both go, '
        'then they stand nowhere.', () {
      expect(standing(['a', 'b', 'e', 'f']), isNull);
    });

    test('when lines come right above and right under them, '
        'then they stand at 4 to 5.', () {
      expect(standing(['a', 'b', 'x', 'c', 'd', 'y', 'e', 'f']), (
        first: 4,
        last: 5,
      ));
    });
  });

  group('Given line 5 of a text that reads "end" at 2 and at 5,', () {
    final text = lineMarksOf(['one', 'end', '', 'two', 'end']);

    ({int first, int last})? standing(List<String> now) =>
        linesStanding(['end'], first: 5, marks: text, now: now);

    test('when a third of them comes above both, '
        'then it stands at 7, the last.', () {
      expect(
        standing(['zero', 'end', 'one', 'end', '', 'two', 'end']),
        (first: 7, last: 7),
      );
    });

    test('when it goes, '
        'then it stands nowhere, though the other does.', () {
      expect(standing(['one', 'end', '', 'two']), isNull);
    });
  });

  test("Given a text's lines, one ending in a carriage return, "
      'when they are marked, '
      'then each has its own mark, that one the same as without it.', () {
    final marks = marksIn(lineMarksOf(['a', '', 'b\r', 'b']));

    expect(
      (marks.length, marks.toSet().length, marks[2] == marks[3]),
      (
        4,
        3,
        true,
      ),
    );
  });

  test('Given lines 2 to 3 of a text whose lines all end in a carriage return, '
      'when they are looked for in the same text without them, a line above, '
      'then they stand at 3 to 4.', () {
    final marks = lineMarksOf(['a\r', 'b\r', 'c\r']);

    expect(
      linesStanding(
        ['b\r', 'c\r'],
        first: 2,
        marks: marks,
        now: ['x', 'a', 'b', 'c'],
      ),
      (first: 3, last: 4),
    );
  });

  test('Given a text rewritten past what the diff reads but for its line 2, '
      'when that line is looked for, '
      'then it stands nowhere.', () {
    final marks = lineMarksOf([
      'was',
      'kept',
      for (var line = 0; line < 4000; line++) 'was $line',
    ]);

    expect(
      linesStanding(
        ['kept'],
        first: 2,
        marks: marks,
        now: [
          'is',
          'kept',
          for (var line = 0; line < 4000; line++) 'is $line',
        ],
      ),
      isNull,
    );
  });

  test('Given a text of two lines, '
      'when a third of it is looked for, '
      'then it stands nowhere.', () {
    final marks = lineMarksOf(['a', 'b']);

    expect(
      linesStanding(['c'], first: 3, marks: marks, now: ['a', 'b', 'c']),
      isNull,
    );
  });
}
