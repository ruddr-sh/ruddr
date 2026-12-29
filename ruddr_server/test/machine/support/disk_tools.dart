import 'dart:io';

import '../../support/executables.dart';
import 'disk_folders.dart';

/// The `du`, `stat` and `git` a walk of the disk finds on its PATH (S865):
/// each notes that it was started, and by which process, then runs the
/// real one, unless it's told to end its spawner first. Gone after the test
/// or group that made it.
final class DiskTools {
  DiskTools._(this._folder);

  final String _folder;

  /// What a program's environment adds to find them.
  Map<String, String> get environment => {'PATH': '$_folder/bin:$_path'};

  static final _path = Platform.environment['PATH'] ?? '';

  static Future<DiskTools> make() async {
    final tools = DiskTools._(await scratchFolder('tools'));
    for (final name in ['du', 'stat', 'git']) {
      writeExecutable('${tools._folder}/bin/$name', '''
#!/bin/sh
echo "$name \$PPID" >> '${tools._folder}/starts'
if [ "\$PPID" != $pid ] && rm '${tools._folder}/ends-$name' 2>/dev/null; then
  kill -9 "\$PPID"
  exit 1
fi
PATH='$_path'
export PATH
exec $name "\$@"
''');
    }
    return tools;
  }

  /// Puts in place of `stat` a Mac's, as Apple's `stat.c` has it
  /// (file_cmds), for the one format the walk asks: `%@`, which of the
  /// files it is, counted from 1 with those it can't read, and `%b`, its
  /// blocks of 512 bytes; its words for one it can't read on stderr.
  void statAsOnMac() => writeExecutable('$_folder/bin/stat', '''
#!/bin/sh
[ "\$1 \$2 \$3" = '-f %@ %b --' ] || exit 64
shift 3
PATH='$_path'
export PATH
n=0
failed=0
for file in "\$@"; do
  n=\$((n + 1))
  if blocks=\$(stat -c %b -- "\$file"); then
    echo "\$n \$blocks"
  else
    failed=1
  fi
done
exit \$failed
''');

  /// The next [name] to start kills the process that started it, the
  /// server's spawner; never this one.
  void endSpawnerAtNext(String name) =>
      File('$_folder/ends-$name').createSync();

  /// How many times each was started since the last [forget], by its name.
  Map<String, int> get starts {
    final counted = <String, int>{};
    for (final (:name, parent: _) in _noted) {
      counted[name] = (counted[name] ?? 0) + 1;
    }
    return counted;
  }

  /// The processes that started them since the last [forget].
  Set<int> get startedBy => {for (final (name: _, :parent) in _noted) parent};

  void forget() => File('$_folder/starts').writeAsStringSync('');

  List<({String name, int parent})> get _noted => [
    for (final line in File('$_folder/starts').readAsLinesSync())
      if (line.split(' ') case [final name, final parent])
        (name: name, parent: int.parse(parent)),
  ];
}
