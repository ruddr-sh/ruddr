import 'dart:io';

import 'package:ruddr_server/src/machine/installers.dart';
import 'package:ruddr_server/src/machine/machine_adds.dart';
import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:test/test.dart';

import '../../support/executables.dart';

/// A scratch machine that Ruddr adds tools to (S580), where no maker's
/// installer ever runs (S580's brief, *Never on this machine*): a home of
/// its own; its system's own folders under a root of its own, which hold
/// nothing; and a login shell of the test's, `bash` in [standIns], which
/// runs what it's asked with that folder alone on its PATH, then whatever
/// the home's `.profile` adds. That folder links the few programs the
/// stand-ins run, and none that fetches anything. Each installer is a
/// stand-in of the test's ([installer]), which its list names by its path
/// ([list]). Its folders go after the test or group that made it.
final class InstallWorld {
  InstallWorld._(this.root, this._home);

  /// A world with nothing installed in its home, which is [home] when
  /// given, as a scratch core's; with [recording], its login shell runs
  /// nothing it's asked to run, and keeps it in [asked] instead, as for
  /// the list Ruddr ships.
  static Future<InstallWorld> make({
    bool recording = false,
    String? home,
  }) async {
    final root = (await Directory('/dev/shm').createTemp('s580.')).path;
    addTearDown(() => Directory(root).delete(recursive: true));
    final world = InstallWorld._(root, home);
    for (final folder in [world.home, world.system, world.data]) {
      await Directory(folder).create(recursive: true);
    }
    writeExecutable('${world.standIns}/bash', recording ? _recorder : _shell);
    for (final program in _linked) {
      final found = Process.runSync('sh', ['-c', 'command -v $program']);
      final path = '${found.stdout}'.trim();
      if (found.exitCode != 0 || path.isEmpty) {
        throw StateError('no $program here to link');
      }
      await Link('${world.standIns}/$program').create(path);
    }
    return world;
  }

  /// Its folder, which holds all of its others.
  final String root;

  /// Its home.
  String get home => _home ?? '$root/home';

  final String? _home;

  /// Its system's own folders' root, which holds no program.
  String get system => '$root/system';

  /// Where its server keeps what it keeps.
  String get data => '$root/data';

  /// The folder of its login shell and the programs it links.
  String get standIns => '$root/stand-ins';

  /// Its login shell, the test's (S580).
  String get shell => '$standIns/bash';

  /// What a recording world's login shell was asked to run, in order, a
  /// line each; none before it was asked.
  List<String> get asked {
    final file = File('$home/asked');
    return file.existsSync() ? file.readAsLinesSync() : const [];
  }

  /// The server's environment on it: its home, its XDG folders, and a
  /// PATH of the stand-ins alone.
  Map<String, String> get environment => {
    'HOME': home,
    'USER': 'probe',
    'LOGNAME': 'probe',
    'PATH': standIns,
    'XDG_DATA_HOME': '$home/.local/share',
    'XDG_CONFIG_HOME': '$home/.config',
    'XDG_STATE_HOME': '$home/.local/state',
    ThisMachine.shellVariable: shell,
  };

  /// Writes [name], an installer of the test's, a script whose [body]
  /// runs as its maker's would, as you, in this world's login shell; its
  /// path, for [list] to name.
  String installer(String name, String body) =>
      writeExecutable('$root/installers/$name', '#!/bin/sh\n$body').path;

  /// Writes the installers' list, `config/installers`, a line for each of
  /// [commands], by its tool's name, for Linux and macOS alike, as the
  /// shipped list names each maker's; its path.
  Future<String> list(Map<String, String> commands) async {
    final file = File('$root/config/installers');
    await file.parent.create(recursive: true);
    await file.writeAsString(
      [
        '# The test\'s own installers (S580).',
        for (final MapEntry(key: tool, value: command) in commands.entries)
          '$tool\tlinux macos\t$command',
        '',
      ].join('\n'),
    );
    return file.path;
  }

  /// Marks this world as running in WSL, as its kernel's version names
  /// Microsoft's (ThisMachine.vmOf).
  Future<void> inWsl() async {
    final version = File('$system/proc/version');
    await version.parent.create(recursive: true);
    await version.writeAsString(
      'Linux version 6.6.87.2-microsoft-standard-WSL2\n',
    );
  }

  /// This machine as the server's start finds it in this world, on [os]
  /// (ThisMachine.find): what it lacks is missing.
  Future<ThisMachine> machine({MachineOs os = MachineOs.linux}) =>
      ThisMachine.find(
        environment: environment,
        installed: false,
        serverFolder: data,
        os: os,
        ports: const [],
        root: system,
        systemShell: () async => shell,
      );

  /// What Ruddr adds to [machine], from the list at [list], with this
  /// world's environment and its system's root; closed after the test or
  /// group that made it.
  MachineAdds adds(ThisMachine machine, {required String list}) {
    final adds = MachineAdds(
      machine: machine,
      installers: Installers(list),
      environment: environment,
      root: system,
    );
    addTearDown(adds.close);
    return adds;
  }

  /// The programs its stand-ins' folder links, so its stand-ins run.
  static const _linked = [
    'sh',
    'cat',
    'mkdir',
    'ln',
    'chmod',
    'cp',
    'mv',
    'rm',
    'sleep',
    'touch',
    'dirname',
    'mkfifo',
    'env',
  ];

  /// A login shell that runs nothing: what it's asked to run it keeps in
  /// its home's `asked`; asked for its PATH, it gives its own folder.
  static const _recorder = r'''#!/bin/sh
# A login shell of the test's that runs nothing (S580).
here=$(cd "$(dirname "$0")" && pwd)
for last; do :; done
case $last in
  *ruddr-path:*) printf 'ruddr-path:%s\n' "$here" ;;
  *) printf '%s\n' "$last" >> "$HOME/asked" ;;
esac
''';

  /// The login shell: its PATH this folder's alone, then its home's
  /// profile's, before what it was asked to run.
  static const _shell = r'''#!/bin/sh
# A login shell of the test's (S580): what it's asked to run runs with
# this folder alone on its PATH, then whatever its home's profile adds.
here=$(cd "$(dirname "$0")" && pwd)
PATH=$here
export PATH
if [ -r "$HOME/.profile" ]; then . "$HOME/.profile"; fi
while [ $# -gt 0 ]; do
  case $1 in
    -*c) shift; break ;;
    -*) shift ;;
    *) break ;;
  esac
done
script=$1
shift
exec /bin/bash --noprofile --norc -c "$script" "$@"
''';
}
