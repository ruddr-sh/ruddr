import 'dart:math' as math;

/// The lines of a file, at one end of its diff, that a hunk of the diff
/// shows there: its [start], and how many from it, its context's too.
typedef HunkLines = ({int start, int count});

/// Of the lines [first] to [last] of a file, at one end of its diff, those
/// GitHub takes a comment on (A723): the ones its diff shows in one of
/// [hunks], the hunk that holds most of them, the first of those that hold
/// as many. Null where it shows none of them.
({int first, int last})? linesGitHubTakes(
  int first,
  int last,
  Iterable<HunkLines> hunks,
) {
  ({int first, int last})? most;
  for (final (:start, :count) in hunks) {
    final from = math.max(first, start);
    final to = math.min(last, start + count - 1);
    if (to < from) continue;
    if (most == null || to - from > most.last - most.first) {
      most = (first: from, last: to);
    }
  }
  return most;
}

/// What a comment for GitHub says where its diff shows none of its lines.
const nearAChange = 'GitHub takes comments only near a change';

/// Why a comment isn't sent once the code changed the lines it was written on.
const itsLinesChanged = 'Its lines changed: draft it again';

/// How many suggestions [words], a comment's, make: the blocks GitHub puts in
/// place of the comment's lines.
int suggestionsIn(String words) => words
    .split('\n')
    .where((line) => line.trimLeft().startsWith('```suggestion'))
    .length;

/// What a suggestion for GitHub says where its diff shows only its lines
/// [first] to [last]: on those alone, it would change what the code says.
String suggestionCut(int first, int last) =>
    'GitHub shows only ${first == last ? 'line $first' : 'lines $first–$last'} '
    'of its suggestion: draft it again';
