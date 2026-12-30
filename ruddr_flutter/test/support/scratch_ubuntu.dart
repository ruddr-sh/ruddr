import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/programs.dart' show runWithin;
import 'package:ruddr_flutter/src/shell/wsl.dart';

import 'windows_programs.dart';
import 'wsl.dart';

// An Ubuntu in WSL for the shell's lines Ruddr runs in it (A465), which run
// for real, in a folder of the test's own: its users and its groups, and the
// files Ruddr writes there.

/// WSL with one distro, an Ubuntu whose `/etc` is a scratch folder. What the
/// app runs in it runs in this machine's shell, `/etc` read as that folder,
/// with an `id`, a `getent` and a `useradd` that know its users alone, a
/// `systemctl` that's up, and a `chmod` that changes nothing. What runs is
/// this machine's, or, in one of its [ownSystem], what the test has run there.
class ScratchUbuntu extends FakeWsl {
  ScratchUbuntu._(this._programs, this._startsAs, {required this.ownSystem})
    : super(defaultName: 'Ubuntu');

  /// One as Microsoft gives it, with the system's own users and groups and
  /// no person's, which starts as root; or, with [person], one that asked at
  /// its first start and starts as them.
  static Future<ScratchUbuntu> scratch({
    String? person,
    bool ownSystem = false,
  }) async {
    final programs = await WindowsPrograms.scratch();
    final ubuntu = ScratchUbuntu._(
      programs,
      person ?? 'root',
      ownSystem: ownSystem,
    );
    await Directory(ubuntu._etc('sudoers.d')).create(recursive: true);
    await File(ubuntu._etc('passwd')).writeAsString(
      'root:x:0:\nbackup:x:34:\nnobody:x:65534:\n'
      '${person == null ? '' : '$person:x:1000:\n'}',
    );
    await File(ubuntu._etc('group')).writeAsString(
      'root:x:0:\nbackup:x:34:\nstaff:x:50:\nsudo:x:27:\n'
      '${person == null ? '' : '$person:x:1000:\n'}',
    );
    final passwd = ubuntu._etc('passwd');
    final group = ubuntu._etc('group');
    await programs.put('id', '''
[ \$# -gt 1 ] || { echo "\$RUNS_AS"; exit; }
grep "^\$2:" "$passwd" | cut -d: -f3 | grep .''');
    await programs.put('getent', 'grep "^\$2:" "$group"');
    // As Ubuntu's own, which makes a group of the user's name and refuses
    // one that's there.
    await programs.put('useradd', '''
for name; do :; done
if grep -q "^\$name:" "$group"; then
  echo "useradd: group \$name exists - if you want to add this user to that group, use -g." >&2
  exit 9
fi
echo "\$name:x:1000:" >> "$passwd"
echo "\$name:x:1000:" >> "$group"''');
    await programs.put('systemctl', 'echo running');
    // Ruddr writes there as root, whom no file's mode stops, as it would
    // whoever runs the tests.
    await programs.put('chmod', ':');
    return ubuntu;
  }

  /// How it stands by WSL's own marks, as one that's been opened unless the
  /// test says otherwise.
  DistroStand stands = DistroStand.opened;

  @override
  Future<DistroStand> standOf(String distro) async => stands;

  /// Each distro opened in a window, in order.
  final opened = <String>[];

  @override
  Future<void> open(String distro) async => opened.add(distro);

  final WindowsPrograms _programs;

  /// Whether `/run`, `/proc` and `/lib` are its own too, with nothing in them
  /// but what the test gives it.
  final bool ownSystem;

  /// Where a line names one of the folders that are its own here.
  RegExp get _own => ownSystem
      ? RegExp(r'(?<!\w)/(etc|run|proc|lib|usr/lib)/')
      : RegExp('/etc/');

  /// Gives one of its [ownSystem] systemd, which WSL runs in it once it's
  /// [on].
  Future<void> hasSystemd({required bool on}) async {
    await Directory(
      _programs.pathOf('usr/lib/systemd'),
    ).create(recursive: true);
    await _programs.put('usr/lib/systemd/systemd', ':');
    if (on) {
      await Directory(
        _programs.pathOf('run/systemd/system'),
      ).create(recursive: true);
    }
  }

  /// Has [exe] run in one of its [ownSystem] as [process], started by [words],
  /// its first as a shell names it, and [comm] as Linux names it.
  Future<void> runs(
    int process, {
    required String exe,
    required List<String> words,
    String comm = '',
  }) async {
    final folder = _programs.pathOf('proc/$process');
    await Directory(folder).create(recursive: true);
    await Link('$folder/exe').create(exe);
    await File(
      '$folder/cmdline',
    ).writeAsString(words.map((word) => '$word\x00').join());
    await File('$folder/comm').writeAsString('$comm\n');
  }

  /// Whom it starts as where its `/etc/wsl.conf` names no one.
  final String _startsAs;

  String _etc(String name) => _programs.pathOf('etc/$name');

  /// Writes [text] into its file [name] in `/etc`.
  Future<void> write(String name, String text) =>
      File(_etc(name)).writeAsString(text);

  /// Gives it a program for its first start, as today's Ubuntu has, which
  /// asks for a user's name; run, it waits for one as [runsFirstStart] says.
  Future<void> hasFirstStart() async {
    await _programs.put('wsl-setup', 'read -r name');
    await write(
      'wsl-distribution.conf',
      '[oobe]\n'
          'command = ${_programs.pathOf('wsl-setup')}\n'
          'defaultUid = 1000\n'
          '\n'
          '[shortcut]\n'
          'icon = /usr/share/wsl/ubuntu.ico\n',
    );
  }

  /// Runs that program, as a terminal of yours does, until the test ends.
  Future<void> runsFirstStart() async {
    final asks = await Process.start(_programs.pathOf('wsl-setup'), const []);
    addTearDown(() async {
      await asks.stdin.close();
      await asks.exitCode;
    });
  }

  /// What its file [name] in `/etc` holds; null while there's none.
  String? holds(String name) {
    final file = File(_etc(name));
    return file.existsSync() ? file.readAsStringSync() : null;
  }

  /// The people it has users for, beside the system's.
  List<String> get people => [
    for (final line in holds('passwd')!.trim().split('\n'))
      if (line.split(':') case [
        final name,
        _,
        final id,
        ...,
      ] when int.parse(id) >= 1000 && name != 'nobody')
        name,
  ];

  /// Whom it starts as.
  String get startsAs =>
      RegExp(
        r'^default=(.+)$',
        multiLine: true,
      ).firstMatch(holds('wsl.conf') ?? '')?.group(1) ??
      _startsAs;

  @override
  Future<CommandRun?> exec(
    String? distro,
    List<String> command, {
    String? user,
    required Duration within,
    Stream<List<int>>? input,
  }) => runWithin(
    command.first,
    [
      for (final each in command.skip(1))
        each.replaceAllMapped(
          _own,
          (path) => _programs.pathOf(path[0]!.substring(1)),
        ),
    ],
    within: within,
    environment: {
      'PATH': '${_programs.pathOf('')}:${Platform.environment['PATH']}',
      'RUNS_AS': (user ?? startsAs) == 'root' ? '0' : '1000',
    },
  );

  @override
  Future<void> terminate(String distro) async {}
}
