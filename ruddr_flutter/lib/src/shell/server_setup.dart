import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'wsl.dart';

// The server the Linux and Windows apps set up and update (S282; platform.md,
// *The app sets up its own server at its first start*): the install.sh the
// app carries, run with the archive beside it, as anyone could run it, on
// Linux in place and from Windows inside WSL. No one types it.

/// The server's systemd user unit, which install.sh sets up.
const serverUnit = 'ruddr-server.service';

/// How long the app gives systemd to say whether it has the server's unit.
const unitAskWithin = Duration(seconds: 30);

/// Where the app sets up its server: on Linux in place
/// ([LinuxServerSetup]), from Windows inside WSL ([WslServerSetup]); a test
/// answers one of its own.
abstract interface class ServerSetup {
  /// Whether systemd has the server's unit, `systemctl --user cat`'s: a
  /// server set up, running or not. One that isn't is what a first start
  /// sets up; a stopped or late one is only waited for. [distro] is WSL's
  /// to ask in, else its default.
  Future<bool> installed({String? distro});

  /// Runs the install.sh the app carries with its archive, with no
  /// terminal, so it asks nothing, and returns once it ended well. One that
  /// fails throws [SetupFailed], in install.sh's own words
  /// ([installWordsOf]); one still running [within] is stopped and throws
  /// [SetupFailed], and the next install takes up what it left, as
  /// install.sh does an install cut short.
  Future<void> install({String? distro, required Duration within});
}

/// Why install.sh didn't set the server up, in its own words.
final class SetupFailed implements Exception {
  const SetupFailed(this.words);

  final String words;

  @override
  String toString() => words;
}

/// Where this app sets up its server, which `main` sets on Linux and
/// Windows when the app carries one and talks to this machine's server;
/// none elsewhere.
final serverSetupProvider = Provider<ServerSetup?>((ref) => null);

/// install.sh's own words for why it ended with [code], from what it wrote
/// to its error output, [err]: its last line that starts `install.sh: `,
/// without it; else the last line written; else that it ended so.
String installWordsOf(String err, int code) {
  final lines = [
    for (final line in const LineSplitter().convert(err))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  const own = 'install.sh: ';
  for (final line in lines.reversed) {
    if (line.startsWith(own)) return line.substring(own.length);
  }
  return lines.lastOrNull ?? 'install.sh ended with $code';
}

/// The words of an install still running [within].
String _late(Duration within) =>
    "install.sh didn't end in ${within.inSeconds} s";

/// The server set up on Linux, in place: install.sh in [folder], with the
/// archive beside it, run by `sh`, and the unit as `systemctl` says; a test
/// names its own [shell] and [systemctl].
final class LinuxServerSetup implements ServerSetup {
  const LinuxServerSetup(
    this.folder, {
    this.shell = 'sh',
    this.systemctl = 'systemctl',
  });

  final String folder;
  final String shell;
  final String systemctl;

  /// One systemctl can't be asked of, as with no systemd, has none.
  @override
  Future<bool> installed({String? distro}) async {
    try {
      final asked = await runWithin(systemctl, [
        '--user',
        'cat',
        serverUnit,
      ], within: unitAskWithin);
      return asked?.code == 0;
    } on ProcessException {
      return false;
    }
  }

  @override
  Future<void> install({String? distro, required Duration within}) async {
    final CommandRun? ran;
    try {
      ran = await runWithin(
        shell,
        ['$folder/install.sh', '$folder/ruddr.tar.gz'],
        within: within,
        text: (bytes) => utf8.decode(bytes, allowMalformed: true),
      );
    } on ProcessException catch (failed) {
      throw SetupFailed(failed.message);
    }
    if (ran == null) throw SetupFailed(_late(within));
    if (ran.code != 0) throw SetupFailed(installWordsOf(ran.err, ran.code));
  }
}

/// The server set up from Windows, inside WSL ([wsl]): install.sh in
/// [folder], a Windows path, with the archive beside it, each as WSL
/// names it (`wslpath -u`), and the unit as WSL's systemd says.
final class WslServerSetup implements ServerSetup {
  const WslServerSetup(this.folder, {required this.wsl});

  final String folder;
  final Wsl wsl;

  /// One WSL can't be asked of has none.
  @override
  Future<bool> installed({String? distro}) async {
    try {
      final asked = await wsl.exec(distro, [
        'systemctl',
        '--user',
        'cat',
        serverUnit,
      ], within: unitAskWithin);
      return asked?.code == 0;
    } on WslFailed {
      return false;
    }
  }

  @override
  Future<void> install({String? distro, required Duration within}) async {
    final CommandRun? ran;
    try {
      ran = await wsl.exec(distro, [
        'sh',
        '-c',
        r'exec sh "$(wslpath -u "$1")" "$(wslpath -u "$2")"',
        'sh',
        '$folder\\install.sh',
        '$folder\\ruddr.tar.gz',
      ], within: within);
    } on WslFailed catch (failed) {
      throw SetupFailed(failed.words);
    }
    if (ran == null) throw SetupFailed(_late(within));
    if (ran.code != 0) throw SetupFailed(installWordsOf(ran.err, ran.code));
  }
}
