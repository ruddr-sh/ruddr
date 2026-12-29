import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

// What a Dart file reads of its repository (S466, S807): the files it
// imports, exports or takes as parts, and those it opens by a path its
// strings give. The CI's parts read their tests so (tool/ci_parts.dart), and
// a night orders the lands it names by what its failing tests read
// (nightly.dart). It imports nothing of the server's, so a tool that needs no
// more starts at once (L516).

/// The file [uri] names from [file], both from the repository's root; null
/// for a package's, or one above the root.
String? takenBy(String file, String uri) =>
    uri.contains(':') ? null : normalizedPath('${folderOf(file)}/$uri');

/// [path], from the repository's root, with its `.` and `..` taken, and
/// no `/` at its ends; null for one above the root.
String? normalizedPath(String path) {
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
String folderOf(String file) {
  final at = file.lastIndexOf('/');
  return at < 0 ? '' : file.substring(0, at);
}

/// A read by path that a Dart file makes, at its [line]: the [path] it reads,
/// a file, or a folder with its `/`, from the repository's root; null for one
/// given by anything but a string.
typedef DartRead = ({int line, String? path});

/// A repository's [files], each from its root, which tell a path in a Dart
/// file's string from any other words.
final class RepositoryFiles {
  RepositoryFiles(this.files)
    : _folders = {
        for (final file in files)
          for (
            var at = file.indexOf('/');
            at >= 0;
            at = file.indexOf('/', at + 1)
          )
            file.substring(0, at),
      };

  final Set<String> files;
  final Set<String> _folders;

  /// The path [text] names from [base], a folder from the root, as the
  /// repository holds it; null for none it holds, or for no [base].
  String? _held(String? base, String text) {
    if (base == null) return null;
    final path = _pathAt.matchAsPrefix(text)?[0] ?? '';
    final normal = normalizedPath(base.isEmpty ? path : '$base/$path');
    if (normal == null || normal.isEmpty) return null;
    if (files.contains(normal)) return normal;
    if (_folders.contains(normal)) return '$normal/';
    return null;
  }

  /// Each read by path that [source] makes, a file of [package], the folder
  /// its tests run in, from the root, empty for the root itself; [helpers]
  /// are the root helpers that it and the files beside it declare. They are
  /// the strings and the calls that tool/ci_parts.dart's `ciReadsOf` lists.
  Iterable<DartRead> readsOf(
    DartSource source, {
    required String package,
    required Set<String> helpers,
  }) sync* {
    final over = package.isEmpty ? null : folderOf(package);
    for (final (:line, :fromRoot, :text) in source._anchors) {
      if (text == null) {
        yield (line: line, path: null);
      } else if (_held(fromRoot ? over : package, text) case final path?) {
        yield (line: line, path: path);
      }
    }
    for (final (:line, :text) in source._upward) {
      if (_held(over, text) case final path?) yield (line: line, path: path);
    }
    for (final (:name, :line, :literal) in source._calls) {
      if (_opens.contains(name)) {
        if (literal == null || literal.startsWith('/')) continue;
        if (_held(package, literal) case final path?) {
          yield (line: line, path: path);
        }
      } else if (helpers.contains(name)) {
        if (literal == null) {
          yield (line: line, path: null);
        } else if (_held(over, literal) case final path?) {
          yield (line: line, path: path);
        }
      }
    }
    for (final (:name, :line) in source._names) {
      if (helpers.contains(name)) yield (line: line, path: null);
    }
  }
}

/// How far each file is from what each of [tests] reads (S807), Dart files
/// among [files], those of the repository checked out at [root]: 0 for the
/// test itself, 1 for each file it imports, exports, takes as a part or opens
/// by a path ([RepositoryFiles.readsOf]), 2 for each that those it takes do,
/// and so on, the repository's own packages' among them. One not in it, the
/// test doesn't read.
///
/// It parses each file it reaches, once: a big package's take seconds, so the
/// server asks for it in an isolate of its own.
Map<String, Map<String, int>> dartReadsFrom(
  String root,
  Set<String> files,
  List<String> tests,
) {
  final held = RepositoryFiles(files);
  String textOf(String path) {
    try {
      return File('$root/$path').readAsStringSync();
    } on FileSystemException {
      // Gone since, as a test may take it away, or no text: it reads nothing.
      return '';
    }
  }

  // Each package's folder, and its name.
  final packages = {
    for (final path in files)
      if (path == _pubspec || path.endsWith('/$_pubspec'))
        folderOf(path): _name.firstMatch(textOf(path))?[1],
  };
  final folderNamed = {
    for (final MapEntry(key: folder, value: name) in packages.entries)
      ?name: folder,
  };
  String packageOf(String file) {
    var folder = folderOf(file);
    while (folder.isNotEmpty && !packages.containsKey(folder)) {
      folder = folderOf(folder);
    }
    return folder;
  }

  final parsed = <String, DartSource>{};
  DartSource sourceOf(String file) =>
      parsed[file] ??= DartSource(file, textOf(file));
  String? takenFrom(String file, String uri) {
    final taken = switch (_package.firstMatch(uri)) {
      final own? when folderNamed.containsKey(own[1]) => normalizedPath(
        '${folderNamed[own[1]]}/lib/${own[2]}',
      ),
      _ => takenBy(file, uri),
    };
    return files.contains(taken) ? taken : null;
  }

  Map<String, int> from(String test) {
    final taken = {test: 0};
    final queue = [test];
    for (var at = 0; at < queue.length; at++) {
      final file = queue[at];
      if (!file.endsWith('.dart')) continue;
      for (final (line: _, :uri) in sourceOf(file).uris) {
        final next = takenFrom(file, uri);
        if (next == null || taken.containsKey(next)) continue;
        taken[next] = taken[file]! + 1;
        queue.add(next);
      }
    }
    final sources = {
      for (final file in queue)
        if (file.endsWith('.dart')) file: sourceOf(file),
    };
    final helpers = {
      for (final source in sources.values) ...source.helpers,
    };
    final far = {...taken};
    for (final MapEntry(key: file, value: source) in sources.entries) {
      final steps = taken[file]! + 1;
      for (final (line: _, :path) in held.readsOf(
        source,
        package: packageOf(file),
        helpers: helpers,
      )) {
        if (path == null) continue;
        for (final read
            in path.endsWith('/')
                ? files.where((each) => each.startsWith(path))
                : [path]) {
          if (steps < (far[read] ?? steps + 1)) far[read] = steps;
        }
      }
    }
    return far;
  }

  return {
    for (final test in tests)
      if (files.contains(test)) test: from(test),
  };
}

const _pubspec = 'pubspec.yaml';
final _name = RegExp(r'^name:\s*(\w+)', multiLine: true);
final _package = RegExp(r'^package:(\w+)/(.+)$');

/// The calls that open a path from where the test runs ([RepositoryFiles.readsOf]).
const _opens = {'File', 'Directory', 'Link'};

/// The path at the start of a string's text after its anchor
/// ([RepositoryFiles.readsOf]).
final _pathAt = RegExp(r'[A-Za-z0-9_.@+\-/]*');

/// A read of a package or of the folder over it in a string
/// ([RepositoryFiles.readsOf]): its [line], whether it's [fromRoot], from the
/// folder over the package, else from the package, and the [text] that goes on
/// after it to its first interpolation; null for one that goes on with an
/// interpolation at once, a path given by a name.
typedef _Anchor = ({int line, bool fromRoot, String? text});

/// A call in a Dart file of a function by its [name], whatever it's called
/// on, at its [line], given one argument: a string, its [literal], null
/// for anything else.
typedef _Call = ({String name, int line, String? literal});

/// A Dart file as its reads are told, parsed by the analyzer: the files
/// it takes by their URIs, its strings' anchors, the strings that start
/// with `../`, the root helpers it declares, its calls of one argument,
/// and the functions it names without calling them.
class DartSource {
  DartSource(String path, String text) {
    final parsed = parseString(
      content: text,
      path: path,
      throwIfDiagnostics: false,
    );
    int lineOf(int offset) => parsed.lineInfo.getLocation(offset).lineNumber;
    for (final directive in parsed.unit.directives) {
      if (directive case UriBasedDirective(:final uri)) {
        if (uri.stringValue case final value?) {
          uris.add((line: lineOf(uri.offset), uri: value));
        }
      }
    }
    parsed.unit.accept(_Reader(this, lineOf));
  }

  /// Each file it imports, exports or takes as a part, with its line.
  final uris = <({int line, String uri})>[];

  final _anchors = <_Anchor>[];

  /// Each string that starts with `../`, as its line and what follows the
  /// `../` up to its first interpolation.
  final _upward = <({int line, String text})>[];

  /// The root helpers it declares ([RepositoryFiles.readsOf]).
  final helpers = <String>{};
  final _calls = <_Call>[];

  /// Each name it uses as a value, as a function passed on, with its line.
  final _names = <({String name, int line})>[];
}

/// Reads a parsed file into its [DartSource].
class _Reader extends RecursiveAstVisitor<void> {
  _Reader(this.source, this.lineOf);

  final DartSource source;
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
  /// ([RepositoryFiles.readsOf]) when it has one parameter and its body holds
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
      source._upward.add((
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
      source._upward.add((line: lineOf(node.offset), text: value.substring(3)));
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
      source._anchors.add((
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
    source._calls.add((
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
    source._names.add((name: node.name, line: lineOf(node.offset)));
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
