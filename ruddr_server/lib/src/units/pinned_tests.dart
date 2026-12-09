import '../reviews/review_diff.dart' show DiffHunk, hunksIn, patchBlocksOf;
import '../generated/protocol.dart' show ReviewLineKind;

/// A test that a patch changes or drops, and the decisions it pins (S373;
/// checks.md, check 5): its file, as the patch names it before, its
/// description as it reads, with its groups' before it, whether the patch
/// drops it, and each decision its description or its groups' names, by
/// its id, as `state-r3/p1`.
typedef PinnedChange = ({
  String path,
  String test,
  bool dropped,
  List<String> decisions,
});

/// Why a patch's tests can't be read before it: the blob its `index` line
/// names for a test file isn't in the repository.
final class PinnedTestsException implements Exception {
  const PinnedTestsException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A decision's code as a test's description or a brief names it (S373):
/// `<topic>/p<n> <option>`, as `state-r3/p1 A`; its first group is the
/// decision's id, `state-r3/p1`.
final decisionCode = RegExp(
  r'(?<![\w-])([a-z0-9][a-z0-9-]*/p[1-9][0-9]*) [A-Za-z0-9]+',
);

/// A decision's id where it's named, as a `Changes:` line names it
/// (S373): `<topic>/p<n>`, its option after it or not.
final _decisionId = RegExp(r'(?<![\w-])([a-z0-9][a-z0-9-]*/p[1-9][0-9]*)\b');

/// The ids of the decisions [text] names by their codes ([decisionCode]),
/// each once, in order.
List<String> decisionsCoded(String text) => [
  ...{for (final match in decisionCode.allMatches(text)) match[1]!},
];

/// The ids of the decisions [description], a test's or a group's, pins
/// (S373; checks.md, check 5): those it names by their codes
/// ([decisionCode]) within its parentheses, as `(state-r3/p1 A)` or
/// `(S310; team/p15 A)`, each once, in order. A code in its words, as a
/// test of decisions names one it opens, pins nothing.
List<String> decisionsPinned(String description) => [
  ...{
    for (final group in _parenthesised.allMatches(description))
      ...decisionsCoded(group[1]!),
  },
];

final _parenthesised = RegExp(r'\(([^()]*)\)');

/// The ids of the decisions [text] names, by their ids alone or with an
/// option, each once, in order: what a `Changes:` line names (S373).
List<String> decisionsNamed(String text) => [
  ...{for (final match in _decisionId.allMatches(text)) match[1]!},
];

/// The tests pinned to a decision that [patch] changes or drops (S373;
/// checks.md, check 5), file by file in its order, each test in its
/// file's: in each Dart test file it changes, `*_test.dart`, read before
/// and after it, each `test` or `testWidgets` whose description, or a
/// description of a `group` it's in, pins a decision ([decisionsPinned]),
/// and that the patch drops, or whose text, or the code it runs in, it
/// changes beyond spaces and comments ([DartTests.ownOf],
/// [DartTests.outerOf]): each group's it's in, its fixtures, its `setUp`
/// family and its options as `skip:`, but its other tests and groups;
/// and the code its outermost group, or itself, is declared in, as
/// `main`'s, but the file's tests and groups. That's where a test keeps
/// its scenario, its Given's values in its groups and global setup in
/// `main` (the test skill); what's declared outside them, as a helper at
/// the file's top or in a support file, is mechanics, and isn't read. A
/// test the patch adds pins nothing yet; one whose description changes is
/// dropped, its new one added, and so is each test of a file renamed to a
/// name that's no test file's.
///
/// A file's before is the blob its `index` line names, read with
/// [blobOf]; for one with none, a rename alike to the byte or a mode's
/// change, the file at `<at>:<its path>`, [at] the commit or tree the
/// patch applies on, `HEAD` unless given. Its after is its before with
/// the patch's hunks applied. A file the patch adds has no before; one it
/// deletes, no after.
///
/// Throws [PinnedTestsException] when a test file's before can't be read.
Future<List<PinnedChange>> pinnedChangesOf(
  String patch,
  Future<String?> Function(String object) blobOf, {
  String at = 'HEAD',
}) async {
  final changes = <PinnedChange>[];
  for (final file in _patchedFiles(patch)) {
    final path = file.from;
    if (path == null || !_isTest(path)) continue;
    final object = file.oldBlob ?? '$at:$path';
    final before =
        await blobOf(object) ??
        (throw PinnedTestsException(
          '$path before the patch, blob $object, isn\'t in the repository',
        ));
    final after = switch (file.to) {
      final to? when _isTest(to) => _applied(before, file.hunks),
      _ => '',
    };
    changes.addAll(_changedIn(path, before, after));
  }
  return changes;
}

/// Whether [path] is a Dart test file's.
bool _isTest(String path) => path.endsWith('_test.dart');

/// A file of a patch: its path before and after, null where it has none,
/// the blob its `index` line names before, null for none or for a file
/// the patch adds, and its hunks.
typedef _PatchedFile = ({
  String? from,
  String? to,
  String? oldBlob,
  List<DiffHunk> hunks,
});

final _index = RegExp(r'^index ([0-9a-f]+)\.\.([0-9a-f]+)');
final _noBlob = RegExp(r'^0+$');

/// [patch]'s files, each from its `diff --git` line, as git writes them
/// ([patchBlocksOf]).
List<_PatchedFile> _patchedFiles(String patch) => [
  for (final block in patchBlocksOf(patch)) _fileOf(block),
];

_PatchedFile _fileOf(List<String> block) {
  String? from;
  String? to;
  String? renamedFrom;
  String? renamedTo;
  String? oldBlob;
  var added = false;
  var deleted = false;
  for (final line in block.skip(1)) {
    if (line.startsWith('@@ ')) break;
    if (line.startsWith('--- ')) {
      from = _pathOf(line.substring(4), 'a/');
    } else if (line.startsWith('+++ ')) {
      to = _pathOf(line.substring(4), 'b/');
    } else if (line.startsWith('rename from ')) {
      renamedFrom = line.substring('rename from '.length);
    } else if (line.startsWith('rename to ')) {
      renamedTo = line.substring('rename to '.length);
    } else if (line.startsWith('new file mode')) {
      added = true;
    } else if (line.startsWith('deleted file mode')) {
      deleted = true;
    } else if (_index.firstMatch(line) case final match?) {
      oldBlob = _noBlob.hasMatch(match[1]!) ? null : match[1];
    }
  }
  // A file whose patch has no lines, renamed or its mode changed, names
  // its paths on its `diff --git` line alone.
  final same = _samePath(block.first.substring('diff --git '.length));
  from ??= added ? null : renamedFrom ?? same;
  to ??= deleted ? null : renamedTo ?? same;
  return (
    from: from,
    to: to,
    oldBlob: added ? null : oldBlob,
    hunks: hunksIn(block.join('\n')),
  );
}

/// The path of a `---` or `+++` line's [text], its [prefix] taken off;
/// null for `/dev/null`.
String? _pathOf(String text, String prefix) {
  final path = text.split('\t').first;
  if (path == '/dev/null') return null;
  return path.startsWith(prefix) ? path.substring(prefix.length) : path;
}

/// The path a `diff --git a/<path> b/<path>` line's [rest] names twice;
/// null when its two paths differ.
String? _samePath(String rest) {
  if (!rest.startsWith('a/') || rest.length.isEven) return null;
  final half = (rest.length - 1) ~/ 2;
  final first = rest.substring(2, half);
  return rest.substring(half) == ' b/$first' ? first : null;
}

/// [before] with [hunks] applied, which were made on it.
String _applied(String before, List<DiffHunk> hunks) {
  final lines = before.split('\n');
  final after = <String>[];
  var next = 0;
  for (final hunk in hunks) {
    final upTo = hunk.oldCount == 0 ? hunk.oldStart : hunk.oldStart - 1;
    while (next < upTo && next < lines.length) {
      after.add(lines[next++]);
    }
    for (final line in hunk.lines) {
      switch (line.kind) {
        case ReviewLineKind.context:
          after.add(line.text);
          next++;
        case ReviewLineKind.removed:
          next++;
        default:
          after.add(line.text);
      }
    }
  }
  while (next < lines.length) {
    after.add(lines[next++]);
  }
  return after.join('\n');
}

/// The tests pinned to a decision in [before], file [path]'s text before
/// a patch, that [after], its text after, drops or changes.
List<PinnedChange> _changedIn(String path, String before, String after) {
  final was = DartTests(before);
  final now = DartTests(after);
  final byChain = <String, List<TestCall>>{};
  for (final test in now.tests) {
    byChain.putIfAbsent(test.chain, () => []).add(test);
  }
  final changes = <PinnedChange>[];
  for (final test in was.tests) {
    final decisions = [
      ...{for (final call in test.lineage) ...decisionsPinned(call.said)},
    ];
    if (decisions.isEmpty) continue;
    final same = byChain[test.chain];
    final kept = same == null || same.isEmpty ? null : same.removeAt(0);
    final changed =
        kept == null ||
        was.ownOf(test) != now.ownOf(kept) ||
        was.outerOf(test) != now.outerOf(kept) ||
        [
          for (final (at, group) in test.groups.indexed)
            was.ownOf(group) != now.ownOf(kept.groups[at]),
        ].any((differs) => differs);
    if (!changed) continue;
    changes.add((
      path: path,
      test: [for (final call in test.lineage) call.said].join(''),
      dropped: kept == null,
      decisions: decisions,
    ));
  }
  return changes;
}

/// A `group`, `test` or `testWidgets` call of a Dart test file, or a
/// `setUp`, `setUpAll`, `tearDown` or `tearDownAll` one: what it is, where
/// it is, from its name to its `)`, its description and the call it's in.
final class TestCall {
  TestCall._(this.kind, this.start, this.end, this.identity, this.said);

