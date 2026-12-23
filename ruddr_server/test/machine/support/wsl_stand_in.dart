import 'dart:io';

import 'package:ruddr_server/src/machine/wsl_distro.dart';

import '../../support/executables.dart' show writeExecutable;
import '../../support/scratch_files.dart' show newScratch;

/// A stand-in for the Windows beside WSL, in a scratch folder named as
/// Windows' drive C: (S644; mechanics only). Its `wsl.exe` writes down its
/// pid and the distro it's asked for, then does as its test says:
/// [runsWhatItsTold] runs the command it's given, as WSL runs it in the
/// distro.
final class WindowsStandIn {
  WindowsStandIn._(this._folder);

  final String _folder;

  /// The end of a `wsl.exe` that runs what it's told, in its own place, so
  /// that it runs for as long as that does.
  static const runsWhatItsTold = r'''
while [ "$1" != --exec ]; do shift; done
shift
exec "$@"
''';

  /// Windows with a `wsl.exe` that ends with [does], a shell's lines, or
  /// with none for null.
  static Future<WindowsStandIn> make({required String? does}) async {
    final windows = WindowsStandIn._(await newScratch('windows'));
    await Directory(windows.drive).create();
    if (does != null) {
      writeExecutable(
        WslDistro.wslOn(windows.drive),
        '#!/bin/sh\n'
        'date +%s%N >> \'${windows._folder}/times\'\n'
        'echo "\$\$ \$2" >> \'${windows._folder}/runs\'\n'
        '$does',
      );
    }
    return windows;
  }

  /// Its drive C:, as WSL mounts it.
  String get drive => '$_folder/c';

  /// A `wslpath` that names [drive] as Windows' drive C:, and WSL's root as
  /// [distro]'s, or no root for null, as outside WSL.
  File wslpath({required String? distro}) => writeExecutable(
    '$_folder/wslpath',
    '#!/bin/sh\n'
        'case "\$1 \$2" in\n'
        '  \'-u C:\\\') echo \'$drive\' ;;\n'
        '${distro == null ? '' : '  \'-w /\') printf \'%s\\n\' \'\\\\wsl.localhost\\$distro\\\' ;;\n'}'
        '  *) exit 1 ;;\n'
        'esac\n',
  );

  /// The distro each run of its `wsl.exe` was asked for, first to last.
  List<String> get asked => [
    for (final run in _linesOf('runs')) run.split(' ')[1],
  ];

  /// The pids of the runs that hold their distro still.
  List<int> get holding => [
    for (final run in _linesOf('runs'))
      if (int.parse(run.split(' ').first) case final pid when _runs(pid)) pid,
  ];

  /// How long after the one before each run came.
  List<Duration> get apart {
    final times = [for (final time in _linesOf('times')) int.parse(time)];
    return [
      for (var at = 1; at < times.length; at++)
        Duration(microseconds: (times[at] - times[at - 1]) ~/ 1000),
    ];
  }

  /// Whether [pid] runs: one that ended, unread by its parent yet, doesn't.
  static bool _runs(int pid) {
    try {
      final stat = File('/proc/$pid/stat').readAsStringSync();
      return stat[stat.lastIndexOf(')') + 2] != 'Z';
    } on FileSystemException {
      return false;
    }
  }

  List<String> _linesOf(String name) {
    final file = File('$_folder/$name');
    if (!file.existsSync()) return const [];
    // Whole lines alone: the last may be under way.
    final text = file.readAsStringSync();
    return text.substring(0, text.lastIndexOf('\n') + 1).split('\n')
      ..removeWhere((line) => line.isEmpty);
  }
}
