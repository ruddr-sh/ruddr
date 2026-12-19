import 'dart:isolate';

import 'package:ruddr_client/word_edits.dart' show diffOf;

import '../generated/protocol.dart';
import 'test_outline.dart';

/// [reviewTestFileOf] for the test file at [path], its ends' texts [was]
/// and [now], each empty at an end it isn't at, outlined by [reader]: read
/// and compared off the calling isolate, so a long file holds none of the
/// server's other work back.
Future<ReviewTestFile?> reviewTestFileRead({
  required TestReader reader,
  required String path,
  required String was,
  required String now,
  required List<ReviewChange> changes,
}) => Isolate.run(
  () => reviewTestFileOf(
    path: path,
    was: reader.outlineOf(was),
    now: reader.outlineOf(now),
    changes: changes,
  ),
);

/// A test file of a review compared as sentences (S518; review.md, *Tests
/// as sentences*; review-tests/p1 A): its calls at the base, [was], and at
/// the head, [now], as its language's reader gives them, and its
/// [changes], with their lines, as the review's diff has them. Nothing here
/// knows a language or a framework.
///
/// The calls are matched in four steps: a call whose line stayed is the
/// same call; then one with the same title that moved, under the same
/// group when it can be; then a call line rewritten, among its siblings in
/// order, a new title on the same call; then a test that reads the same
/// sentence in new groups. A test is then new, reworded (a title on its
/// path changed: a renamed Given rewords every test under it), regrouped
/// (the same words in new groups, commas and spaces aside), unchanged or
/// removed; a group new, renamed, unchanged or removed.
///
/// Each call counts the lines its range, its own lines and its title add
/// and remove, those that only close brackets, and blank ones, aside: the
/// diff pairs closing brackets as it likes, so an unchanged group would
/// own a stray `});`. Each owns the changed rows its range holds that no
/// call it holds does: its parts of the changes, which its mark reviews.
///
/// Null when neither end holds a call: a file with no tests to read.
ReviewTestFile? reviewTestFileOf({
  required String path,
  required List<TestCall> was,
  required List<TestCall> now,
  required List<ReviewChange> changes,
}) {
  if (was.isEmpty && now.isEmpty) return null;
  final diff = _Diff(changes);
  final before = _flat(was);
  final after = _flat(now);
  final match = <_Node, _Node>{};
  final back = <_Node, _Node>{};
  void pair(_Node now, _Node was) {
    match[now] = was;
    back[was] = now;
  }

  bool alike(_Node a, _Node b) =>
      (a.call.kind == TestCallKind.test) == (b.call.kind == TestCallKind.test);
  _Node? first(Iterable<_Node> nodes, bool Function(_Node node) test) {
    for (final node in nodes) {
      if (!back.containsKey(node) && test(node)) return node;
    }
    return null;
  }

  // 1. The same call: its line stayed.
  for (final node in after) {
    final line = diff.oldOf(node.call.line);
    if (line == null) continue;
    final found = first(
      before,
      (was) => was.call.line == line && alike(was, node),
    );
    if (found != null) pair(node, found);
  }
  // 2. The same title, moved: under the same group when it can be.
  for (final node in after) {
    if (match.containsKey(node)) continue;
    final same = [
      for (final was in before)
        if (!back.containsKey(was) &&
            alike(was, node) &&
            was.call.title == node.call.title)
          was,
    ];
    if (same.isEmpty) continue;
    final under = node.parent == null ? null : match[node.parent!];
    pair(
      node,
      same.where((was) => was.parent == under).firstOrNull ?? same.first,
    );
  }
  // 3. A new title on a rewritten call line, in order among its siblings.
  for (final node in after) {
    if (match.containsKey(node) || !diff.added.containsKey(node.call.line)) {
      continue;
    }
    final under = node.parent == null ? null : match[node.parent!];
    if (node.parent != null && under == null) continue;
    final siblings = under?.kids ?? before.where((was) => was.parent == null);
    final found = first(
      siblings,
      (was) => alike(was, node) && diff.removed.containsKey(was.call.line),
    );
    if (found != null) pair(node, found);
  }
  // 4. A test that reads as it did, in new groups.
  for (final node in after) {
    if (match.containsKey(node) || node.call.kind != TestCallKind.test) {
      continue;
    }
    final found = first(
      before,
      (was) =>
          was.call.kind == TestCallKind.test &&
          _loose(was.sentence) == _loose(node.sentence),
    );
    if (found != null) pair(node, found);
  }

  // Every call of the base none of the head's matched, each a removed
  // call of its own, before those it held (A364): a removed group's or
  // label's tests and groups under it, as the head's are under theirs.
  final gone = [
    for (final was in before)
      if (!back.containsKey(was)) was,
  ];
  final index = <_Node, int>{
    for (final (at, node) in after.indexed) node: at,
    for (final (at, was) in gone.indexed) was: after.length + at,
  };

  // Whose each changed row is: the innermost call that holds it, at the
  // head for an added row, at the base for a removed one, there as the
  // call it matched, or as the removed call it is; none outside them.
  _Node? ownerAt(List<_Node> nodes, int line) {
    _Node? owner;
    for (final node in nodes) {
      if (node.call.holds(line)) owner = node;
    }
    return owner;
  }

  _Node? removedOwner(int line) {
    final owner = ownerAt(before, line);
    if (owner == null) return null;
    return back[owner] ?? owner;
  }

  final parts = <_Node, List<String>>{};
  final outside = <String>[];
  for (final change in changes) {
    final rows = <_Node?, List<int>>{};
    void own(bool Function(String text) counts) {
      for (final (row, line) in change.lines.indexed) {
        if (!counts(line.text)) continue;
        final _Node? owner;
        if (line.kind == ReviewLineKind.added && line.newLine != null) {
          owner = ownerAt(after, line.newLine!);
        } else if (line.kind == ReviewLineKind.removed &&
            line.oldLine != null) {
          owner = removedOwner(line.oldLine!);
        } else {
          continue;
        }
        (rows[owner] ??= []).add(row);
      }
    }

    own(_counts);
    // A change of closing brackets alone is its call's all the same.
    if (rows.isEmpty) own((_) => true);
    if (rows.isEmpty) continue;
    // Its rows outside every call, as a call's part is: the change itself
    // when they're all it has.
    if (rows[null] case final its?) {
      outside.add(
        rows.length == 1 ? change.id : '${change.id}@${_rowsOf(its)}',
      );
    }
    final whole = rows.length == 1 && !rows.containsKey(null);
    for (final MapEntry(key: owner, value: its) in rows.entries) {
      if (owner == null) continue;
      (parts[owner] ??= []).add(
        whole ? change.id : '${change.id}@${_rowsOf(its)}',
      );
    }
  }

  // Each call's lines, at the head and at the base.
  ({int added, int removed}) count(
    _Node? now,
    _Node? was,
    bool Function(TestCall call, int line) takes,
  ) => (
    added: now == null
        ? 0
        : diff.added.entries
              .where((e) => _counts(e.value) && takes(now.call, e.key))
              .length,
    removed: was == null
        ? 0
        : diff.removed.entries
              .where((e) => _counts(e.value) && takes(was.call, e.key))
              .length,
  );
  bool inRange(TestCall call, int line) => call.holds(line);
  bool own(TestCall call, int line) => call.owns(line);
  bool inTitle(TestCall call, int line) =>
      line >= call.line && line <= call.titleEnd;

  final keys = <String, int>{};
  String keyOf(String key) {
    final seen = keys[key] = (keys[key] ?? 0) + 1;
    return seen == 1 ? key : '$key#$seen';
  }

  final calls = <ReviewTestCall>[];
  var added = 0, reworded = 0, regrouped = 0, removed = 0;
  for (final node in after) {
    final was = match[node];
    final call = node.call;
    final test = call.kind == TestCallKind.test;
    final ReviewTestStatus status;
    String? before;
    if (was == null) {
      status = ReviewTestStatus.added;
    } else if (test) {
      final same =
          was.sentence == node.sentence &&
          was.clauses.join('\n') == node.clauses.join('\n');
      status = same
          ? ReviewTestStatus.unchanged
          : _loose(was.sentence) == _loose(node.sentence)
          ? ReviewTestStatus.regrouped
          : ReviewTestStatus.reworded;
      if (!same) before = was.sentence;
    } else if (was.call.title != call.title) {
      status = ReviewTestStatus.renamed;
      before = was.call.title;
    } else {
      status = ReviewTestStatus.unchanged;
    }
    if (test) {
      switch (status) {
        case ReviewTestStatus.added:
          added++;
        case ReviewTestStatus.reworded:
          reworded++;
        case ReviewTestStatus.regrouped:
          regrouped++;
        default:
      }
    }
    final range = count(node, was, inRange);
    final owned = count(node, was, own);
    final title = count(node, was, inTitle);
    calls.add(
      ReviewTestCall(
        key: keyOf('${call.kind.name} ${node.path}'),
        parent: node.parent == null ? null : index[node.parent!],
        kind: _kindOf(call.kind),
        status: status,
        title: call.title,
        sentence: node.sentence,
        was: before,
        words:
            status == ReviewTestStatus.reworded ||
                status == ReviewTestStatus.renamed
            ? _wordsOf(
                before!,
                status == ReviewTestStatus.renamed ? call.title : node.sentence,
              )
            : null,
        expects: test ? call.expects : null,
        setsUp: !test && call.setsUp,
        line: call.line,
        end: call.end,
        oldLine: was?.call.line,
        oldEnd: was?.call.end,
        added: range.added,
        removed: range.removed,
        ownAdded: owned.added,
        ownRemoved: owned.removed,
        titleAdded: title.added,
        titleRemoved: title.removed,
        parts: parts[node] ?? const [],
      ),
    );
  }
  // The tests [was] removes with it: itself, a test, and those it holds,
  // through calls none of the head's matched; one matched is no more
  // removed than what it holds.
  Iterable<_Node> removedWith(_Node was) sync* {
    if (back.containsKey(was)) return;
    if (was.call.kind == TestCallKind.test) yield was;
    for (final kid in was.kids) {
      yield* removedWith(kid);
    }
  }

  for (final was in gone) {
    final call = was.call;
    final leaves = [for (final node in removedWith(was)) node.sentence];
    if (call.kind == TestCallKind.test) removed++;
    final range = count(null, was, inRange);
    final owned = count(null, was, own);
    final title = count(null, was, inTitle);
    // Under the call its parent matched at the head, or the removed one
    // its parent is.
    final parent = was.parent;
    calls.add(
      ReviewTestCall(
        key: keyOf('removed ${call.kind.name} ${was.path}'),
        parent: parent == null ? null : index[back[parent] ?? parent],
        kind: _kindOf(call.kind),
        status: ReviewTestStatus.removed,
        title: call.title,
        sentence: was.sentence,
        leaves: leaves,
        expects: call.kind == TestCallKind.test ? call.expects : null,
        setsUp: call.kind != TestCallKind.test && call.setsUp,
        oldLine: call.line,
        oldEnd: call.end,
        added: 0,
        removed: range.removed,
        ownAdded: 0,
        ownRemoved: owned.removed,
        titleAdded: 0,
        titleRemoved: title.removed,
        parts: parts[was] ?? const [],
      ),
    );
  }
  return ReviewTestFile(
    path: path,
    added: added,
    reworded: reworded,
    regrouped: regrouped,
    removed: removed,
    calls: calls,
    outside: outside,
  );
}

