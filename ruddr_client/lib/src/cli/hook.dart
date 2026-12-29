import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/local_server.dart';
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';

import 'arguments.dart';
import 'command.dart';

/// What Ruddr's hooks call (S268; platform.md, What every machine needs:
/// hooks need neither GNU's `date` nor `jq`, the server stamps the time),
/// each with the hook's input piped in as it came, its every byte, for the
/// server to read: no agent calls them, and they have no help.
///
/// - `hook ask`, Claude's AskUserQuestion hook's (`hooks/on-ask.sh`), sends
///   the call, whole, to the server with the chat's token, which opens a
///   decision for each question it holds, and prints the hook's denial of
///   the call with the server's words, which name them; a refusal prints
///   why and ends with 1, as any call's.
/// - `hook stop`, Claude's Stop hook's (`hooks/on-stop.sh`; S749), sends the
///   turn's end to the server with the chat's token, which keeps the agent's
///   last words where its own record can't, and prints nothing.
/// - `hook statusline`, Claude's status line (`hooks/statusline.sh`), sends
///   the line to the server, which labels its terminal with what changed,
///   in an agent the server launched, or its look at a subscription with
///   no message (S664), as `RUDDR_AGENT`, its terminal and its token tell,
///   while it runs your own status line, the one Claude would pick, with
///   the same input, byte for byte, and prints what it printed and ends as
///   it did: the line shows as before, with the server away too.
///   Antigravity's status line calls it too
///   (`hooks/antigravity/statusline.sh`, S259), in an agent whose
///   `RUDDR_AGENT_KIND` names it: there it sends the server nothing, as
///   that script tells its session itself, and runs your own status line,
///   the one agy's settings set.
final class HookCommand extends RuddrFamily {
  HookCommand(super.context) {
    action(
      'ask',
      const ArgumentShape(),
      (client, token, args) async => jsonEncode({
        'hookSpecificOutput': {
          'hookEventName': 'PreToolUse',
          'permissionDecision': 'deny',
          'permissionDecisionReason': await client.decisions.ask(
            token,
            utf8.decode(await _whole(context.input), allowMalformed: true),
          ),
        },
      }),
      hidden: true,
    );
    action(
      'stop',
      const ArgumentShape(),
      (client, token, args) async {
        await client.hooks.stop(
          token,
          utf8.decode(await _whole(context.input), allowMalformed: true),
        );
        return '';
      },
      hidden: true,
    );
    ownAction(
      'statusline',
      const ArgumentShape(),
      (_) => statusLine(context.environment, context.input),
      hidden: true,
    );
  }

  @override
  String get name => 'hook';

  @override
  bool get hidden => true;
}

/// What the hook piped in, whole, byte for byte, its trailing newlines too.
Future<List<int>> _whole(Stream<List<int>> input) async => [
  for (final chunk in await input.toList()) ...chunk,
];

/// How long the status line waits for the server to take its line: what's
/// on the screen never waits on a server that doesn't answer.
const lineWithin = Duration(seconds: 2);

/// Claude's status line, `hook statusline`, as [HookCommand] says, its
/// input [input], in [environment]; returns how it ends.
Future<int> statusLine(
  Map<String, String> environment,
  Stream<List<int>> input,
) async {
  final bytes = await _whole(input);
  final line = utf8.decode(bytes, allowMalformed: true);
  final sent = _send(environment, line);
  var status = 0;
  if (yourStatusLine(environment, line) case final yours?) {
    final process = await Process.start('/bin/sh', ['-c', yours]);
    final printed = process.stdout.forEach(stdout.add);
    final said = process.stderr.forEach(stderr.add);
    process.stdin.add(bytes);
    await process.stdin.close().catchError((Object _) {});
    await Future.wait([printed, said]);
    status = await process.exitCode;
  }
  await sent;
  return status;
}

/// Sends [line] to the server, in an agent it launched: one that names
/// itself so, with `RUDDR_AGENT`, or `COMMAND_AGENT` from before the
/// rename, Claude's, which names no other kind in `RUDDR_AGENT_KIND`, in
/// an hc terminal, with its token. Whatever the server says, or none,
/// changes nothing here.
Future<void> _send(Map<String, String> environment, String line) async {
  final agent = switch (environment['RUDDR_AGENT']) {
    final set? when set.isNotEmpty => set,
    _ => environment['COMMAND_AGENT'],
  };
  final terminal = environment['HC_TERMINAL_ID'] ?? '';
  final token = environment['RUDDR_TOKEN'] ?? '';
  final kind = switch (environment['RUDDR_AGENT_KIND']) {
    final set? when set.isNotEmpty => set,
    _ => 'claude',
  };
  if (agent != '1' || terminal.isEmpty || token.isEmpty || kind != 'claude') {
    return;
  }
  final client = Client(
    localServerAddress(environment),
    connectionTimeout: lineWithin,
  )..authKeyProvider = PairedKey(token);
  try {
    await client.hooks.statusLine(token, terminal, line).timeout(lineWithin);
  } on Object {
    // A server away or refusing: the line shows all the same.
  } finally {
    client.close();
  }
}

/// Your own status line's command, as Claude picks it for the session the
/// line [input] tells of: the project's local settings', the project's,
/// then yours, in `CLAUDE_CONFIG_DIR`, else `~/.claude`, the first that
/// names one, its project the input's `workspace.project_dir`, else its
/// `cwd`. In an Antigravity agent, as `RUDDR_AGENT_KIND` names it, agy's
/// alone: its settings', `~/.gemini/antigravity-cli/settings.json` (S259).
/// Null for none, or one in no settings that can be read.
String? yourStatusLine(Map<String, String> environment, String input) {
  final home = environment['HOME'] ?? '';
  for (final settings in switch (environment['RUDDR_AGENT_KIND']) {
    'antigravity' => ['$home/.gemini/antigravity-cli/settings.json'],
    _ => _claudeSettings(environment, input),
  }) {
    final String text;
    try {
      text = File(settings).readAsStringSync();
    } on FileSystemException {
      continue;
    }
    if (_json(text) case {
      'statusLine': {'command': final String command},
    } when command.isNotEmpty) {
      return command;
    }
  }
  return null;
}

/// The settings Claude reads its status line from for the session the line
/// [input] tells of, first first ([yourStatusLine]).
List<String> _claudeSettings(Map<String, String> environment, String input) {
  final project = switch (_json(input)) {
    {'workspace': {'project_dir': final String folder}}
        when folder.isNotEmpty =>
      folder,
    {'cwd': final String folder} when folder.isNotEmpty => folder,
    _ => null,
  };
  final config = switch (environment['CLAUDE_CONFIG_DIR']) {
    final set? when set.isNotEmpty => set,
    _ => '${environment['HOME'] ?? ''}/.claude',
  };
  return [
    if (project != null) ...[
      '$project/.claude/settings.local.json',
      '$project/.claude/settings.json',
    ],
    '$config/settings.json',
  ];
}

Object? _json(String text) {
  try {
    return jsonDecode(text);
  } on FormatException {
    return null;
  }
}
