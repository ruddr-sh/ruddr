import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart';

import 'windows_programs.dart';
import 'wsl.dart';

// An Ubuntu in WSL for the shell's lines Ruddr runs in it (A465), which run
// for real, in a folder of the test's own: its users and its groups, and the
// files Ruddr writes there.

/// WSL with one distro, an Ubuntu whose `/etc` is a scratch folder. What the
/// app runs in it runs in this machine's shell, `/etc` read as that folder,
/// with an `id`, a `getent` and a `useradd` that know its users alone, a
/// `systemctl` that's up, and a `chmod` that changes nothing.
class ScratchUbuntu extends FakeWsl {
  ScratchUbuntu._(this._programs, this._startsAs)
    : super(defaultName: 'Ubuntu');

  /// One as Microsoft gives it, with the system's own users and groups and
  /// no person's, which starts as root; or, with [person], one that asked at
  /// its first start and starts as them.
  static Future<ScratchUbuntu> scratch({String? person}) async {
    final programs = await WindowsPrograms.scratch();
    final ubuntu = ScratchUbuntu._(programs, person ?? 'root');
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
    [for (final each in command.skip(1)) each.replaceAll('/etc/', _etc(''))],
    within: within,
    environment: {
      'PATH': '${_programs.pathOf('')}:${Platform.environment['PATH']}',
      'RUNS_AS': (user ?? startsAs) == 'root' ? '0' : '1000',
    },
  );

  @override
  Future<void> terminate(String distro) async {}
}
