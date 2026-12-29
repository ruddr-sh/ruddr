// The server part's test files in batches (S457, as S454's probe measured
// them): each batch a test file of its own that runs its files' tests in
// one isolate, each file's under a group named by its path. dart test
// compiles each file it's given apart, one at a time, and starts it in an
// isolate of its own, its JIT cold: 40 batches in place of 468 files took
// 21% less CPU and 17% less time in the land's check, the same tests
// passing.
//
//   dart run tool/test_batches.dart --batches 40 test/transcripts test/chats
//
// Run it from the package's folder, each folder given from there. It
// empties .dart_tool/test_batches/, which analysis and git leave alone,
// and writes there the folders' test files, those dart test would find in
// them (*_test.dart), sorted by path and dealt in turn into at most
// --batches files, batch_<n>_test.dart. It prints what to give dart test,
// a path a line, from the package's folder: the batches, then the files
// it left out, which run alone, as dart test loads them.
//
// Given files after `--`, as the server part's rerun line gives those
// whose tests failed (S469; SPEC §19, *A check that fails on tests
// alone*), it writes the same batches and prints only those that hold
// them, then those of them it left out: what runs their tests again in
// their company and their order. A file of theirs that isn't one of the
// folders' test files exits 1.
//
//   dart run tool/test_batches.dart --batches 40 test/chats -- test/chats/a_test.dart
//
// With --held before them, each line has the test files its path holds too, a
// space before each, itself for one that runs alone: what a job of several
// deals the batches by, each by what its files took (S796; tool/ci/seconds.py
// share).
//
//   dart run tool/test_batches.dart --held --batches 40 test/chats
//
// It reads each file as dart test does (test_core's parseMetadata), with
// the analyzer's parser: its library annotations, those of its first
// directive, and its main. @Tags, @Timeout, @Skip and @Retry go onto its
// group, as dart test read them. A file runs alone when dart test skips
// its tags whole (dart_test.yaml's hc and service), and when where it
// loads or how it runs depends on the platform (@TestOn, @OnPlatform).
// With --here, as the nightly lists its files (S473; L449), it writes no
// batch and prints the folders' test files, sorted by path, but each whose
// @TestOn this machine doesn't meet, as dart test decides it: a file of
// another platform's alone, as a Mac's on Linux, runs no test here, and
// would read as never run.
//
//   dart run tool/test_batches.dart --here test
//
// With --not-run, as a member's try deals its files on another machine
// (S686; ci_try.dart), it writes no batch either and prints, of the files
// given after a system's name, as Platform.operatingSystem has it, those
// dart test runs no test of there, a line each: the file and why, a tab
// between them: one tagged `here`, which tool/ci's scripts leave out, one
// whose tag dart_test.yaml skips, with its words, and one whose @TestOn that
// system doesn't meet.
//
//   dart run tool/test_batches.dart --not-run linux test/a_test.dart
//
// With --apart and two tags before its files, it prints too, by its name
// alone, each that holds a test of the first tag and not of the second, which
// a script of their own runs there (S704; tool/ci/hc.sh). A file may have
// both lines: its tests are all of the first tag, so only that script runs
// them. One whose library is of the second has the first line alone, whose
// why names that one.
//
//   dart run tool/test_batches.dart --not-run linux --apart hc suite test/a_test.dart
//
// With --tagged, it writes no batch either, and prints the folders' test
// files that hold a test of the tag given, sorted by path: those tagged
// `here` need this machine, so the night keeps them on it (S635;
// github_night.dart).
//
//   dart run tool/test_batches.dart --tagged here test
//
// It exits 1, saying why, on a folder with no test file, on any other
// library annotation, on one of those six dart test couldn't read either,
// and on a main a group can't run: one that's async, gives a future or
// takes arguments.
import 'dart:io';
import 'dart:math';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:ruddr_server/src/units/test_file_tags.dart';

export 'package:ruddr_server/src/units/test_file_tags.dart'
    show TestBatchesException, testFilesApart, testFilesNotRun;

/// Where the batches go, from the package's folder.
const batchesFolder = '.dart_tool/test_batches';

