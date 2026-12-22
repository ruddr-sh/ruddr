// The CI's parts (S399; docs/features/lands.md, The checks on GitHub): the
// parts stay one list, team.yaml's, which the server's own parser reads
// here as the lands do, and a pull request runs the jobs of the parts it
// touches, as a land runs their checks, by the land system's own reading of
// what it changes (Landing.changed) and of a part's paths (partHas).
//
//   dart run tool/ci_parts.dart [--team <file>] [--out <file>]
//   dart run tool/ci_parts.dart touched <from> <to>
//   dart run tool/ci_parts.dart touched --all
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
// `touched` prints `<part>=true` or `<part>=false`, a line each, in
// tool/ci/parts.txt's order, as GitHub's step outputs take them: whether
// what <from> to <to> changes in the repository touches the part, or, with
// --all, every part as touched, as a run by hand takes them. It exits 1,
// saying why, when the file or the change can't be read.
//
// `reads` prints each read of the repository by path that a part's tests
// make outside the part's paths in tool/ci/parts.txt (S466; ciReadsOf), a
// line each, as `<part> <file>:<line> <path>`, the part's tests as its
// script lists them (ciPartTestsIn), and exits 1 when there's any, or a
// part with tests has no line there: add each path to its part in
// team.yaml, then write the file again. With <part>, it reads that part's
// alone, as the part's check runs it; with --root, the repository at
// <folder>. Each part's check and its job on GitHub fail while there's
// any (ciReadsOutside).
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:ruddr_client/local_server.dart';
import 'package:ruddr_server/src/starts/starts.dart';
import 'package:ruddr_server/src/units/landing.dart';
import 'package:ruddr_server/src/units/team_settings.dart';

/// The project whose parts the CI runs: this repository's, in team.yaml.
const ciProject = 'ruddr';

/// The filters' file, from the repository's root.
const ciPartsFile = 'tool/ci/parts.txt';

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
  '# Each part of team.yaml\'s (projects: $ciProject: parts), its paths after',
  '# its name. Written from them by ruddr_server/tool/ci_parts.dart: run it',
  '# there once they change, never edit this file. A part\'s jobs run when a',
  '# pull request changes that file, or one under that folder (S227), or, for',
  '# <folder>/**/*<ending>, one under that folder whose name ends so (L477).',
  for (final part in parts) [part.name, ...part.paths].join(' '),
  '',
].join('\n');

/// Each part [root]'s repository's filters' file holds, in its order, with
/// whether what [from] to [to] changes there touches it; each touched when
/// both are null, as a run by hand takes them.
///
/// It reads the change through starts of its own, whose spawner is the
/// command [spawner] gives, [Starts.spawnerHere]'s unless given, and ends
/// that spawner before it returns, whether the change was read or not: one
/// left running holds the tool's process open once it has printed its
/// lines (L515).
///
/// Throws [FileSystemException] when the file can't be read, and
/// [LandException] when the change can't.
Future<List<(String, bool)>> ciPartsTouched(
  String root, {
  String? from,
  String? to,
  Future<List<String>> Function() spawner = Starts.spawnerHere,
}) async {
  final parts = ciPartsIn(root);
  final List<String>? changed;
  if (from == null || to == null) {
    changed = null;
  } else {
    final starts = Starts(
      spawner,
      log: (message) => stderr.writeln('starts: $message'),
    );
    try {
      changed = await Landing(starts: starts).changed(root, from, to);
    } finally {
      await starts.close();
    }
  }
  return [
    for (final (name, paths) in parts)
      (name, changed?.any((path) => partHas(paths, path)) ?? true),
  ];
}

/// Each part [root]'s repository's filters' file holds, in its order, with
/// its paths.
///
/// Throws [FileSystemException] when the file can't be read.
List<(String, List<String>)> ciPartsIn(String root) => [
  for (final line in File('$root/$ciPartsFile').readAsLinesSync())
    if (line.trim().isNotEmpty && !line.startsWith('#'))
      if (line.trim().split(RegExp(r'\s+')) case final words)
        (words.first, words.sublist(1)),
];

