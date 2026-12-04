import 'dart:io';

/// The exit code of a command line its program doesn't take (sysexits'
/// `EX_USAGE`).
const usageExit = 64;

/// The flags that ask an installer for its help.
const _helpFlags = {'--help', '-h'};

/// Reads a hook installer's [arguments] before it changes anything (L312):
/// an installer takes none, so `--help` or `-h` prints [help] and gives 0,
/// and any other argument prints [help] on stderr, after naming the first
/// it doesn't know, and gives [usageExit]. Null, for no argument at all,
/// says to install. Neither answer writes a file or starts a program: an
/// installer that installed on any argument once changed the owner's
/// Codex for a `--help` (S306's member, 2026-12-02).
int? installerHelpExit(List<String> arguments, String help) {
  if (arguments.isEmpty) return null;
  final unknown = arguments
      .where((argument) => !_helpFlags.contains(argument))
      .firstOrNull;
  if (unknown == null) {
    stdout.write(help);
    return 0;
  }
  stderr.write('Unknown argument "$unknown": nothing changed.\n\n$help');
  return usageExit;
}
