import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

/// Checks the test skill's mechanical items in the Dart test files a unit
/// changed (team/p15 A; L214), so that they never cost a review's round:
///
/// 1. **A clause split across strings:** in a `group`, `test` or
///    `testWidgets` description of adjacent string literals, every literal
///    but the last ends a clause, with `,` or `.` and nothing but spaces
///    after it, and every literal but the first begins one, with `Given`,
///    `when`, `then`, `and` or `but`.
/// 2. **A group of one test:** a `group` whose callback holds exactly one
///    `test` or `testWidgets`, no other group and no `setUp`, `setUpAll`,
///    `tearDown` or `tearDownAll` is flattened into its test.
/// 3. **A sleep:** `sleep(`, or `Future.delayed(` with any duration but
///    `Duration.zero`.
///
/// Run from the repository's root, with the Dart SDK alone:
/// `dart run tool/test_style.dart check [--base <rev>]`, once
/// `dart pub get --directory tool` has fetched `package:analyzer`, as a
/// `dart run` in `tool/` does by itself. It reads the
/// `*_test.dart` files changed since the fork point of `<rev>`, `projects`
/// by default, committed or not (new files marked with `git add -N`, or
/// untracked), and reports only the misses that touch a changed line, one
/// line each, `path:line: <rule> — <what to do>`. It exits 1 with any, 0
/// with none, and 2 when it can't run.
Future<void> main(List<String> arguments) async {
  final base = switch (arguments) {
    ['check'] => 'projects',
    ['check', '--base', final rev] => rev,
    _ => null,
  };
  if (base == null) {
    stderr.writeln(_usage);
    exit(2);
  }
  final root = (await _git(['rev-parse', '--show-toplevel'])).trim();
  final fork = (await _git(['merge-base', base, 'HEAD'], root)).trim();
  final changed = <String, Set<int>>{
    ...await _changedLines(root, fork),
    for (final path in await _untracked(root)) path: _allLines,
  };
  final misses = <Miss>[];
  for (final MapEntry(key: path, value: lines) in changed.entries) {
    final file = File('$root/$path');
    if (!file.existsSync()) continue;
    misses.addAll(
      checkSource(
        path,
        file.readAsStringSync(),
      ).where((miss) => lines == _allLines || miss.lines.any(lines.contains)),
    );
  }
  misses.sort(
    (a, b) =>
        a.path != b.path ? a.path.compareTo(b.path) : a.line.compareTo(b.line),
  );
  for (final miss in misses) {
    stdout.writeln(miss);
  }
  if (misses.isNotEmpty) exit(1);
  stdout.writeln(
    'test_style: ${changed.length} changed test '
    '${changed.length == 1 ? 'file' : 'files'}, no misses.',
  );
}

const _usage = '''
Checks the test skill's mechanical items in the Dart test files changed since
the fork point of <rev>, projects by default.

Usage: dart run tool/test_style.dart check [--base <rev>]''';

/// Every line of a file: one git doesn't track yet.
final _allLines = <int>{};

/// One miss of a rule: where, the lines it spans, and what it says.
final class Miss {
  const Miss(this.path, this.line, this.lines, this.rule, this.todo);

  final String path;

  /// Its first line, as its report names it.
  final int line;

  /// The lines it spans, any of which, changed, reports it.
  final Set<int> lines;

  final String rule;
  final String todo;

  @override
  String toString() => '$path:$line: $rule — $todo';
}

/// The misses of [source], the file at [path], whatever lines changed.
List<Miss> checkSource(String path, String source) {
  final parsed = parseString(
    content: source,
    path: path,
    throwIfDiagnostics: false,
  );
  final visitor = _Visitor(path, parsed.lineInfo);
  parsed.unit.accept(visitor);
  return visitor.misses;
}

class _Visitor extends RecursiveAstVisitor<void> {
  _Visitor(this.path, this.lineInfo);

  final String path;
  final LineInfo lineInfo;
  final misses = <Miss>[];

  static const _described = {'group', 'test', 'testWidgets'};
  static const _setups = {'setUp', 'setUpAll', 'tearDown', 'tearDownAll'};
  static final _opening = RegExp(r'^(Given|when|then|and|but)\b');

  int _lineOf(int offset) => lineInfo.getLocation(offset).lineNumber;

  Set<int> _linesOf(AstNode node) => {
    for (var line = _lineOf(node.offset); line <= _lineOf(node.end); line++)
      line,
  };

  void _miss(AstNode at, Set<int> lines, String rule, String todo) =>
      misses.add(Miss(path, _lineOf(at.offset), lines, rule, todo));

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    if (node.target == null && _described.contains(name)) {
      _checkDescription(node);
      if (name == 'group') _checkGroup(node);
    }
    if (node.target == null && name == 'sleep') {
      _sleep(node);
    }
    if (node.target case SimpleIdentifier(
      name: 'Future',
    ) when name == 'delayed') {
      _checkDelay(node, node.argumentList);
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.constructorName.type.name.lexeme;
    if (type == 'Future' && node.constructorName.name?.name == 'delayed') {
      _checkDelay(node, node.argumentList);
    }
    super.visitInstanceCreationExpression(node);
  }

