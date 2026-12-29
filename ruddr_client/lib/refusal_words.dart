/// How a refusal's one text reads to a person, where it has no words of its
/// own for them (S839): the app shows it so, and the server says an agent's
/// record's reason so. Apart from the client's main library, as it holds no
/// protocol.
library;

/// [words], a refusal's one text, as a sentence: its capital, but for a name,
/// a program's, a file's or a decision's, which is written as it is, and its
/// full stop.
String sentenceOf(String words) {
  if (words.isEmpty) return words;
  final begins = _name.hasMatch(words)
      ? words
      : words[0].toUpperCase() + words.substring(1);
  return _ended.hasMatch(begins) ? begins : '$begins.';
}

/// A name at the start of a refusal's text: a program's, or a first word that
/// no sentence begins with, as `docs/notes.md`, `shell/p8` or `s24`.
final _name = RegExp(r'^((hc|gh|git|npm|curl|ruddr|systemd)\b|\S*[/._~\d]\S)');

/// The end of a sentence, a quote or a bracket closed after it included.
final _ended = RegExp(r'[.!?…]["”’`)\]]*$');
