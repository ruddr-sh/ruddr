// The agents' CLI (SPEC §20): an agent the app started runs its team, its
// decisions, its pages and its chat's state with it. Each call prints one
// short line, or one per member for `agent ls`, one per decision for
// `decision list`, one per note or answer for `decision watch` and
// `note wait`, a version for `decision show`, the state for `state show`
// and the state's opens for `savings`, and exits 0; a refused one prints
// why and exits 1.
//
// Its help is by form (S122), from lib/src/cli/usage.dart, where each
// call's syntax lives alone: `ruddr --help` a line per command,
// `ruddr <group> --help` that group's commands in full, and
// `ruddr <group> <command> --help` that command's. A wrong command line
// prints the help of what it names, an unknown group or command the top
// list after saying so, on stderr with exit 2.
//
// The call carries the agent's token, RUDDR_TOKEN, which the app gives
// each agent it starts; `ruddr savings`, read-only, is the owner's too,
// and needs none (S87). The server is RUDDR_SERVER, else this machine's,
// at the port it wrote in its data folder, else http://localhost:8740/
// (lib/local_server.dart).
//
// `ruddr decision ask`, Claude's AskUserQuestion hook's own call
// (ruddr_server/hooks/on-ask.sh), opens a decision for each question of
// the call's input piped in and prints what the hook tells the agent, as
// the server words it. It has no help, and its own `--help` prints the
// top list: no agent calls it.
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
