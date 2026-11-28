// A live run's account reads (S183; S179's probe, made the live tier's):
// the agent's account read as the server reads it (ProviderAccounts),
// logged in, and logged out in a scratch home of no login; its own
// models list, as its program gives it; and, for an agent that takes a
// subscription's credential by process (S203), the check of a token its
// login refuses, as the server checks one added. Each conversation recorded line by
// line by record_process.dart, raw in <out>: what an account answers is
// the owner's, and only into_kit.dart's sanitized form goes into a kit.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/claude/claude_program.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';

import '../../test/contract/support/kit.dart';
import 'agents.dart';

/// Records [agent]'s account reads and models list into [out], each run
/// by [cli], the run's resolved CLI, logged in with [exports], its home of
/// the run's own where it has one (LiveAgent.ownHome).
Future<void> recordAccounts(
  LiveAgent agent,
  String out, {
  required String cli,
  Map<String, String> exports = const {},
  void Function(String line) note = print,
}) async {
  await Directory(out).create(recursive: true);
  final recorder = '${Directory.current.path}/tool/live/record_process.dart';
  final dart = Platform.resolvedExecutable;
  // As the server runs it, beside its sources: Cursor's on its own Node.
  final program = programOf(
    agent.kind,
  )!.account!.commandOf(cli, Directory.current.path)!;
  final empty = await Directory.systemTemp.createTemp('ruddr-live-nologin.');
  try {
    Future<void> read(String name, List<String> through) async {
      final command = [
        ...through,
        dart,
        recorder,
        '$out/$name.jsonl',
        ...program,
      ];
      final accounts = ProviderAccounts(reads: {agent.kind: command});
      try {
        final reading = await accounts.read(agent.kind);
        note('${agent.name}: $name, ${reading?.windows.length} windows');
      } on AccountException catch (error) {
        note('${agent.name}: $name, refused: ${error.message}');
      } finally {
        await accounts.close();
      }
    }

    await read('usage_logged_in', clean(exports));
    final home = await Directory('${empty.path}/${agent.name}').create();
    await read('usage_logged_out', clean(agent.loggedOutEnv(home.path)));
    if (agent.modelsTalk.isNotEmpty) {
      await _models(agent, [
        ...clean(exports),
        dart,
        recorder,
        '$out/models.jsonl',
        ...program,
      ]);
      note('${agent.name}: its models list');
    }
    if (LaunchRecipe.takesCredential(agent.kind)) {
      await recordTokenRefused(agent, out, cli: cli, note: note);
      await recordTokenTaken(agent, out, cli: cli, note: note);
    }
  } finally {
    await empty.delete(recursive: true);
  }
}

/// A token no login takes, for the check the server runs on a token
/// added (S203): its shape a setup token's, its value none's.
const refusedToken = 'sk-ant-oat01-ruddr-live-run-refused-token';

/// Records [agent]'s check of [refusedToken] into [out], as the server
/// checks a subscription's token as it's added
/// ([ProviderAccounts.checkClaudeToken]), run by [cli]: one turn of its
/// cheapest model, which its login refuses. The token, none's, goes
/// through the clean environment ([clean]), which would drop the check's
/// own, and never into the conversation recorded.
Future<void> recordTokenRefused(
  LiveAgent agent,
  String out, {
  required String cli,
  void Function(String line) note = print,
}) => _recordCheck(
  agent,
  out,
  'usage_token_refused',
  clean({ClaudeProgram.tokenVariable: refusedToken}),
  cli: cli,
  note: note,
);

/// Records [agent]'s check of a token its login takes into [out], as
/// [recordTokenRefused] records one it refuses (L222): the stored login
/// stands for the token, which the clean environment ([clean]) drops, so
/// no token of the owner's is ever handed to it; its turn reports the
/// account's windows as one under a token reports that account's.
Future<void> recordTokenTaken(
  LiveAgent agent,
  String out, {
  required String cli,
  void Function(String line) note = print,
}) => _recordCheck(
  agent,
  out,
  'usage_token_taken',
  clean(),
  cli: cli,
  note: note,
);

/// Records [agent]'s check of a token into [out]'s [name], run by [cli]
/// through [through], as the server checks a subscription's token as it's
/// added ([ProviderAccounts.checkClaudeToken]): one turn of its cheapest
/// model.
Future<void> _recordCheck(
  LiveAgent agent,
  String out,
  String name,
  List<String> through, {
  required String cli,
  required void Function(String line) note,
}) async {
  await Directory(out).create(recursive: true);
  final accounts = ProviderAccounts(
    checks: {
      agent.kind: [
        ...through,
        Platform.resolvedExecutable,
        '${Directory.current.path}/tool/live/record_process.dart',
        '$out/$name.jsonl',
        cli,
        ...programOf(agent.kind)!.account!.checkFlags!,
      ],
    },
  );
  try {
    final checked = await accounts.checkToken(agent.kind, refusedToken);
    note(
      '${agent.name}: $name, ${checked.refused ?? 'taken'}, '
      '${checked.reading?.windows.length ?? 0} windows',
    );
  } finally {
    await accounts.close();
  }
}

/// `env` with a clean environment: the owner's home, the PATH the run's
/// CLI runs with (Kit.livePath), [extra], and a BROWSER that opens
/// nothing; no key or session of the run's own.
List<String> clean([Map<String, String> extra = const {}]) {
  final home = Platform.environment['HOME']!;
  return [
    'env',
    '-i',
    'HOME=$home',
    'PATH=${Kit.livePath(home: home)}',
    'XDG_DATA_HOME=$home/.local/share',
    'LANG=C.UTF-8',
    'BROWSER=/bin/true',
    for (final MapEntry(:key, :value) in extra.entries) '$key=$value',
  ];
}

/// Tells [command] [agent]'s models talk, each request's answer awaited,
/// then ends its input once it's quiet.
Future<void> _models(LiveAgent agent, List<String> command) async {
  final process = await Process.start(command.first, command.skip(1).toList());
  final answers = <Object?>[];
  var said = DateTime.now();
  final changed = StreamController<void>.broadcast();
  final lines = process.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((line) {
        try {
          final message = jsonDecode(line);
          if (message is Map) {
            answers.add(message['id']);
            if (message['response'] case {'request_id': final Object id}) {
              answers.add(id);
            }
          }
        } on FormatException {
          // A line of no JSON, as a login shell's profile prints.
        }
        said = DateTime.now();
        changed.add(null);
      });
  unawaited(process.stderr.drain<void>());
  try {
    for (final (:message, :answer) in agent.modelsTalk) {
      process.stdin.writeln(jsonEncode(message));
      await process.stdin.flush();
      if (answer != null) {
        while (!answers.contains(answer)) {
          await changed.stream.first.timeout(const Duration(minutes: 1));
        }
      }
    }
    // What it tells unasked as it starts, as Codex's account, all in: its
    // input ends once it has said nothing for 2 s, or after 10 s.
    final until = DateTime.now().add(const Duration(seconds: 10));
    while (DateTime.now().difference(said) < const Duration(seconds: 2) &&
        DateTime.now().isBefore(until)) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  } finally {
    await process.stdin.close();
    await process.exitCode.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        process.kill();
        return -1;
      },
    );
    await lines.cancel();
    await changed.close();
  }
}
