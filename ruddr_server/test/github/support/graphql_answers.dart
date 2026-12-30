/// GitHub's GraphQL on the fake (S720): a question answered as GitHub
/// answers one, with what it asked for alone, from what each object holds.
/// It reads the part of the language the server writes, fields with their
/// aliases and arguments, inline fragments and named ones; a field no object
/// here holds fails the test, as GitHub refuses one its schema lacks.
library;

import 'dart:math' as math;

/// What a question asks of an object: a field, under [alias] when it names
/// one, with its [args] and the [of] it asks of what it gives; or, with no
/// [name], a fragment, for an object of type [on] alone.
final class _Asked {
  _Asked({this.name, this.alias, this.args = const {}, this.on, this.of});

  final String? name;
  final String? alias;
  final Map<String, Object?> args;
  final String? on;
  final List<_Asked>? of;
}

/// An answer: its `data`, the `errors` of what it couldn't find, and the
/// points GitHub counts for the question.
typedef GraphqlAnswer = ({
  Map<String, Object?> data,
  List<Map<String, Object?>> errors,
  int points,
});

/// The name of [question]'s operation, a question's as `PullParts`, or a
/// change's as `PullAct`; null for one with none.
String? operationOf(String question) =>
    RegExp(r'^\s*(?:query|mutation)\s+(\w+)').firstMatch(question)?[1];

/// The PRs that [question] asks by their numbers, in its order.
List<int> pullsAskedBy(String question) => [
  for (final match in RegExp(
    r'pullRequest\(number: (\d+)\)',
  ).allMatches(question))
    int.parse(match[1]!),
];

/// GitHub's answer to [question] with its [variables], over [root], the
/// query's own fields: each an object's map, a list, a scalar, or a function
/// of the field's arguments that gives one. An object names its type under
/// `__typename`. A null under a function of the root's or the repository's
/// is one GitHub couldn't find: null in `data`, with its error.
GraphqlAnswer answerTo(
  String question, {
  required Map<String, Object?> variables,
  required Map<String, Object?> root,
}) {
  final asked = _Question(question, variables).read();
  final errors = <Map<String, Object?>>[];

  Object? given(_Asked field, Object? held, List<Object> path) {
    final value = held is Function
        ? (held as Object? Function(Map<String, Object?>))(field.args)
        : held;
    if (value == null && held is Function && path.length <= 2) {
      errors.add({
        'type': 'NOT_FOUND',
        'path': path,
        'message': 'Could not resolve to a ${field.name} of ${field.args}.',
      });
    }
    return value;
  }

  late final Object? Function(Object?, List<_Asked>?, List<Object>) shown;

  Map<String, Object?> objectOf(
    Map<String, Object?> object,
    List<_Asked> of,
    List<Object> path,
  ) {
    final answer = <String, Object?>{};
    for (final each in of) {
      final name = each.name;
      if (name == null) {
        if (each.on == null || each.on == object['__typename']) {
          answer.addAll(objectOf(object, each.of!, path));
        }
        continue;
      }
      if (!object.containsKey(name)) {
        throw StateError(
          'the fake GraphQL holds no $name of a ${object['__typename']}',
        );
      }
      final under = each.alias ?? name;
      final at = [...path, under];
      answer[under] = shown(given(each, object[name], at), each.of, at);
    }
    return answer;
  }

  shown = (value, of, path) => switch (value) {
    final Map<String, Object?> object => objectOf(object, of!, path),
    final List<Object?> list => [
      for (final (at, each) in list.indexed) shown(each, of, [...path, at]),
    ],
    _ => value,
  };
  final data = objectOf({'__typename': 'Query', ...root}, asked, const []);
  return (data: data, errors: errors, points: _pointsOf(asked));
}

/// The points GitHub counts for a question: the lists it asks, each by how
/// many objects it's asked of, a hundred a point, one at least.
int _pointsOf(List<_Asked> asked) {
  int listsOf(List<_Asked> asked, int times) => [
    for (final each in asked)
      switch (each.args['first'] ?? each.args['last']) {
        final int most => times + listsOf(each.of ?? const [], times * most),
        _ => listsOf(each.of ?? const [], times),
      },
  ].fold(0, (sum, lists) => sum + lists);
  return math.max(1, (listsOf(asked, 1) / 100).round());
}

