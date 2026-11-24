import 'diff.dart';
import 'review.dart';

// The words a change's lines change (A136; page 4's `--add-hi` and
// `--del-hi`), as the first design finds them (`core.js`'s `diffBlock`): each run
// of removed and added lines between the lines around them is read as
// words, its spaces left out, and the removed words are compared with the
// added ones; what doesn't match is what the run changes. A run that only
// adds lines, or only removes them, changes no words of its own: its lines
// are new or gone whole.

/// Where some words of a line stand in its text: from [start], up to
/// [end].
typedef WordRange = ({int start, int end});

/// The words each line of [change] changes, by its line, in order along
/// it: each run of them with the spaces between them as one range. A line
/// that changes none, or a line around the change, has none. Worked out
/// once for each change.
Map<ReviewLine, List<WordRange>> changedWordsOf(ReviewChange change) =>
    _changed[change] ??= _changedIn(change.lines);

/// Each change's changed words once worked out. A change is const, as the
/// review's fixtures are, so it can't hold them in a late field of its own.
final _changed = Expando<Map<ReviewLine, List<WordRange>>>('changed words');

/// A word of a line: where it stands, and what it matches by.
typedef _Word = ({ReviewLine line, int start, int end, String key});

/// A name or a number, else any other character but a space, alone.
final _words = RegExp(r'[A-Za-z0-9_$]+|\S');

Map<ReviewLine, List<WordRange>> _changedIn(List<ReviewLine> lines) {
  final changed = <ReviewLine, List<WordRange>>{};
  var at = 0;
  while (at < lines.length) {
    if (lines[at].kind == ReviewLineKind.context) {
      at++;
      continue;
    }
    final run = <ReviewLine>[];
    while (at < lines.length && lines[at].kind != ReviewLineKind.context) {
      run.add(lines[at++]);
    }
    _changedInRun(run, changed);
  }
  return changed;
}

/// The words of [lines] of one kind, in order, each matching by its text, a
/// bracket by its text and how deep it stands, so that one closes only
/// what it opened.
List<_Word> _wordsOf(Iterable<ReviewLine> lines) {
  var depth = 0;
  return [
    for (final line in lines)
      for (final match in _words.allMatches(line.text))
        (
          line: line,
          start: match.start,
          end: match.end,
          key: switch (match[0]!) {
            '(' || '[' || '{' => '${match[0]}${depth++}',
            ')' || ']' || '}' => '${match[0]}${--depth}',
            final word => word,
          },
        ),
  ];
}

void _changedInRun(
  List<ReviewLine> run,
  Map<ReviewLine, List<WordRange>> changed,
) {
  final removed = _wordsOf(
    run.where((line) => line.kind == ReviewLineKind.removed),
  );
  final added = _wordsOf(
    run.where((line) => line.kind == ReviewLineKind.added),
  );
  if (removed.isEmpty || added.isEmpty) return;
  final diff = diffOf(
    [for (final word in removed) word.key],
    [for (final word in added) word.key],
  );
  // Past the diff's reach, which of the run's words match isn't known: it
  // marks none, rather than words that may survive it, and its lines'
  // grounds alone say they changed.
  if (diff == null) return;
  final gone = diff.deleted.toSet();
  final came = diff.inserted.toSet();
  // Between two words that match, what went and what came is one edit; an
  // edit whose words read the same on both sides changed only how deep a
  // bracket stands, which is no edit.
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
      String textOf(List<_Word> words, int from, int to) => [
        for (var at = from; at < to; at++)
          words[at].line.text.substring(words[at].start, words[at].end),
      ].join(' ');
      if (textOf(removed, fromX, x) == textOf(added, fromY, y)) {
        for (var at = fromX; at < x; at++) {
          gone.remove(at);
        }
        for (var at = fromY; at < y; at++) {
          came.remove(at);
        }
      }
      continue;
    }
    // A pair that matches.
    x++;
    y++;
  }
  _rangesOf(removed, gone, changed);
  _rangesOf(added, came, changed);
}

/// The ranges of [words] whose places [marked] holds, by their lines: words
/// next to each other on a line, with only spaces between them, as one.
void _rangesOf(
  List<_Word> words,
  Set<int> marked,
  Map<ReviewLine, List<WordRange>> changed,
) {
  for (var at = 0; at < words.length; at++) {
    if (!marked.contains(at)) continue;
    final word = words[at];
    final ranges = changed.putIfAbsent(word.line, () => []);
    final last = ranges.isEmpty ? null : ranges.last;
    if (last != null &&
        at > 0 &&
        marked.contains(at - 1) &&
        identical(words[at - 1].line, word.line) &&
        word.line.text.substring(last.end, word.start).trim().isEmpty) {
      ranges.last = (start: last.start, end: word.end);
    } else {
      ranges.add((start: word.start, end: word.end));
    }
  }
}
