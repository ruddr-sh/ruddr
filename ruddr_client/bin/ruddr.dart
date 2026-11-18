// The agents' CLI (SPEC §20): an agent the app started runs its team, its
// decisions, its pages and its chat's state with it. Each call prints one
// short line, or one per member for `agent ls`, one per decision for
// `decision list`, one per note or answer for `decision watch` and
// `note wait`, a version for `decision show`, the state for `state show`
// and the state's opens for `savings`, and exits 0; a refused one prints
// why and exits 1.
//
//   ruddr agent start <role> [--name <name>] [--worktree <branch>] <<'MD'
//   ruddr agent start <role> --name <name> --session <id> [--codex] [--stop]
//   ruddr agent send <name> <<'MD'
//   ruddr agent send <name> --file <message>
//   ruddr agent send chat:<n> <<'MD'
//   ruddr agent deny <name> <approval> <<'MD'
//   ruddr agent forward <name> <item> <<'MD'
//   ruddr agent ls
//   ruddr agent stop <name>
//   ruddr agent detach <name>
//   ruddr worktree add <branch>
//   ruddr decision open --topic <topic> (--waits | --goes-on-with <option>)
//       [--several | --check [--answer Done|Approve]] [--at <state>]
//       [--on <selector>] [--from <note>] <<'MD'
//   ruddr decision show <id> [--version <n>]
//   ruddr decision list --open
//   ruddr decision find <text>
//   ruddr decision patch <id> <block> <<'MD'
//   ruddr decision capture <id> <png…>
//   ruddr decision wait <id>
//   ruddr decision settle <id> [<option>…]
//   ruddr decision withdraw <id> <<'MD'
//   ruddr decision link <id> <sha…>
//   ruddr decision watch
//   ruddr decision reply <id> <note> <<'MD'
//   ruddr page open <file> --topic <topic>
//   ruddr page publish <topic> [--answers <note…>]
//   ruddr page drop <topic>
//   ruddr note wait
//   ruddr note reply <note> <<'MD'
//   ruddr note resolve <note>
//   ruddr state set now <<'MD'
//   ruddr state set <id> [--title <title>] [--who <name>…] <<'MD'
//   ruddr state item <id> (--feature | --fix) <title> [--who <name>…]
//       [--waits <decision>] <<'MD'
//   ruddr state done <id> '<line>'
//   ruddr state next <id> (--feature | --fix) <title> '<line>'
//   ruddr state fact <id> '<label>' '<value>'
//   ruddr state flag <id> '<title>' '<line>'
//   ruddr state drop <id> ['<last line>']
//   ruddr state show
//   ruddr state reply <id> <question> <<'MD'
//   ruddr savings [--days <n>]
//
// The call carries the agent's token, RUDDR_TOKEN, which the app gives
// each agent it starts; `ruddr savings`, read-only, is the owner's too,
// and needs none (S87). The server is RUDDR_SERVER, else
// http://localhost:8740/.
//
// `ruddr decision ask`, Claude's AskUserQuestion hook's own call
// (ruddr_server/hooks/on-ask.sh), opens a decision for each question of
// the call's input piped in and prints what the hook tells the agent, as
// the server words it. It stays out of the usage, which the agents' skill
// teaches whole: no agent calls it.
//
// `ruddr state item`, `done`, `next`, `fact` and `flag` stay out of the
// usage too, until the skill teaches them, with the app's half of the
// state's items (design page 8).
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