/// A list of GitHub's, [items], as a question's [args] ask for it: its
/// `totalCount`, and its `nodes` `first` or `last`, from `after`.
Map<String, Object?> connectionOf(
  List<Object?> items,
  Map<String, Object?> args,
) {
  final from = int.tryParse('${args['after'] ?? 0}') ?? 0;
  final first = args['first'] as int?;
  final last = args['last'] as int?;
  final start = last == null ? from : math.max(0, items.length - last);
  final end = first == null
      ? items.length
      : math.min(items.length, start + first);
  return {
    '__typename': 'Connection',
    'totalCount': items.length,
    'nodes': items.sublist(math.min(start, items.length), end),
    'pageInfo': {
      '__typename': 'PageInfo',
      'hasNextPage': end < items.length,
      'endCursor': '$end',
      'hasPreviousPage': start > 0,
    },
  };
}

/// Reads a question's text.
final class _Question {
  _Question(String text, this._variables)
    : _tokens = [
        for (final match in RegExp(
          r'"[^"]*"|\.\.\.|[A-Za-z_]\w*|-?\d+|[{}()\[\]:$!=]',
        ).allMatches(text))
          match[0]!,
      ];

  final Map<String, Object?> _variables;
  final List<String> _tokens;
  var _at = 0;

  /// The fragments it names, by their names, once read.
  final _fragments = <String, _Asked>{};

  String get _next => _at < _tokens.length ? _tokens[_at] : '';
  String _take() => _tokens[_at++];

  void _expect(String token) {
    final found = _take();
    if (found != token) throw StateError('GraphQL: $found, not $token');
  }

  /// What its operation asks, each fragment in its place.
  List<_Asked> read() {
    late List<_Asked> asked;
    while (_at < _tokens.length) {
      final kind = _take();
      if (kind == 'fragment') {
        final name = _take();
        _expect('on');
        _fragments[name] = _Asked(on: _take(), of: _selection());
      } else {
        while (_next != '{') {
          _take();
        }
        asked = _selection();
      }
    }
    return _placed(asked);
  }

  List<_Asked> _placed(List<_Asked> asked) => [
    for (final each in asked)
      if (each.name?.startsWith('...') ?? false)
        _Asked(
          on: _fragments[each.name!.substring(3)]!.on,
          of: _placed(_fragments[each.name!.substring(3)]!.of!),
        )
      else
        _Asked(
          name: each.name,
          alias: each.alias,
          args: each.args,
          on: each.on,
          of: each.of == null ? null : _placed(each.of!),
        ),
  ];

  List<_Asked> _selection() {
    _expect('{');
    final asked = <_Asked>[];
    while (_next != '}') {
      if (_next == '...') {
        _take();
        if (_next == 'on') {
          _take();
          asked.add(_Asked(on: _take(), of: _selection()));
        } else {
          asked.add(_Asked(name: '...${_take()}'));
        }
        continue;
      }
      var name = _take();
      String? alias;
      if (_next == ':') {
        _take();
        alias = name;
        name = _take();
      }
      final args = <String, Object?>{};
      if (_next == '(') {
        _take();
        while (_next != ')') {
          final arg = _take();
          _expect(':');
          args[arg] = _value();
        }
        _take();
      }
      asked.add(
        _Asked(
          name: name,
          alias: alias,
          args: args,
          of: _next == '{' ? _selection() : null,
        ),
      );
    }
    _take();
    return asked;
  }

  Object? _value() {
    final token = _take();
    switch (token) {
      case r'$':
        return _variables[_take()];
      case '[':
        final list = <Object?>[];
        while (_next != ']') {
          list.add(_value());
        }
        _take();
        return list;
      case '{':
        final object = <String, Object?>{};
        while (_next != '}') {
          final name = _take();
          _expect(':');
          object[name] = _value();
        }
        _take();
        return object;
      default:
        if (token.startsWith('"')) return token.substring(1, token.length - 1);
        return int.tryParse(token) ?? token;
    }
  }
}
