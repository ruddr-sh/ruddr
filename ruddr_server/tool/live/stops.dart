// The stops a live run makes on purpose (S183; S146's probe, made the
// live tier's), each turn's transcript kept raw for into_kit.dart:
//
// - a refused login: the agent run once, headless, in a scratch home of
//   its own with a made-up key, never the owner's; for an agent whose
//   transcript the server writes, as Grok's, launched as the server
//   launches it in a home of no login, its transcript written as the
//   server writes it, through the stop its sign-in makes (S318);
// - a lost connection: the agent launched as the server launches it, its
//   HTTPS through a CONNECT proxy of the run's that relays bytes it never
//   reads; a first turn through it, then the proxy gone and a second
//   turn, until the agent stops it.
import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirrors.dart';

import 'accounts.dart' show clean;
import 'agents.dart';
import 'bring_sdk.dart';
import 'probe_core.dart';
import 'session.dart' show sessionRecipe;

/// Records [agent]'s refused login's transcript as `<out>/login.jsonl`,
/// run by [cli], the run's resolved CLI.
Future<void> recordLogin(
  LiveAgent agent,
  String out, {
  required String cli,
  void Function(String line) note = print,
}) async {
  await Directory(out).create(recursive: true);
  if (programOf(agent.kind)?.mirror != null) {
    return _recordMirroredLogin(agent, out, cli: cli, note: note);
  }
  final scratch = await Directory.systemTemp.createTemp('ruddr-live-login.');
  try {
    final home = await Directory('${scratch.path}/home').create();
    final work = await Directory('${scratch.path}/work').create();
    final run = agent.refusedLogin(
      home.path,
      'Reply with one word: hello.',
      cli,
    );
    for (final MapEntry(:key, :value) in run.files.entries) {
      await File('${home.path}/$key').writeAsString(value);
    }
    if (!run.argv.contains(cli) && !run.env.values.contains(cli)) {
      throw StateError('its login runs ${run.argv.first}, not $cli');
    }
    final command = [...clean(run.env), ...run.argv];
    final process = await Process.start(
      command.first,
      command.skip(1).toList(),
      workingDirectory: work.path,
    );
    await process.stdin.close();
    unawaited(process.stdout.drain<void>());
    unawaited(process.stderr.drain<void>());
    List<File> written() => [
      if (Directory(run.transcripts).existsSync())
        for (final file in Directory(
          run.transcripts,
        ).listSync(recursive: true).whereType<File>())
          if (file.path.endsWith('.jsonl')) file,
    ];
    if (run.waitsForLogin) {
      // It waits for a login once its transcript says it stopped on one:
      // ended then.
      try {
        await until(
          () async =>
              written().any((file) => file.lengthSync() > 0) ? true : null,
          'its transcript of the login',
          within: const Duration(minutes: 1),
        );
      } finally {
        process.kill();
        await process.exitCode;
      }
    } else {
      await process.exitCode.timeout(
        const Duration(minutes: 5),
        onTimeout: () {
          process.kill();
          return -1;
        },
      );
    }
    final transcripts = written();
    if (transcripts.length != 1) {
      throw StateError(
        'its refused login wrote ${transcripts.length} transcripts, not one',
      );
    }
    await transcripts.single.copy('$out/login.jsonl');
    note('${agent.name}: its refused login');
  } finally {
    await scratch.delete(recursive: true);
  }
}

/// Records the refused login of [agent], whose transcript the server writes
/// (AgentProgram.mirror), as Grok's, as `<out>/login.jsonl`, run by [cli]:
/// launched as the server launches it, on a scratch core, in a home of no
/// login of the run's ([LiveAgent.loggedOutEnv]), where it stays on its
/// sign-in, which hc reports as a block on `auth` (S318's probe); its
/// transcript written as the server writes it (TranscriptMirrors), through
/// the line that stops its turn on its login.
Future<void> _recordMirroredLogin(
  LiveAgent agent,
  String out, {
  required String cli,
  required void Function(String line) note,
}) async {
  final program = programOf(agent.kind)!;
  final adapter = program.adapter();
  bool stops(String line) =>
      turnEndIn(adapter.parse(line))?.failure?.cause == InterruptionCause.login;
  if (program.mirror != null) await bringGrokSdk(note);
  final scratch = await Directory.systemTemp.createTemp('ruddr-live-login.');
  try {
    final home = await Directory('${scratch.path}/home').create();
    final exports = agent.loggedOutEnv(home.path);
    final environment = {...Platform.environment, ...exports};
    final agentHome = program.homeIn(environment, environment['HOME']);
    final probe = await ProbeCore.start(cli: cli, exports: exports);
    final gateway = HcGateway(
      socketPath: probe.core.socketPath,
      filter: const {'app': 'ruddr'},
    );
    final mirrors = TranscriptMirrors(
      gateway: gateway,
      folder: '${scratch.path}/mirror',
      homes: {agent.kind: ?agentHome},
      log: (message) => note('${agent.name}: its transcript: $message'),
    )..start();
    gateway.start();
    try {
      final terminal = await probe.run(
        sessionRecipe(
          agent,
          '${probe.root}/hooks',
          probe.work,
          model: agent.model,
          effort: 'low',
        ),
      );
      final session = await until(
        () => probe.sessionOf(terminal),
        'its session',
        within: const Duration(minutes: 1),
      );
      final transcript = File(mirrors.fileOf(session));
      await until(
        () async =>
            transcript.existsSync() && transcript.readAsLinesSync().any(stops)
            ? true
            : null,
        'its stop on its login',
        within: const Duration(minutes: 2),
      );
      await mirrors.settled;
      await transcript.copy('$out/login.jsonl');
      await probe.kill(terminal);
      note('${agent.name}: its refused login');
    } finally {
      await mirrors.close();
      await gateway.stop();
      await probe.stop();
    }
  } finally {
    await scratch.delete(recursive: true);
  }
}

