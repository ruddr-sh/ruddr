// S390's probes (AGENTS.md, hc and Sensitive content): the cells of the
// agents' contract that the code alone can't decide (design page 71), each
// tried on the agent's own CLI, as the server's recipe launches it
// (tool/live/session.dart), on its cheapest model and neutral prompts, in a
// scratch folder, on a scratch hc core of its own (ProbeCore), started with
// a clean environment and stopped after.
//
//   dart run tool/probes/s390_probe.dart <agent> <out> [--logged-out] [--owner-settings]
//
// Run it from ruddr_server. <agent> is claude, codex, grok or antigravity.
// Grok and Antigravity run copies of their CLIs, in scratch homes, their
// updaters off or checked just now, never the installed ones (AGENTS.md,
// hc; LiveAgent's grokCli, grokHome, antigravityCli, antigravityIn); Codex
// in a scratch CODEX_HOME with the login linked (codexHome); Claude in the
// owner's home, the one key each `/model` or `/effort` it types names put
// back once its session ends, while it still holds what the probe picked
// (OwnerSettings, as the live run's). With --logged-out, each in
// a scratch home of no login, as its account's logged-out read has it
// (LiveAgent.loggedOutEnv), Grok's XDG folders in it too. With
// --owner-settings, Antigravity's home holds the owner's settings as they
// are, rather than the live run's that ask for each command. <out> may be
// relative: it's taken from where the probe starts.
//
// The probe is driven a step at a time: each connection to its Unix socket,
// /dev/shm/s390-<out's folder name>.sock, sends one JSON line, an op, and
// reads one back, its answer. Every op and its answer go to <out>/log.jsonl,
// and hc's events to <out>/events.jsonl, each with its time. Ops:
//
//   {"op": "launch", "model": …, "effort": …, "session"?: …, "mode"?: …,
//    "extra"?: […]}                        a chat's launch; its terminal
//   {"op": "settle", "t": …}               until it rests at its start
//   {"op": "send", "t": …, "text": …, "force"?: true}
//   {"op": "keys", "t": …, "keys": […], "picks"?: …}
//                                          with "picks", keys that pick in
//                                          a `/model` or `/effort` menu: the
//                                          value they pick, as Claude writes
//                                          it, null for the menu's default
//   {"op": "screen", "t": …, "save"?: …}   its screen, kept as screen-<save>.txt
//   {"op": "get", "t": …}                  hc's terminal.get
//   {"op": "rest", "t": …, "since"?: …, "within"?: <s>, "allow"?: true}
//   {"op": "kill", "t": …}
//   {"op": "home"}                          the agent's home and environment
//   {"op": "stop"}                          ends the core, and the probe
//
// Nothing goes into the repository: what it records stays in <out>.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirrors.dart';

import '../live/agents.dart';
import '../live/bring_sdk.dart';
import '../live/hooks.dart';
import '../live/owner_settings.dart';
import '../live/probe_core.dart';
import '../live/session.dart';

Future<void> main(List<String> args) async {
  final flags = args.where((each) => each.startsWith('--')).toSet();
  final words = args.where((each) => !each.startsWith('--')).toList();
  if (words.length != 2) {
    stderr.writeln(
      'usage: s390_probe.dart claude|codex|grok|antigravity <out> '
      '[--logged-out] [--owner-settings]',
    );
    exit(64);
  }
  final agent = LiveAgent.named(words[0]);
  // Absolute: the core runs each copy from a work folder of its own.
  final made = await Directory(words[1]).create(recursive: true);
  final out = Uri.file(made.absolute.path).normalizePath().toFilePath();
  final probe = await Probe.start(
    agent,
    out,
    loggedOut: flags.contains('--logged-out'),
    ownerSettings: flags.contains('--owner-settings'),
  );
  try {
    await probe.serve();
  } finally {
    // Its mirror, its gateway and its core end with it, whatever ended
    // it; after the `stop` op, nothing is left to end.
    await probe.close();
  }
}

/// The socket a probe writing into [out] takes its ops on: in /dev/shm, as
/// a Unix socket's path holds at most 107 bytes, named after [out]'s folder.
String socketOf(String out) =>
    '/dev/shm/s390-${Directory(out).uri.pathSegments.where((each) => each.isNotEmpty).last}.sock';

final _owner = Platform.environment['HOME']!;

/// The installed CLI of [agent], by the path the server's PATH finds it.
String _installed(LiveAgent agent) => switch (agent.kind) {
  AgentKind.claude => '$_owner/.local/bin/claude',
  AgentKind.codex => '$_owner/.local/bin/codex',
  AgentKind.grok => '$_owner/.local/bin/grok',
  AgentKind.antigravity => '$_owner/.local/bin/agy',
  _ => throw ArgumentError.value(agent.kind, 'agent'),
};

