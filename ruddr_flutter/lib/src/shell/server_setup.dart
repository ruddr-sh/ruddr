import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'programs.dart';
import 'windows_package.dart';
import 'wsl.dart';

// The server the Linux and Windows apps set up and update (S282; platform.md,
// *The app sets up its own server at its first start*): the install.sh the
// app carries, run with the archive beside it, as anyone could run it, on
// Linux in place and from Windows inside WSL. No one types it.

/// The server's systemd user unit, which install.sh sets up.
const serverUnit = 'ruddr-server.service';

/// How long the app gives install.sh to put the server in: past the 2
/// minutes it waits at most for the new one to answer, the 2 for the one
/// before it once it took that back (S814), and what systemd gives a server
/// to stop.
const installWithin = Duration(minutes: 6);

/// What names the app to the install.sh that puts its server in, which keeps
/// it in the server's unit (A554; platform.md, *A server goes with its app*).
const appVariable = 'RUDDR_APP';

/// The name the app run as [executable] on [platform] gives the server it
/// puts in, which then leaves this computer with it, a minute after it's
/// gone:
///
/// - **Windows:** its [package]'s family.
/// - **Linux:** its folder, where it holds the install.sh that puts it among
///   your apps and takes it out (`linux/install.sh`).
///
/// Empty for any other, as a build of your own, whose server stays: nothing
/// tells when one is gone for good.
Future<String> appNameOf(
  String executable,
  TargetPlatform platform, {
  WindowsPackage? package,
}) async {
  final folder = File(executable).parent.path;
  return switch (platform) {
    TargetPlatform.windows when package != null => 'windows:${package.family}',
    TargetPlatform.linux when await File('$folder/install.sh').exists() =>
      'linux:$folder',
    _ => '',
  };
}

/// Where the app sets up its server: on Linux in place
/// ([LinuxServerSetup]), from Windows inside WSL ([WslServerSetup]); a test
/// answers one of its own.
abstract interface class ServerSetup {
  /// Whether systemd has the server's unit, `systemctl --user cat`'s: a
  /// server set up, running or not. One that isn't is what a first start
  /// sets up; a stopped or late one is only waited for. [distro] is WSL's
  /// to ask in, else its default; throws [WslSilent] where WSL doesn't answer,
  /// which is no word that there's none (A683).
  Future<bool> installed({String? distro});

  /// Runs the install.sh the app carries with its archive, with no
  /// terminal, so it asks nothing, and returns once it ended well. One that
  /// fails throws [SetupFailed], in install.sh's own words
  /// ([installWordsOf]); one still running [within] is stopped and throws
  /// [SetupFailed], and the server's next start or the next install takes up
  /// what it left, as install.sh does an install cut short. One run
  /// [unasked], as the app does by itself, fails too where you went back from
  /// the version it carries (S862; `install.sh --unasked`).
  ///
  /// It gives the command that keeps the server running once you sign out,
  /// where this system stops it then ([stopsAtSignOutIn]); null where nothing
  /// does.
  Future<String?> install({
    String? distro,
    required Duration within,
    bool unasked = false,
  });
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

/// The command that keeps the server running once you sign out of this
/// computer, where the last install found that it stops then (S953); null where
/// nothing stops it, and once you take the foot's line of it away.
final stopsAtSignOutProvider = NotifierProvider<StopsAtSignOut, String?>(
  StopsAtSignOut.new,
);

/// What an install that ended well says of it, until the next one does.
class StopsAtSignOut extends Notifier<String?> {
  @override
  String? build() => null;

  /// An install ended well, and gave [command], or none.
  void installed(String? command) => state = command;

