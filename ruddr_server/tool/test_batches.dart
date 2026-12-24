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
import 'package:analyzer/dart/ast/visitor.dart';
// The platform dart test runs a file on names its system so, and
// backend.dart, which gives the rest, doesn't export it.
// ignore: implementation_imports
import 'package:test_api/src/backend/operating_system.dart';
import 'package:test_api/backend.dart';
import 'package:yaml/yaml.dart';

/// Where the batches go, from the package's folder.
const batchesFolder = '.dart_tool/test_batches';

/// Why the batches can't be written.
final class TestBatchesException implements Exception {
  TestBatchesException(this.message);

  final String message;

  @override
  String toString() => message;
}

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
}) {
  final (:written, :leftOut) = _written(root, folders, batches: batches);
  return [for (final (:name, files: _) in written) name, ...leftOut];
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
  final (:written, :leftOut) = _written(root, folders, batches: batches);
  final wanted = {
    for (final file in files) file.replaceFirst(RegExp(r'^(\./)+'), ''),
  };
  final known = {
    for (final (name: _, files: held) in written) ...held,
    ...leftOut,
  };
  for (final file in wanted) {
    if (!known.contains(file)) {
      throw TestBatchesException(
        '$file isn\'t one of the folders\' test files',
      );
    }
  }
  return [
    for (final (:name, files: held) in written)
      if (held.any(wanted.contains)) name,
    for (final file in leftOut)
      if (wanted.contains(file)) file,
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
  final platform = _vmOn(os ?? Platform.operatingSystem);
  return [
    for (final path in _testFilesOf(root, folders))
      if (_testOn(path, File('$root/$path').readAsStringSync())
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
        when text.contains(tag) && _tagged(path, text, tag))
      path,
];

/// Whether the test file at [path], which holds [text], holds a test tagged
/// [tag] ([testFilesTagged]), and not [but] in the same place, unless null.
bool _tagged(String path, String text, String tag, {String? but}) {
  final tags = _TagsWritten();
  parseString(
    content: text,
    path: path,
    throwIfDiagnostics: false,
  ).unit.accept(tags);
  return tags.written.any(
    (given) => given.contains(tag) && !given.contains(but),
  );
}

/// The tags a test file gives its tests, those of each place it does.
final class _TagsWritten extends RecursiveAstVisitor<void> {
  final written = <Set<String>>[];

  void _take(Expression tags) => written.add({
    for (final each in tags is ListLiteral ? tags.elements : [tags])
      if (each case StringLiteral(:final String stringValue)) stringValue,
  });

  @override
  void visitAnnotation(Annotation node) {
    if (node.name.name.split('.').last == 'Tags') {
      node.arguments?.arguments.forEach(
        (argument) => _take(argument.argumentExpression),
      );
    }
    super.visitAnnotation(node);
  }

  @override
  void visitArgumentList(ArgumentList node) {
    for (final argument in node.arguments) {
      if (argument is NamedArgument && argument.name.lexeme == 'tags') {
        _take(argument.argumentExpression);
      }
    }
    super.visitArgumentList(node);
  }
}

/// The tag of the tests that need the machine their repository's work is
/// done on, which tool/ci's scripts leave out (dart_test.yaml).
const _hereTag = 'here';

/// Of [files], test files from [root], the package's folder, those that
/// dart test runs no test of on a vm on the system [os], named as
/// [Platform.operatingSystem] names it, as tool/ci's scripts run it, by
/// their library's annotations, each with why, in words that follow its name
/// (S686); with [but], a tag, a library of that one is told by it, over any
/// other it's skipped by.
///
/// Throws [TestBatchesException] for a `@Tags` or a `@TestOn` dart test
/// couldn't read either.
Map<String, String> testFilesNotRun(
  String root,
  List<String> files, {
  required String os,
  String? but,
}) {
  final platform = _vmOn(os);
  final skipped = _skippedTags(root);
  String? whyNot(String path) {
    final text = File('$root/$path').readAsStringSync();
    final tags = _tagsOf(path, text);
    if (tags.contains(_hereTag)) {
      return 'is tagged $_hereTag, so it runs on a machine of yours alone';
    }
    if (tags.contains(but)) {
      return 'is tagged $but, which the night alone runs';
    }
    for (final tag in tags) {
      if (skipped[tag] case final words?) {
        return 'is tagged $tag, which dart_test.yaml skips'
            '${words.isEmpty ? '' : ': $words'}';
      }
    }
    final selector = _testOn(path, text);
    return selector == null || selector.evaluate(platform)
        ? null
        : 'runs on $selector alone, not on $os';
  }

  return {for (final path in files) path: ?whyNot(path)};
}

/// Of [files], test files from [root], the package's folder, those that
/// hold a test tagged [tag] and not [but], as [testFilesTagged] finds them,
/// which a script of that tag's own runs on the system [os], as
/// tool/ci/hc.sh does (S704): none whose library's annotations keep it from
/// there, by its `@TestOn`, [but] or the tag of this machine.
///
/// Throws [TestBatchesException] as [testFilesNotRun] does.
List<String> testFilesApart(
  String root,
  List<String> files, {
  required String os,
  required String tag,
  required String but,
}) {
  final platform = _vmOn(os);
  return [
    for (final path in files)
      if (File('$root/$path').readAsStringSync() case final text
          when text.contains(tag) && _tagged(path, text, tag, but: but))
        if (_tagsOf(path, text).intersection({but, _hereTag}).isEmpty &&
            (_testOn(path, text)?.evaluate(platform) ?? true))
          path,
  ];
}

/// A vm on the system [os], named as [Platform.operatingSystem] names it.
SuitePlatform _vmOn(String os) => SuitePlatform(
  Runtime.vm,
  compiler: Runtime.vm.defaultCompiler,
  os: OperatingSystem.findByIoName(os),
);

/// The library annotations of the test file at [path], which holds [text],
/// those of its first directive, with its import prefixes.
({List<Annotation> annotations, Set<String> prefixes}) _libraryOf(
  String path,
  String text,
) => _annotationsIn(
  parseString(content: text, path: path, throwIfDiagnostics: false).unit,
);

/// [_libraryOf] the file whose [unit] it is.
({List<Annotation> annotations, Set<String> prefixes}) _annotationsIn(
  CompilationUnit unit,
) => (
  annotations: unit.directives.isEmpty
      ? const []
      : unit.directives.first.metadata,
  prefixes: {
    for (final directive in unit.directives)
      if (directive is ImportDirective) ?directive.prefix?.name,
  },
);

/// The tags of the test file at [path], which holds [text], by its library
/// `@Tags`; none without one.
Set<String> _tagsOf(String path, String text) {
  final (:annotations, :prefixes) = _libraryOf(path, text);
  return _Annotations(path, prefixes).tagsIn(annotations);
}

/// The platforms the test file at [path], which holds [text], runs on, by
/// its library `@TestOn`; null for none.
PlatformSelector? _testOn(String path, String text) {
  for (final annotation in _libraryOf(path, text).annotations) {
    final name = switch (annotation.name) {
      PrefixedIdentifier(:final identifier) => identifier.name,
      final name => name.name,
    };
    if (name != 'TestOn') continue;
    final arguments = annotation.arguments?.arguments ?? const [];
    try {
      return switch (arguments.firstOrNull?.argumentExpression) {
        StringLiteral(:final String stringValue) => PlatformSelector.parse(
          stringValue,
        ),
        _ => throw const FormatException('not a string literal'),
      };
    } on FormatException catch (error) {
      throw TestBatchesException(
        '$path: its @TestOn, which dart test couldn\'t read either: '
        '${error.message}',
      );
    }
  }
  return null;
}

/// Writes [writeTestBatches]' batches: each its name and the files it
/// holds, in its order, and the files left out.
({List<({String name, List<String> files})> written, List<String> leftOut})
_written(String root, List<String> folders, {required int batches}) {
  if (batches < 1) {
    throw TestBatchesException('--batches is $batches, and needs 1 or more');
  }
  final skipped = _skippedTags(root);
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
          'import ${_quoted(Uri(path: '../../${file.path}').toString())} '
              'as t$index;',
        '',
        'void main() {',
        for (final (:index, :file) in files)
          '  group(${_quoted(file.path)}, t$index.main${file.arguments});',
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

/// The tags whose tests dart_test.yaml in [root] skips, `skip` set on the
/// tag's own settings, each with the words it gives, empty for none. None
/// without that file.
Map<String, String> _skippedTags(String root) {
  final config = File('$root/dart_test.yaml');
  if (!config.existsSync()) return const {};
  final tags = switch (loadYaml(config.readAsStringSync())) {
    {'tags': final YamlMap tags} => tags,
    _ => YamlMap(),
  };
  return {
    for (final MapEntry(:key, :value) in tags.entries)
      if (value case {'skip': final skip} when skip != null && skip != false)
        '$key': skip == true ? '' : '$skip',
  };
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
  final (:annotations, :prefixes) = _annotationsIn(unit);
  final read = _Annotations(path, prefixes).read(annotations);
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

/// The library annotations of the test file at [path], read as test_core's
/// parseMetadata reads them, its import prefixes, [prefixes], set apart
/// from a named constructor.
final class _Annotations {
  _Annotations(this.path, this.prefixes);

  final String path;
  final Set<String> prefixes;

  /// The tags of [annotations], and its group's named arguments, in the
  /// batches' own words; null for a file that names a platform, which
  /// runs alone.
  ///
  /// Throws [TestBatchesException] for an annotation dart test doesn't
  /// read, and for one it reads that it couldn't read either.
  ({Set<String> tags, String arguments})? read(List<Annotation> annotations) {
    var alone = false;
    final tags = <String>{};
    String? timeout;
    String? skip;
    String? retry;
    var tagged = false;
    for (final annotation in annotations) {
      final (name, constructor) = _resolve(
        annotation.name,
        annotation.constructorName,
      );
      final arguments = annotation.arguments?.arguments;
      final written = [
        annotation.name.name,
        ?annotation.constructorName?.name,
      ].join('.');
      try {
        switch (name) {
          case 'TestOn' || 'OnPlatform':
            alone = true;
          case 'Timeout':
            if (timeout != null) throw const FormatException('a second one');
            timeout = _timeout(constructor, arguments);
          case 'Skip':
            if (skip != null) throw const FormatException('a second one');
            skip = arguments == null || arguments.isEmpty
                ? 'true'
                : _quoted(_string(arguments.first.argumentExpression));
          case 'Tags':
            if (tagged) throw const FormatException('a second one');
            tagged = true;
            tags.addAll(_tags(_first(arguments)));
          case 'Retry':
            retry = '${_int(_first(arguments))}';
          default:
            throw TestBatchesException(
              '$path: a library annotation a batch can\'t carry: @$written',
            );
        }
      } on FormatException catch (error) {
        throw TestBatchesException(
          '$path: its @$written, which dart test couldn\'t read either: '
          '${error.message}',
        );
      }
    }
    if (alone) return null;
    return (
      tags: tags,
      arguments: [
        if (tags.isNotEmpty) ', tags: [${tags.map(_quoted).join(', ')}]',
        if (timeout != null) ', timeout: $timeout',
        if (skip != null) ', skip: $skip',
        if (retry != null) ', retry: $retry',
      ].join(),
    );
  }

  /// The tags of [annotations]' `@Tags` alone, whatever the others say.
  ///
  /// Throws [TestBatchesException] for one dart test couldn't read either.
  Set<String> tagsIn(List<Annotation> annotations) => {
    for (final annotation in annotations)
      if (_resolve(annotation.name, annotation.constructorName).$1 == 'Tags')
        ...?read([annotation])?.tags,
  };

  /// An annotation's class and its named constructor, as parseMetadata
  /// resolves them: `x.y` is the class y of the import x when x is one
  /// of [prefixes], and the constructor y of the class x when not.
  (String, String?) _resolve(Identifier name, SimpleIdentifier? constructor) {
    if (name is PrefixedIdentifier &&
        !prefixes.contains(name.prefix.name) &&
        constructor == null) {
      return (name.prefix.name, name.identifier.name);
    }
    final className = name is PrefixedIdentifier
        ? name.identifier.name
        : name.name;
    return (className, constructor?.name);
  }

  /// @Timeout's value: none, a factor, or a Duration of int literals.
  String _timeout(String? constructor, List<Argument>? arguments) {
    if (constructor == 'none') return 'Timeout.none';
    final value = _first(arguments);
    if (constructor == 'factor') {
      return switch (value) {
        IntegerLiteral(value: final int factor) => 'Timeout.factor($factor)',
        DoubleLiteral(value: final factor) => 'Timeout.factor($factor)',
        _ => throw const FormatException('a factor that isn\'t a number'),
      };
    }
    if (constructor != null) throw const FormatException('no such Timeout');
    return 'Timeout(Duration(microseconds: '
        '${_duration(value).inMicroseconds}))';
  }

  /// A `Duration(...)`, its arguments int literals by name, as
  /// parseMetadata reads it.
  Duration _duration(Expression expression) {
    final (className, arguments) = switch (expression) {
      InstanceCreationExpression(:final constructorName, :final argumentList)
          when constructorName.name == null =>
        (constructorName.type.name.lexeme, argumentList.arguments),
      MethodInvocation(:final methodName, :final argumentList) => (
        methodName.name,
        argumentList.arguments,
      ),
      _ => throw const FormatException('a timeout that isn\'t a Duration'),
    };
    if (className != 'Duration') {
      throw const FormatException('a timeout that isn\'t a Duration');
    }
    final values = {
      for (final argument in arguments)
        if (argument is NamedArgument)
          argument.name.lexeme: _int(argument.argumentExpression),
    };
    return Duration(
      days: values['days'] ?? 0,
      hours: values['hours'] ?? 0,
      minutes: values['minutes'] ?? 0,
      seconds: values['seconds'] ?? 0,
      milliseconds: values['milliseconds'] ?? 0,
      microseconds: values['microseconds'] ?? 0,
    );
  }

  /// @Tags' names: a list of string literals, each a name dart test takes.
  Iterable<String> _tags(Expression list) {
    if (list is! ListLiteral) throw const FormatException('tags not a list');
    return [
      for (final element in list.elements)
        if (element is Expression && _string(element).contains(_tagName))
          _string(element)
        else
          throw const FormatException('a tag dart test doesn\'t take'),
    ];
  }

  /// A tag's name, as test_api's anchoredHyphenatedIdentifier has it.
  static final _tagName = RegExp(r'^[a-zA-Z_-][a-zA-Z0-9_-]*$');

  Expression _first(List<Argument>? arguments) {
    if (arguments == null || arguments.isEmpty) {
      throw const FormatException('no argument');
    }
    return arguments.first.argumentExpression;
  }

  /// A string literal's value, adjacent ones joined.
  String _string(Expression expression) => switch (expression) {
    StringLiteral(:final String stringValue) => stringValue,
    _ => throw const FormatException('not a string literal'),
  };

  int _int(Expression expression) => switch (expression) {
    IntegerLiteral(value: final int value) => value,
    _ => throw const FormatException('not an int literal'),
  };
}

/// [value] as a Dart string literal, in single quotes, each character
/// that would end it, interpolate or not read as itself escaped.
String _quoted(String value) => [
  "'",
  for (final rune in value.runes)
    switch (rune) {
      0x5C => r'\\',
      0x27 => r"\'",
      0x24 => r'\$',
      0x0A => r'\n',
      0x0D => r'\r',
      0x09 => r'\t',
      < 0x20 ||
      0x7F ||
      >= 0xD800 && <= 0xDFFF => '\\u{${rune.toRadixString(16)}}',
      _ => String.fromCharCode(rune),
    },
  "'",
].join();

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
  final folders = <String>[];
  // The files after `--`, whose batches it gives (S469); null for none.
  List<String>? files;
  for (var index = 0; index < args.length; index++) {
    if (files != null) {
      files.add(args[index]);
    } else if (args[index] == '--') {
      files = [];
    } else if (args[index] == '--batches' && index + 1 < args.length) {
      batches = int.tryParse(args[++index]);
      if (batches == null) break;
    } else {
      folders.add(args[index]);
    }
  }
  if (batches == null || folders.isEmpty || (files?.isEmpty ?? false)) {
    _usage('--batches <n> <folder>... [-- <file>...]');
  }
  final List<String> paths;
  try {
    paths = files == null
        ? writeTestBatches(Directory.current.path, folders, batches: batches)
        : batchesHolding(
            Directory.current.path,
            folders,
            files,
            batches: batches,
          );
  } on TestBatchesException catch (error) {
    stderr.writeln('test_batches: $error');
    exit(1);
  }
  for (final path in paths) {
    stdout.writeln(path);
  }
}
