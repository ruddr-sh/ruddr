/// How Ruddr answers Grok's own Allow? dialog (S317; other-agents.md,
/// *Allow? on Antigravity … Grok's is its own dialog*), by the options its
/// screen shows, each by its number, which chooses it alone, the one its
/// mark rests on drawn `(●)` and the others `(○)` (S317's probe): a
/// command's, "2 (●) Yes, proceed", "3 (○) No, reject (type to add
/// feedback)", "4 (○) Never allow: printf"; a file's, "2 (○) Yes, allow
/// edits in … for this session", "3 (●) Yes", "4 (○) No, reject (type to
/// add feedback)"; then one with no number, "Yes, and don't ask again for
/// anything (always-approve mode)".
///
/// Allow chooses this one call's yes, "Yes" or "Yes, proceed", never one
/// that allows more; deny chooses "No, reject", each by its number. Words
/// with a deny go in its own box, which typing a key opens on that option:
/// the mark moves there, a key and a backspace leave its box open and
/// empty, and the words go in as typed, then Enter, so the turn goes on
/// with them. A screen that shows no option for the answer takes no key.
final class GrokDialog {
  const GrokDialog();

  /// An option of its list: its number, if any, the mark, and its words.
  static final _option = RegExp(r'^[\s┃│|]*(\d)?\s*\(([●○])\)\s+(\S.*?)\s*$');

  /// The keys, by hc's names, that answer the dialog open at [screen]'s
  /// foot as [allow] says, and, for a deny with [reason]'s words, whether
  /// they go in its box after them; null when it shows no option for that
  /// answer.
  ({List<String> keys, String? words})? answerOn(
    String screen, {
    required bool allow,
    String? reason,
  }) {
    final options = _optionsOn(screen);
    final wanted = options.indexWhere(
      (option) =>
          option.number != null &&
          (allow
              ? option.words == 'Yes' || option.words == 'Yes, proceed'
              : option.words.startsWith('No, reject')),
    );
    if (wanted < 0) return null;
    final words = reason?.trim() ?? '';
    final chosen = options[wanted];
    if (allow || words.isEmpty || !chosen.words.contains('feedback')) {
      return (keys: [chosen.number!], words: null);
    }
    final marked = options.indexWhere((option) => option.marked);
    final moves = wanted - (marked < 0 ? 0 : marked);
    return (
      keys: [
        for (var i = 0; i < moves.abs(); i++) moves > 0 ? 'down' : 'up',
        'a',
        'backspace',
      ],
      words: words,
    );
  }

  /// The last list of options on [screen], in order: the lines that draw
  /// one, with nothing but blank lines, or its frame's, between.
  static List<({String? number, bool marked, String words})> _optionsOn(
    String screen,
  ) {
    final lines = screen.split('\n');
    for (var end = lines.length - 1; end >= 0; end--) {
      if (_option.firstMatch(lines[end]) == null) continue;
      final options = <({String? number, bool marked, String words})>[];
      for (var i = end; i >= 0; i--) {
        final line = lines[i];
        if (line.replaceAll(RegExp(r'[┃│|]'), '').trim().isEmpty) continue;
        final match = _option.firstMatch(line);
        if (match == null) break;
        options.insert(0, (
          number: match[1],
          marked: match[2] == '●',
          words: match[3]!,
        ));
      }
      return options;
    }
    return const [];
  }
}