  /// Its function's name, as `testWidgets`.
  final String kind;

  /// Where its name starts in its file's text, and where its call ends,
  /// past its `)`.
  final int start;
  final int end;

  /// Its first argument as its source writes it, its spaces and comments
  /// left out: what it's known by.
  final String identity;

  /// Its first argument's string literals as they read, together.
  final String said;

  /// The call it's in; null for one of its file's own.
  TestCall? parent;

  /// The calls directly in it.
  final children = <TestCall>[];

  bool get isTest => kind == 'test' || kind == 'testWidgets';
  bool get isGroup => kind == 'group';
  bool get isSetup => !isTest && !isGroup;

  /// The groups it's in, the outermost first.
  List<TestCall> get groups => [
    for (var call = parent; call != null; call = call.parent)
      if (call.isGroup) call,
  ].reversed.toList();

  /// Its groups, then itself.
  List<TestCall> get lineage => [...groups, this];

  /// Its groups' identities, then its own: what it's matched by in the
  /// file after a patch.
  String get chain =>
      [for (final call in lineage) call.identity].join('\u0000');
}

/// A Dart test file's `group`, `test` and `testWidgets` calls, and the
/// `setUp` family's, read from its [text] with no analyzer: its strings,
/// their interpolations, its comments and its brackets, so a name inside
/// a string or a comment is no call.
final class DartTests {
  DartTests(this.text) {
    _kinds = List.filled(text.length, _code);
    _scan(0, top: true);
    _closing = _closes();
    _recordCommas = _oneFieldRecords();
    _calls();
  }

