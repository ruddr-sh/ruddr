import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart' show Backend;
import '../model/files.dart' show fileLinesOf;
import '../model/page.dart';
import '../model/review.dart';
import 'code_layout.dart';
import 'code_left.dart';
import 'review_code.dart';
import 'review_state.dart';

/// Where you left review [PageId]'s code (L627; shell.md, *Opens where you
/// left it*), kept while the window runs, whatever shows the review or
/// doesn't, as its list's places are ([reviewListPlacesProvider]): where
/// the last window left it, until the code first goes.
final reviewLeftProvider = Provider.family<ReviewLeft, PageId>(
  (ref, page) => ReviewLeft(ref.read(startReviewSpotsProvider)[page]),
);

/// Where each review a window opens with stood in its code, by its page, as
/// the last one handed it over (L630), or none, which `main` sets from what
/// started the app.
final startReviewSpotsProvider = Provider<Map<PageId, ReviewSpot>>(
  (ref) => const {},
);

/// Holds where you left a review's code, as the code last went.
class ReviewLeft extends CodeLeft<ReviewSpot> {
  ReviewLeft([super.spot]);

  /// Where you left the code as it showed what [shows] is in [review] now
  /// ([showsNow]), [goes] picks in ([ReviewPlace.goes]); none once you, or
  /// what opened the review, picked where it goes since. Where it stands [now]
  /// in a pane that still shows it, as one gives way to another in one frame,
  /// whichever is told first.
  ReviewSpot? at(Review? review, ReviewShows? shows, int goes) => switch (now) {
    final spot?
        when spot.goes == goes &&
            review != null &&
            showsNow(review, spot.shows) == shows =>
      spot,
    _ => null,
  };

