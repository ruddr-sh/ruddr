import 'package:ruddr_client/word_edits.dart';

import 'review.dart';

// The words a change's lines change (A136; page 4's `--add-hi` and
// `--del-hi`), its edits as the server reads them too ([wordEditsOf];
// S201): what doesn't match in a run of its removed and added lines is
// what the run changes. A run that only adds lines, or only removes them,
// changes no words of its own: its lines are new or gone whole.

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

Map<ReviewLine, List<WordRange>> _changedIn(List<ReviewLine> lines) {
  final changed = <ReviewLine, List<WordRange>>{};
  final edits = wordEditsOf([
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
  for (final edit in edits) {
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
  List<ReviewLine> lines,
  List<EditWord> words,
  Map<ReviewLine, List<WordRange>> changed,
) {
  EditWord? before;
  for (final word in words) {
    final line = lines[word.line];
    final ranges = changed.putIfAbsent(line, () => []);
    final last = ranges.lastOrNull;
    if (last != null &&
        before?.line == word.line &&
        line.text.substring(last.end, word.start).trim().isEmpty) {
      ranges.last = (start: last.start, end: word.end);
    } else {
      ranges.add((start: word.start, end: word.end));
    }
    before = word;
  }
}
