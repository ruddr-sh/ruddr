import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/review_tests.dart';

import 'review_fixtures.dart';
import 'review_tests_fixtures.dart';

// A review of one made-up test file from its diff, as a test's Given writes
// it, for what a group's own code shows where its tests stood (L769).

/// A line of the diff, at each end it stands at.
typedef _Line = ({String mark, String text, int? old, int? now});

/// A call of the file at one end: its titles down to it, and its range.
typedef _Call = ({bool test, List<String> titles, int from, int to});

/// The backend of a review whose picker_test.dart changes as [diff] says, a
/// line each, its first character its mark: a space for one that stays, `+`
/// for one added, `-` for one removed, and `|` for one that stays outside
/// the change, read from the file's text at the head. An empty line stays.
/// Its calls are its `group('…', () {` and `test('…', () {` lines, each to
/// the `});` as far in, owned and marked as the server has them: an empty
/// line, or one that only closes brackets, is no part of any (S518).
FakeBackend backendOfDiff(String diff) {
  final lines = <_Line>[];
  var old = 0, now = 0;
  for (final line in diff.trimRight().split('\n')) {
    final mark = line.isEmpty ? ' ' : line[0];
    lines.add((
      mark: mark,
      text: line.isEmpty ? '' : line.substring(1),
      old: mark == '+' ? null : ++old,
      now: mark == '-' ? null : ++now,
    ));
  }
  final changed = [
    for (final line in lines)
      if (line.mark != '|') line,
  ];
  ReviewLineKind kindOf(_Line line) => switch (line.mark) {
    '+' => ReviewLineKind.added,
    '-' => ReviewLineKind.removed,
    _ => ReviewLineKind.context,
  };
  final change = ReviewChange(
    id: 'c4',
    oldStart: changed.map((line) => line.old).nonNulls.first,
    oldCount: changed.map((line) => line.old).nonNulls.length,
    newStart: changed.map((line) => line.now).nonNulls.first,
    newCount: changed.map((line) => line.now).nonNulls.length,
    commits: [ReviewPage.second],
    lines: [
      for (final line in changed)
        ReviewLine(
          kind: kindOf(line),
          oldLine: line.old,
          newLine: line.now,
          text: line.text,
          commit: kindOf(line) == ReviewLineKind.context
              ? null
              : ReviewPage.second,
        ),
    ],
  );
  return TestsPage.backend(
    review: TestsPage.reviewOf(picker: change),
    tests: ReviewTests(
      head: ReviewPage.second,
      files: [_testsOf(lines, change)],
    ),
    atHead: [
      for (final line in lines)
        if (line.now != null) line.text,
    ],
  );
}

final _opens = RegExp(r"^( *)(group|test)\('(.*)', \(\) \{$");

/// The calls of [lines], a file's at one end by their numbers there, each
/// before those it holds.
List<_Call> _callsOf(List<(int, String)> lines) {
  final calls = <_Call>[];
  for (final (at, (number, text)) in lines.indexed) {
    final opened = _opens.firstMatch(text);
    if (opened == null) continue;
    final end = lines
        .skip(at)
        .firstWhere((line) => line.$2 == '${opened[1]}});');
    calls.add((
      test: opened[2] == 'test',
      titles: [
        for (final call in calls)
          if (call.from < number && call.to > number) call.titles.last,
        opened[3]!,
      ],
      from: number,
      to: end.$1,
    ));
  }
  return calls;
}

String _keyOf(_Call call) =>
    '${call.test ? 'test' : 'group'} ${call.titles.join('/')}';

/// The tests of [lines] as the server compares them, changed by [change].
ReviewTestFile _testsOf(List<_Line> lines, ReviewChange change) {
  final head = _callsOf([
    for (final line in lines)
      if (line.now case final now?) (now, line.text),
  ]);
  final base = _callsOf([
    for (final line in lines)
      if (line.old case final old?) (old, line.text),
  ]);
  final keys = {for (final call in head) _keyOf(call)};
  final gone = [
    for (final call in base)
      if (!keys.contains(_keyOf(call))) call,
  ];
  final all = [...head, ...gone];
  final order = [for (final call in all) _keyOf(call)];
  // The rows of the change each call owns, the innermost that holds it.
  final owned = <String?, List<int>>{};
  for (final (row, line) in change.lines.indexed) {
    if (line.kind == ReviewLineKind.context) continue;
    if (RegExp(r'^[\s})\];,]*$').hasMatch(line.text)) continue;
    final (calls, number) = line.newLine == null
        ? (base, line.oldLine!)
        : (head, line.newLine!);
    final owner = calls
        .where((call) => call.from <= number && call.to >= number)
        .lastOrNull;
    (owned[owner == null ? null : _keyOf(owner)] ??= []).add(row);
  }
  int countOf(String key, ReviewLineKind kind) => (owned[key] ?? const [])
      .where((row) => change.lines[row].kind == kind)
      .length;
  return ReviewTestFile(
    path: TestsPage.pickerTest,
    added: head
        .where((call) => call.test && !base.map(_keyOf).contains(_keyOf(call)))
        .length,
    removed: gone.where((call) => call.test).length,
    calls: [
      for (final (at, call) in all.indexed)
        _testCallOf(
          call,
          was: base.where((each) => _keyOf(each) == order[at]).firstOrNull,
          gone: at >= head.length,
          parent: order.indexWhere(
            (key) =>
                key ==
                'group ${call.titles.take(call.titles.length - 1).join('/')}',
          ),
          added: countOf(order[at], ReviewLineKind.added),
          removed: countOf(order[at], ReviewLineKind.removed),
          rows: owned[order[at]] ?? const [],
        ),
    ],
    outside: [if (owned[null] case final rows?) 'c4@${rows.join(',')}'],
  );
}

ReviewTestCall _testCallOf(
  _Call call, {
  required _Call? was,
  required bool gone,
  required int parent,
  required int added,
  required int removed,
  required List<int> rows,
}) => ReviewTestCall(
  key: '${gone ? 'removed ' : ''}${_keyOf(call)}',
  parent: parent < 0 ? null : parent,
  kind: call.test ? ReviewTestKind.test : ReviewTestKind.group,
  status: gone
      ? ReviewTestStatus.removed
      : was == null
      ? ReviewTestStatus.added
      : ReviewTestStatus.unchanged,
  title: call.titles.last,
  sentence: call.titles.join(' '),
  leaves: gone ? [call.titles.join(' ')] : null,
  expects: call.test ? 1 : null,
  setsUp: !call.test,
  line: gone ? null : call.from,
  end: gone ? null : call.to,
  oldLine: was?.from,
  oldEnd: was?.to,
  added: added,
  removed: removed,
  ownAdded: call.test ? 0 : added,
  ownRemoved: call.test ? 0 : removed,
  parts: [if (rows.isNotEmpty) 'c4@${rows.join(',')}'],
);
