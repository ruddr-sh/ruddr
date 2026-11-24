// A live run's account reads (S183; S179's probe, made the live tier's):
// the agent's account read as the server reads it (ProviderAccounts),
// logged in, and logged out in a scratch home of no login; and its own
// models list, as its program gives it. Each conversation recorded line by
// line by record_process.dart, raw in <out>: what an account answers is
// the owner's, and only into_kit.dart's sanitized form goes into a kit.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';

import '../../test/contract/support/kit.dart';
import 'agents.dart';

/// Records [agent]'s account reads and models list into [out], each run
/// by [cli], the run's resolved CLI.
Future<void> recordAccounts(
  LiveAgent agent,
  String out, {
  required String cli,
  void Function(String line) note = print,
}) async {
  await Directory(out).create(recursive: true);
  final recorder = '${Directory.current.path}/tool/live/record_process.dart';
  final dart = Platform.resolvedExecutable;
  final program = [
    cli,
    ...(agent.kind == AgentKind.claude
        ? ProviderAccounts.claudeFlags
        : ProviderAccounts.codexFlags),
  ];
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
      final accounts = ProviderAccounts(
        claude: agent.kind == AgentKind.claude ? command : null,
        codex: agent.kind == AgentKind.codex ? command : null,
      );
      try {
        final reading = await accounts.read(agent.kind);
        note('${agent.name}: $name, ${reading?.windows.length} windows');
      } on AccountException catch (error) {
        note('${agent.name}: $name, refused: ${error.message}');
      } finally {
        await accounts.close();
      }
    }

    await read('usage_logged_in', clean());
    final home = await Directory('${empty.path}/${agent.name}').create();
    await read(
      'usage_logged_out',
      clean({
        agent.kind == AgentKind.claude ? 'CLAUDE_CONFIG_DIR' : 'CODEX_HOME':
            home.path,
      }),
    );
    await _models(agent, [
      ...clean(),
      dart,
      recorder,
      '$out/models.jsonl',
      ...program,
    ]);
    note('${agent.name}: its models list');
  } finally {
    await empty.delete(recursive: true);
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
