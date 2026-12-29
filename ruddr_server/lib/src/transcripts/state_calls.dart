import '../generated/protocol.dart';
import 'team_calls.dart' show teamCommand;

/// A call of the agents' CLI that changes its chat's state, as its line in
/// the run draws it (quiet.md, Only your words and the agent's replies to
/// them are bubbles): its kind, the block, and the line it gives the
/// block, null for a blank one.
typedef StateCall = ({ChatItemKind kind, String block, String? line});

/// A block's id, as the server takes it: lowercase letters, digits and -.
const _block = '[a-z0-9-]+';

/// A member's name, as hc names terminals (Roles.namePattern), that the
/// CLI doesn't read as a flag.
const _name = '(?!--)[a-z0-9_-]{1,32}';

/// One shell word a shell passes on as it is, unquoted: nothing it splits,
/// quotes, expands, globs or reads as a comment there.
const _plainWord = r'''[^\s|&;()<>'"$`\\*?\[\]{}~#]+''';

/// One shell word a shell passes on as it is: plain, in single quotes, or
/// in double quotes with nothing a shell expands inside.
const _word = '$_plainWord|\'[^\']*\'|"[^"\$`\\\\]*"';

/// One shell word in single quotes, or in double quotes with nothing a
/// shell expands inside.
const _quoted = r'''^'([^']*)'$|^"([^"$`\\]*)"$''';

/// A call that pipes in a here-document: `set` or `item`, its block, its
/// flags, and the here-document's word, quoted or not.
final _piped = RegExp(
  '^$teamCommand state (set|item) ($_block)(.*) '
  '<<([\'"]?)([A-Za-z_][A-Za-z0-9_]*)\\4\$',
);

/// A call that names the file its text is in: `set` or `item`, its block and
/// its flags, `--file` among them (L702).
final _fromFile = RegExp(
  '^$teamCommand state (set|item) ($_block)(.* --file .+)\$',
);

/// `--file` with one word, at its place.
final _fileFlag = RegExp(' --file (?:$_word)(?= --|\$)');

/// One flag of a set, at its place: `--title` with one word, or `--who`
/// with the names up to the next flag, none included.
final _setFlag = RegExp(' --(?:(title) ($_word)|(who)((?: $_name)*))');

/// One flag of an item, at its place: `--feature`, `--fix` or `--waits`
/// with one word, or `--who` with the names up to the next flag, none
/// included. An item has no steps or stage (the owner, 2026-11-12, note
/// state/n1), so the CLI takes no `--steps` or `--at`.
final _itemFlag = RegExp(
  ' --(?:(feature|fix|waits) ($_word)|(who)((?: $_name)*))',
);

final _drop = RegExp('^$teamCommand state (drop|done) ($_block) (.+)\$');

/// A fact's or a flag's drop, which names no line.
final _dropAlone = RegExp('^$teamCommand state drop ($_block)\$');

/// An item up next, a fact or a flag: its block, one word, then its line.
final _named = RegExp(
  '^$teamCommand state '
  '(?:next ($_block) --(?:feature|fix)|(?:fact|flag) ($_block)) '
  '(?:$_word) (.+)\$',
);
final _quotedLine = RegExp(_quoted);
final _plainLine = RegExp('^$_plainWord(?: +$_plainWord)*\$');
final _trailing = RegExp(r'\n+$');

