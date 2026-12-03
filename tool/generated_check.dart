import 'dart:io';

/// Checks that the generated code is the generator's (L319): runs the
/// project's own Serverpod generator, `dart run serverpod_cli
/// --no-analytics generate` in `ruddr_server` (its README), and fails,
/// naming each file, when what it makes differs from what the tree holds
/// in [generated]: a generated file edited by hand, or a model or an
/// endpoint changed without generating again (L318: `alone` and `out` on
/// the wrong methods, by hand, through every land). Either way, it puts
/// back what it found, so the tree is left as it was, committed or not.
///
/// Run from the repository's root, with the Dart SDK alone:
/// `dart run tool/generated_check.dart`. It fetches the server's packages
/// offline first, as a land's check has.
Future<void> main(List<String> arguments) async {
  if (!Directory('ruddr_server').existsSync()) {
    _fail(
      'Run this script from the root of the repository: '
      '`dart run tool/generated_check.dart`.',
    );
  }
  final watch = Stopwatch()..start();
  final found = _filesIn(generated);
  final folders = _foldersIn(generated);
  final ({String? error, List<String> differences}) checked;
  try {
    checked = await _check(found);
  } finally {
    _putBack(found, folders);
  }
  final took = '${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)} s';
  switch (checked) {
    case (error: final String error, differences: _):
      _fail('generated: $error ($took)');
    case (error: null, differences: []):
      stdout.writeln(
        'generated: ${found.length} files as the generator makes them '
        '($took)',
      );
    case (error: null, :final differences):
      _fail(
        'generated: ${_files(differences.length)} from what the '
        "project's generator makes ($took). Generate them with `cd "
        'ruddr_server && dart run serverpod_cli --no-analytics generate`, '
        'and never edit them by hand:\n'
        '${differences.map((line) => '  $line').join('\n')}',
      );
  }
}

/// Runs the generator over [found], the files under [generated] as the
/// tree held them: how what it made differs, a line a file, or why it
/// didn't run.
Future<({String? error, List<String> differences})> _check(
  Map<String, List<int>> found,
) async {
  final changes = _changesOutside();
  final fetched = await Process.run('dart', [
    'pub',
    'get',
    '--offline',
  ], workingDirectory: 'ruddr_server');
  if (fetched.exitCode != 0) {
    return (
      error:
          "the server's packages didn't come, offline:\n"
          '${fetched.stdout}${fetched.stderr}',
      differences: const <String>[],
    );
  }
  final ran = await Process.run('dart', [
    'run',
    'serverpod_cli',
    '--no-analytics',
    'generate',
  ], workingDirectory: 'ruddr_server');
  if (ran.exitCode != 0) {
    return (
      error:
          'the generator ended with ${ran.exitCode}:\n'
          '${ran.stdout}${ran.stderr}',
      differences: const <String>[],
    );
  }
  final made = _filesIn(generated);
  final differences = [
    for (final path in {...found.keys, ...made.keys}.toList()..sort())
      if (_differs(found[path], made[path]))
        switch ((found[path], made[path])) {
          (null, _) => '$path: missing, which the generator makes',
          (_, null) => "$path: the generator doesn't make it",
          _ => "$path: differs from the generator's",
        },
    for (final path in _changesOutside().difference(changes))
      "$path: the generator changed it, outside the generated code's "
          'folders',
  ];
  return (error: null, differences: differences);
}

/// The folders the generator writes, and the one file it writes beside
/// the server's own tests.
const generated = [
  'ruddr_server/lib/src/generated',
  'ruddr_client/lib/src/protocol',
  'ruddr_server/test/integration/test_tools',
];

/// Each file under [roots], by its path from the repository's root, with
/// its bytes.
Map<String, List<int>> _filesIn(List<String> roots) => {
  for (final root in roots)
    if (Directory(root).existsSync())
      for (final entity in Directory(root).listSync(recursive: true))
        if (entity is File)
          entity.path.replaceAll(Platform.pathSeparator, '/'): entity
              .readAsBytesSync(),
};

/// Whether [found] and [made], a file's bytes or null for none, differ.
bool _differs(List<int>? found, List<int>? made) {
  if (found == null || made == null) return found != made;
  if (found.length != made.length) return true;
  for (var at = 0; at < found.length; at++) {
    if (found[at] != made[at]) return true;
  }
  return false;
}

/// The paths git sees changed or new outside [generated], each with its
/// state, so that one the generator changes there is told.
Set<String> _changesOutside() {
  final status = Process.runSync('git', [
    'status',
    '--porcelain',
    '--untracked-files=all',
    '--',
    '.',
    for (final root in generated) ':(exclude)$root',
  ]);
  if (status.exitCode != 0) return const {};
  return {
    for (final line in (status.stdout as String).split('\n'))
      if (line.trim().isNotEmpty) line.substring(3),
  };
}

/// Each folder under [roots], by its path from the repository's root.
Set<String> _foldersIn(List<String> roots) => {
  for (final root in roots)
    if (Directory(root).existsSync())
      for (final entity in Directory(root).listSync(recursive: true))
        if (entity is Directory)
          entity.path.replaceAll(Platform.pathSeparator, '/'),
};

/// Puts [found] back under [generated]: each file as it was, and no file
/// or folder the generator added, of those beside [folders].
void _putBack(Map<String, List<int>> found, Set<String> folders) {
  final now = _filesIn(generated);
  for (final path in now.keys) {
    if (!found.containsKey(path)) File(path).deleteSync();
  }
  for (final MapEntry(key: path, value: bytes) in found.entries) {
    if (_differs(now[path], bytes)) {
      File(path)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(bytes);
    }
  }
  final added = _foldersIn(generated).difference(folders).toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final folder in added) {
    if (Directory(folder).existsSync()) {
      Directory(folder).deleteSync(recursive: true);
    }
  }
}

/// [count] files that differ, as said.
String _files(int count) =>
    count == 1 ? '1 file differs' : '$count files differ';

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}
