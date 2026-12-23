/// What the app reads of a tool's whole output (S615): the one rule the app
/// draws by and the server sends by, so that a result goes to a device as
/// those lines alone. Apart from the client's main library, as it holds no
/// protocol.
library;

/// The line in which the agents' CLI said, in [output], that it didn't do
/// what it was asked: `refused: …`, `not sent: …` or `failed: …`. Null when
/// it says no such thing, as when it did.
String? cliRefusalOf(String output) {
  for (final line in output.split('\n')) {
    final said = line.trim();
    if (said.startsWith('refused: ') ||
        said.startsWith('not sent: ') ||
        said.startsWith('failed: ')) {
      return said;
    }
  }
  return null;
}

/// Where the worktree is that the agents' CLI made, from what it printed,
/// [output]: its last line, the worktree's path (SPEC §20). Null when that
/// is no path.
String? worktreePathOf(String output) {
  final last = output.trim().split('\n').last.trim();
  return last.startsWith('/') ? last : null;
}

/// The lines of [output] that [cliRefusalOf] and [worktreePathOf] read, in
/// their order, from which each reads what it reads from [output]. Null
/// when neither reads any.
String? cliAnswerOf(String output) => switch ((
  cliRefusalOf(output),
  worktreePathOf(output),
)) {
  (final refusal?, final path?) => '$refusal\n$path',
  (final refusal, final path) => refusal ?? path,
};
