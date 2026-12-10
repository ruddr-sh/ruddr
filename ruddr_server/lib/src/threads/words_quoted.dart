import '../generated/protocol.dart';

/// [words], the words a note or a thread is on, as its line to its agent
/// quotes them (S409; docs.md, A note on words): `the words “opens the
/// page”`, whole, on one line, each run of whitespace one space.
String wordsQuoted(QuotedWords words) =>
    'the words “${words.text.replaceAll(RegExp(r'\s+'), ' ').trim()}”';

/// [words] as a thread's or a note's file keeps them: their text and where
/// they start; null for none.
Map<String, Object?>? wordsKept(QuotedWords? words) =>
    words == null ? null : {'text': words.text, 'start': words.start};

/// The words [entry], a line of a thread's or a note's file, keeps under
/// `words` ([wordsKept]); null for none, as a line written before S409.
QuotedWords? wordsIn(Map<String, Object?> entry) => switch (entry['words']) {
  {'text': final String text, 'start': final int start} => QuotedWords(
    text: text,
    start: start,
  ),
  _ => null,
};