/// The tests each part runs, by its name, each a folder with its `/` or a
/// file, from the repository at [root]'s root, a folder's tests its
/// `_test.dart` files (S466): as the part's own script, `tool/ci/<part>.sh`,
/// lists them in its two labelled lines, `package=` its package's folder
/// and `tests="…"` the folders and files in it that it runs, their one
/// list. A script with no such lines, as the generated and wire parts',
/// runs no tests.
///
/// Throws [FileSystemException] for a script's test path its package
/// doesn't hold, as its job fails then.
Map<String, List<String>> ciPartTestsIn(String root) {
  final scripts = [
    for (final entry in Directory('$root/tool/ci').listSync())
      if (entry is File && entry.path.endsWith('.sh')) entry,
  ]..sort((a, b) => a.path.compareTo(b.path));
  return {
    for (final script in scripts)
      if (_listedIn(script.readAsStringSync()) case (
        final package,
        final listed,
      ))
        script.uri.pathSegments.last.replaceAll('.sh', ''): [
          for (final each in listed)
            if (Directory('$root/$package/$each').existsSync())
              '$package/$each/'
            else if (File('$root/$package/$each').existsSync())
              '$package/$each'
            else
              throw FileSystemException(
                'it runs $each, which $package doesn\'t hold',
                script.path,
              ),
        ],
  };
}

/// A part's script's labelled lines ([ciPartTestsIn]): its package's
/// folder and the tests in it that it runs, each a word; null for a script
/// with no such lines.
(String, List<String>)? _listedIn(String script) {
  final package = RegExp(r'^package=(\S+)$', multiLine: true);
  final tests = RegExp(r'^tests="([^"]*)"$', multiLine: true);
  final named = package.firstMatch(script)?[1];
  final listed = tests.firstMatch(script)?[1];
  if (named == null || listed == null) return null;
  return (
    named,
    [
      for (final word in listed.split(RegExp(r'\s+')))
        if (word.isNotEmpty) word,
    ],
  );
}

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
/// in tool/ci/parts.txt, as `<part> <file>:<line> <path>`; one for a part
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
          for (final read in ciReadsOf(root, runs))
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
  final files = _filesIn(root);
  final folders = {
    for (final file in files)
      for (var at = file.indexOf('/'); at >= 0; at = file.indexOf('/', at + 1))
        file.substring(0, at),
  };
  // Each test file, then its support, each parsed once.
  final scanned = <String, _Source>{};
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
    final source = _Source(file, File('$root/$file').readAsStringSync());
    scanned[file] = source;
    for (final uri in source.uris) {
      if (_taken(file, uri) case final imported?
          when files.contains(imported)) {
        queue.add(imported);
      }
    }
  }
  // The path [text] names from [base], a folder from the root, as the
  // repository holds it; null for none it holds.
  String? held(String base, String text) {
    final path = _pathAt.matchAsPrefix(text)?[0] ?? '';
    final normal = _normalized(base.isEmpty ? path : '$base/$path');
    if (normal == null || normal.isEmpty) return null;
    if (files.contains(normal)) return normal;
    if (folders.contains(normal)) return '$normal/';
    return null;
  }

  final helpers = {
    for (final source in scanned.values) ...source.helpers,
  };
  final reads = <CiRead>{};
  for (final MapEntry(key: file, value: source) in scanned.entries) {
    final package = file.substring(0, file.indexOf('/'));
    for (final anchor in source.anchors) {
      if (anchor.text case final text?) {
        if (held(anchor.fromRoot ? '' : package, text) case final path?) {
          reads.add((file: file, line: anchor.line, path: path));
        }
      } else {
        reads.add((file: file, line: anchor.line, path: null));
      }
    }
    for (final upward in source.upward) {
      if (held('', upward.text) case final path?) {
        reads.add((file: file, line: upward.line, path: path));
      }
    }
    for (final (:name, :line, :literal) in source.calls) {
      if (_opens.contains(name)) {
        if (literal == null || literal.startsWith('/')) continue;
        if (held(package, literal) case final path?) {
          reads.add((file: file, line: line, path: path));
        }
      } else if (helpers.contains(name)) {
        if (literal == null) {
          reads.add((file: file, line: line, path: null));
        } else if (held('', literal) case final path?) {
          reads.add((file: file, line: line, path: path));
        }
      }
    }
    for (final (:name, :line) in source.names) {
      if (helpers.contains(name)) {
        reads.add((file: file, line: line, path: null));
      }
    }
  }
  return reads.toList()..sort((a, b) {
    final byFile = a.file.compareTo(b.file);
    return byFile != 0 ? byFile : a.line.compareTo(b.line);
  });
}

/// The calls that open a path from where the test runs ([ciReadsOf]).
const _opens = {'File', 'Directory', 'Link'};

