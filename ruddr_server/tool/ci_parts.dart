// The CI's parts (S399; docs/features/lands.md, The checks on GitHub): the
// parts stay one list, team.yaml's, which the server's own parser reads
// here as the lands do, and a pull request runs the jobs of the parts it
// touches, as a land runs their checks: tool/ci_touched.dart tells which.
//
//   dart run tool/ci_parts.dart [--team <file>] [--out <file>]
//   dart run tool/ci_parts.dart reads [<part>] [--root <folder>]
//
// Run it from ruddr_server. The first writes each part of the ruddr
// project, with its paths, in the order team.yaml gives them, into <file>,
// tool/ci/parts.txt at the repository's root unless given, from <file>,
// the server's team.yaml, its data folder's (installedDataFolder) unless
// given: run it once the parts change. A test of the land system's
// (test/units/ci_parts_test.dart) fails while the file isn't what this
// machine's team.yaml gives.
//
// `reads` prints each read of the repository by path that a part's tests
// make outside the part's paths in tool/ci/parts.txt (S466; ciReadsOf), a
// line each, as `<part> <file>:<line> <path>`, the part's tests as its
// script lists them (ciPartTestsIn), and exits 1 when there's any, or a
// part with tests has no line there: add each path to its part in
// team.yaml, then write the file again. After them, it prints each test
// file of the part's package that nothing runs, with why (S842;
// ci_taken.dart), and exits 1 for one too. With <part>, it reads that
// part's alone, as the part's check runs it; with --root, the repository
// at <folder>. Each part's check and its job on GitHub fail while there's
// any (ciReadsOutside).
import 'dart:io';

import 'package:ruddr_client/local_server.dart';
import 'package:ruddr_server/src/units/ci_jobs.dart';
import 'package:ruddr_server/src/units/dart_reads.dart';
import 'package:ruddr_server/src/units/team_settings.dart';
import 'package:ruddr_server/src/units/test_file_tags.dart'
    show TestBatchesException;

import 'ci_taken.dart';
import 'ci_touched.dart' show ciPartsFile, ciPartsIn;

/// The project whose parts the CI runs: this repository's, in team.yaml.
const ciProject = 'ruddr';

/// The server's team.yaml on this machine, in its data folder; null with
/// no home to find it from.
String? teamYamlHere() => switch (installedDataFolder(Platform.environment)) {
  final folder? => '$folder/team.yaml',
  null => null,
};

/// The parts of [ciProject] as [teamYaml], a team.yaml's text, gives them;
/// null when it names no such project.
///
/// Throws [TeamSettingsException] when the server would refuse the text.
List<LandPartSetting>? ciPartsOf(String teamYaml) =>
    parseTeamWorkflow(teamYaml).projects[ciProject]?.parts;

/// The filters' file for [parts]: a line each, its name, then its paths,
/// each a file, a folder or a folder's files by how their names end, from
/// the repository's root, as team.yaml gives them, apart by a space.
String ciPartsText(List<LandPartSetting> parts) => [
  '# Each part of Ruddr\'s own team.yaml (projects: $ciProject: parts), its paths',
  '# after its name. Its team writes this file from there, by',
  '# ruddr_server/tool/ci_parts.dart, and nobody by hand. With no such',
  '# team.yaml and the check of the parts red, say so in your pull request:',
  '# we write it again. A part\'s jobs run when a pull request changes that',
  '# file, or one under that folder (S227), or, for <folder>/**/*<ending>,',
  '# one under that folder whose name ends so (L477).',
  for (final part in parts) [part.name, ...part.paths].join(' '),
  '',
].join('\n');

