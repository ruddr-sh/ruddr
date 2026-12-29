import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_client/local_server.dart'
    show installedDataFolder, notStartedFileName, whyNotStartedIn;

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

  /// Why the server couldn't start, as it said since it was last started
  /// (S814); null while it hasn't, and on Linux and in WSL, where install.sh
  /// says it and puts the server before it back.
  Future<String?> whyNotStarted();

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
/// putting in, which holds the lock on the folder as it works. One cut short
/// holds none, and the server's start takes up what it left (S814).
///
/// An install.sh from before that left no copy of itself in the folder, and
/// is known by the folders it works in: nothing but the next install starts
/// what may be a half new set, with the old one aside in build.old, and one
/// staged in build.new holds the server back for 10 minutes. A unit that
/// failed too often is let start again.
const _startEnded =
    'unit=$serverUnit; '
    r'folder=$(systemctl --user show -p WorkingDirectory --value "$unit"); '
    r'if [ -n "$folder" ]; then '
    r'if [ -e "$folder/install.sh" ]; then '
    r'flock -s -n "$folder" true || { echo runs; exit; }; '
    r'elif [ -e "$folder/build.old" ] || '
    r'[ -n "$(find "$folder/build.new" -maxdepth 0 -mmin -10 2> /dev/null)" ]; '
    'then echo runs; exit; fi; '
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

  @override
  Future<String?> whyNotStarted() async => null;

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
  Future<String?> whyNotStarted() async => null;

  @override
  Future<void> openSwitch() async {}
}

/// A Mac's launchd, which runs the server the app carries as a login item;
/// a test names its own [launchctl] and [environment].
final class MacServerService implements ServerService {
  const MacServerService({
    this.apps = const MacApps(),
    this.launchctl = '/bin/launchctl',
    this.environment,
  });

  final MacApps apps;
  final String launchctl;
  final Map<String, String>? environment;

  /// The server's data folder; null with no home to find it in.
  String? get _folder =>
      installedDataFolder(environment ?? Platform.environment, macOS: true);

  @override
  Future<String?> whyNotStarted() async => switch (_folder) {
    final folder? => whyNotStartedIn(folder),
    null => null,
  };

  /// Lets go of what an earlier start said ([whyNotStarted]), as another
  /// begins, which says its own.
  Future<void> _startsAnew() async {
    final folder = _folder;
    if (folder == null) return;
    try {
      await File('$folder/$notStartedFileName').delete();
    } on FileSystemException {
      // It said nothing.
    }
  }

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
      await _startsAnew();
      return await apps.registerServer(anew: true) == 'registered'
          ? ServerStands.starts
          : ServerStands.unknown;
    }
    if (_running.hasMatch(told.out)) return ServerStands.runs;
    await _startsAnew();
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
