/// How an agent gives one of Ruddr's calls its text (S609): the one place
/// that says each way, for the server, which teaches it with the skill and
/// names it in what it prints, and for the agents' CLI, whose help and
/// refusals name it. Apart from the client's main library, as it holds no
/// protocol.
library;

/// The ways an agent gives a call its text. Ruddr's words, the skill, the
/// help and what a call prints, are written once, for a text piped in, and
/// read each agent's own way ([read]), so none is told another's.
enum TextWay {
  /// Piped in, in a here-document in the call itself.
  piped(
    "Pipe Markdown in with a quoted here-document, `<<'MD'`, so `\$` and "
    'backticks stay as written.',
  ),

  /// From a file in its folder, for an agent whose rule runs a call unasked
  /// by the call's own words alone, as Codex's does: one a here-document, a
  /// redirect or a pipe feeds is off it (S107).
  file(
    'Where a call says `--file <file>`, write its text in a file in your '
    'folder first: your rule runs\nno call unasked with its text piped in or '
    'redirected.',
  );

  const TextWay(this.taught);

  /// What Ruddr's skill teaches of it, a paragraph of its own.
  final String taught;

  /// The variable an agent's launch names its way in, for the CLI.
  static const variable = 'RUDDR_TEXT_WAY';

  /// The way [environment] names, an agent's own; [piped] for none, as in
  /// your own terminal.
  static TextWay of(Map<String, String> environment) =>
      values.asNameMap()[environment[variable]] ?? piped;

  /// [words], written for a text piped in, as an agent of this way reads
  /// them: with [file], each here-document a call shows is `--file <file>`,
  /// and an example's lines are what its file holds.
  String read(String words) => switch (this) {
    piped => words,
    file =>
      words
          .replaceFirst(piped.taught, taught)
          .replaceAllMapped(
            _example,
            (example) =>
                '${example[1]}${example[2]}--file <file>\n'
                '${example[1]}with this in <file>:\n'
                '${example[3]}',
          )
          .replaceAll("<<'MD'", '--file <file>'),
  };

  /// An example: its call, indented, the lines its here-document gives it,
  /// and the line that ends them.
  static final _example = RegExp(
    r"^( *)(.*)<<'MD'\n((?:(?! *MD\n)(?!.*<<'MD').*\n)+) *MD\n",
    multiLine: true,
  );
}