/// What's off in [parts]' test lines, team.yaml's, against the lists of
/// the scripts of the repository at [root] ([ciPartTestsIn]), a line each
/// (S466): a land runs the tests CI runs (the parts' `tests` and `files`
/// commands; LandPartSetting). A tests line names its part's folders and
/// files, as its package names them, the same as the script's, in its
/// order, or runs the script itself, `tool/ci/<part>.sh`; one that names
/// none is off, as a runner with no path runs folders the script leaves
/// out. A files line, when there's one, names the same.
List<String> ciPartLinesOff(String root, List<LandPartSetting> parts) {
  final named = {for (final part in parts) part.name: part};
  return [
    for (final MapEntry(key: name, value: tests) in ciPartTestsIn(root).entries)
      if (named[name] case final part?)
        for (final (which, line) in [
          ('tests', part.tests ?? ''),
          if (part.files case final files?) ('files', files),
        ])
          if (which != 'tests' || !_words(line).contains('tool/ci/$name.sh'))
            if ((_testPathsIn(line).join(' '), _inPackage(tests)) case (
              final names,
              final listed,
            ) when names != listed)
              names.isEmpty
                  ? '$name: its $which line names no test folders: '
                        'tool/ci/$name.sh lists $listed'
                  : '$name: its $which line names $names: '
                        'tool/ci/$name.sh lists $listed',
  ];
}

/// A shell [line]'s words, their quotes and parentheses taken off.
List<String> _words(String line) => [
  for (final word in line.split(RegExp(r'\s+')))
    word.replaceAll(RegExp('[\'"()]'), ''),
];

/// The test folders and files a part's shell [line] names, as its package
/// runs them: each word that's `test` or starts with `test/`, in order;
/// `test` after `dart` or `flutter` is their command, no folder.
List<String> _testPathsIn(String line) {
  final words = _words(line);
  return [
    for (final (at, word) in words.indexed)
      if (word.startsWith('test/') ||
          word == 'test' &&
              (at == 0 || !const {'dart', 'flutter'}.contains(words[at - 1])))
        word,
  ];
}

/// [tests], a part's ([ciPartTestsIn]), as its package names them, apart by
/// a space.
String _inPackage(List<String> tests) => [
  for (final path in tests)
    path.substring(path.indexOf('/') + 1).replaceFirst(RegExp(r'/$'), ''),
].join(' ');

/// What `reads` prints for [part], or for every part its script gives
/// tests when none: a line for each read its tests make outside its paths
/// in tool/ci/parts.txt, as `<part> <file>:<line> <path>`, and for each
/// file its package takes from outside them, when they hold the whole
/// package, as its check then analyzes all of it (L549); one for a part
/// with no line there, and one for a [part] whose script gives no tests,
/// so no part goes unread. None when there's nothing outside (S466).
///
/// Throws [FileSystemException] when parts.txt or a script can't be read,
/// or a script runs a test its package doesn't hold.
List<String> ciReadsOutside(String root, {String? part}) {
  final paths = {for (final (name, each) in ciPartsIn(root)) name: each};
  final tests = ciPartTestsIn(root);
  return [
    for (final name in part == null ? tests.keys : [part])
      ...switch ((paths[name], tests[name])) {
        (null, _) => ['$name: no line in $ciPartsFile'],
        (_, null) => ['$name: tool/ci/$name.sh lists no tests'],
        (final kept?, final runs?) => [
          for (final read in {
            ...ciReadsOf(root, runs),
            if (kept.contains('${_packageOf(runs.first)}/'))
              ...ciImportsOf(root, _packageOf(runs.first)),
          })
            if (read.path == null || !partHas(kept, read.path!))
              '$name ${read.file}:${read.line} '
                  '${read.path ?? 'a path not given as a string: give it as a string'}',
        ],
      },
  ];
}

/// A read of the repository by path in a part's tests (S466): the [file]
/// that makes it, from the repository's root, its [line], and the [path]
/// it reads, a file, or a folder with its `/`, from the root; null for one
/// given by anything but a string, which the file should give as one.
typedef CiRead = ({String file, int line, String? path});