/// The calls of [file] that [keys] name, with every call each holds, at
/// the head and removed: what their marks review ([ReviewTestCall.parts]).
///
/// Throws [ArgumentError] for a key that names none of its calls.
Set<int> reviewTestCallsUnder(ReviewTestFile file, Iterable<String> keys) {
  final byKey = {
    for (final (at, call) in file.calls.indexed) call.key: at,
  };
  final picked = <int>{};
  for (final key in keys) {
    picked.add(byKey[key] ?? (throw ArgumentError.value(key, 'keys')));
  }
  bool under(int at) {
    for (int? up = at; up != null; up = file.calls[up].parent) {
      if (picked.contains(up)) return true;
    }
    return false;
  }

  return {
    for (final (at, _) in file.calls.indexed)
      if (under(at)) at,
  };
}

/// A line that says something: one that isn't blank, nor only closing
/// brackets.
bool _counts(String text) => !_closing.hasMatch(text);
final _closing = RegExp(r'^[\s})\];,]*$');

/// Row indexes as ranges, as `3-5,9`.
String _rowsOf(List<int> rows) {
  final sorted = [...rows]..sort();
  final out = <String>[];
  var start = sorted.first;
  var last = start;
  for (final row in sorted.skip(1)) {
    if (row == last + 1) {
      last = row;
      continue;
    }
    out.add(start == last ? '$start' : '$start-$last');
    start = last = row;
  }
  out.add(start == last ? '$start' : '$start-$last');
  return out.join(',');
}

