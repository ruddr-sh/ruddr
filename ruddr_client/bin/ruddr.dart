// The agents' CLI (SPEC §20): an agent the app started runs its team with
// it. Each call prints one short line, or one per member for `agent ls`,
// and exits 0; a refused one prints why and exits 1.
//
//   ruddr agent start <role> [--name <name>] [--worktree <branch>] <<'MD'
//   ruddr agent send <name> <<'MD'
//   ruddr agent ls
//   ruddr agent stop <name>
//   ruddr worktree add <branch>
//
// The call carries the agent's token, RUDDR_TOKEN, which the app gives
// each agent it starts. The server is RUDDR_SERVER, else
// http://localhost:8740/.
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart';

/// The command's name, as the roles teach it and the install puts it on
/// PATH (`~/.local/bin/ruddr`).
const cliName = 'ruddr';

const _usage =
    '''
Usage:
  $cliName agent start <role> [--name <name>] [--worktree <branch>] <<'MD'
      Starts a member of your team in the role, with the task you pipe in,
      and prints its name and chat: `started <name>, chat <id>`. Its name is
      --name, else the role, numbered when taken. With --worktree, it runs
      in that branch's worktree, made if missing.
  $cliName agent send <name> <<'MD'
      Sends the member the message you pipe in, and prints
      `sent to <name>, chat <id>`. A member names its coordinator
      `coordinator`.
  $cliName agent ls
      Lists your team, one line each: name, role, agent, state, message.
  $cliName agent stop <name>
      Stops a member of yours.
  $cliName worktree add <branch>
      Makes the branch's worktree beside the repository, and prints its path.
Only an agent the app started can call: it carries RUDDR_TOKEN. The server
is RUDDR_SERVER, else http://localhost:8740/.''';

Future<void> main(List<String> args) async {
  exitCode = await ruddr(args, Platform.environment, stdin);
}

/// Runs the command with [args], reading what's piped in from [input];
/// returns its exit code: 0 done, 1 refused or not sent, 2 a wrong command
/// line.
Future<int> ruddr(
  List<String> args,
  Map<String, String> environment,
  Stream<List<int>> input,
) async {
  final call = _Call.parse(args);
  if (call == null) {
    stderr.writeln(_usage);
    return 2;
  }
  final token = environment['RUDDR_TOKEN'] ?? '';
  if (token.isEmpty) {
    stdout.writeln(
      'refused: no RUDDR_TOKEN: only an agent the app started can call',
    );
    return 1;
  }
  final server = environment['RUDDR_SERVER'] ?? 'http://localhost:8740/';
  final client = Client(server.endsWith('/') ? server : '$server/');
  try {
    switch (call) {
      case _Start(:final role, :final name, :final worktree):
        final task = await _piped(input);
        stdout.writeln(
          await client.team.start(token, role, name, worktree, task),
        );
      case _Send(:final name):
        stdout.writeln(
          await client.team.send(token, name, await _piped(input)),
        );
      case _List():
        final team = await client.team.list(token);
        if (team.isEmpty) stdout.writeln('no members');
        for (final member in team) {
          stdout.writeln(
            [
              member.name,
              member.role ?? '-',
              member.agentKind.name,
              member.state,
              if (member.message case final message? when message.isNotEmpty)
                _oneLine(message),
            ].join(' '),
          );
        }
      case _Stop(:final name):
        final stopped = await client.team.stop(token, name);
        stdout.writeln(stopped ? 'stopped $name' : '$name had ended');
      case _Worktree(:final branch):
        stdout.writeln(await client.team.addWorktree(token, branch));
    }
    return 0;
  } on AgentException catch (error) {
    final what = switch ((call, error.kind)) {
      (_Send(), AgentErrorKind.blocked || AgentErrorKind.stopped) => 'not sent',
      _ => 'refused',
    };
    stdout.writeln('$what: ${error.message}');
    return 1;
  } on Exception catch (error) {
    stdout.writeln('failed: $error');
    return 1;
  } finally {
    client.close();
  }
}

/// What's piped in, without the newline a here-document ends with.
Future<String> _piped(Stream<List<int>> input) async {
  final text = await input.transform(utf8.decoder).join();
  return text.endsWith('\n') ? text.substring(0, text.length - 1) : text;
}

String _oneLine(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();

sealed class _Call {
  const _Call();

  static _Call? parse(List<String> args) => switch (args) {
    ['agent', 'start', final role, ...final flags] => _Start.parse(role, flags),
    ['agent', 'send', final name] => _Send(name),
    ['agent', 'ls'] => const _List(),
    ['agent', 'stop', final name] => _Stop(name),
    ['worktree', 'add', final branch] => _Worktree(branch),
    _ => null,
  };
}

final class _Start extends _Call {
  const _Start(this.role, {this.name, this.worktree});

  final String role;
  final String? name;
  final String? worktree;

  static _Start? parse(String role, List<String> flags) {
    String? name;
    String? worktree;
    for (var i = 0; i < flags.length; i += 2) {
      if (i + 1 >= flags.length) return null;
      switch (flags[i]) {
        case '--name' when name == null:
          name = flags[i + 1];
        case '--worktree' when worktree == null:
          worktree = flags[i + 1];
        default:
          return null;
      }
    }
    return _Start(role, name: name, worktree: worktree);
  }
}

final class _Send extends _Call {
  const _Send(this.name);

  final String name;
}

final class _List extends _Call {
  const _List();
}

final class _Stop extends _Call {
  const _Stop(this.name);

  final String name;
}

final class _Worktree extends _Call {
  const _Worktree(this.branch);

  final String branch;
}