final class Probe {
  Probe._(
    this.agent,
    this.out,
    this.core,
    this.exports,
    this.home,
    this.hooks,
    this.rules,
    this._mirrors,
    this._gateway,
    this._settings,
  );

  static Future<Probe> start(
    LiveAgent agent,
    String out, {
    required bool loggedOut,
    required bool ownerSettings,
  }) async {
    final scratch = (await Directory('$out/scratch').create()).path;
    final installed = _installed(agent);
    final cli = await agent.ownCli?.call(scratch, installed) ?? installed;
    final exports = <String, String>{
      ...switch (agent.kind) {
        _ when loggedOut => await _loggedOut(agent, scratch),
        AgentKind.claude => const <String, String>{},
        AgentKind.antigravity when ownerSettings => await _antigravityAsOwner(
          scratch,
        ),
        _ => await agent.ownHome!(scratch, _owner, cli),
      },
    };
    // Claude in the owner's home writes its picks into their settings.
    final settings = agent.kind == AgentKind.claude && !loggedOut
        ? OwnerSettings.keep(_owner)
        : null;
    final program = programOf(agent.kind)!;
    final environment = {...Platform.environment, ...exports};
    final home = program.homeIn(environment, environment['HOME']);
    final core = await ProbeCore.start(cli: cli, exports: exports);
    try {
      final repoHooks = '${Directory.current.path}/hooks';
      final hooks = await recordingHooks(
        repoHooks,
        '${core.root}/hooks',
        '$out/hooks',
      );
      final rules = await sessionRules(
        agent,
        repoHooks,
        '${core.root}/rules/1',
      );
      HcGateway? gateway;
      TranscriptMirrors? mirrors;
      if (program.mirror != null) {
        await bringGrokSdk((line) => _note(out, line));
        gateway = HcGateway(
          socketPath: core.core.socketPath,
          filter: const {'app': 'ruddr'},
        );
        mirrors = TranscriptMirrors(
          gateway: gateway,
          folder: '$out/mirror',
          homes: {agent.kind: ?home},
          log: (message) => _note(out, 'mirror: $message'),
        )..start();
        gateway.start();
      }
      return Probe._(
        agent,
        out,
        core,
        exports,
        home,
        hooks,
        rules,
        mirrors,
        gateway,
        settings,
      );
    } catch (_) {
      await core.stop();
      rethrow;
    }
  }

  final LiveAgent agent;
  final String out;
  final ProbeCore core;
  final Map<String, String> exports;
  final String? home;
  final String hooks;
  final String? rules;
  final TranscriptMirrors? _mirrors;
  final HcGateway? _gateway;

  /// The owner's settings, kept around Claude's picks in their home
  /// (OwnerSettings); null for any other run.
  final OwnerSettings? _settings;

  /// Puts back what the probe's picks wrote, as its session ends.
  void _restore() {
    for (final line in _settings?.restore() ?? const <String>[]) {
      _note(out, line);
    }
  }

  var _closed = false;