/// The file [uri] names from [file], both from the repository's root; null
/// for a package's, or one above the root.
String? _taken(String file, String uri) =>
    uri.contains(':') ? null : _normalized('${_folderOf(file)}/$uri');

/// The path at the start of a string's text after its anchor
/// ([ciReadsOf]).
final _pathAt = RegExp(r'[A-Za-z0-9_.@+\-/]*');

/// The files of the repository at [root] that git tracks or would add,
/// each from the root: its own, never what it ignores, such as a package's
/// `.dart_tool`.
///
/// Throws [FileSystemException] when git can't list them.
Set<String> _filesIn(String root) {
  final listed = Process.runSync('git', [
    '-C',
    root,
    'ls-files',
    '-z',
    '--cached',
    '--others',
    '--exclude-standard',
  ]);
  if (listed.exitCode != 0) {
    throw FileSystemException('git lists no files: ${listed.stderr}', root);
  }
  return {
    for (final file in (listed.stdout as String).split('\x00'))
      if (file.isNotEmpty && File('$root/$file').existsSync()) file,
  };
}

/// [path], from the repository's root, with its `.` and `..` taken, and
/// no `/` at its ends; null for one above the root.
String? _normalized(String path) {
  final parts = <String>[];
  for (final part in path.split('/')) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      if (parts.isEmpty) return null;
      parts.removeLast();
    } else {
      parts.add(part);
    }
  }
  return parts.join('/');
}

/// The folder [file] is in, from the repository's root.
String _folderOf(String file) {
  final at = file.lastIndexOf('/');
  return at < 0 ? '' : file.substring(0, at);
}

/// A read of the repository's root or of a package in a string, as
/// [ciReadsOf] takes it: its [line], whether it's [fromRoot], else from the
/// file's package, and the [text] that goes on after it to its first
/// interpolation; null for one that goes on with an interpolation at once,
/// a path given by a name.
typedef _Anchor = ({int line, bool fromRoot, String? text});

/// A call in a Dart file of a function by its [name], whatever it's called
/// on, at its [line], given one argument: a string, its [literal], null
/// for anything else.
typedef _Call = ({String name, int line, String? literal});

/// A Dart file as [ciReadsOf] reads it, parsed by the analyzer: the files
/// it takes by their URIs, its strings' anchors, the strings that start
/// with `../`, the root helpers it declares, its calls of one argument,
/// and the functions it names without calling them.
class _Source {
  _Source(String path, String text) {
    final parsed = parseString(
      content: text,
      path: path,
      throwIfDiagnostics: false,
    );
    for (final directive in parsed.unit.directives) {
      if (directive case UriBasedDirective(:final uri)) {
        if (uri.stringValue case final value?) uris.add(value);
      }
    }
    parsed.unit.accept(
      _Reader(this, (offset) => parsed.lineInfo.getLocation(offset).lineNumber),
    );
  }

  final uris = <String>[];

  final anchors = <_Anchor>[];

  /// Each string that starts with `../`, as its line and what follows the
  /// `../` up to its first interpolation.
  final upward = <({int line, String text})>[];

  /// The root helpers it declares ([ciReadsOf]).
  final helpers = <String>{};
  final calls = <_Call>[];

  /// Each name it uses as a value, as a function passed on, with its line.
  final names = <({String name, int line})>[];
}

/// Reads a parsed file into its [_Source].
class _Reader extends RecursiveAstVisitor<void> {
  _Reader(this.source, this.lineOf);

  final _Source source;
  final int Function(int offset) lineOf;

  /// The strings the helpers read the root by, in their declarations: no
  /// reads of their own.
  final _helpersOwn = <StringInterpolation>{};

  /// A directive's names, such as what an import shows, are no values.
  @override
  void visitImportDirective(ImportDirective node) {}

