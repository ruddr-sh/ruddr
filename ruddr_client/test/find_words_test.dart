import 'package:ruddr_client/find_words.dart';
import 'package:test/test.dart';

void main() {
  /// What [typed] marks in [text], as it stands there.
  List<String> marked(String typed, String text) => [
    for (final mark in FindWords.of(typed).marksIn(text))
      text.substring(mark.start, mark.end),
  ];

  test(
    'Given a text whose words have accents and capitals, '
    'when a Find looks for one of them in small letters without its accents, '
    'then it marks the word as it stands there.',
    () {
      expect(marked('observacoes', 'As Observações de 2 maio'), [
        'Observações',
      ]);
    },
  );

  test(
    'Given a text that writes a letter and its accent apart, '
    'when a Find looks for its word, '
    'then it marks the word with its accents.',
    () {
      expect(marked('cafe', 'Um cafe\u0301 curto'), ['cafe\u0301']);
    },
  );

  test(
    'Given a text that holds two words apart, '
    'when a Find looks for them in the other order, '
    'then the text holds them and each is marked where it stands.',
    () {
      const text = 'The window is how full its context is';

      expect(FindWords.of('context window').heldBy(text), isTrue);
      expect(marked('context window', text), ['window', 'context']);
    },
  );

  test(
    'Given a text that holds one of two words, '
    'when a Find looks for both, '
    "then the text doesn't hold them.",
    () {
      expect(FindWords.of('context tide').heldBy('Its context'), isFalse);
    },
  );

  test(
    'Given a text that holds two words together and then apart, '
    'when a Find looks for them in quotes, '
    'then it marks them only where they stand together.',
    () {
      expect(
        marked('"context window"', 'A context  window, a window of context'),
        ['context  window'],
      );
    },
  );

  test(
    'Given a text with a word that holds a shorter one, '
    'when a Find looks for both, '
    'then it marks them as one.',
    () {
      expect(marked('text context', 'Its context.'), ['context']);
    },
  );

  test(
    'Given any text, '
    'when a Find looks for spaces and an empty pair of quotes, '
    'then it looks for nothing.',
    () {
      final words = FindWords.of('  "" ');

      expect(words.isEmpty, isTrue);
      expect(words.heldBy('Any text'), isFalse);
      expect(words.marksIn('Any text'), isEmpty);
    },
  );

  test(
    "Given a text with a pattern's signs, "
    'when a Find looks for them, '
    'then it finds them as they stand.',
    () {
      expect(marked('a.b(c)', 'axb(c) and a.b(c)'), ['a.b(c)']);
    },
  );

  test(
    'Given a text of plain letters, one with accents, and one that writes a letter and its accent apart, '
    'when each is folded to be looked in, '
    'then it reads as a Find folds it word by word.',
    () {
      const texts = ['The Dredger', 'Já É AÇÃO', 'Um CAFE\u0301 curto'];

      expect(
        [for (final text in texts) foldedText(text)],
        [for (final text in texts) foldWords(text).text],
      );
    },
  );

  test(
    'Given a text folded already, '
    'when it is asked for each word of a Find, one of them in quotes, '
    'then it holds those it has, spaces in quotes as many as they are.',
    () {
      final words = FindWords.of('window "Context  Window" tide');
      final folded = foldedText('A context   window');

      expect(
        [for (final pattern in words.patterns) folded.contains(pattern)],
        [true, true, false],
      );
    },
  );
}