/// Records [agent]'s lost connection's transcript as
/// `<out>/connection.jsonl`, through the line that stops its turn, run by
/// [cli], the run's resolved CLI.
Future<void> recordConnection(
  LiveAgent agent,
  String out,
  String repoHooks, {
  required String cli,
  void Function(String line) note = print,
}) async {
  await Directory(out).create(recursive: true);
  final proxy = await _Relay.start();
  try {
    await _throughProxy(agent, out, repoHooks, cli, proxy, note);
  } finally {
    // Its listener too, whatever failed: a socket left listening keeps the
    // run from ending.
    await proxy.close();
  }
}

Future<void> _throughProxy(
  LiveAgent agent,
  String out,
  String repoHooks,
  String cli,
  _Relay proxy,
  void Function(String line) note,
) async {
  final probe = await ProbeCore.start(
    cli: cli,
    exports: {
      'HTTPS_PROXY': 'http://127.0.0.1:${proxy.port}',
      'https_proxy': 'http://127.0.0.1:${proxy.port}',
      ...agent.stopsSooner,
    },
  );
  try {
    final hooks = '${probe.root}/hooks';
    final copied = await Process.run('cp', ['-r', repoHooks, hooks]);
    if (copied.exitCode != 0) throw StateError('cp: ${copied.stderr}');
    final terminal = await probe.run(
      LaunchRecipe.forAgent(
        kind: agent.kind,
        chatId: 1,
        hooksDirectory: hooks,
        model: agent.model,
        effort: 'low',
        cwd: probe.work,
      ),
    );
    await probe.settle(terminal);
    final turn = await probe.turnOf(terminal);
    await probe.send(terminal, 'Reply with one word: first.');
    await probe.rested(terminal, since: turn);
    final transcript = await until(
      () => probe.transcriptOf(terminal),
      'its transcript',
    );
    await proxy.close();
    note('${agent.name}: its connection lost');
    await probe.send(terminal, 'Reply with one word: second.');
    final adapter = adapterFor(agent.kind);
    final lines = await until(
      () async {
        final lines = File(transcript).readAsLinesSync();
        final stop = lines.indexWhere(
          (line) => switch (adapter.parse(line)) {
            ItemEntry(failure: _?) || TurnFinished(failure: _?) => true,
            _ => false,
          },
        );
        return stop < 0 ? null : lines.take(stop + 1).toList();
      },
      'its turn\'s stop',
      within: const Duration(minutes: 12),
    );
    await File('$out/connection.jsonl').writeAsString(
      [for (final line in lines) '$line\n'].join(),
    );
    await probe.kill(terminal);
    note('${agent.name}: its stop on the lost connection');
  } finally {
    await probe.stop();
  }
}

/// A CONNECT proxy that relays each tunnel's bytes, reading none of them,
/// until it's closed: its listener then, and every tunnel with it.
final class _Relay {
  _Relay._(this._server);

  static Future<_Relay> start() async {
    final relay = _Relay._(
      await ServerSocket.bind(InternetAddress.loopbackIPv4, 0),
    );
    relay._server.listen(relay._tunnel);
    return relay;
  }

  final ServerSocket _server;
  final _open = <Socket>{};
  var _closed = false;

  int get port => _server.port;

  Future<void> _tunnel(Socket client) async {
    _open.add(client);
    final head = <int>[];
    late StreamSubscription<List<int>> reading;
    Socket? upstream;
    reading = client.listen(
      (bytes) async {
        if (upstream != null) {
          upstream!.add(bytes);
          return;
        }
        head.addAll(bytes);
        final text = String.fromCharCodes(head);
        final end = text.indexOf('\r\n\r\n');
        if (end < 0) return;
        reading.pause();
        final target = RegExp(r'^CONNECT (\S+):(\d+) ').firstMatch(text);
        try {
          if (target == null || _closed) throw const SocketException('no');
          final to = await Socket.connect(target[1], int.parse(target[2]!));
          _open.add(to);
          upstream = to;
          client.add('HTTP/1.1 200 Connection established\r\n\r\n'.codeUnits);
          final rest = head.sublist(end + 4);
          if (rest.isNotEmpty) to.add(rest);
          to.listen(
            client.add,
            onDone: client.destroy,
            onError: (Object _) => client.destroy(),
          );
          reading.resume();
        } on Object {
          client.destroy();
        }
      },
      onDone: () => upstream?.destroy(),
      onError: (Object _) => upstream?.destroy(),
    );
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _server.close();
    for (final socket in _open) {
      socket.destroy();
    }
  }
}