/// What dart test is given to run (S796): its [path], from the package's
/// folder, and the test files it holds, in its order, itself for a file that
/// runs alone.
typedef BatchHeld = ({String path, List<String> files});

/// Writes the test files of [folders], each from [root], the package's
/// folder, into at most [batches] batches in [batchesFolder], emptied
/// first. Returns what to give dart test, from [root]: the batches, then
/// the files left out, which run alone.
///
/// Throws [TestBatchesException] for a folder that isn't there or holds no
/// test file, and for a file whose library annotations or main a batch
/// can't carry.
List<String> writeTestBatches(
  String root,
  List<String> folders, {
  required int batches,
}) => [
  for (final each in heldInBatches(root, folders, batches: batches)) each.path,
];

/// Writes the batches [writeTestBatches] writes, and returns what it does,
/// each with the test files it holds.
///
/// Throws [TestBatchesException] as [writeTestBatches] does.
List<BatchHeld> heldInBatches(
  String root,
  List<String> folders, {
  required int batches,
}) {
  final (:written, :leftOut) = _written(root, folders, batches: batches);
  return [
    for (final (:name, :files) in written) (path: name, files: files),
    for (final file in leftOut) (path: file, files: [file]),
  ];
}

/// Writes the batches [writeTestBatches] writes, and returns what to give
/// dart test to run the tests of [files] again in their company and
/// their order (S469), each a test file from [root]: each batch that
/// holds one of them, then those of them left out, which run alone.
///
/// Throws [TestBatchesException] as [writeTestBatches] does, and for a
/// file of [files] that isn't one of [folders]' test files.
List<String> batchesHolding(
  String root,
  List<String> folders,
  List<String> files, {
  required int batches,
}) {
  final all = heldInBatches(root, folders, batches: batches);
  return [for (final each in _holding(all, files)) each.path];
}

/// Those of [all] that hold one of [files], each a test file from the
/// package's folder.
///
/// Throws [TestBatchesException] for a file none of them holds.
List<BatchHeld> _holding(List<BatchHeld> all, List<String> files) {
  final wanted = {
    for (final file in files) file.replaceFirst(RegExp(r'^(\./)+'), ''),
  };
  final known = {for (final each in all) ...each.files};
  for (final file in wanted) {
    if (!known.contains(file)) {
      throw TestBatchesException(
        '$file isn\'t one of the folders\' test files',
      );
    }
  }
  return [
    for (final each in all)
      if (each.files.any(wanted.contains)) each,
  ];
}

/// The test files of [folders], each from [root], the package's folder,
/// sorted by path, but each whose library `@TestOn` a vm on the system
/// [os], named as [Platform.operatingSystem] names it, this machine's
/// unless given, doesn't meet, as dart test reads and decides it (L449):
/// what runs on it.
///
/// Throws [TestBatchesException] for a folder that isn't there or holds no
/// test file, and for a `@TestOn` dart test couldn't read either.
List<String> testFilesOn(
  String root,
  List<String> folders, {
  String? os,
}) {
  final platform = vmOn(os ?? Platform.operatingSystem);
  return [
    for (final path in _testFilesOf(root, folders))
      if (testOnOf(path, File('$root/$path').readAsStringSync())
          case final selector
          when selector == null || selector.evaluate(platform))
        path,
  ];
}

/// The test files of [folders], each from [root], the package's folder,
/// sorted by path, that hold a test tagged [tag]: by the file's library
/// annotation `@Tags`, or by the `tags` of a test or a group in it, each a
/// string literal or a list of them, as dart test takes them (S635). Only
/// the test files are read: a tag that a support file gives isn't seen.
///
/// Throws [TestBatchesException] for a folder that isn't there or holds no
/// test file.
List<String> testFilesTagged(String root, List<String> folders, String tag) => [
  for (final path in _testFilesOf(root, folders))
    if (File('$root/$path').readAsStringSync() case final text
        // Parsed only when it holds the tag's name at all.
        when text.contains(tag) && holdsTagged(path, text, tag))
      path,
];