  /// Ends the probe: what its picks wrote put back, its mirror, its
  /// gateway and its core stopped. Once. They stop also when the put-back
  /// fails, as on settings that aren't JSON, whose error it then throws.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      _restore();
    } finally {
      await _mirrors?.close();
      await _gateway?.stop();
      if (core.core.pid case final pid?
          when Directory('/proc/$pid').existsSync()) {
        await core.stop();
      }
    }
  }

  Future<void> serve() async {
    final events = File('$out/events.jsonl').openWrite(mode: FileMode.append);
    final subscription = await core.hc.subscribe({'app': 'ruddr'});
    subscription.notifications.listen((notification) {
      if (notification is HcEvent) {
        events.writeln(
          jsonEncode({
            'at': DateTime.now().toUtc().toIso8601String(),
            'type': notification.type,
            'terminal': notification.terminal,
            'data': notification.data,
          }),
        );
      }
    }, onError: (Object _) {});
    final socket = File(socketOf(out));
    if (socket.existsSync()) socket.deleteSync();
    final server = await ServerSocket.bind(
      InternetAddress(socket.path, type: InternetAddressType.unix),
      0,
    );
    _note(out, '${agent.name}: ready, core ${core.root}');
    try {
      await for (final client in server) {
        // A client that goes before its op is no op: the probe waits for
        // the next.
        final String line;
        try {
          line = await utf8.decoder
              .bind(client)
              .transform(const LineSplitter())
              .first;
        } on Object {
          client.destroy();
          continue;
        }
        final op = (jsonDecode(line) as Map).cast<String, Object?>();
        Object? answer;
        try {
          answer = {'ok': await _do(op)};
        } catch (error) {
          answer = {'error': '$error'};
        }
        _log(op, answer);
        client.writeln(jsonEncode(answer));
        await client.flush();
        await client.close();
        if (op['op'] == 'stop') break;
      }
    } finally {
      await server.close();
      await events.close();
      if (socket.existsSync()) socket.deleteSync();
    }
  }

  Future<Object?> _do(Map<String, Object?> op) async {
    final t = op['t'] as String?;
    switch (op['op']) {
      case 'launch':
        if (agent.kind == AgentKind.antigravity) antigravityChecked(home!);
        final recipe = sessionRecipe(
          agent,
          hooks,
          core.work,
          model: op['model'] as String? ?? agent.model,
          effort: op['effort'] as String? ?? 'low',
          session: op['session'] as String?,
          mode: op['mode'] as String?,
          rules: rules,
        );
        final extra = (op['extra'] as List? ?? const []).cast<String>();
        final address = await core.run(
          LaunchRecipe(
            argv: [...recipe.argv, ...extra],
            env: recipe.env,
            labels: recipe.labels,
          ),
        );
        _settings?.runs(op['model'] as String? ?? agent.model, at: address);
        return address;
      case 'settle':
        await core.settle(t!);
        return core.get(t);
      case 'send':
        final text = op['text']! as String;
        _settings?.typing(text, at: t!);
        await core.send(t!, text, force: op['force'] == true);
        return null;
      case 'keys':
        // Keys that pick in a pick's menu claim the value the op names
        // they pick, in the menu of their terminal (S402).
        if (op.containsKey('picks')) {
          _settings?.choosing(op['picks'] as String?, at: t!);
        }
        await core.keys(t!, (op['keys']! as List).cast<String>());
        return null;
      case 'screen':
        final text = await core.screenText(t!);
        if (op['save'] case final String name) {
          await File('$out/screen-$name.txt').writeAsString(text);
        }
        return text;
      case 'get':
        return core.get(t!);
      case 'rest':
        await core.rested(
          t!,
          since: op['since'] as int?,
          allow: op['allow'] == true,
          dialog: op['allow'] == true
              ? (screen) => programOf(
                  agent.kind,
                )!.dialogAnswer(allow: true, screen: screen)?.keys
              : null,
          within: Duration(seconds: op['within'] as int? ?? 180),
        );
        return core.get(t);
      case 'kill':
        await core.kill(t!);
        _restore();
        return null;
      case 'home':
        return {'home': home, 'exports': exports, 'work': core.work};
      case 'stop':
        await close();
        return null;
      default:
        throw ArgumentError.value(op['op'], 'op');
    }
  }

  void _log(
    Map<String, Object?> op,
    Object? answer,
  ) => File('$out/log.jsonl').writeAsStringSync(
    '${jsonEncode({'at': DateTime.now().toUtc().toIso8601String(), 'op': op, 'answer': answer})}\n',
    mode: FileMode.append,
  );
}

void _note(String out, String line) => File('$out/notes.txt').writeAsStringSync(
  '${DateTime.now().toUtc().toIso8601String()} $line\n',
  mode: FileMode.append,
);

/// [agent]'s home of no login in [scratch], as its account's logged-out
/// read has it ([LiveAgent.loggedOutEnv]): Grok's updater off and its
/// update checked, Antigravity's checked, Codex's `CODEX_HOME` and
/// Claude's `CLAUDE_CONFIG_DIR` there; Grok's XDG folders in it too, so
/// nothing it writes leaves the scratch.
Future<Map<String, String>> _loggedOut(LiveAgent agent, String scratch) async {
  final home = (await Directory(
    '$scratch/${agent.name}-logged-out',
  ).create(recursive: true)).path;
  return {
    ...agent.loggedOutEnv(home),
    if (agent.kind == AgentKind.grok) ...{
      'XDG_CONFIG_HOME': '$home/.config',
      'XDG_DATA_HOME': '$home/.local/share',
      'XDG_STATE_HOME': '$home/.local/state',
      'XDG_CACHE_HOME': '$home/.cache',
    },
  };
}

/// Antigravity's home as the owner's runs: a copy of their settings as
/// they are, their onboarding, their login linked, and its update checked
/// just now. Nothing of the owner's is written.
Future<Map<String, String>> _antigravityAsOwner(String scratch) async {
  final home = '$scratch/antigravity-home';
  final own = '$_owner/.gemini/antigravity-cli';
  final mine = await Directory(
    '$home/.gemini/antigravity-cli/cache',
  ).create(recursive: true);
  final settings = File('$own/settings.json');
  if (settings.existsSync()) {
    await settings.copy('${mine.parent.path}/settings.json');
  }
  final onboarding = File('$own/cache/onboarding.json');
  if (onboarding.existsSync()) {
    await onboarding.copy('${mine.path}/onboarding.json');
  }
  await Link(
    '${mine.parent.path}/antigravity-oauth-token',
  ).create('$own/antigravity-oauth-token');
  antigravityChecked(home);
  return {'HOME': home};
}
