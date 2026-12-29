import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

/// A refusal in the server's code whose message isn't fit for a person, and
/// which has no words for one (S839; `lib/src/refusals.dart`).
final class UnfitRefusal {
  const UnfitRefusal(this.file, this.line, this.holds, this.message);

  final String file;
  final int line;

  /// What its message names that no person knows, as its code writes it.
  final List<String> holds;

  /// The message, as its code writes it.
  final String message;

  /// Whether its message begins with [words], as its code writes it.
  bool says(String words) => message.replaceFirst(_quote, '').startsWith(words);

  static final _quote = RegExp('^[\'"]');

  @override
  String toString() =>
      '$file:$line names ${[for (final each in holds) '\$$each'].join(', ')} '
      'to a person: $message\n'
      '    Throw it as `refusal(kind, message, says: …)`, `says` being what '
      'happened, then what to do, in a sentence or two. Where a person reads '
      'the message well as it is, or only an agent does, name it in '
      'test/refusals/refusals_fit_you_test.dart.';
}

/// The refusals of [sources], each file's code by its path, that name to a
/// person, with no words for one:
/// - an id, as a chat's, a project's or a session's number;
/// - another program's or an exception's text;
/// - a path;
/// - a state's inner name.
///
/// A message of what isn't there, `no chat 8`, passes where its kind says so:
/// the server answers a person "It's no longer there." for it (sayRefusals).
List<UnfitRefusal> unfitRefusals(Map<String, String> sources) {
  final parsed = {
    for (final MapEntry(key: file, value: source) in sources.entries)
      file: parseString(content: source, throwIfDiagnostics: false),
  };
  final makers = _Makers();
  for (final each in parsed.values) {
    each.unit.accept(makers);
  }
  return [
    for (final MapEntry(key: file, value: each) in parsed.entries)
      ...(_Refusals(file, each.lineInfo, makers.found)..read(each.unit)).unfit,
  ];
}

/// The functions that make a refusal of the message they take, each with where
/// it takes it, and the kind it gives.
final class _Makers extends RecursiveAstVisitor<void> {
  final found = <String, ({int at, String body})>{};

  void _look(
    String name,
    TypeAnnotation? type,
    FunctionBody body,
    FormalParameterList? takes,
  ) {
    if (type?.toSource() != 'AgentException' || takes == null) return;
    final source = body.toSource();
    final message = _message.firstMatch(source)?.group(1) ?? 'message';
    final at = takes.parameters.indexWhere(
      (each) => each.isPositional && each.name?.lexeme == message,
    );
    if (at >= 0) found[name] = (at: at, body: source);
  }

  static final _message = RegExp(r'message: (\w+)[,)]');

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    _look(node.name.lexeme, node.returnType, node.body, node.parameters);
    super.visitMethodDeclaration(node);
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    final function = node.functionExpression;
    _look(
      node.name.lexeme,
      node.returnType,
      function.body,
      function.parameters,
    );
    super.visitFunctionDeclaration(node);
  }
}

final class _Refusals extends RecursiveAstVisitor<void> {
  _Refusals(this.file, this.lines, this.makers);

  final String file;
  final LineInfo lines;
  final Map<String, ({int at, String body})> makers;
  final unfit = <UnfitRefusal>[];

  void read(CompilationUnit unit) => unit.accept(this);

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _call(node, node.methodName.name, node.argumentList);
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _call(node, node.constructorName.type.name.lexeme, node.argumentList);
    super.visitInstanceCreationExpression(node);
  }

  void _call(AstNode node, String name, ArgumentList arguments) {
    final named = {
      for (final each in arguments.arguments.whereType<NamedArgument>())
        each.name.lexeme: each.argumentExpression,
    };
    final placed = [
      for (final each in arguments.arguments)
        if (each is Expression) each,
    ];
    final maker = makers[name];
    final (message, kind) = switch (name) {
      'AgentException' => (named['message'], '${named['kind']}'),
      _ when maker != null && placed.length > maker.at => (
        placed[maker.at],
        '${maker.body} ${placed.take(maker.at).join(' ')}',
      ),
      _ => (null, ''),
    };
    if (message == null || named.containsKey('says')) return;
    if (_gone.hasMatch(kind) && _notThere.hasMatch(_textOf(message))) return;
    final holds = _holes(message);
    if (holds.isEmpty) return;
    unfit.add(
      UnfitRefusal(
        file,
        lines.getLocation(node.offset).lineNumber,
        holds,
        _textOf(message),
      ),
    );
  }

  /// What [message] writes in that no person knows: of each expression
  /// between its words, or of itself, where it's no text but another's, as
  /// `error.message`.
  static List<String> _holes(Expression message) {
    if (message is PrefixedIdentifier || message is PropertyAccess) {
      return [if (_unfit.hasMatch('$message')) '$message'];
    }
    final holes = _Holes();
    message.accept(holes);
    return {
      for (final each in holes.found)
        if (_unfit.hasMatch(each) || holes.numbers.contains(each)) each,
    }.toList();
  }

  static String _textOf(Expression message) => '$message'.replaceAll("' '", '');

  /// The kinds a person is answered "It's no longer there." for.
  static final _gone = RegExp(r'AgentErrorKind\.(notFound|gone)\b');

  /// `no chat $chatId`: a thing, by its number, that isn't there, and no more.
  static final _notThere = RegExp(r'''^['"]no [^:]*['"]$''');

  /// What of a message a person doesn't know: an id, an error's text, a path
  /// or a state's inner name.
  static final _unfit = RegExp(
    r'(^|\.)(id|uuid|pid|session|key|doc)$|Id$|Ids$|Id\)|Uuid$|'
    r'^error|\berror\b|stderr|unknownBecause|_reason\(|invalidValue|'
    r'(^|\.)(path|folder|cwd|worktree|config|top|target|from|to)$|'
    r'\bstand\b|runtimeType|\.phase\b',
  );
}

final class _Holes extends RecursiveAstVisitor<void> {
  final found = <String>[];

  /// Those that number a chat, a project, a review or a session, whatever
  /// their code calls them: `chat $team`.
  final numbers = <String>{};

  @override
  void visitStringInterpolation(StringInterpolation node) {
    var before = '';
    for (final part in node.elements) {
      switch (part) {
        case InterpolationString(:final value):
          before = value;
        case InterpolationExpression(:final expression):
          if (_numbered.hasMatch(before) && !_name.hasMatch('$expression')) {
            numbers.add('$expression');
          }
      }
    }
    super.visitStringInterpolation(node);
  }

  static final _numbered = RegExp(r'\b(chat|project|review|session) $');
  static final _name = RegExp(r'(^project|[nN]ame|[tT]itle|topic)$');

  @override
  void visitInterpolationExpression(InterpolationExpression node) {
    final expression = node.expression;
    // A choice's own words are read inside it.
    if (expression is ConditionalExpression ||
        expression is SwitchExpression ||
        expression is StringInterpolation) {
      super.visitInterpolationExpression(node);
    } else {
      found.add('$expression');
    }
  }
}
