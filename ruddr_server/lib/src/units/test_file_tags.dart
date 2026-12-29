// What a Dart test file's own annotations and tags say of where its tests run
// (S457, S635, S686, S704), read by the analyzer's parser as dart test reads
// them: for the batches of a check (tool/test_batches.dart), and for how a
// member's try is dealt (try_deal.dart).
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
// The platform dart test runs a file on names its system so, and
// backend.dart, which gives the rest, doesn't export it.
// ignore: implementation_imports
import 'package:test_api/src/backend/operating_system.dart';
import 'package:test_api/backend.dart';
import 'package:yaml/yaml.dart';

/// Why the batches can't be written.
final class TestBatchesException implements Exception {
  TestBatchesException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Whether the test file at [path], which holds [text], holds a test tagged
/// [tag] ([testFilesTagged]), and not [but] in the same place, unless null.
bool holdsTagged(String path, String text, String tag, {String? but}) {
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
  final platform = vmOn(os);
  final skipped = skippedTags(root);
  String? whyNot(String path) {
    final text = File('$root/$path').readAsStringSync();
    final tags = libraryTagsOf(path, text);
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
    final selector = testOnOf(path, text);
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
  final platform = vmOn(os);
  return [
    for (final path in files)
      if (File('$root/$path').readAsStringSync() case final text
          when text.contains(tag) && holdsTagged(path, text, tag, but: but))
        if (libraryTagsOf(path, text).intersection({but, _hereTag}).isEmpty &&
            (testOnOf(path, text)?.evaluate(platform) ?? true))
          path,
  ];
}

/// A vm on the system [os], named as [Platform.operatingSystem] names it.
SuitePlatform vmOn(String os) => SuitePlatform(
  Runtime.vm,
  compiler: Runtime.vm.defaultCompiler,
  os: OperatingSystem.findByIoName(os),
);

/// Whether the tests of the file at [path] run on this machine, by its library
/// `@TestOn`, as dart test reads it on a vm here (S885). True for one that
/// names no platform, one whose words dart test couldn't read either, and one
/// that isn't there: nothing says then that a run left it out rightly.
bool runsHere(String path) {
  if (!path.endsWith('.dart')) return true;
  try {
    final platforms = testOnOf(path, File(path).readAsStringSync());
    return platforms?.evaluate(vmOn(Platform.operatingSystem)) ?? true;
  } on FileSystemException {
    return true;
  } on TestBatchesException {
    return true;
  }
}

/// The library annotations of the test file at [path], which holds [text],
/// those of its first directive, with its import prefixes.
({List<Annotation> annotations, Set<String> prefixes}) _libraryOf(
  String path,
  String text,
) => libraryAnnotationsIn(
  parseString(content: text, path: path, throwIfDiagnostics: false).unit,
);

/// [_libraryOf] the file whose [unit] it is.
({List<Annotation> annotations, Set<String> prefixes}) libraryAnnotationsIn(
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
Set<String> libraryTagsOf(String path, String text) {
  final (:annotations, :prefixes) = _libraryOf(path, text);
  return TestAnnotations(path, prefixes).tagsIn(annotations);
}

/// The platforms the test file at [path], which holds [text], runs on, by
/// its library `@TestOn`; null for none.
PlatformSelector? testOnOf(String path, String text) {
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

/// The tags whose tests dart_test.yaml in [root] skips, `skip` set on the
/// tag's own settings, each with the words it gives, empty for none. None
/// without that file.
Map<String, String> skippedTags(String root) {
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

/// The library annotations of the test file at [path], read as test_core's
/// parseMetadata reads them, its import prefixes, [prefixes], set apart
/// from a named constructor.
final class TestAnnotations {
  TestAnnotations(this.path, this.prefixes);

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
                : dartQuoted(_string(arguments.first.argumentExpression));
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
        if (tags.isNotEmpty) ', tags: [${tags.map(dartQuoted).join(', ')}]',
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
String dartQuoted(String value) => [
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