  /// Rule 1: each literal of a description of adjacent strings ends a
  /// clause, but the last, and begins one, but the first.
  void _checkDescription(MethodInvocation node) {
    final arguments = node.argumentList.arguments;
    if (arguments.isEmpty) return;
    final description = arguments.first;
    if (description is! AdjacentStrings) return;
    final strings = description.strings;
    for (var i = 0; i + 1 < strings.length; i++) {
      final (before, after) = (strings[i], strings[i + 1]);
      final ends = RegExp(r'[,.]\s*$').hasMatch(_textOf(before, last: true));
      final begins = _opening.hasMatch(_textOf(after, last: false));
      if (ends && begins) continue;
      _miss(
        after,
        {..._linesOf(before), ..._linesOf(after)},
        'a clause split across strings',
        'keep each clause in one string literal, each literal ending with '
            'its comma or period and the next starting with Given, when, '
            'then, and or but',
      );
    }
  }

  /// The words of [string], a literal of a description: its whole value,
  /// or the words at its [last] end or its first, around what it
  /// interpolates.
  String _textOf(StringLiteral string, {required bool last}) =>
      switch (string) {
        SimpleStringLiteral(:final value) => value,
        StringInterpolation(:final elements) => switch (last
            ? elements.last
            : elements.first) {
          InterpolationString(:final value) => value,
          _ => '',
        },
        _ => '',
      };

  /// Rule 2: a group of one test, with no setup of its own.
  void _checkGroup(MethodInvocation node) {
    final arguments = node.argumentList.arguments;
    final body = arguments
        .whereType<FunctionExpression>()
        .map((callback) => callback.body)
        .firstOrNull;
    final statements = switch (body) {
      BlockFunctionBody(:final block) => block.statements,
      _ => null,
    };
    if (statements == null) return;
    final calls = [
      for (final statement in statements)
        if (statement case ExpressionStatement(
          expression: MethodInvocation(target: null, :final methodName),
        ))
          methodName.name,
    ];
    final tests = calls
        .where((call) => call == 'test' || call == 'testWidgets')
        .length;
    if (tests != 1 || calls.contains('group') || calls.any(_setups.contains)) {
      return;
    }
    _miss(
      node,
      _linesOf(node),
      'a group of one test',
      'flatten it into its test, its description the start of the test\'s',
    );
  }

  /// Rule 3: `sleep(`.
  void _sleep(MethodInvocation node) => _miss(
    node,
    _linesOf(node),
    'a sleep',
    'await the condition the test waits for, or control the clock, never '
        'a fixed delay',
  );

  /// Rule 3: `Future.delayed(` with any duration but `Duration.zero`.
  void _checkDelay(AstNode node, ArgumentList arguments) {
    final duration = arguments.arguments.firstOrNull;
    if (duration case PrefixedIdentifier(
      prefix: SimpleIdentifier(name: 'Duration'),
      identifier: SimpleIdentifier(name: 'zero'),
    )) {
      return;
    }
    _miss(
      node,
      _linesOf(node),
      'a sleep',
      'await the condition the test waits for, or control the clock, never '
          'a fixed delay',
    );
  }
}

/// The lines of each `*_test.dart` file changed since [fork], committed or
/// not, by its path from the repository's root [root]: the lines it has now
/// that are new, and around each place lines were taken out, the lines on
/// either side, so that a group whose other tests went counts as changed.
Future<Map<String, Set<int>>> _changedLines(String root, String fork) async {
  final diff = await _git([
    'diff',
    '--unified=0',
    '--no-color',
    '--no-renames',
    '--diff-filter=AM',
    fork,
    '--',
    '*_test.dart',
  ], root);
  final changed = <String, Set<int>>{};
  Set<int>? lines;
  final hunk = RegExp(r'^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@');
  for (final line in diff.split('\n')) {
    if (line.startsWith('+++ ')) {
      final path = line.substring(4);
      lines = path == '/dev/null'
          ? null
          : changed.putIfAbsent(path.substring(2), () => {});
    } else if (hunk.firstMatch(line) case final match? when lines != null) {
      final start = int.parse(match[1]!);
      final count = int.parse(match[2] ?? '1');
      lines.addAll(
        count == 0
            // Lines taken out after line [start].
            ? [start, start + 1]
            : [for (var at = start; at < start + count; at++) at],
      );
    }
  }
  return changed;
}

/// The `*_test.dart` files git doesn't track yet, from [root].
Future<List<String>> _untracked(String root) async => [
  for (final path in (await _git([
    'ls-files',
    '--others',
    '--exclude-standard',
    '--',
    '*_test.dart',
  ], root)).split('\n'))
    if (path.isNotEmpty) path,
];

/// Runs git with [arguments] in [directory], the current one by default,
/// and answers what it printed; one that fails ends the check with 2.
Future<String> _git(List<String> arguments, [String? directory]) async {
  final result = await Process.run(
    'git',
    arguments,
    workingDirectory: directory,
  );
  if (result.exitCode != 0) {
    stderr.writeln('test_style: git ${arguments.join(' ')}: ${result.stderr}');
    exit(2);
  }
  return result.stdout as String;
}
