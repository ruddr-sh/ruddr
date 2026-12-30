import 'package:ruddr_client/word_edits.dart';

import 'review.dart';

// The words a change's lines change (A136; page 4's `--add-hi` and
// `--del-hi`), its edits as the server reads them too ([wordEditsOf];
// S201): what doesn't match in a run of its removed and added lines is
// what the run changes. A run that only adds lines, or only removes them,
// changes no words of its own: its lines are new or gone whole, and none
// of their words is read (A164). Each run's are read once a line of it is
// drawn, not the change's whole.

/// Where some words of a line stand in its text: from [start], up to
/// [end].
typedef WordRange = ({int start, int end});

/// The words [line] of [change] changes, in order along it: each run of them
/// with the spaces between them as one range. They're worked out for its run
/// of removed and added lines alone, once a line of it asks, as it's drawn;
/// none for a line that changes none, for one around the change, and for one
/// of a run that only removes or only adds lines.
List<WordRange> changedWordsOn(ReviewChange change, ReviewLine line) {
  if (line.kind == ReviewLineKind.context) return const [];
  final runs = _runsOf(change);
  return switch (runs.holding(line, change)) {
    final run? => runs.wordsIn(run, change)[line] ?? const [],
    null => const [],
  };
}

/// Each change's runs that both remove and add lines, once found. A change
/// is const, as the review's fixtures are, so it can't hold them in a late
/// field of its own.
final _runs = Expando<_Runs>('runs of changed lines');

/// [change]'s runs that both remove and add lines, found by its lines'
/// kinds alone.
_Runs _runsOf(ReviewChange change) => _runs[change] ??= _Runs(change.lines);

/// A change's runs of removed and added lines that both remove and add, in
/// order (A164): each one's place among its lines, from [_from] up to
/// [_to], and the numbers its first removed line and its first added line
/// stand at, which a line of it is found by; and the words each one's
/// lines change, once read.
final class _Runs {
  _Runs(List<ReviewLine> lines) {
    var at = 0;
    while (at < lines.length) {
      if (lines[at].kind == ReviewLineKind.context) {
        at++;
        continue;
      }
      final from = at;
      int? removed, added, lastRemoved, lastAdded;
      var removes = false, adds = false, numbered = true;
      while (at < lines.length && lines[at].kind != ReviewLineKind.context) {
        final line = lines[at++];
        if (line.kind == ReviewLineKind.removed) {
          removes = true;
          removed ??= line.oldLine;
          lastRemoved = line.oldLine;
          numbered &= line.oldLine != null;
        } else {
          adds = true;
          added ??= line.newLine;
          lastAdded = line.newLine;
          numbered &= line.newLine != null;
        }
      }
      if (!removes || !adds) continue;
      _numbered &= numbered;
      _from.add(from);
      _to.add(at);
      _removed.add((removed ?? 0, lastRemoved ?? 0));
      _added.add((added ?? 0, lastAdded ?? 0));
    }
  }

  final _from = <int>[];
  final _to = <int>[];

  /// The numbers each run's removed lines stand at, its first's and its
  /// last's, and its added lines'; and whether each line has its number.
  final _removed = <(int, int)>[];
  final _added = <(int, int)>[];
  var _numbered = true;
  final _words = <int, Map<ReviewLine, List<WordRange>>>{};

  int get count => _from.length;

  /// The run [line] of [change] stands in: the last whose lines on its
  /// side start at its number or before it, holding it as far as theirs
  /// reach, as a change's lines' numbers follow on along it; else, a change
  /// with a line not numbered, the one holding it. None for a line of a
  /// run that only removes or only adds lines.
  int? holding(ReviewLine line, ReviewChange change) {
    final removed = line.kind == ReviewLineKind.removed;
    final numbers = removed ? _removed : _added;
    final number = removed ? line.oldLine : line.newLine;
    if (number != null && _numbered) {
      var low = 0, high = count;
      while (low < high) {
        final middle = (low + high) ~/ 2;
        if (numbers[middle].$1 <= number) {
          low = middle + 1;
        } else {
          high = middle;
        }
      }
      final run = low - 1;
      return run >= 0 && number <= numbers[run].$2 ? run : null;
    }
    final lines = change.lines;
    for (var run = 0; run < count; run++) {
      for (var at = _from[run]; at < _to[run]; at++) {
        if (lines[at] == line) return run;
      }
    }
    return null;
  }

  /// The words the lines of [run] of [change] change, by their lines.
  Map<ReviewLine, List<WordRange>> wordsIn(int run, ReviewChange change) =>
      _words[run] ??= _changedIn(change.lines.sublist(_from[run], _to[run]));
}

Map<ReviewLine, List<WordRange>> _changedIn(List<ReviewLine> lines) {
  final changed = <ReviewLine, List<WordRange>>{};
  final ranges = wordsChangedIn([
    for (final line in lines)
      (
        side: switch (line.kind) {
          ReviewLineKind.removed => EditSide.removed,
          ReviewLineKind.added => EditSide.added,
          ReviewLineKind.context => null,
        },
        text: line.text,
      ),
  ]);
  for (final (at, words) in ranges.indexed) {
    if (words.isNotEmpty) (changed[lines[at]] ??= []).addAll(words);
  }
  return changed;
}

/// The words each of [lines], a change's, changes, in order along it: each run
/// of them with the spaces between them as one range; none for a line that
/// changes none, and for those of a run that only removes or only adds lines.
List<List<WordRange>> wordsChangedIn(List<EditLine> lines) {
  final changed = [for (final _ in lines) <WordRange>[]];
  for (final edit in wordEditsOf(lines)) {
    // A run's lines that go or come whole, and one past the diff's reach,
    // whose surviving words aren't known, mark none: their lines' grounds
    // alone say they changed.
    if (edit.whole) continue;
    _rangesOf(lines, edit.removed, changed);
    _rangesOf(lines, edit.added, changed);
  }
  return changed;
}

/// The ranges of an edit's [words] by their [lines]: words next to each
/// other on a line, with only spaces between them, as one.
void _rangesOf(
  List<EditLine> lines,
  List<EditWord> words,
  List<List<WordRange>> changed,
) {
  EditWord? before;
  for (final word in words) {
    final ranges = changed[word.line];
    final last = ranges.lastOrNull;
    if (last != null &&
        before?.line == word.line &&
        lines[word.line].text.substring(last.end, word.start).trim().isEmpty) {
      ranges.last = (start: last.start, end: word.end);
    } else {
      ranges.add((start: word.start, end: word.end));
    }
    before = word;
  }
}