/// Writes [writeTestBatches]' batches: each its name and the files it
/// holds, in its order, and the files left out.
({List<({String name, List<String> files})> written, List<String> leftOut})
_written(String root, List<String> folders, {required int batches}) {
  if (batches < 1) {
    throw TestBatchesException('--batches is $batches, and needs 1 or more');
  }
  final skipped = skippedTags(root);
  final batched = <({String path, String arguments})>[];
  final leftOut = <String>[];
  for (final path in _testFilesOf(root, folders)) {
    final arguments = _groupArguments(
      path,
      File('$root/$path').readAsStringSync(),
      skipped,
    );
    if (arguments == null) {
      leftOut.add(path);
    } else {
      batched.add((path: path, arguments: arguments));
    }
  }
  final out = Directory('$root/$batchesFolder');
  if (out.existsSync()) out.deleteSync(recursive: true);
  out.createSync(recursive: true);
  final count = min(batches, batched.length);
  final written = <({String name, List<String> files})>[];
  for (var batch = 0; batch < count; batch++) {
    final name =
        '$batchesFolder/batch_${batch.toString().padLeft(3, '0')}_test.dart';
    final files = [
      for (var index = batch; index < batched.length; index += count)
        (index: index, file: batched[index]),
    ];
    File('$root/$name').writeAsStringSync(
      [
        '// Written by tool/test_batches.dart (S457): never edit it. Each',
        '// file\'s tests, under a group named by its path.',
        "import 'package:test/test.dart';",
        '',
        for (final (:index, :file) in files)
          'import ${dartQuoted(Uri(path: '../../${file.path}').toString())} '
              'as t$index;',
        '',
        'void main() {',
        for (final (:index, :file) in files)
          '  group(${dartQuoted(file.path)}, t$index.main${file.arguments});',
        '}',
        '',
      ].join('\n'),
    );
    written.add((
      name: name,
      files: [for (final (index: _, :file) in files) file.path],
    ));
  }
  return (written: written, leftOut: leftOut);
}

/// The test files of [folders], each from [root], each once, sorted by
/// path.
///
/// Throws [TestBatchesException] for a folder that isn't there or holds no
/// test file.
List<String> _testFilesOf(String root, List<String> folders) {
  final paths = <String>{};
  for (final folder in folders) {
    final found = _testFilesIn(root, folder);
    if (found.isEmpty) {
      throw TestBatchesException('$folder holds no test file');
    }
    paths.addAll(found);
  }
  return paths.toList()..sort();
}

/// The test files in [folder], from [root], as dart test finds them there:
/// each file under it whose name ends in `_test.dart`, links followed.
List<String> _testFilesIn(String root, String folder) {
  final trimmed = folder.replaceFirst(RegExp(r'^(\./)+'), '');
  final within = trimmed.replaceFirst(RegExp(r'/+$'), '');
  if (within.isEmpty ||
      within.startsWith('/') ||
      within.split('/').contains('..')) {
    throw TestBatchesException(
      '$folder isn\'t a folder inside the package, given from its folder',
    );
  }
  final directory = Directory('$root/$within');
  if (!directory.existsSync()) {
    throw TestBatchesException('$folder isn\'t there');
  }
  return [
    for (final entry in directory.listSync(recursive: true))
      if (entry is File && entry.path.endsWith('_test.dart'))
        entry.path.substring(root.length + 1),
  ];
}

/// What the group of the test file at [path], which holds [text], takes
/// after its body, its library annotations as dart test reads them, each
/// as `, <name>: <value>`; null when the file runs alone: dart test skips
/// its tags, which [skipped] holds, whole, or it names a platform.
///
/// Throws [TestBatchesException] for an annotation a batch can't carry
/// and a main a group can't run.
String? _groupArguments(
  String path,
  String text,
  Map<String, String> skipped,
) {
  final unit = parseString(
    content: text,
    path: path,
    throwIfDiagnostics: false,
  ).unit;
  final (:annotations, :prefixes) = libraryAnnotationsIn(unit);
  final read = TestAnnotations(path, prefixes).read(annotations);
  _mainOf(path, unit);
  if (read == null || read.tags.any(skipped.containsKey)) return null;
  return read.arguments;
}

