import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// Claude's and Codex's accounts as their stand-ins answer them (S145):
/// [claude] runs `fake_claude_usage.dart`, a headless Claude answering
/// `get_usage`, and [codex] `fake_codex_app_server.dart`, Codex's app
/// server, each for the account this sets, in a scratch folder of its own,
/// removed after the test or group that made it. Neither reaches a real
/// account.
final class FakeAccounts {
  FakeAccounts._(this.folder);

  static Future<FakeAccounts> start() async {
    final folder = await Directory.systemTemp.createTemp('accounts.');
    addTearDown(() => folder.delete(recursive: true));
    return FakeAccounts._(folder.path);
  }

  final String folder;

  String get _claude => '$folder/claude.json';
  String get _codex => '$folder/codex.json';

  static String get _support =>
      '${Directory.current.path}/test/machine/support';

  /// The command line of Claude's stand-in.
  List<String> get claude => [
    Platform.resolvedExecutable,
    '$_support/fake_claude_usage.dart',
    _claude,
  ];

  /// The command line of Codex's stand-in.
  List<String> get codex => [
    Platform.resolvedExecutable,
    '$_support/fake_codex_app_server.dart',
    _codex,
  ];

  /// Codex's stand-in as a program of its own, for a server that runs it
  /// by its path, as `codex`: a script running [codex] with what it is
  /// given.
  Future<String> codexProgram() => _program('codex', codex);

  /// Claude's stand-in as a program of its own, as [codexProgram] is
  /// Codex's: a script running [claude], as `claude`.
  Future<String> claudeProgram() => _program('claude', claude);

  Future<String> _program(String name, List<String> command) async {
    final program = File('$folder/$name');
    await program.writeAsString(
      '#!/bin/sh\n'
      'exec ${[for (final word in command) "'$word'"].join(' ')} "\$@"\n',
    );
    final made = await Process.run('chmod', ['+x', program.path]);
    if (made.exitCode != 0) throw StateError('chmod: ${made.stderr}');
    return program.path;
  }

  /// Claude's account holds [rateLimits], as `get_usage` answers them.
  Future<void> claudeHolds(Map<String, Object?> rateLimits) =>
      File(_claude).writeAsString(jsonEncode({'rate_limits': rateLimits}));

  /// Claude's stand-in fails at `get_usage`, as [how] says: `exit` or
  /// `refuse`.
  Future<void> claudeFails(String how) =>
      File(_claude).writeAsString(jsonEncode({'fails': how}));

  /// Codex's account holds [rateLimits] and [resetsLeft] resets; a reset
  /// comes to [consume], else `reset` while it holds one.
  Future<void> codexHolds({
    required Map<String, Object?> rateLimits,
    required int resetsLeft,
    String? consume,
  }) => File(_codex).writeAsString(
    jsonEncode({
      'rateLimits': rateLimits,
      'resetsLeft': resetsLeft,
      'consume': ?consume,
    }),
  );

  /// Codex's stand-in fails at the account's read, as [how] says: `exit`,
  /// `refuse`, or `hang`, deaf to its input's end and to SIGTERM.
  Future<void> codexFails(String how) =>
      File(_codex).writeAsString(jsonEncode({'fails': how}));

  /// The control requests Claude's stand-in was sent, in order, over all
  /// its runs.
  List<String> claudeCalls() => _lines('$_claude.calls');

  /// The methods Codex's stand-in was sent, in order, over all its runs.
  List<String> codexCalls() => _lines('$_codex.calls');

  /// The folder Claude's stand-in last ran in, and what it held then.
  Future<({String path, List<String> holds})> claudeFolder() async {
    final json =
        jsonDecode(await File('$_claude.folder').readAsString())
            as Map<String, Object?>;
    return (
      path: json['path'] as String,
      holds: (json['holds'] as List<Object?>).cast<String>(),
    );
  }

  /// The folder Codex's stand-in last ran in.
  Future<String> codexFolder() => File('$_codex.folder').readAsString();

  /// The pid of Codex's stand-in's last run.
  Future<int> codexPid() async =>
      int.parse(await File('$_codex.pid').readAsString());

  static List<String> _lines(String path) {
    final file = File(path);
    if (!file.existsSync()) return const [];
    return const LineSplitter().convert(file.readAsStringSync());
  }
}

/// One of Codex's windows as its app server gives it: [used]% of
/// [minutes] minutes, resetting at [resetsAt].
Map<String, Object?> codexWindow({
  required int used,
  required int? minutes,
  required DateTime resetsAt,
}) => {
  'usedPercent': used,
  'windowDurationMins': minutes,
  'resetsAt': resetsAt.millisecondsSinceEpoch ~/ 1000,
};

/// One of Claude's windows as `get_usage` gives it: [used]% used,
/// resetting at [resetsAt].
Map<String, Object?> claudeWindow({
  required int used,
  required DateTime resetsAt,
}) => {'utilization': used, 'resets_at': resetsAt.toIso8601String()};

/// A model's own week as `get_usage` gives it, in `model_scoped`.
Map<String, Object?> claudeModel(
  String name, {
  required int used,
  required DateTime resetsAt,
}) => {
  'display_name': name,
  'utilization': used,
  'resets_at': resetsAt.toIso8601String(),
};