/// Each read of the repository at [root] by path that [tests] make, each a
/// folder or a file from the root, as [ciPartTestsIn] gives them, in the
/// order of their files and lines (S466). They are a folder's `_test.dart`
/// files, and with them the files they import, export or take as parts by
/// a relative path, and those that those do, as their support, each parsed
/// by the analyzer (`parseString`), as test_batches.dart parses a test. A
/// part's tests run in its package's folder, so a read is:
///
/// - a file so taken from outside the `test/` folder of the tests' own
///   package (L549): another package's, as a stand-in the app's tests share
///   with the server's, or a tool of its own;
/// - a string whose interpolation `${Directory.current.parent.path}`, or
///   `${Directory.current.path}` then `/../`, goes on with `/` and a path:
///   that path from the root;
/// - one whose `${Directory.current.path}` goes on with `/` and a path:
///   that path in the file's package;
/// - a string that starts with `../` and a path: that path from the root;
/// - a call of `File`, `Directory` or `Link` given a string that isn't
///   absolute: its path from the file's package, where its test runs;
/// - or a call of a root helper, a function these files declare with one
///   parameter, `name(String path)`, whose body holds the string
///   `'${Directory.current.parent.path}/$path'`, given a string: that
///   string's path from the root. Its declaration's own string is no read.
///
/// Nothing is resolved: no constant, variable or import's prefix. So a
/// root helper is called by its name alone, on anything, wherever it's
/// declared, and one given anything but a string, or itself passed on, as
/// to a `map`, is a read with no path, as is a string from the root or the
/// package that goes on with an interpolation at once. `File`, `Directory`
/// and `Link` open a test's scratch files by name everywhere, so given
/// anything but a string they are no read.
///
/// A path runs as far as its letters, digits and `_.-/@+` do, up to any
/// interpolation, so `'../docs/$name'` reads the folder docs/. It's read
/// only where the repository holds it, a file or a folder of files that
/// git tracks or would add, so a fixture's path is no read; a comment, an
/// escaped `\$` and a raw string hold no interpolation.
List<CiRead> ciReadsOf(String root, List<String> tests) {
  final files = repositoryFiles(root);
  final held = RepositoryFiles(files);
  // The test folder of the package the tests are in.
  final own = {
    for (final entry in tests) '${_packageOf(entry)}/test/',
  };
  final reads = <CiRead>{};
  // Each test file, then its support, each parsed once.
  final scanned = <String, DartSource>{};
  final queue = [
    for (final entry in tests)
      if (entry.endsWith('/'))
        ...files.where(
          (file) => file.startsWith(entry) && file.endsWith('_test.dart'),
        )
      else if (files.contains(entry))
        entry,
  ];
  while (queue.isNotEmpty) {
    final file = queue.removeLast();
    if (scanned.containsKey(file)) continue;
    final source = DartSource(file, File('$root/$file').readAsStringSync());
    scanned[file] = source;
    for (final (:line, :uri) in source.uris) {
      if (takenBy(file, uri) case final imported?
          when files.contains(imported)) {
        queue.add(imported);
        if (!own.any(imported.startsWith)) {
          reads.add((file: file, line: line, path: imported));
        }
      }
    }
  }
  final helpers = {
    for (final source in scanned.values) ...source.helpers,
  };
  for (final MapEntry(key: file, value: source) in scanned.entries) {
    for (final (:line, :path) in held.readsOf(
      source,
      package: _packageOf(file),
      helpers: helpers,
    )) {
      reads.add((file: file, line: line, path: path));
    }
  }
  return _inOrder(reads);
}

