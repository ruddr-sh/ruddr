import '../generated/protocol.dart' show ToolKind;
import 'named_command.dart';

/// hc's reason for a terminal its own stop ended, as by `hc server stop`
/// (S772).
const hcStopReason = 'server_stop';

/// What a restart's pause line says stopped its agent's terminal (S233;
/// startup.md, The agents after a restart; design page 41, section 4,
/// "Paused at 14:33 · WSL restarted"): hc's reason for a terminal it lost
/// (HcTerminal.lost), in words, by where the server runs.
///
/// | hc's reason          | in WSL              | elsewhere               |
/// |----------------------|---------------------|-------------------------|
/// | `stopped_by_restart` | WSL restarted       | hc restarted            |
/// | `host_shutdown`      | WSL shut down       | logged out or shut down |
/// | `holder_lost`        | hc's holder stopped | hc's holder stopped     |
/// | `server_stop`        | hc was stopped      | hc was stopped          |
///
/// hc tells `stopped_by_restart` of a terminal that wasn't running any more
/// once it started again, which in WSL is WSL's restart; `host_shutdown`
/// when the host shut down or its user logged out, which in WSL is WSL
/// shutting down; `holder_lost` when its holder, the process that keeps
/// its terminals, died; `server_stop` when hc was stopped by hand, as by
/// `hc server stop`, and ended its terminals with it (S772). Null for any
/// other reason, and for none: a terminal hc no longer lists says nothing of
/// why.
String? restartWords(String? reason, {required bool onWsl}) => switch (reason) {
  'stopped_by_restart' => onWsl ? 'WSL restarted' : 'hc restarted',
  'host_shutdown' => onWsl ? 'WSL shut down' : 'logged out or shut down',
  'holder_lost' => "hc's holder stopped",
  hcStopReason => 'hc was stopped',
  _ => null,
};

/// What the line of an agent a pause stopped begins with, in place of a
/// restart's words (S699; [restartLine]).
const pausedWords = 'you were paused';

/// The line that tells an agent, as it comes back, what its terminal's end
/// took of its work, in place of "Continue where you stopped." (S452, S683;
/// startup.md, The agents after a restart): when that terminal ended, [at],
/// its day too when that isn't [now]'s, and of what, a restart in its
/// [words] ([restartWords]), a pause in its own ([pausedWords]; S699), or
/// with none that it ended; its [turn] and the [commands] it had left running past it, by
/// their names, the first three and how many more; and what that asks of
/// it: before it runs one again, to look at what that one had done, as one
/// that had pushed or paid already would do it twice (S866). A command
/// nothing names is empty. Its [crons], which its resume
/// brought back on their own (S452's probe), it names so that it sets none
/// of them again. The wakes it had set it names none of: those are its
/// loop's at its own pace, which Ruddr sets again itself once it rests
/// (S532; goals/p1 A, the coordinator's answer 2), and a restart that ended
/// them alone types no line at all (InterruptionRec.asksNothing):
///
/// - "WSL restarted at 22:17, ending the command you had running, `git
///   push`: look at what it had done before you run it again, and go on from
///   there."
/// - "WSL restarted at 22:17, ending your turn and the 5 commands you had
///   running, `a`, `b`, `c` and 2 more: look at what they had done before you
///   run any of them again, then continue where you stopped."
/// - "You were paused at 18:42, ending your turn and the command you had
///   running, `sleep 600`: look at what it had done before you run it again,
///   then continue where you stopped."
/// - "Your terminal ended at 01:10 on 23 December, and with it the command
///   you had running, `sleep 300`: look at what it had done before you run it
///   again, and go on from there."
/// - "You were paused at 18:43, before `git push` was allowed: continue
///   where you stopped." ([waited], [waitedWords]'s; S744)
/// - "You were paused at 18:43, ending the command you had running, `sleep
///   300`, before `git push` was allowed: look at what that command had done
///   before you run it again, then continue where you stopped."
/// - "WSL restarted at 22:17. Your cron jobs came back with your session."
String restartLine({
  required String? words,
  required DateTime at,
  required DateTime now,
  required bool turn,
  required List<String> commands,
  bool crons = false,
  String? waited,
}) {
  final clock = clockWords(at, now: now);
  final ended = [
    // What it waited for says it was in its turn.
    if (turn && waited == null) 'your turn',
    if (commands.isNotEmpty) commandsWords(commands),
  ].join(' and ');
  // One allowed or not beside it is a command too: "it" would be either.
  final looks = switch (commands.length) {
    0 => null,
    1 when waited == null => 'look at what it had done before you run it again',
    1 => 'look at what that command had done before you run it again',
    _ => 'look at what they had done before you run any of them again',
  };
  final asks = switch ((looks, turn)) {
    (final looks?, true) => '$looks, then continue where you stopped',
    (final looks?, false) => '$looks, and go on from there',
    (null, _) => 'continue where you stopped',
  };
  final before = waited == null ? '' : ', before $waited was allowed';
  final line = switch ((words, ended)) {
    (null, '') when waited != null =>
      'Your terminal ended at $clock$before: $asks.',
    (final words?, '') when waited != null =>
      '${_first(words)} at $clock$before: $asks.',
    (null, '') => 'Your terminal ended at $clock.',
    (null, _) =>
      'Your terminal ended at $clock, and with it $ended$before: $asks.',
    (final words?, '') => '${_first(words)} at $clock.',
    (final words?, _) =>
      '${_first(words)} at $clock, ending $ended$before: $asks.',
  };
  return crons ? '$line Your cron jobs came back with your session.' : line;
}

