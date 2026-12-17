/// How Ruddr reads and answers Grok's own Allow? dialog (S317, S430;
/// other-agents.md, *Allow? on Antigravity … Grok's is its own dialog*),
/// by what its screen shows: what it asks, its head and the command under
/// it ([askOn]); and its options, each by its number, which chooses it
/// alone, the one its mark rests on drawn `(●)` and the others `(○)`
/// (S317's probe on 2.0.9, S430's on 2.0.15, the same): a command's, "2
/// (●) Yes, proceed", "3 (○) No, reject (type to add feedback)", "4 (○)
/// Never allow: printf"; a file's, "2 (○) Yes, allow edits in … for this
/// session", "3 (●) Yes", "4 (○) No, reject (type to add feedback)"; then
/// one with no number, "Yes, and don't ask again for anything
/// (always-approve mode)".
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

  /// What the dialog open at [screen]'s foot asks, read off its frame
  /// above its options (S430's probe, 2.0.15): its head, `›  <words>`,
  /// for a file what those words name ([askIn]); else the command its `│`
  /// lines show under its head, Run and that command. A line of it too
  /// long for the frame goes on in `┆` lines, a `·` at the wrap standing
  /// for the space there; it reads whole, up to its options, each of its
  /// lines on a line of its own, as it runs. Null for a screen that shows
  /// no dialog, or neither.
  ({String tool, String summary})? askOn(String screen) {
    final lines = screen.split('\n');
    final (:start, :options) = _lastOptions(lines);
    if (options.isEmpty) return null;
    // Its lines, read up from its foot, each of its parts in order.
    final command = <List<String>>[];
    var line = <String>[];
    for (var i = start - 1; i >= 0; i--) {
      final inner = _framed.firstMatch(lines[i])?[1]?.trim();
      if (inner == null) return null;
      if (inner.isEmpty || inner.startsWith('→')) continue;
      if (_head.firstMatch(inner) case final head?) {
        if (askIn(head[1]!) case final file?) return file;
        if (line.isNotEmpty || command.isEmpty) return null;
        return (
          tool: 'Run',
          summary: command.reversed.map(_joined).join('\n'),
        );
      }
      final match = _commandLine.firstMatch(inner);
      if (match == null) return null;
      line.insert(0, match[2]!);
      // Its `│` begins it.
      if (match[1] == '│') {
        command.add(line);
        line = [];
      }
    }
    return null;
  }

  /// A line of the dialog's frame, what it holds inside.
  static final _framed = RegExp(r'^\s*┃(.*)$');

  /// Its head, its words.
  static final _head = RegExp(r'^›\s+(.*)$');

  /// What Grok's [words] for its dialog name, its head's and its words to
  /// hc alike: as it asks to change a file, `Allow Edit to <path>?`
  /// (S317's probe), or to delete one, `Allow Delete <path>?` (S499's
  /// probe of 2.0.21), the tool and the file; null for a command's, its
  /// own words for it, as `Write notes.txt`, which name no tool.
  ({String tool, String summary})? askIn(String words) =>
      switch (_allow.firstMatch(words) ?? _allowNamed.firstMatch(words)) {
        final match? => (tool: match[1]!, summary: match[2]!),
        null => null,
      };

  /// A file's ask: its tool and the file.
  static final _allow = RegExp(r'^Allow (\S+) to (.+)\?$');

  /// A file's ask with no "to": its tool, by its name, as Delete, and the
  /// file.
  static final _allowNamed = RegExp(r'^Allow ([A-Z]\S*) (.+)\?$');

  /// A command's line, `│`, or a line it goes on in past the frame's
  /// width, `┆`: which, and what it holds.
  static final _commandLine = RegExp(r'^([│┆]) ?(.*)$');

  /// A command's line from its [parts], the first `│`'s and each `┆`'s
  /// after it, a `·` at either side of a wrap the space there.
  static String _joined(List<String> parts) {
    final out = StringBuffer();
    for (final (index, part) in parts.indexed) {
      var text = part.trimRight();
      if (index > 0 && text.startsWith('·')) {
        text = ' ${text.substring(1)}';
      }
      if (index < parts.length - 1 && text.endsWith('·')) {
        text = '${text.substring(0, text.length - 1)} ';
      }
      out.write(text);
    }
    return '$out';
  }

  /// The last list of options on [screen], in order: the lines that draw
  /// one, with nothing but blank lines, or its frame's, between.
  static List<({String? number, bool marked, String words})> _optionsOn(
    String screen,
  ) => _lastOptions(screen.split('\n')).options;

  /// The last list of options of [lines] ([_optionsOn]), and the index of
  /// its first line; none at [lines]' end.
  static ({
    int start,
    List<({String? number, bool marked, String words})> options,
  })
  _lastOptions(List<String> lines) {
    for (var end = lines.length - 1; end >= 0; end--) {
      if (_option.firstMatch(lines[end]) == null) continue;
      final options = <({String? number, bool marked, String words})>[];
      var start = end;
      for (var i = end; i >= 0; i--) {
        final line = lines[i];
        if (line.replaceAll(RegExp(r'[┃│|]'), '').trim().isEmpty) continue;
        final match = _option.firstMatch(line);
        if (match == null) break;
        start = i;
        options.insert(0, (
          number: match[1],
          marked: match[2] == '●',
          words: match[3]!,
        ));
      }
      return (start: start, options: options);
    }
    return (start: lines.length, options: const []);
  }
}
