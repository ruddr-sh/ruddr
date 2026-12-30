import '../generated/protocol.dart';
import '../team/branches.dart';

/// The agents' CLI (SPEC §20), as ruddr_client's `bin/ruddr.dart` is
/// named and the roles teach it.
const teamCommand = 'ruddr';

/// A call of the agents' CLI that a team line draws (§19): its kind, the
/// member it names, as typed, and the text it pipes in, or the branch.
typedef TeamCall = ({ChatItemKind kind, String? toName, String text});

/// A role or a member's name, as hc names terminals: 1 to 32 of a-z 0-9 -
/// _ (Roles.namePattern).
const _name = '[a-z0-9_-]{1,32}';

/// A chat by its number, as `agent send` names one outside the caller's
/// team (S68): `chat:5`.
const _chatRef = 'chat:[1-9][0-9]{0,17}';

/// Whom `agent send` reaches: a name in the team, or a chat by its number.
const _sendTo = '(?:$_name|$_chatRef)';

final _chatNumber = RegExp('^chat:([1-9][0-9]{0,17})\$');

/// The chat [name] names by its number, as `chat:5` does (S68), or null
/// for a name in the team.
int? chatNumberOf(String? name) => switch (_chatNumber.firstMatch(name ?? '')) {
  final match? => int.parse(match[1]!),
  null => null,
};

/// A model or an effort, as `agent start` takes them (L351): a word a
/// shell passes on as it is, as `astra`, `claude-opus-5-5` or `xhigh`.
const _runsOnWord = '[A-Za-z0-9._-]+';

/// The file `--file` names (L702), a path a shell passes on as it is.
const _file = '[A-Za-z0-9._/-]+';

/// A flag of `agent start` with its value.
const _startFlag =
    'name $_name|worktree [^ ]+|model $_runsOnWord|effort $_runsOnWord';

final _start = RegExp(
  '^$teamCommand agent start ($_name)((?: --(?:$_startFlag))*) '
  '<<([\'"]?)([A-Za-z_][A-Za-z0-9_]*)\\3\$',
);

/// A start whose task is in a file.
final _startFrom = RegExp(
  '^$teamCommand agent start ($_name)'
  '((?: --(?:$_startFlag|file $_file))+)\$',
);
final _send = RegExp(
  '^$teamCommand agent send ($_sendTo) '
  '<<([\'"]?)([A-Za-z_][A-Za-z0-9_]*)\\2\$',
);

/// A send whose message is in a file, as Codex's agents send every one.
final _sendFrom = RegExp(
  '^$teamCommand agent send ($_sendTo) --file $_file\$',
);
final _worktree = RegExp('^$teamCommand worktree add ([^ ]+)\$');
final _fresh = RegExp('^$teamCommand agent fresh ($_name)\$');
final _flag = RegExp(' --(name|worktree|model|effort|file) ([^ ]+)');
final _trailing = RegExp(r'\n+$');

/// What a shell does more with than pass on: it splits, quotes, expands
/// or redirects there.
final _shellSpecial = RegExp(r'''[|&;()<>'"$`]''');

/// A brace expansion, which a shell makes more words of.
final _braces = RegExp(r'\{[^{}]*,[^{}]*\}');

/// Whether a shell passes [word] to the CLI as it is, one word, and it is
/// a branch by git's rule ([isBranchName]), the one the CLI's server
/// checks.
bool _isBranchWord(String word) =>
    !word.startsWith('#') &&
    !_shellSpecial.hasMatch(word) &&
    !_braces.hasMatch(word) &&
    isBranchName(word);

/// Whether [line] of a transcript may hold a call that writes to another
/// agent, `agent start` or `agent send` ([teamCallOf]): a cheap test before
/// it's parsed.
bool mayWrite(String line) =>
    line.contains('$teamCommand agent send ') ||
    line.contains('$teamCommand agent start ');

/// The team line of the shell [command] an agent ran, when it is exactly
/// one of the forms the roles teach, else null:
///
/// - `ruddr agent start <role> [--name <name>] [--worktree <branch>]`,
///   with `[--model <model>] [--effort <effort>] <<'MD'` after (L351),
///   then the task and `MD`, or `--file <file>` for the task (L702), whose
///   words the call doesn't say: a line with no text;
/// - `ruddr agent send <name> <<'MD'`, or `chat:<n>` for the name, then
///   the message and `MD`, or `--file <file>`, with no text likewise;
/// - `ruddr worktree add <branch>`;
/// - `ruddr agent fresh <name>` (S178).
///
/// The here-document's word may be any, quoted or not, and only its last
/// line ends it: a line of just that word before it, which a shell would
/// read as the end and run what follows, leaves it a tool call. Anything
/// around the call, such as a `cd` before it, a pipe after or a `;` after
/// a branch, leaves it a tool call too.
TeamCall? teamCallOf(String command) {
  // Spaces after the word don't end a here-document: only newlines go.
  final lines = command.trimLeft().replaceFirst(_trailing, '').split('\n');
  final first = lines.first.trimRight();
  if (lines.length == 1) {
    if (_fresh.firstMatch(first) case final fresh?) {
      return (kind: ChatItemKind.freshAgent, toName: fresh[1], text: '');
    }
    if (_sendFrom.firstMatch(first) case final send?) {
      return (kind: ChatItemKind.toAgent, toName: send[1], text: '');
    }
    if (_startFrom.firstMatch(first) case final start?) {
      final flags = _flagsIn(start[2]!);
      return flags == null || !flags.containsKey('file')
          ? null
          : _startOf(start[1]!, flags, '');
    }
    final worktree = _worktree.firstMatch(first);
    if (worktree == null || !_isBranchWord(worktree[1]!)) return null;
    return (kind: ChatItemKind.madeWorktree, toName: null, text: worktree[1]!);
  }
  final start = _start.firstMatch(first);
  final send = start == null ? _send.firstMatch(first) : null;
  final word = start?[4] ?? send?[3];
  if (word == null || lines.last != word) return null;
  final body = lines.sublist(1, lines.length - 1);
  if (body.contains(word)) return null;
  final text = body.join('\n');
  if (send != null) {
    return (kind: ChatItemKind.toAgent, toName: send[1], text: text);
  }
  final flags = _flagsIn(start![2]!);
  return flags == null ? null : _startOf(start[1]!, flags, text);
}

