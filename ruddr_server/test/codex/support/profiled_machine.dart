import 'dart:io';

import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:test/test.dart';

/// A machine of a test's own (mechanics only): a scratch HOME whose login
/// profile, `.bash_profile`, holds [profile], Codex's Main home in it,
/// `$HOME/.codex`, holding [mainLogin] as its `auth.json`, and a bin
/// folder holding [codex] as `codex`, the only Codex its runs find. Its
/// login shell is bash on that HOME and that bin folder's PATH, so no run
/// reads your own profile or reaches your own Codex. It goes after the
/// test or group that made it.
final class ProfiledMachine {
  ProfiledMachine._(this.root);

  /// Makes it.
  static Future<ProfiledMachine> make({
    required String profile,
    required String mainLogin,
    required String codex,
  }) async {
    final root = await Directory.systemTemp.createTemp('profiled.');
    addTearDown(() => root.delete(recursive: true));
    final machine = ProfiledMachine._(root.path);
    await Directory(machine.mainHome).create(recursive: true);
    await Directory(machine._bin).create();
    await File('${machine.home}/.bash_profile').writeAsString('$profile\n');
    await File('${machine.mainHome}/auth.json').writeAsString(mainLogin);
    await _executable('${machine._bin}/codex', codex);
    await _executable(
      '${machine._bin}/bash',
      '#!/bin/sh\n'
          'exec /usr/bin/env HOME="${machine.home}" '
          'PATH="${machine._bin}:/usr/bin:/bin" /bin/bash "\$@"\n',
    );
    return machine;
  }

  final String root;

  /// Its HOME.
  String get home => '$root/home';

  /// Codex's Main home, `$HOME/.codex`.
  String get mainHome => '$home/.codex';

  String get _bin => '$root/bin';

  /// Its login shell: bash, on its own HOME and PATH.
  LoginShell get shell => LoginShell.of('$_bin/bash');

  /// Runs [run], a `terminal.run`'s, as hc runs it: its argv in its folder,
  /// with its environment alone. Returns its exit code.
  Future<int> runs(Map<String, Object?> run) async {
    final argv = (run['argv']! as List).cast<String>();
    final ran = await Process.run(
      argv.first,
      argv.sublist(1),
      workingDirectory: run['cwd'] as String?,
      environment: (run['env']! as Map).cast<String, String>(),
      includeParentEnvironment: false,
    );
    return ran.exitCode;
  }

  /// What its stand-in Codex noted in `$HOME/codex-notes`, a line a run.
  List<String> get notes {
    final file = File('$home/codex-notes');
    return file.existsSync() ? file.readAsLinesSync() : const [];
  }

  /// Main's `auth.json`, as it holds it now.
  String get mainLogin => File('$mainHome/auth.json').readAsStringSync();

  static Future<void> _executable(String path, String text) async {
    await File(path).writeAsString(text);
    final made = await Process.run('chmod', ['755', path]);
    if (made.exitCode != 0) throw StateError('chmod $path: ${made.stderr}');
  }
}