  @override
  void visitExportDirective(ExportDirective node) {}

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    _declares(
      node.name.lexeme,
      node.functionExpression.parameters,
      node.functionExpression.body,
    );
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    _declares(node.name.lexeme, node.parameters, node.body);
    super.visitMethodDeclaration(node);
  }

  /// Takes the function [name] of [parameters] and [body] as a root helper
  /// ([ciReadsOf]) when it has one parameter and its body holds
  /// `'${Directory.current.parent.path}/$<that parameter>'`.
  void _declares(
    String name,
    FormalParameterList? parameters,
    FunctionBody body,
  ) {
    if (parameters?.parameters case [final only]) {
      final strings = _ReadsGiven(only.name?.lexeme)..visitIn(body);
      if (strings.found.isEmpty) return;
      source.helpers.add(name);
      _helpersOwn.addAll(strings.found);
    }
  }

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    // A part's URI is the file it takes, no read.
    if (node.parent is UriBasedDirective) return;
    if (node.value.startsWith('../')) {
      source.upward.add((
        line: lineOf(node.offset),
        text: node.value.substring(3),
      ));
    }
  }

  @override
  void visitStringInterpolation(StringInterpolation node) {
    super.visitStringInterpolation(node);
    if (_helpersOwn.contains(node)) return;
    final elements = node.elements;
    if (elements.first case InterpolationString(
      :final value,
    ) when value.startsWith('../')) {
      source.upward.add((line: lineOf(node.offset), text: value.substring(3)));
    }
    for (final (at, element) in elements.indexed) {
      if (element is! InterpolationExpression) continue;
      final next = elements[at + 1] as InterpolationString;
      final (fromRoot, rest) = switch ((
        element.expression.toSource(),
        next.value,
      )) {
        ('Directory.current.parent.path', final text)
            when text.startsWith('/') =>
          (true, text.substring(1)),
        ('Directory.current.path', final text) when text.startsWith('/../') => (
          true,
          text.substring(4),
        ),
        ('Directory.current.path', final text) when text.startsWith('/') => (
          false,
          text.substring(1),
        ),
        _ => (null, ''),
      };
      if (fromRoot == null) continue;
      // Nothing after the `/` but an interpolation: a path given by a name.
      final byName = rest.isEmpty && at + 2 < elements.length;
      source.anchors.add((
        line: lineOf(element.offset),
        fromRoot: fromRoot,
        text: byName ? null : rest,
      ));
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    node.target?.accept(this);
    node.typeArguments?.accept(this);
    node.argumentList.accept(this);
    final arguments = node.argumentList.arguments;
    source.calls.add((
      name: node.methodName.name,
      line: lineOf(node.offset),
      literal: switch (arguments) {
        [final StringLiteral only] => only.stringValue,
        _ => null,
      },
    ));
  }

  /// A named argument's name is no value.
  @override
  void visitLabel(Label node) {}

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    source.names.add((name: node.name, line: lineOf(node.offset)));
  }
}

/// The strings in a function's body, [found], that hold
/// `'${Directory.current.parent.path}/$` and its [parameter]: those a root
/// helper reads the root by.
class _ReadsGiven extends RecursiveAstVisitor<void> {
  _ReadsGiven(this.parameter);

  final String? parameter;
  final found = <StringInterpolation>[];

  void visitIn(FunctionBody body) => body.accept(this);

  @override
  void visitStringInterpolation(StringInterpolation node) {
    final elements = node.elements;
    // Its elements go string, interpolation, string, and so on.
    for (var at = 1; at + 2 < elements.length; at += 2) {
      final anchor = elements[at] as InterpolationExpression;
      final slash = elements[at + 1] as InterpolationString;
      final given = (elements[at + 2] as InterpolationExpression).expression;
      if (anchor.expression.toSource() == 'Directory.current.parent.path' &&
          slash.value == '/' &&
          given is SimpleIdentifier &&
          given.name == parameter) {
        found.add(node);
      }
    }
    super.visitStringInterpolation(node);
  }
}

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
      outside = ciReadsOutside(from, part: named.firstOrNull);
    } on FileSystemException catch (error) {
      stderr.writeln(
        'ci_parts: ${error.path} can\'t be read: ${error.message}',
      );
      exit(1);
    }
    outside.forEach(stdout.writeln);
    exit(outside.isEmpty ? 0 : 1);
  }
  if (args.firstOrNull == 'touched') {
    final all = args.length == 2 && args[1] == '--all';
    if (!all && args.length != 3) {
      stderr.writeln('usage: ci_parts.dart touched <from> <to> | --all');
      exit(64);
    }
    final List<(String, bool)> touched;
    try {
      touched = await ciPartsTouched(
        root,
        from: all ? null : args[1],
        to: all ? null : args[2],
      );
    } on FileSystemException catch (error) {
      stderr.writeln('ci_parts: $ciPartsFile can\'t be read: ${error.message}');
      exit(1);
    } on LandException catch (error) {
      stderr.writeln(
        'ci_parts: what the change touches can\'t be read: $error',
      );
      exit(1);
    }
    for (final (name, touches) in touched) {
      stdout.writeln('$name=$touches');
    }
    return;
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
