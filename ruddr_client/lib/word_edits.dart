/// The edits a change's words make (A136, S201): what a run of its removed and
/// added lines removes and adds between the words that match, as the review's
/// first design finds them (`core.js`'s `diffBlock`), the one way the app marks
/// a change's changed words and the server reads the same change in several
/// places; with the diff two lists take, as a page's versions compare too.
/// Apart from the client's main library, as it holds no protocol.
library;

import 'dart:math' as math;
import 'dart:typed_data';

/// What a line of a change is to its edits: one it removes, or one it
/// adds. A line around them is none.
enum EditSide { removed, added }

/// A line of a change, as its edits read it: [side] null for one around
/// them.
typedef EditLine = ({EditSide? side, String text});

/// A word of a change's line: the line's place among the change's lines,
/// and where the word stands in its text, from [start] up to [end].
typedef EditWord = ({int line, int start, int end});

/// One edit of a change: the words one of its runs of removed and added
/// lines, between the lines around it, removes and adds between two words
/// that match, each side's in order. [whole] for a run read whole, all its
/// words one edit: one that only removes lines or only adds them, whose
/// lines go or come whole, or one past the diff's reach, where which of
/// its words match isn't known.
typedef WordEdit = ({
  List<EditWord> removed,
  List<EditWord> added,
  bool whole,
});

/// The edits of a change of [lines], in order: each run of its removed and
/// added lines between the lines around them is read as words, its spaces
/// left out, and its removed words are compared with its added ones
/// ([diffOf]); what doesn't match is what it edits. An edit whose words
/// read the same on both sides changed only how deep a bracket stands,
/// which is no edit.
List<WordEdit> wordEditsOf(List<EditLine> lines) {
  final edits = <WordEdit>[];
  var at = 0;
  while (at < lines.length) {
    if (lines[at].side == null) {
      at++;
      continue;
    }
    final run = <int>[];
    while (at < lines.length && lines[at].side != null) {
      run.add(at++);
    }
    edits.addAll(_editsInRun(lines, run));
  }
  return edits;
}

/// A name or a number, else any other character but a space, alone.
final _words = RegExp(r'[A-Za-z0-9_$]+|\S');

/// A word of a run, and what it matches by.
typedef _Word = ({EditWord word, String key});

/// The words of [lines] at [run], in order, each matching by its text, a
/// bracket by its text and how deep it stands, so that one closes only
/// what it opened.
List<_Word> _wordsOf(List<EditLine> lines, Iterable<int> run) {
  var depth = 0;
  return [
    for (final line in run)
      for (final match in _words.allMatches(lines[line].text))
        (
          word: (line: line, start: match.start, end: match.end),
          key: switch (match[0]!) {
            '(' || '[' || '{' => '${match[0]}${depth++}',
            ')' || ']' || '}' => '${match[0]}${--depth}',
            final word => word,
          },
        ),
  ];
}

/// The edits of the run of [lines] at [run].
List<WordEdit> _editsInRun(List<EditLine> lines, List<int> run) {
  final removed = _wordsOf(
    lines,
    run.where((line) => lines[line].side == EditSide.removed),
  );
  final added = _wordsOf(
    lines,
    run.where((line) => lines[line].side == EditSide.added),
  );
  List<EditWord> wordsOf(Iterable<_Word> words) => [
    for (final word in words) word.word,
  ];
  if (removed.isEmpty && added.isEmpty) return const [];
  final whole = (removed: wordsOf(removed), added: wordsOf(added), whole: true);
  if (removed.isEmpty || added.isEmpty) return [whole];
  final diff = diffOf(
    [for (final word in removed) word.key],
    [for (final word in added) word.key],
  );
  if (diff == null) return [whole];
  final gone = diff.deleted.toSet();
  final came = diff.inserted.toSet();
  String textOf(List<_Word> words, int from, int to) => [
    for (var at = from; at < to; at++)
      lines[words[at].word.line].text.substring(
        words[at].word.start,
        words[at].word.end,
      ),
  ].join(' ');
  // Between two words that match, what went and what came is one edit.
  final edits = <WordEdit>[];
  var x = 0;
  var y = 0;
  while (x < removed.length || y < added.length) {
    final fromX = x;
    final fromY = y;
    while (x < removed.length && gone.contains(x)) {
      x++;
    }
    while (y < added.length && came.contains(y)) {
      y++;
    }
    if (x > fromX || y > fromY) {
      if (textOf(removed, fromX, x) != textOf(added, fromY, y)) {
        edits.add((
          removed: wordsOf(removed.sublist(fromX, x)),
          added: wordsOf(added.sublist(fromY, y)),
          whole: false,
        ));
      }
      continue;
    }
    // A pair that matches.
    x++;
    y++;
  }
  return edits;
}

/// What changed from [a] to [b], item by item: the indexes of [a]'s items
/// that went, and of [b]'s that came, by Myers' diff, after their common
/// start and end; as few as a longest common subsequence leaves. Null when
/// more than [maxEdits] differ.
({List<int> deleted, List<int> inserted})? diffOf(
  List<String> a,
  List<String> b, {
  int maxEdits = 3000,
}) {
  var start = 0;
  while (start < a.length && start < b.length && a[start] == b[start]) {
    start++;
  }
  var endA = a.length, endB = b.length;
  while (endA > start && endB > start && a[endA - 1] == b[endB - 1]) {
    endA--;
    endB--;
  }
  final n = endA - start, m = endB - start;
  if (n == 0 || m == 0) {
    return (
      deleted: [for (var i = 0; i < n; i++) start + i],
      inserted: [for (var j = 0; j < m; j++) start + j],
    );
  }
  bool same(int x, int y) => a[start + x] == b[start + y];
  final most = math.min(n + m, maxEdits);
  final offset = most + 1;
  final v = Int32List(2 * most + 3);
  // Each round's furthest points, for the walk back.
  final trace = <Int32List>[];
  var found = -1;
  for (var d = 0; d <= most && found < 0; d++) {
    trace.add(Int32List.fromList(v.sublist(offset - d, offset + d + 1)));
    for (var k = -d; k <= d; k += 2) {
      var x = k == -d || (k != d && v[offset + k - 1] < v[offset + k + 1])
          ? v[offset + k + 1]
          : v[offset + k - 1] + 1;
      var y = x - k;
      while (x < n && y < m && same(x, y)) {
        x++;
        y++;
      }
      v[offset + k] = x;
      if (x >= n && y >= m) {
        found = d;
        break;
      }
    }
  }
  if (found < 0) return null;
  final deleted = <int>[], inserted = <int>[];
  var x = n, y = m;
  for (var d = found; d > 0; d--) {
    final round = trace[d];
    int at(int k) => round[k + d];
    final k = x - y;
    final before = k == -d || (k != d && at(k - 1) < at(k + 1)) ? k + 1 : k - 1;
    final beforeX = at(before), beforeY = beforeX - before;
    while (x > beforeX && y > beforeY) {
      x--;
      y--;
    }
    if (x == beforeX) {
      inserted.add(start + beforeY);
    } else {
      deleted.add(start + beforeX);
    }
    x = beforeX;
    y = beforeY;
  }
  return (
    deleted: deleted.reversed.toList(),
    inserted: inserted.reversed.toList(),
  );
}