/// What an agent's turn waited on you to allow, as its line names it
/// ([restartLine]; S744), by its card's [tool] and [summary]: a command as it
/// is, "`git push`", a file as the edit of it, "your edit of
/// `lib/parser.dart`", and any other by its tool and what it works on,
/// "`WebFetch https://dart.dev`". Null for one nothing names, whose line
/// says that its turn ended.
String? waitedWords({
  required String tool,
  required String summary,
  required ToolKind kind,
}) => switch ((summary, tool)) {
  ('', '') => null,
  ('', _) => '`$tool`',
  (_, '') => '`$summary`',
  _ => switch (kind) {
    ToolKind.run => '`$summary`',
    ToolKind.edit => 'your edit of `$summary`',
    _ => '`$tool $summary`',
  },
};

/// What the note of a chat's move to another agent tells that one of the
/// [commands] the one it came [from] had left running, which ended with its
/// terminal (S707; other-agents.md, *A chat moves to another agent*), named
/// as [restartLine] names them: as the chat moved, at [at], or, [before]
/// it, as that terminal ended by itself or by your pause. With no [from],
/// they're the told agent's own, which ended as it left the chat it gets
/// back (S717). It asks nothing: the message the note goes with does.
///
/// - "As the chat moved at 14:31, `npm run dev` ended."
/// - "As the chat moved at 14:31, `a`, `b`, `c` and 2 more ended."
/// - "Claude's terminal ended at 01:10, and with it the command it had
///   running, `sleep 300`."
/// - "As the chat moved at 14:31, your `make watch` ended."
/// - "Your terminal ended at 14:10, and with it the command you had
///   running, `make watch`."
String movedEndingLine({
  required String? from,
  required DateTime at,
  required DateTime now,
  required List<String> commands,
  required bool before,
}) {
  final clock = clockWords(at, now: now);
  if (before) {
    return from == null
        ? 'Your terminal ended at $clock, and with it '
              '${commandsWords(commands)}.'
        : '$from\'s terminal ended at $clock, and with it '
              '${commandsWords(commands, running: 'it had running')}.';
  }
  final names = switch (_namesOf(commands)) {
    final names? => from == null ? 'your $names' : names,
    null => _countOf(commands, '${from ?? 'you'} had running'),
  };
  return 'As the chat moved at $clock, $names ended.';
}

/// [at]'s time, as `22:17`, with its day when that isn't [now]'s, as
/// `01:10 on 23 December`; always with it where [now] is null, for words
/// read on a day nobody knows yet.
String clockWords(DateTime at, {required DateTime? now}) {
  String two(int n) => n.toString().padLeft(2, '0');
  final today =
      at.year == now?.year && at.month == now?.month && at.day == now?.day;
  return '${two(at.hour)}:${two(at.minute)}'
      '${today ? '' : ' on ${at.day} ${_months[at.month - 1]}'}';
}

/// The [commands] an agent had left running, by their names, the first
/// three and how many more: "the 2 commands you had running, `a` and `b`",
/// or as [running] says it, of ones that still do, or another agent's. One
/// nothing names is empty.
String commandsWords(
  List<String> commands, {
  String running = 'you had running',
}) => switch (_namesOf(commands)) {
  final names? => '${_countOf(commands, running)}, $names',
  null => _countOf(commands, running),
};

/// How many [commands], as [running] says of them: "the command you had
/// running".
String _countOf(List<String> commands, String running) => commands.length == 1
    ? 'the command $running'
    : 'the ${commands.length} commands $running';

/// [commands] by their names ([namedCommand]), the first three and how many
/// more: "`a`", "`a` and `b`", "`a`, `b`, `c` and 2 more"; null where nothing
/// names one.
String? _namesOf(List<String> commands) {
  final names = [
    for (final it in commands)
      if (it.isNotEmpty) '`${namedCommand(it)}`',
  ].take(3).toList();
  final more = commands.length - names.length;
  if (names.isEmpty) return null;
  if (more > 0) return '${names.join(', ')} and $more more';
  if (names.length == 1) return names.single;
  return '${names.take(names.length - 1).join(', ')} and ${names.last}';
}

/// [words] as they begin a line, hc's own name as hc writes it.
String _first(String words) => words.startsWith('hc')
    ? words
    : '${words[0].toUpperCase()}${words.substring(1)}';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