/// A sentence with its commas and spaces as one space each: what a
/// regrouped test keeps.
String _loose(String sentence) =>
    sentence.replaceAll(RegExp(r'[,\s]+'), ' ').trim();

ReviewTestKind _kindOf(TestCallKind kind) => switch (kind) {
  TestCallKind.test => ReviewTestKind.test,
  TestCallKind.group => ReviewTestKind.group,
  TestCallKind.label => ReviewTestKind.label,
};

/// [now]'s words against [was]'s, each kept, added or removed, in the
/// order they read: at a change, the removed ones before the added. By the
/// diff two lists take ([diffOf]), as a page's versions compare; past its
/// most edits, every word of [was] removed and every one of [now] added.
List<ReviewTestWord> _wordsOf(String was, String now) {
  List<String> words(String text) =>
      text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final a = words(was);
  final b = words(now);
  final diff = diffOf(a, b);
  final deleted =
      diff?.deleted.toSet() ?? {for (var i = 0; i < a.length; i++) i};
  final inserted =
      diff?.inserted.toSet() ?? {for (var j = 0; j < b.length; j++) j};
  ReviewTestWord word(String text, ReviewTestWordChange change) =>
      ReviewTestWord(word: text, change: change);
  final out = <ReviewTestWord>[];
  var i = 0, j = 0;
  while (i < a.length || j < b.length) {
    if (i < a.length && deleted.contains(i)) {
      out.add(word(a[i++], ReviewTestWordChange.removed));
    } else if (j < b.length && inserted.contains(j)) {
      out.add(word(b[j++], ReviewTestWordChange.added));
    } else {
      // A pair that matches.
      out.add(word(b[j], ReviewTestWordChange.kept));
      i++;
      j++;
    }
  }
  return out;
}