/// The main of the test file at [path], [unit]: a group's body, which runs
/// at once and gives no future.
///
/// Throws [TestBatchesException] for none at its top level, and for one
/// that's async, gives a future or takes arguments.
FunctionDeclaration _mainOf(String path, CompilationUnit unit) {
  final main =
      unit.declarations
          .whereType<FunctionDeclaration>()
          .where((declaration) => declaration.name.lexeme == 'main')
          .firstOrNull ??
      (throw TestBatchesException('$path: no main at its top level'));
  final function = main.functionExpression;
  if (function.body.isAsynchronous) {
    throw TestBatchesException(
      '$path: its main is async, and a group\'s body can\'t be',
    );
  }
  if (main.returnType case NamedType(
    :final name,
  ) when name.lexeme == 'Future' || name.lexeme == 'FutureOr') {
    throw TestBatchesException(
      '$path: its main gives a future, and a group\'s body can\'t',
    );
  }
  if (function.parameters?.parameters.isNotEmpty ?? false) {
    throw TestBatchesException(
      '$path: its main takes arguments, which a group gives none',
    );
  }
  return main;
}

/// What `--not-run` prints of [files], test files from the package's folder,
/// on the system [os] ([testFilesNotRun]).
List<String> _notRunLines(
  List<String> files, {
  required String os,
  String? but,
}) => [
  for (final MapEntry(key: path, value: why) in testFilesNotRun(
    Directory.current.path,
    files,
    os: os,
    but: but,
  ).entries)
    '$path\t${why.replaceAll(RegExp(r'\s+'), ' ')}',
];

/// Ends it on a call it doesn't take, saying what it does.
Never _usage(String takes) {
  stderr.writeln('usage: dart run tool/test_batches.dart $takes');
  exit(64);
}

void main(List<String> args) {
  final listed = switch (args) {
    ['--here', final folder, ...final more] => () => testFilesOn(
      Directory.current.path,
      [folder, ...more],
    ),
    ['--tagged', final tag, final folder, ...final more] =>
      () => testFilesTagged(Directory.current.path, [folder, ...more], tag),
    [
      '--not-run',
      final system,
      '--apart',
      final tag,
      final but,
      final file,
      ...final more,
    ] =>
      () => [
        ..._notRunLines([file, ...more], os: system, but: but),
        ...testFilesApart(
          Directory.current.path,
          [file, ...more],
          os: system,
          tag: tag,
          but: but,
        ),
      ],
    ['--not-run', final system, final file, ...final more]
        when file != '--apart' =>
      () => _notRunLines([file, ...more], os: system),
    ['--here' || '--tagged' || '--not-run', ...] => _usage(
      '--here <folder>... | --tagged <tag> <folder>... | '
      '--not-run <system> [--apart <tag> <but>] <file>...',
    ),
    _ => null,
  };
  if (listed != null) {
    try {
      listed().forEach(stdout.writeln);
    } on TestBatchesException catch (error) {
      stderr.writeln('test_batches: $error');
      exit(1);
    }
    return;
  }
  int? batches;
  var held = false;
  final folders = <String>[];
  // The files after `--`, whose batches it gives (S469); null for none.
  List<String>? files;
  for (var index = 0; index < args.length; index++) {
    if (files != null) {
      files.add(args[index]);
    } else if (args[index] == '--') {
      files = [];
    } else if (args[index] == '--held') {
      held = true;
    } else if (args[index] == '--batches' && index + 1 < args.length) {
      batches = int.tryParse(args[++index]);
      if (batches == null) break;
    } else {
      folders.add(args[index]);
    }
  }
  if (batches == null || folders.isEmpty || (files?.isEmpty ?? false)) {
    _usage('[--held] --batches <n> <folder>... [-- <file>...]');
  }
  final List<BatchHeld> given;
  try {
    final all = heldInBatches(
      Directory.current.path,
      folders,
      batches: batches,
    );
    given = files == null ? all : _holding(all, files);
  } on TestBatchesException catch (error) {
    stderr.writeln('test_batches: $error');
    exit(1);
  }
  for (final (:path, files: holds) in given) {
    stdout.writeln(held ? [path, ...holds].join(' ') : path);
  }
}
