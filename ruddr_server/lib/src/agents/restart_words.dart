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
///
/// hc tells `stopped_by_restart` of a terminal that wasn't running any more
/// once it started again, which in WSL is WSL's restart; `host_shutdown`
/// when the host shut down or its user logged out, which in WSL is WSL
/// shutting down; `holder_lost` when its holder, the process that keeps
/// its terminals, died. Null for any other reason, and for none: a
/// terminal hc no longer lists says nothing of why.
String? restartWords(String? reason, {required bool onWsl}) => switch (reason) {
  'stopped_by_restart' => onWsl ? 'WSL restarted' : 'hc restarted',
  'host_shutdown' => onWsl ? 'WSL shut down' : 'logged out or shut down',
  'holder_lost' => "hc's holder stopped",
  _ => null,
};

/// The line a restart's try types into its agent, in place of "Continue
/// where you stopped." (S452; startup.md, The agents after a restart):
/// what the restart, in [words] ([restartWords]) at [at], the time of its
/// pause as its pause line reads it, ended of its agent's work, its [turn]
/// and the [commands] it left running past it, and what that asks of it;
/// and its [crons], which its resume brought back on their own (S452's
/// probe), so it sets none of them again. The wakes it had set it names
/// none of: those are its loop's at its own pace, which Ruddr sets again
/// itself once it rests (S532; goals/p1 A, the coordinator's answer 2), and
/// a restart that ended them alone types no line at all
/// (InterruptionRec.wakesAlone). A restart [words] can't name is "A
/// restart":
///
/// - "WSL restarted at 22:17, ending the commands you had running: run
///   again what was in flight."
/// - "WSL restarted at 22:17, ending your turn and the commands you had
///   running: run again what was in flight, then continue where you
///   stopped."
/// - "A restart at 22:17 ended your turn: continue where you stopped."
/// - "WSL restarted at 22:17. Your cron jobs came back with your session."
String restartLine({
  required String? words,
  required DateTime at,
  required bool turn,
  required bool commands,
  bool crons = false,
}) {
  String two(int n) => n.toString().padLeft(2, '0');
  String joined(List<String> items, String last) => items.length < 2
      ? items.join()
      : '${items.sublist(0, items.length - 1).join(', ')}$last${items.last}';
  final clock = '${two(at.hour)}:${two(at.minute)}';
  final ended = joined([
    if (turn) 'your turn',
    if (commands) 'the commands you had running',
  ], ' and ');
  final asks = joined([
    if (commands) 'run again what was in flight',
    if (turn) 'continue where you stopped',
  ], ', then ');
  final named = switch (words) {
    null => null,
    _ when words.startsWith('hc') => words,
    _ => '${words[0].toUpperCase()}${words.substring(1)}',
  };
  final restart = switch ((named, ended)) {
    (null, '') => 'A restart came at $clock.',
    (null, _) => 'A restart at $clock ended $ended: $asks.',
    (_, '') => '$named at $clock.',
    _ => '$named at $clock, ending $ended: $asks.',
  };
  return crons
      ? '$restart Your cron jobs came back with your session.'
      : restart;
}
