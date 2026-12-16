import '../generated/protocol.dart';
import '../transcripts/adapter.dart' show imageMark, withImageMarks;

/// [words], the words a note or a thread is on, as its line to its agent
/// quotes them (S409; docs.md, A note on words): `the words “opens the
/// page”`, whole, on one line, each run of whitespace one space.
String wordsQuoted(QuotedWords words) =>
    'the words “${words.text.replaceAll(RegExp(r'\s+'), ' ').trim()}”';

/// What a thread on [words] tells its agent after your words that start it
/// (S409): an empty line, then `on the words “…”` ([wordsQuoted]); nothing
/// for none.
String toldOnWords(QuotedWords? words) =>
    words == null ? '' : '\n\non ${wordsQuoted(words)}';

/// [text], a message of yours in a thread on [words], as its thread shows
/// it: your words alone, without the line its agent was told the words by
/// after them ([toldOnWords]; L421), from the words the thread's file
/// keeps, whatever white space its agent's line lays between them, as
/// Claude's drops a paste's blank lines with an image (S340), its images'
/// marks kept after them ([withImageMarks]); [text] as it is for a thread
/// on none, or a message with no such line.
String yourWordsIn(String text, QuotedWords? words) {
  if (words == null) return text;
  final lines = text.trimRight().split('\n');
  var marks = 0;
  while (marks < lines.length - 1 &&
      lines[lines.length - 1 - marks] == imageMark) {
    marks++;
  }
  final said = lines.sublist(0, lines.length - marks).join('\n').trimRight();
  final told = 'on ${wordsQuoted(words)}';
  if (!said.endsWith(told)) return text;
  final yours = said.substring(0, said.length - told.length);
  if (yours.isNotEmpty && yours.trimRight() == yours) return text;
  return withImageMarks(yours.trimRight(), marks);
}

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
