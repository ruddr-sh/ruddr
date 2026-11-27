// Brings a session from outside the app in (SPEC §8.5): lists a folder's
// sessions, or resumes one in a new chat. Bringing one in again is safe: a
// session already in says so, and one whose launch got stuck goes again in
// its chat. The app has no button for it; an agent runs it on your request,
// mostly for the first migration.
//
//   dart run bin/bring_in.dart --list <folder> [--agent <agent>]
//   dart run bin/bring_in.dart <folder> <session> [--agent <agent>]
//       [--model <model>] [--effort <effort>] [--stop]
//
// The server is RUDDR_SERVER, else this machine's, at the port it wrote in
// its data folder, else http://localhost:8740/.
import 'dart:io';

import 'package:ruddr_client/agent_names.dart';
import 'package:ruddr_client/local_server.dart';
import 'package:ruddr_client/ruddr_client.dart';

const _usage = '''
Usage:
  bring_in.dart --list <folder> [--agent <agent>]
      The folder's sessions no chat holds, newest first: id, last activity,
      whether it runs (Claude), first message.
  bring_in.dart <folder> <session> [--agent <agent>] [--model <model>]
      [--effort <effort>] [--stop]
      Resumes the session in a new chat and prints what it did: brought in
      (chat N), already in (chat N) when its chat's agent runs it, or
      replayed (chat N) when its chat's launch got stuck and went again.
      With --stop, a Claude session that runs is stopped where it runs once
      it's idle, then comes in. A Codex session open elsewhere, as in Codex
      Desktop, is refused: close it there first. It's in once its agent
      loaded the session: a resume that fails is refused with the agent's
      words, and its chat goes.
--agent names the session's agent, claude by default, or codex; --codex
is --agent codex. A name no agent has is refused, with the agents' names.
The server is RUDDR_SERVER, else this machine's, at the port it wrote in
its data folder, else http://localhost:8740/.''';

Future<void> main(List<String> args) async {
  exitCode = await bringIn(args, Platform.environment);
}

/// Runs the script with [args]; returns its exit code: 0 done, 1 refused,
/// 2 a wrong command line.
Future<int> bringIn(List<String> args, Map<String, String> environment) async {
  final options = _Options.parse(args);
  if (options == null) {
    stderr.writeln(_usage);
    return 2;
  }
  // Its agent by its name (S180), before anything is asked.
  final kind = agentKindNamed(options.agent);
  if (kind == null) {
    stderr.writeln('refused (invalid): ${noAgentNamed(options.agent)}');
    return 1;
  }
  final client = Client(
    localServerAddress(environment),
    // A session that runs comes in once its turn outside ends.
    connectionTimeout: options.stop
        ? const Duration(hours: 24)
        : const Duration(minutes: 2),
  );
  try {
    final folder = _absolute(options.folder);
    if (options.list) {
      final sessions = await client.agents.sessions(kind, folder);
      if (sessions.isEmpty) stdout.writeln('No sessions to bring in.');
      for (final session in sessions) {
        stdout.writeln(
          [
            session.id,
            session.lastActivityAt.toLocal().toIso8601String(),
            if (session.state case final state?) _stateOf(state),
            session.firstMessage ?? '(no message)',
          ].join('  '),
        );
      }
      return 0;
    }
    final result = await client.agents.bringIn(
      LaunchRequest(
        kind: kind,
        cwd: folder,
        session: options.session,
        model: options.model,
        effort: options.effort,
        stop: options.stop,
      ),
    );
    final what = switch (result.outcome) {
      BringInOutcome.broughtIn => 'brought in',
      BringInOutcome.alreadyIn => 'already in',
      BringInOutcome.replayed => 'replayed',
      BringInOutcome.unknown => 'done',
    };
    stdout.writeln('$what (chat ${result.agent.chatId})');
    return 0;
  } on AgentException catch (error) {
    stderr.writeln('refused (${error.kind.name}): ${error.message}');
    return 1;
  } on Exception catch (error) {
    stderr.writeln('failed: $error');
    return 1;
  } finally {
    client.close();
  }
}

/// [folder] as the server reads it: a relative one from this script's
/// folder; one with a leading `~` stays, for the server's home.
String _absolute(String folder) {
  if (folder.startsWith('/') || folder.startsWith('~')) return folder;
  final path = Directory(folder).absolute.uri.normalizePath().toFilePath();
  return path.length > 1 && path.endsWith('/')
      ? path.substring(0, path.length - 1)
      : path;
}

String _stateOf(SessionState state) => switch (state) {
  SessionState.runningIdle => 'running idle',
  SessionState.runningBusy => 'running busy',
  SessionState.notRunning => 'not running',
  SessionState.open => 'open',
  SessionState.unknown => 'unknown',
};

final class _Options {
  _Options({
    required this.list,
    required this.folder,
    required this.agent,
    required this.stop,
    this.session,
    this.model,
    this.effort,
  });

  final bool list;
  final String folder;
  final String? session;

  /// Its agent's name: claude, unless --agent or --codex names another.
  final String agent;
  final bool stop;
  final String? model;
  final String? effort;

  static _Options? parse(List<String> args) {
    var list = false;
    var codex = false;
    String? agent;
    var stop = false;
    String? model;
    String? effort;
    final positional = <String>[];
    for (var i = 0; i < args.length; i++) {
      switch (args[i]) {
        case '--list':
          list = true;
        case '--codex':
          codex = true;
        case '--agent' when agent == null && i + 1 < args.length:
          agent = args[++i];
        case '--stop':
          stop = true;
        case '--model' when i + 1 < args.length:
          model = args[++i];
        case '--effort' when i + 1 < args.length:
          effort = args[++i];
        case final arg when arg.startsWith('--'):
          return null;
        case final arg:
          positional.add(arg);
      }
    }
    // One way to name it, --codex being --agent codex.
    if (codex && agent != null) return null;
    final named = codex ? 'codex' : agent ?? 'claude';
    if (list) {
      if (positional.length != 1 || stop || model != null || effort != null) {
        return null;
      }
      return _Options(
        list: true,
        folder: positional[0],
        agent: named,
        stop: false,
      );
    }
    if (positional.length != 2) return null;
    return _Options(
      list: false,
      folder: positional[0],
      session: positional[1],
      agent: named,
      stop: stop,
      model: model,
      effort: effort,
    );
  }
}