/// A call in its outline, with the group or label that holds it.
final class _Node {
  _Node(this.call, this.parent);

  final TestCall call;
  final _Node? parent;
  final kids = <_Node>[];

  /// Its titles down from its file's top, labels' too: what its key is
  /// made of.
  late final String path = parent == null
      ? call.title
      : '${parent!.path}\n${call.title}';

  /// The clauses of its sentence: its groups' titles and its own, down
  /// from the top, a label's left out.
  late final List<String> clauses = [
    ...?parent?.clauses,
    if (call.kind != TestCallKind.label) call.title.trim(),
  ];

  late final String sentence = clauses.join(' ');
}

/// [calls] and every call they hold, each before those it holds.
List<_Node> _flat(List<TestCall> calls, [_Node? parent]) {
  final out = <_Node>[];
  for (final call in calls) {
    final node = _Node(call, parent);
    parent?.kids.add(node);
    out
      ..add(node)
      ..addAll(_flat(call.calls, node));
  }
  return out;
}

/// A file's diff, line by line: what each end added and removed, and the
/// line at the base of each line at the head that stayed.
final class _Diff {
  _Diff(List<ReviewChange> changes) {
    for (final change in changes) {
      for (final line in change.lines) {
        switch (line.kind) {
          case ReviewLineKind.added when line.newLine != null:
            added[line.newLine!] = line.text;
          case ReviewLineKind.removed when line.oldLine != null:
            removed[line.oldLine!] = line.text;
          case ReviewLineKind.context
              when line.newLine != null && line.oldLine != null:
            _kept[line.newLine!] = line.oldLine!;
          default:
        }
      }
      if (change.newCount == 0 && change.oldCount == 0) continue;
      int next(int start, int count) => count == 0 ? start + 1 : start + count;
      _after.add((
        line: next(change.newStart, change.newCount),
        by:
            next(change.oldStart, change.oldCount) -
            next(change.newStart, change.newCount),
      ));
    }
    _after.sort((a, b) => a.line.compareTo(b.line));
  }

  /// The texts of the lines the head added, by their numbers there.
  final added = <int, String>{};

  /// The texts of the lines the head removed, by their numbers at the
  /// base.
  final removed = <int, String>{};

  final _kept = <int, int>{};

  /// Where each change ends at the head, and how far lines after it moved.
  final _after = <({int line, int by})>[];

  /// The line at the base of [line] at the head; null for an added one.
  int? oldOf(int line) {
    if (added.containsKey(line)) return null;
    if (_kept[line] case final kept?) return kept;
    var by = 0;
    for (final after in _after) {
      if (line < after.line) break;
      by = after.by;
    }
    return line + by;
  }
}