  final String text;

  /// Each character's kind: code, a string's or a comment's.
  late final List<int> _kinds;

  /// Each bracket's of the code by where it opens, where it closes.
  late final Map<int, int> _closing;

  /// Where each comma that makes a one-field record is, as `('A',)`: the
  /// one comma of a bracket that's no call's, last before its `)`, which
  /// tells it from `('A')`.
  late final Set<int> _recordCommas;

  /// Each top-level string literal's body, from after its quotes to its
  /// closing ones.
  final _literals = <(int, int)>[];

  /// The calls, in the order they start.
  final calls = <TestCall>[];

  /// Its tests, in the order they start.
  Iterable<TestCall> get tests => calls.where((call) => call.isTest);

  static const _code = 0;
  static const _string = 1;
  static const _comment = 2;

  /// [call]'s own code, a test's or a group's, from its name to its `)`,
  /// but the tests and groups in it, its spaces and comments left out: a
  /// group's description, the fixtures and helpers it declares, its
  /// `setUp`, `setUpAll`, `tearDown` and `tearDownAll`, and its arguments
  /// after its body, as `skip: true`.
  String ownOf(TestCall call) => _bare(call.start, call.end, [
    for (final child in call.children)
      if (!child.isSetup) child,
  ]);

  /// The code [call]'s outermost group, or [call] itself, is declared in,
  /// as `main`'s: the outermost block around it, from its `{` to its `}`,
  /// but the tests and groups in it outside any group, its spaces and
  /// comments left out. Its fixtures, its `setUp` family, and a wrapper's
  /// arguments, as `withServerpod`'s, are in it.
  String outerOf(TestCall call) {
    final root = call.lineage.first;
    int? open;
    for (final MapEntry(key: at, value: close) in _closing.entries) {
      if (text[at] == '{' &&
          at < root.start &&
          close >= root.end &&
          (open == null || at < open)) {
        open = at;
      }
    }
    if (open == null) return '';
    final close = _closing[open]!;
    return _bare(open, close + 1, [
      for (final each in calls)
        if (each.parent == null &&
            !each.isSetup &&
            each.start > open &&
            each.end <= close)
          each,
    ]);
  }

