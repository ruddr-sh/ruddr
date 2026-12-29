import 'package:ruddr_client/message_words.dart';
import 'package:test/test.dart';

// A message whose Markdown the parser failed on (S758): it is read and drawn,
// so it never costs the messages around it; and one long with no space in it,
// which is read at once.

void main() {
  test(
    "Given a text with a table right after a footnote's mark, on which the Markdown parser never goes on, "
    'when its words are read, '
    'then they are the text as written.',
    () {
      const text = '[^1]| tide | b |\n|---|---|\n| c | d |';

      expect(messageWordsOf(text), text);
    },
  );

  test(
    'Given a text with a footnote whose own words are a list, '
    'when its words are read, '
    "then they start with the list's one item, the footnote's number.",
    () {
      const text = '[^1]: - [^1]';

      expect(messageWordsOf(text), startsWith('• 1'));
    },
  );

  test(
    'Given a text of 3,000 lists each in the one before, '
    'when its words are read, '
    'then they still end with the word the last one holds.',
    () {
      final text = '${'- ' * 3000}tide';

      expect(messageWordsOf(text), endsWith('- tide'));
    },
  );

  test(
    "Given a text with a table right after a footnote's mark, on which the Markdown parser never goes on, "
    'when it is parsed for its bubble, '
    'then it is one paragraph, as written.',
    () {
      const text = '[^1]| tide | b |\n|---|---|\n| c | d |';

      final [paragraph] = parseMessage(text);

      expect(paragraph.textContent, text);
    },
  );

  group('Given a text of one word of 65,000 letters,', () {
    final text = 'a' * 65000;

    test(
      'when its words are read, '
      'then they are the word whole, read in a moment.',
      () {
        final (words, took) = timed(() => messageWordsOf(text));

        expect((words == text, took < aMoment), (true, true));
      },
    );

    test(
      "when it is read as a table's cell, "
      'then its words are the word whole, read in a moment.',
      () {
        final (words, took) = timed(() => messageWordsOf(text, inline: true));

        expect((words == text, took < aMoment), (true, true));
      },
    );
  });

  test('Given a text of 65,000 opening brackets, '
      'when its words are read, '
      'then they are the brackets as written, read in a moment.', () {
    final text = '[' * 65000;

    final (words, took) = timed(() => messageWordsOf(text));

    expect((words == text, took < aMoment), (true, true));
  });

  test(
    'Given a text that opens and closes emphasis over and over, never its own, 65,000 characters of it, '
    'when its words are read, '
    'then they are read in a moment.',
    () {
      final text = '*a_ ' * 16250;

      final (_, took) = timed(() => messageWordsOf(text));

      expect(took, lessThan(aMoment));
    },
  );

  test(
    "Given a text that starts a link's address over and over and never ends one, 65,000 characters of it, "
    'when its words are read, '
    'then they are the text as written, read in a moment.',
    () {
      final text = '[a](' * 16250;

      final (words, took) = timed(() => messageWordsOf(text));

      expect((words == text, took < aMoment), (true, true));
    },
  );

  group(
    'Given a text with an image described as The "Save" button\'s <b> mark,',
    () {
      const image =
          '![The "Save" button\'s <b> mark](https://example.com/save.png)';

      test('when its words are read, '
          'then the image reads as it was described.', () {
        expect(messageWordsOf(image), 'The "Save" button\'s <b> mark');
      });

      test("when it is read as a table's cell, "
          'then the image reads as it was described.', () {
        expect(
          messageWordsOf(image, inline: true),
          'The "Save" button\'s <b> mark',
        );
      });
    },
  );
}

/// The longest a text takes to read that never stands still: far more than
/// one does on a busy computer, and far less than the minute or more a text
/// read again from each of its characters takes.
const aMoment = Duration(seconds: 5);

/// What [read] gives, and how long it took.
(T, Duration) timed<T>(T Function() read) {
  final clock = Stopwatch()..start();
  final given = read();
  return (given, clock.elapsed);
}