/// The flags of a start, each once, as the CLI takes them; null for one
/// given twice, or a branch a shell would change.
Map<String, String>? _flagsIn(String words) {
  final flags = <String, String>{};
  for (final flag in _flag.allMatches(words)) {
    if (flags.containsKey(flag[1])) return null;
    flags[flag[1]!] = flag[2]!;
  }
  if (flags['worktree'] case final branch? when !_isBranchWord(branch)) {
    return null;
  }
  return flags;
}

/// The line of a start in [role] with [flags], its task [text].
TeamCall _startOf(String role, Map<String, String> flags, String text) => (
  kind: ChatItemKind.startedAgent,
  toName: flags['name'] ?? role,
  text: text,
);

/// The one line `ruddr agent start` prints (§20): the member's name, then
/// its chat, which the start's team line takes ([printedChatOf]), and what it
/// runs on [besides], where its role's agent isn't here (A652): `started
/// implementer, chat 12 · on Codex: Claude, which its role names, isn't on
/// this PC`.
String startedLine(String name, int chatId, {String? besides}) =>
    'started $name, chat $chatId${_besides(besides)}';

String _besides(String? besides) => besides == null ? '' : ' · $besides';

/// The one line `ruddr agent send` prints: the name sent to, then its chat,
/// and what the message [waits] for, where nobody reads it yet (S818, S916):
/// `sent to reviewer, chat 5 · waits for its usage limit, until 11:01`, or
/// `· waits for the owner's answer`.
String sentLine(String name, int chatId, {String? waits}) =>
    'sent to $name, chat $chatId${waits == null ? '' : ' · waits for $waits'}';

/// The one line `ruddr agent fresh` prints (S178): the member's name, then
/// its chat, which the call's team line takes ([printedChatOf]).
String freshLine(String name, int chatId) =>
    'started $name fresh, chat $chatId';

/// The line `ruddr agent fresh` prints for a member whose own work runs on,
/// its background shells, which starts fresh at its next rest once they
/// end (L445): no team line takes it, as nothing started yet.
String freshAtRestLine(String name, int chatId) =>
    '$name starts fresh once its shells end, chat $chatId';

/// The line `ruddr agent start` prints for a member that waits, as Pause
/// all stands (S696; §21), and starts, or comes in with [comesIn], as the
/// owner pulls Resume all, and `ruddr agent fresh`'s, with [fresh]: no team
/// line takes it, as nothing started yet. What it runs on [besides] is said as
/// [startedLine] says it.
String startWaitsLine(
  String name,
  int chatId, {
  bool comesIn = false,
  bool fresh = false,
  String? besides,
}) =>
    'all is paused: $name ${comesIn ? 'comes in' : 'starts'}'
    '${fresh ? ' fresh' : ''} as soon as the owner resumes all, '
    'chat $chatId${_besides(besides)}';

final _started = RegExp(
  '^started $_name, chat ([1-9][0-9]{0,17})(?: · on [^\n]+)?\$',
);
final _sent = RegExp(
  '^sent to $_sendTo, chat ([1-9][0-9]{0,17})(?: · waits for [^\n]+)?\$',
);
final _freshened = RegExp('^started $_name fresh, chat ([1-9][0-9]{0,17})\$');

/// What a team call's [output] says, when it is just [startedLine],
/// [sentLine] or [freshLine]: the kind of call that prints it, and the
/// chat. Else null.
({ChatItemKind kind, int chatId})? printedChatOf(String output) {
  final text = output.trim();
  if (_started.firstMatch(text) case final started?) {
    return (kind: ChatItemKind.startedAgent, chatId: int.parse(started[1]!));
  }
  if (_sent.firstMatch(text) case final sent?) {
    return (kind: ChatItemKind.toAgent, chatId: int.parse(sent[1]!));
  }
  if (_freshened.firstMatch(text) case final fresh?) {
    return (kind: ChatItemKind.freshAgent, chatId: int.parse(fresh[1]!));
  }
  return null;
}