  /// The text from [start] to [end] but [skipped]'s, each with the `;`
  /// that ends its statement, so one added beside them leaves none, its
  /// spaces and comments left out.
  String _bare(int start, int end, List<TestCall> skipped) {
    final out = StringBuffer();
    var at = start;
    for (final call in skipped) {
      out.write(_kept(at, call.start));
      at = _statementEnd(call.end, end);
    }
    out.write(_kept(at, end));
    return '$out';
  }

  /// Past the `;` that ends the statement of a call ending at [at], when
  /// one follows it before [end] past spaces and comments; else [at].
  int _statementEnd(int at, int end) {
    for (var next = at; next < end; next++) {
      if (_kinds[next] == _comment || text[next].trim().isEmpty) continue;
      return _kinds[next] == _code && text[next] == ';' ? next + 1 : at;
    }
    return at;
  }

  /// The text from [start] to [end] as it reads whatever its format: its
  /// comments, the spaces of its code and the commas that close a list
  /// left out, as `dart format` adds and takes them, but a one-field
  /// record's ([_recordCommas]); a string's words as they are.
  String _kept(int start, int end) {
    final out = StringBuffer();
    for (var at = start; at < end; at++) {
      final kind = _kinds[at];
      if (kind == _comment) continue;
      final unit = text.codeUnitAt(at);
      if (kind == _code &&
          (unit == 0x20 || unit == 0x09 || unit == 0x0A || unit == 0x0D)) {
        continue;
      }
      if (kind == _code &&
          unit == 0x2C &&
          !_recordCommas.contains(at) &&
          _closesAfter(at + 1, end)) {
        continue;
      }
      out.writeCharCode(unit);
    }
    return '$out';
  }

  /// Whether the code from [at] to [end] goes on with a closing bracket,
  /// past spaces and comments.
  bool _closesAfter(int at, int end) {
    for (; at < end; at++) {
      if (_kinds[at] == _comment) continue;
      final char = text[at];
      if (char.trim().isEmpty) continue;
      return _kinds[at] == _code && (char == ')' || char == ']' || char == '}');
    }
    return false;
  }

  /// A quote, a dollar or a backslash escaped in a string literal.
  static final _escaped = RegExp(r'''\\(['"$\\])''');

  static final _nameChar = RegExp(r'[\w$]');

  static final _head = RegExp(
    r'(?<![\w$.])(group|testWidgets|test|setUpAll|setUp|tearDownAll|tearDown)\s*\(',
  );

  void _calls() {
    for (final match in _head.allMatches(text)) {
      final open = match.end - 1;
      if (_kinds[match.start] != _code || _kinds[open] != _code) continue;
      final close = _closing[open];
      if (close == null) continue;
      final argEnd = _firstArgumentEnd(open, close);
      calls.add(
        TestCall._(
          match[1]!,
          match.start,
          close + 1,
          _kept(open + 1, argEnd),
          [
            for (final (start, end) in _literals)
              if (start > open && end <= argEnd)
                text
                    .substring(start, end)
                    .replaceAllMapped(_escaped, (match) => match[1]!),
          ].join(),
        ),
      );
    }
    final open = <TestCall>[];
    for (final call in calls) {
      while (open.isNotEmpty && open.last.end <= call.start) {
        open.removeLast();
      }
      if (open.isNotEmpty) {
        call.parent = open.last;
        open.last.children.add(call);
      }
      open.add(call);
    }
  }

  /// The commas of the code's one-field records ([_recordCommas]): of
  /// each `(` that opens no call's arguments, its parameters' or a
  /// condition's, its one comma of its own when only spaces or comments
  /// follow it to its `)`.
  Set<int> _oneFieldRecords() => {
    for (final MapEntry(key: open, value: close) in _closing.entries)
      if (text[open] == '(' && !_opensCall(open))
        if (_argumentEnd(open, close) case final comma
            when comma < close &&
                _argumentEnd(comma, close) == close &&
                _closesAfter(comma + 1, close + 1))
          comma,
  };

  /// Words before a `(` that opens an expression's bracket, not a call's.
  static const _beforeExpression = {
    'return', 'await', 'yield', 'throw', 'case', 'when', 'in', 'else', //
    'is', 'as', 'async', 'sync',
  };

  /// Whether the `(` at [open] opens a call's arguments, its parameters'
  /// or a condition's: after a name, but a word an expression follows, or
  /// after `)`, `]`, `!` or a type's `>`.
  bool _opensCall(int open) {
    var at = open - 1;
    while (at >= 0 && (_kinds[at] == _comment || text[at].trim().isEmpty)) {
      at--;
    }
    if (at < 0 || _kinds[at] != _code) return false;
    final char = text[at];
    if (_nameChar.hasMatch(char)) {
      var from = at;
      while (from > 0 && _nameChar.hasMatch(text[from - 1])) {
        from--;
      }
      return !_beforeExpression.contains(text.substring(from, at + 1));
    }
    if (char == '>') return at == 0 || text[at - 1] != '=';
    return char == ')' || char == ']' || char == '!';
  }

