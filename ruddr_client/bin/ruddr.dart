// The agents' CLI (SPEC §20): an agent the app started runs its team, its
// decisions, its pages and its chat's state with it. Each call prints one
// short line, or one per member for `agent ls`, one per unit and round
// for `team report`, one per decision for `decision list`, one per wake
// for `wake list`, a version for
// `decision show`, the state for `state show` and the state's opens for
// `savings`, and exits 0; a refused one prints why and exits 1.
//
// Its help is by form (S122), from lib/src/cli/usage.dart, where each
// call's syntax lives alone: `ruddr --help` a line per command,
// `ruddr <group> --help` that group's commands in full, and
// `ruddr <group> <command> --help` that command's. A wrong command line
// prints the help of what it names, an unknown group or command one line
// that says so and where the help is, on stderr with exit 2.
// `ruddr --version` prints its version (S952).
//
// The call carries the agent's token, RUDDR_TOKEN, which the app gives
// each agent it starts; `ruddr savings`, read-only, is the owner's too,
// and needs none (S87). The server is RUDDR_SERVER, else this machine's,
// at the port it wrote in its data folder, else http://localhost:8740/
// (lib/local_server.dart).
//
// `ruddr hook ask`, `ruddr hook stop` and `ruddr hook statusline` are
// Ruddr's hooks' own calls (S268, S749; ruddr_server/hooks/on-ask.sh,
// on-stop.sh and statusline.sh), each with the hook's input piped in as it
// came, for the server to read
// (lib/src/cli/hook.dart). They have no help, and their own `--help` prints
// the top list: no agent calls them.
import 'dart:io';

import 'package:ruddr_client/src/cli/runner.dart';

export 'package:ruddr_client/src/cli/usage.dart' show cliName;

Future<void> main(List<String> args) async {
  exitCode = await ruddr(args, Platform.environment, stdin);
}

/// Runs the command with [args], reading what's piped in from [input];
/// returns 0 done, 1 refused or not sent, 2 a wrong command line.
Future<int> ruddr(
  List<String> args,
  Map<String, String> environment,
  Stream<List<int>> input,
) => RuddrCommandRunner(environment, input).run(args);
