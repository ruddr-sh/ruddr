import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

import '../units/test_names.dart';
import 'test_outline.dart';

/// Dart's reader of test files (S518; review-tests/p1 A): `test`,
/// `testWidgets` and `group`, each called by name, and any other call by
/// name whose first argument is a string and that holds calls: a group
/// when its title is a clause, else a label, as Serverpod's
/// `withServerpod` is. Its files are those `dart test` runs, `_test.dart`,
/// read with `package:analyzer`'s parser alone.
final class DartTestReader implements TestReader {
  const DartTestReader();

  @override
  bool reads(String path) => isNamedAsTest(path);

  @override
  List<TestCall> outlineOf(String text) {
    final parsed = parseString(content: text, throwIfDiagnostics: false);
    final found = _Calls(parsed.lineInfo);
    parsed.unit.accept(found);
    return [for (final call in found.top) ?call.made()];
  }
}

/// The names of the calls that are tests, and of the one that's a group.
const _tests = {'test', 'testWidgets'};
const _group = 'group';

/// The calls whose own body sets the calls under them up.
const _setUps = {'setUp', 'setUpAll'};

/// The calls a test asserts with, called by name.
const _expects = {'expect', 'expectLater'};

/// A title that's a clause of a sentence: Given, when or then first.
final _clause = RegExp(r'^\s*(given|when|then)\b', caseSensitive: false);

/// A call as it's found, before the calls it holds tell what it is.
final class _Found {
  _Found(this.node, this.name, this.title, this.lines);

  final MethodInvocation node;
  final String name;
  final String title;

  /// Its first line, its title's last and its last.
  final ({int line, int titleEnd, int end}) lines;

  final calls = <_Found>[];
  var expects = 0;
  var setsUp = false;

  /// What it is: a test, a group, a call titled first that holds calls,
  /// as a group or a label; null for one that holds none.
  TestCall? made() {
    final held = [for (final call in calls) ?call.made()];
    final TestCallKind kind;
    if (_tests.contains(name)) {
      kind = TestCallKind.test;
    } else if (name == _group) {
      kind = TestCallKind.group;
    } else if (held.isEmpty) {
      return null;
    } else {
      kind = _clause.hasMatch(title) ? TestCallKind.group : TestCallKind.label;
    }
    return TestCall(
      kind: kind,
      title: title,
      line: lines.line,
      titleEnd: lines.titleEnd,
      end: lines.end,
      expects: kind == TestCallKind.test ? expects : 0,
      setsUp: kind != TestCallKind.test && setsUp,
      calls: kind == TestCallKind.test ? const [] : held,
    );
  }
}

/// The titled calls of a unit, nested as they nest, with each test's
/// expects and whether each group sets anything up.
final class _Calls extends RecursiveAstVisitor<void> {
  _Calls(this.lines);

  final LineInfo lines;
  final top = <_Found>[];
  final _open = <_Found>[];

  int _lineOf(int offset) => lines.getLocation(offset).lineNumber;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    final within = _open.lastOrNull;
    if (node.target == null && within != null) {
      // An expect counts for the test it's in, through any call between.
      if (_expects.contains(name)) {
        _open
            .lastWhere(
              (call) => _tests.contains(call.name),
              orElse: () => within,
            )
            .expects++;
      }
      // A setUp in the group's own body, as a variable's value there: one
      // in a helper it may never call sets nothing up.
      if (_setUps.contains(name) &&
          node.parent is ExpressionStatement &&
          identical(node.parent!.parent, _callbackOf(within.node))) {
        within.setsUp = true;
      }
    }
    final found = _foundOf(node);
    if (found == null) return super.visitMethodInvocation(node);
    (within?.calls ?? top).add(found);
    _open.add(found);
    try {
      super.visitMethodInvocation(node);
    } finally {
      _open.removeLast();
    }
  }

  @override
  void visitVariableDeclarationStatement(VariableDeclarationStatement node) {
    // A variable with a value in a group's own body, which the calls under
    // it share: it sets their scenario up as a setUp would.
    final within = _open.lastOrNull;
    if (within != null &&
        identical(node.parent, _callbackOf(within.node)) &&
        node.variables.variables.any((v) => v.initializer != null)) {
      within.setsUp = true;
    }
    super.visitVariableDeclarationStatement(node);
  }

  /// A statement's call by name whose first argument is its title: a test
  /// or a group whatever that argument is, any other only for a string.
  _Found? _foundOf(MethodInvocation node) {
    if (node.target != null || node.parent is! ExpressionStatement) {
      return null;
    }
    final name = node.methodName.name;
    final arguments = node.argumentList.arguments;
    if (arguments.isEmpty || arguments.first is NamedArgument) return null;
    final first = arguments.first.argumentExpression;
    final named = _tests.contains(name) || name == _group;
    final title = first is StringLiteral ? _titleOf(first) : null;
    if (title == null && !named) return null;
    final statement = node.parent!;
    return _Found(node, name, title ?? first.toSource(), (
      line: _lineOf(statement.offset),
      titleEnd: _lineOf(first.end),
      end: _lineOf(statement.end),
    ));
  }

  /// The block of the function [node] passes, which its own lines are in.
  static Block? _callbackOf(MethodInvocation node) {
    for (final argument in node.argumentList.arguments) {
      if (argument.argumentExpression case FunctionExpression(
        body: BlockFunctionBody(:final block),
      )) {
        return block;
      }
    }
    return null;
  }

  /// A string's text as its title reads it: adjacent strings joined, with
  /// a space where they meet when neither has one, as a title split over
  /// lines so often forgets; an interpolation as written.
  static String _titleOf(StringLiteral literal) => switch (literal) {
    AdjacentStrings(:final strings) =>
      strings
          .map(_titleOf)
          .reduce(
            (joined, next) =>
                joined.isNotEmpty &&
                    next.isNotEmpty &&
                    joined.trimRight() == joined &&
                    next.trimLeft() == next
                ? '$joined $next'
                : '$joined$next',
          ),
    SimpleStringLiteral(:final value) => value,
    StringInterpolation(:final elements) => [
      for (final element in elements)
        switch (element) {
          InterpolationString(:final value) => value,
          InterpolationExpression() => element.toSource(),
        },
    ].join(),
  };
}
