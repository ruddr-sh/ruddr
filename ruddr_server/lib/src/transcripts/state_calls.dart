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

/// One shell word in single quotes, or in double quotes with nothing a
/// shell expands inside.
const _quoted = r'''^'([^']*)'$|^"([^"$`\\]*)"$''';

final _set = RegExp(
  '^$teamCommand state set ($_block)(.*) '
  '<<([\'"]?)([A-Za-z_][A-Za-z0-9_]*)\\3\$',
);

/// One flag of a set, at its place: `--title` with one word, or `--who`
/// with the names up to the next flag, none included.
final _setFlag = RegExp(
  ' --(?:(title) ($_plainWord|\'[^\']*\'|"[^"\$`\\\\]*")|(who)((?: $_name)*))',
);

final _drop = RegExp('^$teamCommand state drop ($_block) (.+)\$');
final _quotedLine = RegExp(_quoted);
final _plainLine = RegExp('^$_plainWord(?: +$_plainWord)*\$');
final _trailing = RegExp(r'\n+$');

/// The state line of the shell [command] an agent ran, when it is exactly
/// one of the forms the quiet skill teaches, else null:
///
/// - `ruddr state set <id> [--title '<title>'] [--who <name>…] <<'MD'`,
///   then the block's new line, its detail and `MD`: an update, with the
///   first line, trimmed;
/// - `ruddr state drop <id> '<last line>'`, in double quotes or none too:
///   a drop, with that line.
///
/// The here-document's word may be any, quoted or not, and only its last
/// line ends it, as a team call's ([teamCallOf]); each flag once, as the
/// CLI takes them. Anything around the call, or a word a shell would
/// change, leaves it a tool call, as do `state show` and `state reply`,
/// which change no line.
StateCall? stateCallOf(String command) {
  // Spaces after the word don't end a here-document: only newlines go.
  final lines = command.trimLeft().replaceFirst(_trailing, '').split('\n');
  final first = lines.first.trimRight();
  if (lines.length == 1) {
    final drop = _drop.firstMatch(first);
    if (drop == null) return null;
    final line = _lineOf(drop[2]!);
    if (line == null) return null;
    return (kind: ChatItemKind.stateDropped, block: drop[1]!, line: line);
  }
  final set = _set.firstMatch(first);
  final word = set?[4];
  if (set == null || word == null || lines.last != word) return null;
  final body = lines.sublist(1, lines.length - 1);
  if (body.contains(word) || !_takesFlags(set[2]!)) return null;
  final line = body.firstOrNull?.trim() ?? '';
  return (
    kind: ChatItemKind.stateUpdated,
    block: set[1]!,
    line: line.isEmpty ? null : line,
  );
}

/// Whether [flags], what a set names between its block and its
/// here-document, are its flags whole, each once.
bool _takesFlags(String flags) {
  final seen = <String>{};
  var at = 0;
  while (at < flags.length) {
    final flag = _setFlag.matchAsPrefix(flags, at);
    if (flag == null || !seen.add(flag[1] ?? flag[3]!)) return false;
    at = flag.end;
  }
  return true;
}

/// The last line a drop names, from what follows its block: one quoted
/// word's text, or plain words, as the CLI joins them, trimmed; null for
/// what a shell would change, or a blank line.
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
