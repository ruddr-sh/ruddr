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
/// And what an `until(` waits on, where it passes or comes before what the
/// test reads next (L235), each with the wait of
/// `ruddr_server/test/hc/support/waits.dart` that lasts:
///
/// 4. **An ended terminal read where it fades:** `live == false`, or
///    `live ?? true`, which hc's mirror and the fleet drop once the server
///    removes the terminal: `terminalEnded`, on its chat's record.
/// 5. **hc's mirror read in a wait:** `gateway.terminals`, but for a
///    terminal's going, `!….terminals.containsKey(…)`, which lasts:
///    `hcHolds` for what only hc tells, else the chat's record.
/// 6. **A row's turn's end in a wait:** `lastTurnEndedAt`, which its
///    record takes after the row: `rowRead`, which waits for both.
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
    if (node.target == null && name == 'until') {
      _checkWait(node);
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

  /// Rules 4 to 6: what the condition of an `until(` reads, when it's one
  /// that passes or that comes before its record (L235).
  void _checkWait(MethodInvocation node) {
    final condition = node.argumentList.arguments.firstOrNull;
    if (condition is! FunctionExpression) return;
    final reads = _WaitReads();
    condition.body.accept(reads);
    final lines = _linesOf(node);
    if (reads.fadingEnd) {
      _miss(
        node,
        lines,
        'an ended terminal read where it fades',
        'hc\'s mirror and the fleet drop a terminal once the server removes '
            'it: wait on its chat\'s record with terminalEnded '
            '(test/hc/support/waits.dart)',
      );
    } else if (reads.mirror) {
      _miss(
        node,
        lines,
        'hc\'s mirror read in a wait',
        'wait with hcHolds for what only hc tells, or on the chat\'s record '
            'with terminalEnded or rowRead (test/hc/support/waits.dart)',
      );
    }
    if (reads.turnEnd) {
      _miss(
        node,
        lines,
        'a row\'s turn\'s end in a wait',
        'its record takes that end after its row: wait with rowRead '
            '(test/hc/support/waits.dart), which waits for both',
      );
    }
  }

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

/// What the condition of an `until(` reads (rules 4 to 6), by its names
/// alone, as the check reads no types.
class _WaitReads extends RecursiveAstVisitor<void> {
  /// Whether it reads an ended terminal where it fades: `live == false`,
  /// or `!(… live ?? true)`.
  var fadingEnd = false;

  /// Whether it reads hc's mirror, `gateway.terminals`, other than for a
  /// terminal's going, `!….terminals.containsKey(…)`, which lasts.
  var mirror = false;

  /// Whether it reads a row's `lastTurnEndedAt`.
  var turnEnd = false;

  static String? _nameOf(Expression? expression) => switch (expression) {
    PropertyAccess(:final propertyName) => propertyName.name,
    PrefixedIdentifier(:final identifier) => identifier.name,
    SimpleIdentifier(:final name) => name,
    _ => null,
  };

  static Expression? _targetOf(Expression expression) => switch (expression) {
    PropertyAccess(:final target) => target,
    PrefixedIdentifier(:final prefix) => prefix,
    _ => null,
  };

  @override
  void visitBinaryExpression(BinaryExpression node) {
    final (left, op, right) = (
      node.leftOperand,
      node.operator.lexeme,
      node.rightOperand,
    );
    bool literal(Expression expression, bool value) =>
        expression is BooleanLiteral && expression.value == value;
    if (op == '==' &&
        ((_nameOf(left) == 'live' && literal(right, false)) ||
            (_nameOf(right) == 'live' && literal(left, false)))) {
      fadingEnd = true;
    }
    if (op == '??' && _nameOf(left) == 'live' && literal(right, true)) {
      fadingEnd = true;
    }
    super.visitBinaryExpression(node);
  }

  @override
  void visitPrefixExpression(PrefixExpression node) {
    // A terminal's going, which lasts once it went.
    if (node.operand case MethodInvocation(
      methodName: SimpleIdentifier(name: 'containsKey'),
      :final target?,
    ) when node.operator.lexeme == '!' && _mirror(target)) {
      return;
    }
    super.visitPrefixExpression(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    _read(node);
    super.visitPropertyAccess(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    _read(node);
    super.visitPrefixedIdentifier(node);
  }

  void _read(Expression node) {
    if (_mirror(node)) mirror = true;
    if (_nameOf(node) == 'lastTurnEndedAt') turnEnd = true;
  }

  /// Whether [expression] is hc's mirror: `….gateway.terminals`.
  static bool _mirror(Expression expression) =>
      _nameOf(expression) == 'terminals' &&
      _nameOf(_targetOf(expression)) == 'gateway';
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
