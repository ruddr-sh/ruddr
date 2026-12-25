import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'mac_install.dart' show MacApps;
import 'server_setup.dart' show serverUnit;
import 'wsl.dart';

// Whenever Ruddr is open on the computer its server is on, the server runs
// (A539; platform.md, *macOS*): this computer's own service manager says
// whether it does, launchd on a Mac and systemd on Linux and in WSL, and
// starts one that ended, whatever ended it. Each leaves one that ended well
// ended, as from Activity Monitor, until your next login.

/// What became of a server that doesn't answer, as this computer's service
/// manager has it.
enum ServerStands {
  /// It runs, its service starts it again by itself, or an install.sh is
  /// putting it in anew: nothing is asked of it.
  runs,

  /// It had ended, and starts now.
  starts,

  /// You switched it off in a Mac's Login Items, where it stays off.
  switchedOff,

  /// Nothing says, or it couldn't be started.
  unknown,
}

/// This computer's service manager, as the app asks it about its server.
abstract interface class ServerService {
  /// Starts the server where it has ended, and says how it stands. [distro]
  /// is WSL's to ask in, else its default.
  Future<ServerStands> startEnded({String? distro});

  /// Opens the system's place where you switch the server back on, where it
  /// has one.
  Future<void> openSwitch();
}

/// This computer's service manager, which `main` sets on a desktop that
/// talks to this machine's server; none elsewhere, and none for a Ruddr
/// that offers to install itself first.
final serverServiceProvider = Provider<ServerService?>((ref) => null);

/// What a service manager wrote, any byte that's no UTF-8 aside, as one in
/// the environment launchd tells of the job.
String _words(List<int> bytes) => utf8.decode(bytes, allowMalformed: true);

/// How long a service manager may take to say how the server stands.
const _askWithin = Duration(seconds: 30);

/// What a shell asks of systemd: `starts` once it starts the server's unit,
/// `runs` for one that runs, that systemd starts again by itself, that is
/// stopping, whose stop a start would call off, or that an install.sh is
/// putting in, by the folders it stages in and sets the old
/// one aside in. A swap cut short leaves the second, whose half new set
/// nothing starts but the next install; one cut short before it leaves the
/// first, which holds the server back for 10 minutes. A unit that failed too
/// often is let start again.
const _startEnded =
    'unit=$serverUnit; '
    r'folder=$(systemctl --user show -p WorkingDirectory --value "$unit"); '
    r'if [ -n "$folder" ]; then '
    r'[ ! -e "$folder/build.old" ] || { echo runs; exit; }; '
    r'[ -z "$(find "$folder/build.new" -maxdepth 0 -mmin -10 2> /dev/null)" ] '
    r'|| { echo runs; exit; }; '
    'fi; '
    r'case $(systemctl --user is-active "$unit") in '
    'active | activating | reloading | deactivating) echo runs; exit ;; '
    'esac; '
    r'systemctl --user reset-failed "$unit" 2> /dev/null; '
    r'systemctl --user start --no-block "$unit" && echo starts';

/// What a shell that ran [_startEnded] said.
ServerStands _saidBy(CommandRun? ran) => switch (ran?.out.trim()) {
  'runs' => ServerStands.runs,
  'starts' => ServerStands.starts,
  _ => ServerStands.unknown,
};

/// A Linux PC's systemd; a test names its own [environment].
final class LinuxServerService implements ServerService {
  const LinuxServerService({this.environment});

  final Map<String, String>? environment;

  @override
  Future<ServerStands> startEnded({String? distro}) async {
    try {
      return _saidBy(
        await runWithin(
          'sh',
          const ['-c', _startEnded],
          within: _askWithin,
          environment: environment,
          text: _words,
        ),
      );
    } on ProcessException {
      return ServerStands.unknown;
    }
  }

  /// systemd's has none.
  @override
  Future<void> openSwitch() async {}
}

/// The systemd of the distro a Windows PC's server is in, asked only while
/// that distro runs, since asking starts it.
final class WslServerService implements ServerService {
  const WslServerService(this.wsl);

  final Wsl wsl;

  @override
  Future<ServerStands> startEnded({String? distro}) async {
    try {
      return _saidBy(
        await wsl.exec(distro, const [
          'sh',
          '-c',
          _startEnded,
        ], within: _askWithin),
      );
    } on WslFailed {
      return ServerStands.unknown;
    }
  }

  @override
  Future<void> openSwitch() async {}
}

/// A Mac's launchd, which runs the server the app carries as a login item;
/// a test names its own [launchctl].
final class MacServerService implements ServerService {
  const MacServerService({
    this.apps = const MacApps(),
    this.launchctl = '/bin/launchctl',
  });

  final MacApps apps;
  final String launchctl;

  /// The server's job, as its LaunchAgent names it.
  static const job = 'sh.ruddr.server';

  @override
  Future<ServerStands> startEnded({String? distro}) async {
    try {
      return switch (await apps.registerServer()) {
        'registered' => ServerStands.starts,
        'switchedOff' => ServerStands.switchedOff,
        'on' => await _startJob(),
        _ => ServerStands.unknown,
      };
    } on ProcessException {
      return ServerStands.unknown;
    } on PlatformException {
      return ServerStands.unknown;
    }
  }

  /// Starts the login item's job where it has ended. One that launchd doesn't
  /// have, though the item is on, is registered anew, which hands it over: it
  /// was taken out as Ruddr went in the Trash.
  Future<ServerStands> _startJob() async {
    final person = await _run('/usr/bin/id', ['-u']);
    final service = 'gui/${person?.out.trim()}/$job';
    final told = await _run(launchctl, ['print', service]);
    if (told == null) return ServerStands.unknown;
    if (told.code != 0) {
      return await apps.registerServer(anew: true) == 'registered'
          ? ServerStands.starts
          : ServerStands.unknown;
    }
    if (_running.hasMatch(told.out)) return ServerStands.runs;
    final started = await _run(launchctl, ['kickstart', service]);
    return started?.code == 0 ? ServerStands.starts : ServerStands.unknown;
  }

  /// What launchd says of a job that runs, by its process, or that it starts
  /// again by itself in a moment.
  static final _running = RegExp(
    r'^\t(?:pid = \d+|state = spawn scheduled)$',
    multiLine: true,
  );

  static Future<CommandRun?> _run(String program, List<String> arguments) =>
      runWithin(program, arguments, within: _askWithin, text: _words);

  @override
  Future<void> openSwitch() => apps.openLoginItems();
}