  /// Takes the line away, until an install finds it so again.
  void close() => state = null;
}

/// install.sh's own words for why it didn't end well, from what it wrote
/// to its error output, [err]: its last line that starts `install.sh: `,
/// without it; else the last line written; else that it stopped.
String installWordsOf(String err) {
  final lines = [
    for (final line in const LineSplitter().convert(err))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  const own = 'install.sh: ';
  for (final line in lines.reversed) {
    if (line.startsWith(own)) return line.substring(own.length);
  }
  return lines.lastOrNull ??
      'The installer stopped before it finished. Try again.';
}

/// The command that keeps the server running once you sign out, from what an
/// install.sh that ended well wrote to its error output, [err]: its line that
/// says the server stops then, where the system refused to keep it (S953);
/// null where it says none.
String? stopsAtSignOutIn(String err) => RegExp(
  r'^install\.sh: Ruddr stops when you sign out\b.* run: (.+)$',
  multiLine: true,
).firstMatch(err)?[1]?.trim();

/// What tells install.sh that the app runs it by itself, not by your press.
const _unasked = '--unasked';

/// The words of an install still running past its time.
const _late = 'The installer took too long. Try again.';

/// The server set up on Linux, in place: install.sh in [folder], with the
/// archive beside it, run by `sh`, and the unit as `systemctl` says; a test
/// names its own [shell] and [systemctl]. install.sh is told whose the server
/// is by [app]'s name ([appNameOf]).
final class LinuxServerSetup implements ServerSetup {
  const LinuxServerSetup(
    this.folder, {
    this.app = '',
    this.shell = 'sh',
    this.systemctl = 'systemctl',
  });

  final String folder;
  final String app;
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
      ], within: answersWithin);
      return asked?.code == 0;
    } on ProcessException {
      return false;
    }
  }

  @override
  Future<String?> install({
    String? distro,
    required Duration within,
    bool unasked = false,
  }) async {
    final CommandRun? ran;
    try {
      ran = await runWithin(
        shell,
        ['$folder/install.sh', if (unasked) _unasked, '$folder/ruddr.tar.gz'],
        within: within,
        // Told to stop, it takes back what it began first.
        stops: null,
        environment: {appVariable: app},
      );
    } on ProcessException catch (failed) {
      throw SetupFailed(failed.message);
    }
    if (ran == null) throw const SetupFailed(_late);
    if (ran.code != 0) throw SetupFailed(installWordsOf(ran.err));
    return stopsAtSignOutIn(ran.err);
  }
}

/// The server set up from Windows, inside WSL ([wsl]): the archive in
/// [folder] given to WSL through its input, since WSL may not read a folder
/// of Windows', as a package's (release/p1 A), and the archive's own
/// install.sh run there, told whose the server is by [app]'s name
/// ([appNameOf]); and the unit as WSL's systemd says.
final class WslServerSetup implements ServerSetup {
  const WslServerSetup(this.folder, {required this.wsl, this.app = ''});

  final String folder;
  final String app;
  final Wsl wsl;

  /// What WSL runs: it keeps its input, the archive, in a new folder of its
  /// own, takes the archive's install.sh out beside it, and runs that with
  /// the archive and no input, so it asks nothing. The folder goes as it
  /// ends, however it ends, and it ends as install.sh did.
  ///
  /// WSL hangs up on it alone once `wsl.exe` is stopped, so it hangs up on
  /// install.sh in turn, and on each program that started: they run in a
  /// session of their own, whose group takes the signal whole. It waits for
  /// install.sh as a shell waits for a job, since one that runs a program in
  /// its foreground hears a signal only after that program ends.
  /// [unasked], it tells install.sh so.
  static String _install({required bool unasked}) =>
      // Its one argument is the app's name, which Windows may drop, empty.
      '$appVariable="\${1:-}"; export $appVariable; '
      r'folder=$(mktemp -d) || exit; installing=; '
      r'''trap 'rm -rf "$folder"' EXIT; '''
      r'''trap '[ -z "$installing" ] || kill -s HUP -- "-$installing"; exit 1' HUP INT TERM; '''
      r'cat > "$folder/ruddr.tar.gz" && '
      r'tar -xzf "$folder/ruddr.tar.gz" -C "$folder" ruddr/install.sh || exit; '
      'setsid sh "\$folder/ruddr/install.sh" ${unasked ? '$_unasked ' : ''}'
      r'"$folder/ruddr.tar.gz" < /dev/null & '
      r'installing=$!; wait "$installing"';

  /// One WSL can't be asked of has none.
  @override
  Future<bool> installed({String? distro}) async {
    try {
      final asked = await wsl.exec(distro, [
        'systemctl',
        '--user',
        'cat',
        serverUnit,
      ], within: answersWithin);
      return asked == null ? throw const WslSilent() : asked.code == 0;
    } on WslSilent {
      rethrow;
    } on WslFailed {
      return false;
    }
  }

  @override
  Future<String?> install({
    String? distro,
    required Duration within,
    bool unasked = false,
  }) async {
    final CommandRun? ran;
    try {
      ran = await wsl.exec(
        distro,
        ['sh', '-c', _install(unasked: unasked), 'sh', app],
        within: within,
        input: File('$folder${Platform.pathSeparator}ruddr.tar.gz').openRead(),
      );
    } on WslFailed catch (failed) {
      throw SetupFailed(failed.words);
    }
    if (ran == null) throw const SetupFailed(_late);
    if (ran.code != 0) throw SetupFailed(installWordsOf(ran.err));
    return stopsAtSignOutIn(ran.err);
  }
}