/// Each file outside [package], a folder at the root of the repository at
/// [root], that a Dart file of it imports, exports or takes as a part by a
/// relative path, or that one so taken does, in the order of their files
/// and lines (L549): what the package's analysis reads, its tests that no
/// part runs included, so a change to one can break it.
List<CiRead> ciImportsOf(String root, String package) {
  final files = repositoryFiles(root);
  final reads = <CiRead>{};
  final read = <String>{};
  bool outside(String? taken) =>
      taken != null && files.contains(taken) && !taken.startsWith('$package/');
  void readIn(String file) {
    if (!read.add(file)) return;
    final text = File('$root/$file').readAsStringSync();
    // One that takes none is never parsed: they're most of a package's.
    if (!_takes
        .allMatches(text)
        .any((take) => outside(takenBy(file, take[1]!)))) {
      return;
    }
    for (final (:line, :uri) in DartSource(file, text).uris) {
      if (takenBy(file, uri) case final taken? when outside(taken)) {
        reads.add((file: file, line: line, path: taken));
        readIn(taken);
      }
    }
  }

  files
      .where((file) => file.startsWith('$package/') && file.endsWith('.dart'))
      .forEach(readIn);
  return _inOrder(reads);
}

/// A line that takes a file by its path, as `dart format` writes it.
final _takes = RegExp("^(?:import|export|part) '([^':]+)'", multiLine: true);

/// [reads] in the order of their files and lines.
List<CiRead> _inOrder(Iterable<CiRead> reads) => reads.toList()
  ..sort((a, b) {
    final byFile = a.file.compareTo(b.file);
    return byFile != 0 ? byFile : a.line.compareTo(b.line);
  });

/// Each test file of the package of [part]'s tests, of every package when
/// none, that nothing runs in the repository at [root], with why, a line
/// each ([ciNotRun]).
///
/// Throws as [ciNotRun] does, and [FileSystemException] when git can't list
/// the repository's files.
List<String> ciUnrunIn(String root, {String? part}) {
  final package = switch (part == null ? null : ciPartTestsIn(root)[part]) {
    [final first, ...] => '${_packageOf(first)}/',
    _ => '',
  };
  return ciNotRun(
    root,
    repositoryFiles(root).where((file) => file.startsWith(package)),
  );
}

/// The package [path], from the repository's root, is in: its first folder.
String _packageOf(String path) => path.substring(0, path.indexOf('/'));

Future<void> main(List<String> args) async {
  final root = Directory.current.parent.path;
  if (args.firstOrNull == 'reads') {
    final at = args.indexOf('--root');
    final from = at > 0 && at + 1 < args.length ? args[at + 1] : root;
    final named = [
      for (final (index, arg) in args.indexed.skip(1))
        if (at < 0 || (index != at && index != at + 1)) arg,
    ];
    if (named.length > 1 || (at > 0 && at + 1 >= args.length)) {
      stderr.writeln('usage: ci_parts.dart reads [<part>] [--root <folder>]');
      exit(64);
    }
    final List<String> outside;
    try {
      outside = [
        ...ciReadsOutside(from, part: named.firstOrNull),
        ...ciUnrunIn(from, part: named.firstOrNull),
      ];
    } on TestBatchesException catch (error) {
      stderr.writeln('ci_parts: $error');
      exit(1);
    } on FileSystemException catch (error) {
      stderr.writeln(
        'ci_parts: ${error.path} can\'t be read: ${error.message}',
      );
      exit(1);
    }
    outside.forEach(stdout.writeln);
    exit(outside.isEmpty ? 0 : 1);
  }
  String? option(String name) => switch (args.indexOf(name)) {
    final at when at >= 0 && at + 1 < args.length => args[at + 1],
    _ => null,
  };
  final team = option('--team') ?? teamYamlHere();
  if (team == null || !File(team).existsSync()) {
    stderr.writeln('ci_parts: no team.yaml at ${team ?? 'no home'}');
    exit(64);
  }
  final parts = ciPartsOf(File(team).readAsStringSync());
  if (parts == null) {
    stderr.writeln('ci_parts: $team names no project $ciProject');
    exit(1);
  }
  final out = option('--out') ?? '$root/$ciPartsFile';
  File(out).writeAsStringSync(ciPartsText(parts));
  stdout.writeln('$out: ${parts.length} parts, from $team');
}
