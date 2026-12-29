import 'package:ruddr_client/message_words.dart';
import 'package:test/test.dart';

// A message whose Markdown the parser fails on (S758): it is read and drawn
// as written, so it never costs the messages around it.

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
    'Given a text with a footnote whose own words are a list, on which the Markdown parser fails by a type of its own, '
    'when its words are read, '
    'then they are the text as written.',
    () {
      const text = '[^1]: - [^1]';

      expect(messageWordsOf(text), text);
    },
  );

  test(
    'Given a text of 3,000 lists each in the one before, too deep for the Markdown parser, '
    'when its words are read, '
    'then they are the text as written.',
    () {
      final text = '${'- ' * 3000}tide';

      expect(messageWordsOf(text), text);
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
}