  /// Where its code stands [now], for the next window to open to, you
  /// standing in the review at [place]: none once you picked where it goes
  /// since. Nothing picked yet, it stands on what it shows.
  ReviewSpot? handedAt(ReviewPlace place) => switch (now) {
    final spot?
        when spot.goes == place.goes &&
            (place.shows == null || spot.shows == place.shows) =>
      spot,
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
class ReviewSpot implements CodeSpot {
  const ReviewSpot({
    required this.shows,
    required this.goes,
    required this.line,
    required this.at,
    this.commit,
    this.blob,
    this.text,
    this.file,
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

  @override
  CodeLines get reads => line;
  @override
  double get down => at;

  /// The head of its file's folder then; its file at its side there, and
  /// its text, each of its lines, as far as the review held it. A window's
  /// next one gets no text, and reads it again by the two ([textThen]).
  final String? commit;
  final String? blob;
  final List<String>? text;

  /// Its file as the review held it then, its changes' lines among it; none
  /// for a window's next one.
  final ReviewFile? file;

  final bool whole;
  final ReviewFolds folds;

  /// The accepted changes of its file whose diff you showed again.
  final Set<String> diffs;

  /// It as the window hands it to its next, its text left out ([textThen]).
  Map<String, Object?> toJson() => {
    'file': line.file,
    'side': line.side.name,
    'line': line.first,
    'y': at,
    'commit': ?commit,
    'blob': ?blob,
    if (whole) 'whole': true,
    if (folds.isNotEmpty)
      'folds': {
        for (final MapEntry(:key, :value) in folds.entries)
          // Those opened at the head it stood at, as any other is shut.
          if (value.head == commit) key: [value.open.down, value.open.up],
      },
    if (diffs.isNotEmpty) 'diffs': [...diffs],
  };

  /// What [json] says of a review whose code shows [shows], as the window
  /// before handed it over ([toJson]), nothing picked in this one yet; null
  /// for what this build can't read.
  static ReviewSpot? handed(Object? json, {required ReviewShows? shows}) {
    if (json is! Map || shows == null) return null;
    final side = CodeSide.values.asNameMap()[json['side']];
    if (json case {
      'file': final String file,
      'line': final int line,
      'y': final num y,
    } when side != null && line > 0 && y.isFinite) {
      final commit = json['commit'];
      final head = commit is String ? commit : null;
      return ReviewSpot(
        shows: shows,
        goes: 0,
        line: (file: file, first: line, last: line, side: side),
        at: y.toDouble(),
        commit: head,
        blob: switch (json['blob']) {
          final String blob => blob,
          _ => null,
        },
        whole: json['whole'] == true,
        folds: {
          if (json['folds'] case final Map<Object?, Object?> folds
              when head != null)
            for (final MapEntry(:key, :value) in folds.entries)
              if ((key, value) case (
                final String key,
                [final int down, final int up],
              ))
                key: (open: (down: down, up: up), head: head, path: file),
        },
        diffs: {
          if (json['diffs'] case final List<Object?> diffs)
            ...diffs.whereType<String>(),
        },
      );
    }
    return null;
  }

  /// The line where [file], its file now, by its name now, holds it, [text]
  /// being its text now, and [then] the one the line was read in, where this
  /// holds none ([linesMoved]); while either text isn't here, as its changes'
  /// lines, which come ahead of it, moved it ([linesMovedBy]).
  CodeLines lineIn(ReviewFile file, List<String>? text, {List<String>? then}) {
    final (:first, :last, :side, file: _) = _lineIn(file, text, then);
    return (file: pathAt(file, side), first: first, last: last, side: side);
  }

  CodeLines _lineIn(ReviewFile file, List<String>? text, List<String>? then) {
    if (file.blobAt(line.side) == blob) return line;
    final from = this.text ?? then;
    if (from != null && text != null) {
      return linesMoved(line, from: from, to: text);
    }
    return switch (this.file) {
      final was? => linesMovedBy(line, was: was, now: file) ?? line,
      null => line,
    };
  }
}

/// Where [lines] at the head of [was], a file as the review held it, stand
/// in [now], the file since, as the changes of both tell it with neither
/// text: both start from one base, whose lines neither changes stand the
/// same distance from it in both. Null with another base, or before the
/// lines of either's changes are here.
CodeLines? linesMovedBy(
  CodeLines lines, {
  required ReviewFile was,
  required ReviewFile now,
}) {
  bool told(ReviewFile file) => file.linesIn && !file.folded;
  if (lines.side != CodeSide.head || was.oldBlob != now.oldBlob) return null;
  if (!told(was) || !told(now)) return null;
  // The base's lines, as far as the changes and [lines] reach: each as the
  // changes have it, or, changed by neither, told apart by its number alone.
  final known = <int, String>{
    for (final file in [was, now])
      for (final change in file.changes)
        for (final line in change.lines) ?line.oldLine: line.text,
  };
  final changed = [
    for (final file in [was, now])
      for (final change in file.changes) ?afterAt(change, CodeSide.base),
  ].fold(0, math.max);
  final base = [
    for (var n = 1; n <= changed + lines.last; n++) known[n] ?? '\u0000$n',
  ];
  final from = _headOf(was, base);
  final to = _headOf(now, base);
  if (from == null || to == null) return null;
  return linesMoved(lines, from: from, to: to);
}

/// What [file] reads at its head, each of its lines, as its changes make it
/// of [base], its text there; null where they don't fit it.
List<String>? _headOf(ReviewFile file, List<String> base) {
  final head = <String>[];
  var passed = 0;
  for (final change in file.changes) {
    final first = firstAt(change, CodeSide.base);
    final after = afterAt(change, CodeSide.base);
    if (first == null || after == null) return null;
    if (first <= passed || after < first || after > base.length + 1) {
      return null;
    }
    head.addAll(base.getRange(passed, first - 1));
    for (final line in change.lines) {
      if (line.newLine != null) head.add(line.text);
    }
    passed = after - 1;
  }
  return head..addAll(base.skip(passed));
}

/// The text [blob] names in the tree of [commit] of review [page], each of
/// its lines, as History reads a commit's (S410): what a line the last
/// window handed over was read in, once a commit since moved its file. None
/// where the review no longer has that commit, or it can't be read, the line
/// then standing at its number.
Future<List<String>?> textThen(
  Backend backend,
  PageId page, {
  required String? commit,
  required String? blob,
}) async {
  if (commit == null || blob == null) return null;
  try {
    final texts = await backend.reviewCommitTexts(page, commit, [blob]);
    return switch (texts[blob]) {
      final text? => fileLinesOf(text),
      null => null,
    };
  } on Exception {
    return null;
  }
}

/// The line you read in [layout]'s code, its view's top [pixels] down its
/// scroll and [tall], and how far down the view it stands: the one that
/// stays as the rows around it change ([CodeLayout.readAt]), at the code's
/// top the first in view from under what covers it, [under]; else, where a
/// thread fills the view, the one over it. A fold stands for the first of
/// its lines. None for code with no line.
({CodeLines line, double at})? codeLineRead(
  CodeLayout layout,
  double pixels, {
  required double tall,
  required double under,
}) {
  final rows = layout.rows;
  final first = layout.readAt(pixels) ?? layout.rowInView(under, pixels);
  if (first == null) return null;
  ({CodeLines line, double at})? read(int at) =>
      switch (codeLineOf(rows[at], read: layout.lineReadIn(rows[at]))) {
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

/// The line [row] shows, or the first of those a fold does, or a page's block,
/// unless you [read] another in it; none for any other.
CodeLines? codeLineOf(CodeRow row, {CodeLineAt? read}) {
  final (side, number) = switch (row) {
    CodeBlock() when read != null => (read.side, read.number),
    CodeLine(:final line) => (sideOf(line), numberAt(line, sideOf(line))),
    CodeBlock(:final side, :final number) => (side, number),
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
    final number = switch (row) {
      CodeLine(line: final its) => numberAt(its, line.side),
      CodeBlock() => row.linesAt(line.side)?.first,
      _ => null,
    };
    if (number == null) continue;
    if (number > line.last) break;
    over = at;
  }
  return over;
}

/// How far down a view [tall] a thread's card under its lines stands as the
/// code goes to it, its row [whole] tall (A708), never under what covers the
/// view's top, [under], nor its [foot]: whole, with its lines over it, the
/// last of them a third down as every landing, or higher for its foot to show,
/// as many of the [over] between that line and it as fit. One taller than the
/// room [threadRoomIn] gives, at the first new words it holds, [news] down it,
/// under its head, [head] tall, kept over them; with none, at its foot.
double threadLandsAt(
  double whole, {
  required double tall,
  required double under,
  required CodeMetrics metrics,
  required double over,
  required double head,
  required double? news,
}) {
  final foot = metrics.foot;
  if (whole <= threadRoomIn(tall, metrics)) {
    final lines = over + whole + foot <= tall - under ? over : metrics.line;
    return lines + cardLandsAt(lines + whole + foot, tall: tall, under: under);
  }
  if (news != null) return math.min(under, under + head - news);
  return tall - foot - whole;
}

/// How far down a view [tall] a card [height] tall is brought to stand
/// whole: a third down, as every landing, or higher, for its foot to show,
/// never under what covers the view's top, [under].
double cardLandsAt(
  double height, {
  required double tall,
  required double under,
}) => math.max(under, math.min(tall / 3, tall - height));
