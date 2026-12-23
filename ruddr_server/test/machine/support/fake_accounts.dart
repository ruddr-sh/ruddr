import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../support/executables.dart' show writeExecutable;
import '../../support/scratch_files.dart' show takeAway;

/// The accounts' stand-in, which stays for the failures no live run can
/// produce, and only for them (S179; test/contract/kits/README.md, What
/// stays a stand-in): everything a live run can produce is a recording in
/// its agent's kit, played by the contract's player, and a scenario's own
/// windows are set above the protocol (given_accounts.dart). The failures:
///
/// - **Codex's app server ends before it answers** its account's read
///   ([codexFails] `exit`): a crash, which no live run can make on demand;
/// - **it hangs**, deaf to its input's end and to SIGTERM ([codexFails]
///   `hang`): only SIGKILL stops it;
/// - **it spends a reset** ([codexHolds], then Reset now): a live run
///   would spend one of the real account's.
///
/// [codex] runs `fake_codex_app_server.dart`, Codex's app server, for the
/// account this sets, in a scratch folder of its own, removed after the
/// test or group that made it. It never reaches a real account.
final class FakeAccounts {
  FakeAccounts._(this.folder);

  static Future<FakeAccounts> start() async {
    final folder = await Directory.systemTemp.createTemp('accounts.');
    addTearDown(() => takeAway(folder));
    return FakeAccounts._(folder.path);
  }

  final String folder;

  String get _codex => '$folder/codex.json';

  static String get _support =>
      '${Directory.current.path}/test/machine/support';

  /// The command line of Codex's stand-in.
  List<String> get codex => [
    Platform.resolvedExecutable,
    '$_support/fake_codex_app_server.dart',
    _codex,
  ];

  /// Codex's stand-in as a program of its own, for a server that runs it
  /// by its path, as `codex`: a script running [codex] with what it is
  /// given.
  Future<String> codexProgram() async {
    return writeExecutable(
      '$folder/codex',
      '#!/bin/sh\n'
          'exec ${[for (final word in codex) "'$word'"].join(' ')} "\$@"\n',
    ).path;
  }

  /// Codex's account holds [rateLimits] and [resetsLeft] resets, for a
  /// reset to spend; a reset comes to [consume], else `reset` while it
  /// holds one; its login is signed in as [account], as `account/read`
  /// answers it (S572), none when not given.
  Future<void> codexHolds({
    required Map<String, Object?> rateLimits,
    required int resetsLeft,
    String? consume,
    Map<String, Object?>? account,
  }) => File(_codex).writeAsString(
    jsonEncode({
      'rateLimits': rateLimits,
      'resetsLeft': resetsLeft,
      'consume': ?consume,
      'account': ?account,
    }),
  );

  /// Codex's stand-in fails at the account's read, as [how] says: `exit`,
  /// or `hang`, deaf to its input's end and to SIGTERM.
  Future<void> codexFails(String how) =>
      File(_codex).writeAsString(jsonEncode({'fails': how}));

  /// The methods Codex's stand-in was sent, in order, over all its runs.
  List<String> codexCalls() => _lines('$_codex.calls');

  /// The homes Codex's stand-in's last run was given, `CODEX_HOME` and
  /// `CODEX_SQLITE_HOME`, each empty for none.
  List<String> codexHomes() => _lines('$_codex.homes');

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