/// The state line of the shell [command] an agent ran, when it is exactly
/// one of the forms the CLI takes (quiet.md, The CLI; design page 8, What
/// the agent writes), else null:
///
/// - `ruddr state set <id> [--title '<title>'] [--who <name>…] <<'MD'`,
///   or `ruddr state item <id>` with its flags (`--feature` or `--fix`
///   with its title, `--who`, `--waits`), then the
///   block's new line, its detail and `MD`: an update, with the first
///   line, trimmed; with `--file <file>` for the here-document (L702), an
///   update with no line, which the call doesn't say;
/// - `ruddr state next <id> --feature '<title>' '<line>'` (or `--fix`),
///   `ruddr state fact <id> '<label>' '<value>'` and
///   `ruddr state flag <id> '<title>' '<line>'`: an update, with that
///   line, the fact's value;
/// - `ruddr state drop <id> '<last line>'` or
///   `ruddr state done <id> '<line>'`: a drop, with that line; and
///   `ruddr state drop <id>` alone, a fact's or a flag's, a drop with no
///   line.
///
/// A word may be in single or double quotes, or none, and a line plain
/// words too. The here-document's word may be any, quoted or not, and only
/// its last line ends it, as a team call's ([teamCallOf]); each flag once,
/// as the CLI takes them, `--feature` and `--fix` as one. Anything around
/// the call, or a word a shell would change, leaves it a tool call, as do
/// `state show` and `state reply`, which change no line.
StateCall? stateCallOf(String command) {
  // Spaces after the word don't end a here-document: only newlines go.
  final lines = command.trimLeft().replaceFirst(_trailing, '').split('\n');
  final first = lines.first.trimRight();
  if (lines.length == 1) return _oneLineCall(first);
  final call = _piped.firstMatch(first);
  final word = call?[5];
  if (call == null || word == null || lines.last != word) return null;
  final body = lines.sublist(1, lines.length - 1);
  final flags = call[1] == 'set' ? _setFlag : _itemFlag;
  if (body.contains(word) || !_takesFlags(call[3]!, flags)) return null;
  final line = body.firstOrNull?.trim() ?? '';
  return (
    kind: ChatItemKind.stateUpdated,
    block: call[2]!,
    line: line.isEmpty ? null : line,
  );
}

/// The state line of a call on one line: a set or an item whose text is in a
/// file, a drop or a done, an item up next, a fact or a flag; null for none, or for a line a shell would
/// change, or a blank one.
StateCall? _oneLineCall(String call) {
  if (_dropAlone.firstMatch(call) case final drop?) {
    return (kind: ChatItemKind.stateDropped, block: drop[1]!, line: null);
  }
  if (_fromFile.firstMatch(call) case final from?) {
    final file = _fileFlag.firstMatch(from[3]!);
    if (file == null) return null;
    final flags = from[3]!.replaceRange(file.start, file.end, '');
    return _takesFlags(flags, from[1] == 'set' ? _setFlag : _itemFlag)
        ? (kind: ChatItemKind.stateUpdated, block: from[2]!, line: null)
        : null;
  }
  if (_drop.firstMatch(call) case final drop?) {
    final line = _lineOf(drop[3]!);
    if (line == null) return null;
    return (kind: ChatItemKind.stateDropped, block: drop[2]!, line: line);
  }
  if (_named.firstMatch(call) case final named?) {
    final line = _lineOf(named[3]!);
    if (line == null) return null;
    return (
      kind: ChatItemKind.stateUpdated,
      block: named[1] ?? named[2]!,
      line: line,
    );
  }
  return null;
}

/// Whether [flags], what a set or an item names between its block and its
/// here-document, are its flags whole as [flag] reads each, each once,
/// `--feature` and `--fix` as one.
bool _takesFlags(String flags, RegExp flag) {
  final seen = <String>{};
  var at = 0;
  while (at < flags.length) {
    final match = flag.matchAsPrefix(flags, at);
    if (match == null) return false;
    final name = match[1] ?? match[3]!;
    if (!seen.add(name == 'fix' ? 'feature' : name)) return false;
    at = match.end;
  }
  return true;
}

/// The line a drop, a done, an item up next, a fact or a flag names, from
/// what follows its words: one quoted word's text, or plain words, as the
/// CLI joins them, trimmed; null for what a shell would change, or a blank
/// line.
String? _lineOf(String words) {
  final String text;
  if (_quotedLine.firstMatch(words) case final quoted?) {
    text = quoted[1] ?? quoted[2]!;
  } else if (_plainLine.hasMatch(words)) {
    text = words.split(RegExp(' +')).join(' ');
  } else {
    return null;
  }
  final line = text.trim();
  return line.isEmpty ? null : line;
}
