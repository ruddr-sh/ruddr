import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/page.dart';
import '../model/review.dart';
import 'code_layout.dart';
import 'review_code.dart';
import 'review_state.dart';

/// Where you left review [PageId]'s code (L627; shell.md, *Opens where you
/// left it*), kept while the window runs, whatever shows the review or
/// doesn't, as its list's places are ([reviewListPlacesProvider]).
final reviewLeftProvider = Provider.family<ReviewLeft, PageId>(
  (ref, page) => ReviewLeft(),
);

/// Holds where you left a review's code, as the code last went.
class ReviewLeft {
  ReviewSpot? spot;

  /// Where you left the code as it showed [shows], [goes] picks in
  /// ([ReviewPlace.goes]); none once you, or what opened the review, picked
  /// where it goes since.
  ReviewSpot? at(ReviewShows? shows, int goes) => switch (spot) {
    final spot? when spot.shows == shows && spot.goes == goes => spot,
    _ => null,
  };
}

/// How far each fold you opened of a file stood open, by its key, at the
/// file's head it was opened at.
typedef ReviewFolds =
    Map<String, ({CodeFoldOpened open, String head, String path})>;

/// Where a review's code stood: the line you were reading and how far down
/// the view it stood, with its file's text then, so that the line is found
/// again by the code it's on, wherever a commit since moved it; and how its
/// file stood, whole or with the folds you had opened.
class ReviewSpot {
  const ReviewSpot({
    required this.shows,
    required this.goes,
    required this.line,
    required this.at,
    this.blob,
    this.text,
    this.whole = false,
    this.folds = const {},
    this.diffs = const {},
  });

  final ReviewShows shows;
  final int goes;

  /// The line, alone, by its number in its file at its side.
  final CodeLines line;

  /// How far down the code's view it stood ([CodeLayout.inView]).
  final double at;

  /// Its file at its side then, and its text, each of its lines, as far as
  /// the review held it.
  final String? blob;
  final List<String>? text;

  final bool whole;
  final ReviewFolds folds;

  /// The accepted changes of its file whose diff you showed again.
  final Set<String> diffs;

  /// The line where [file], its file now, holds it, [text] being its text
  /// now ([linesMoved]).
  CodeLines lineIn(ReviewFile file, List<String>? text) =>
      file.blobAt(line.side) == blob
      ? line
      : linesMoved(line, from: this.text, to: text);
}

/// The line you read in [layout]'s code, its view's top [pixels] down its
/// scroll and [tall], and how far down the view it stands: the first in
/// view from under what covers the view's top, [under]; else, where a
/// thread fills the view, the one over it. A fold stands for the first of
/// its lines. None for code with no line.
({CodeLines line, double at})? codeLineRead(
  CodeLayout layout,
  double pixels, {
  required double tall,
  required double under,
}) {
  final rows = layout.rows;
  final first = layout.rowInView(under, pixels);
  if (first == null) return null;
  ({CodeLines line, double at})? read(int at) => switch (_lineOf(rows[at])) {
    final line? => (line: line, at: layout.inView(at, pixels)),
    null => null,
  };
  for (var at = first; at < rows.length; at++) {
    if (at > first && layout.inView(at, pixels) >= tall) break;
    if (read(at) case final line?) return line;
  }
  for (var at = first - 1; at >= 0; at--) {
    if (read(at) case final line?) return line;
  }
  return null;
}

CodeLines? _lineOf(CodeRow row) {
  final (side, number) = switch (row) {
    CodeLine(:final line) => (sideOf(line), numberAt(line, sideOf(line))),
    CodeFold(:final side, :final from) => (side, from),
    _ => (CodeSide.head, null),
  };
  if (number == null) return null;
  return (
    file: pathAt(row.file, side),
    first: number,
    last: number,
    side: side,
  );
}

/// The row of [rows] that shows [line]: its own, else what folds it, else
/// the last of its file's over it, or its file's first; none for a file
/// that isn't among them.
int? codeRowShowing(List<CodeRow> rows, CodeLines line) {
  final own = rows.indexWhere((row) => isIn(row, line));
  if (own >= 0) return own;
  final fold = rows.indexWhere((row) => foldsIn(row, line));
  if (fold >= 0) return fold;
  int? over;
  for (final (at, row) in rows.indexed) {
    if (pathAt(row.file, line.side) != line.file) continue;
    over ??= at;
    if (row is! CodeLine) continue;
    final number = numberAt(row.line, line.side);
    if (number == null) continue;
    if (number > line.last) break;
    over = at;
  }
  return over;
}

/// How far down a view [tall] a card [height] tall is brought to stand
/// whole: a third down, as every landing, or higher, for its foot to show,
/// never under what covers the view's top, [under].
double cardLandsAt(
  double height, {
  required double tall,
  required double under,
}) => math.max(under, math.min(tall / 3, tall - height));
