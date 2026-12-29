import 'package:ruddr_client/note_words.dart';
import 'package:test/test.dart';

// A note's text holds each of its pictures as a token in its place, and its
// words are read apart from them (A608).

void main() {
  test(
    'Given the text From [image 1] to [image 2]. of a note with two pictures, '
    'when its words are read apart, '
    'then they hold no token, and each picture its place.',
    () {
      final read = noteWordsIn('From [image 1] to [image 2].', 2);

      expect(read.words, 'From  to .');
      expect(read.at, [5, 9]);
    },
  );

  test('Given the words From  to . with pictures at 5 and 9, '
      'when they are put together, '
      'then each token stands in its place.', () {
    expect(noteTextOf('From  to .', [5, 9]), 'From [image 1] to [image 2].');
  });

  test('Given the text See [image 7]. of a note with one picture, '
      'when its words are read apart, '
      'then the token is words, and the picture stands after them.', () {
    final read = noteWordsIn('See [image 7].', 1);

    expect(read.words, 'See [image 7].');
    expect(read.at, [14]);
  });

  group('Given the text [image 1]test it of a note with one picture,', () {
    const text = '[image 1]test it';

    test('when the places of test are read in its words, '
        'then they are the first four.', () {
      expect((inNoteWords(text, 1, 9), inNoteWords(text, 1, 13)), (0, 4));
    });

    test('when the first four of its words are read in its text, '
        'then they are those of test.', () {
      final start = inNoteText([0], 0);
      final end = inNoteText([0], 4, end: true);

      expect(text.substring(start, end), 'test');
    });
  });

  test('Given a note with one picture twice, from before placements, '
      'when they are named, '
      'then each is its own.', () {
    expect(placementsFor(['belt.png', 'belt.png']), [
      'belt.png#1',
      'belt.png#2',
    ]);
  });
}