  /// Each bracket's of the code by where it opens, where it closes.
  Map<int, int> _closes() {
    final closes = <int, int>{};
    final opened = <int>[];
    for (var at = 0; at < text.length; at++) {
      if (_kinds[at] != _code) continue;
      switch (text[at]) {
        case '(' || '[' || '{':
          opened.add(at);
        case ')' || ']' || '}':
          if (opened.isNotEmpty) closes[opened.removeLast()] = at;
      }
    }
    return closes;
  }

  /// Where the first argument of the call whose `(` is at [open] and
  /// whose `)` is at [close] ends: its first comma of its own, else its
  /// `)`.
  int _firstArgumentEnd(int open, int close) => _argumentEnd(open, close);

  /// Where the argument after [at], the call's `(` or a comma of its own,
  /// ends in the call whose `)` is at [close]: its next comma of its own,
  /// else its `)`.
  int _argumentEnd(int at, int close) {
    if (at >= close) return close;
    var depth = 0;
    for (at = at + 1; at < close; at++) {
      if (_kinds[at] != _code) continue;
      switch (text[at]) {
        case '(' || '[' || '{':
          depth++;
        case ')' || ']' || '}':
          depth--;
        case ',' when depth == 0:
          return at;
      }
    }
    return close;
  }

  /// Reads code from [at] to the text's end, or, within an interpolation,
  /// to the `}` that closes it, whose place it returns; at [top], marks
  /// its strings' and comments' characters.
  int _scan(int at, {required bool top, bool interpolated = false}) {
    var depth = 0;
    while (at < text.length) {
      final char = text[at];
      if (text.startsWith('//', at)) {
        final end = text.indexOf('\n', at);
        final stop = end < 0 ? text.length : end;
        if (top) _mark(at, stop, _comment);
        at = stop;
      } else if (text.startsWith('/*', at)) {
        final stop = _blockCommentEnd(at);
        if (top) _mark(at, stop, _comment);
        at = stop;
      } else if (_startsString(at)) {
        final (stop, body, bodyEnd) = _stringAt(at);
        if (top) {
          _mark(at, stop, _string);
          _literals.add((body, bodyEnd));
        }
        at = stop;
      } else if (interpolated && char == '{') {
        depth++;
        at++;
      } else if (interpolated && char == '}') {
        if (depth == 0) return at;
        depth--;
        at++;
      } else {
        at++;
      }
    }
    return at;
  }

  void _mark(int start, int end, int kind) {
    for (var at = start; at < end; at++) {
      _kinds[at] = kind;
    }
  }

  /// Where a `/* */` comment starting at [at] ends, past its `*/`, nested
  /// ones within it.
  int _blockCommentEnd(int at) {
    var depth = 0;
    while (at < text.length) {
      if (text.startsWith('/*', at)) {
        depth++;
        at += 2;
      } else if (text.startsWith('*/', at)) {
        depth--;
        at += 2;
        if (depth == 0) return at;
      } else {
        at++;
      }
    }
    return at;
  }

  /// Whether a string literal starts at [at]: a quote, or a raw one's `r`
  /// before it, not a name's last letter.
  bool _startsString(int at) {
    final char = text[at];
    if (char == "'" || char == '"') return true;
    if ((char == 'r' || char == 'R') && at + 1 < text.length) {
      final next = text[at + 1];
      if (next != "'" && next != '"') return false;
      return at == 0 || !_nameChar.hasMatch(text[at - 1]);
    }
    return false;
  }

  /// The string literal starting at [at]: where it ends, past its closing
  /// quotes, and where its body starts and ends.
  (int, int, int) _stringAt(int at) {
    final raw = text[at] == 'r' || text[at] == 'R';
    if (raw) at++;
    final quote = text[at];
    final triple = text.startsWith(quote * 3, at);
    final closing = triple ? quote * 3 : quote;
    at += closing.length;
    final body = at;
    while (at < text.length) {
      if (text.startsWith(closing, at)) {
        return (at + closing.length, body, at);
      }
      final char = text[at];
      if (!raw && char == r'\') {
        at += 2;
      } else if (!raw && text.startsWith(r'${', at)) {
        at = _scan(at + 2, top: false, interpolated: true) + 1;
      } else if (!triple && char == '\n') {
        // An unclosed string ends at its line.
        return (at, body, at);
      } else {
        at++;
      }
    }
    return (text.length, body, text.length);
  }
}
