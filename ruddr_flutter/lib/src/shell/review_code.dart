import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../model/page.dart';
import '../model/review.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/unselected.dart';
import '../widgets/whole_pixels.dart';
import 'decision_view.dart' show ChoiceMark;
import 'review_state.dart';

// A review's code, drawn natively (review.md, *Built in Ruddr*; round 2 of
// design page 4's `.cd`): each line with its numbers and sign in the
// gutter, a box to mark each change, reviewed changes folded, a lens's other
// lines fainter still, the lines between changes folded, and the pill at
// its foot. Until A102 its text has no colours, only its font, its signs
// and its lines' grounds.

/// How tall a line of a review's code is (round 2's `.cl`), a fold between
/// its changes (`.fold`), and a file's head in a lens (`.sec-h` with its
/// room).
const codeLineHeight = 20.0;
const codeFoldHeight = 26.0;
const codeHeadHeight = 38.0;

/// The room above the code's first row, and below its last, where the pill
/// stands over it (`.cd-b`).
const codeTop = 6.0;
const codeFoot = 70.0;

/// The gutter's columns: the box, the number and the sign (`.cl`'s grid).
const _boxColumn = 26.0;
const _numberColumn = 38.0;
const _signColumn = 14.0;

/// How far in from the code's start a drag down the gutter starts a note:
/// past the box, over the numbers and the signs.
const _gutterEnd = _boxColumn + _numberColumn + _signColumn;

/// A row of what the code shows.
@immutable
sealed class CodeRow {
  const CodeRow(this.file);

  final ReviewFile file;

  double get height;

  /// What names it among the code's rows, the same as long as it stands.
  Object get id;
}

/// A file's head in a lens over several files (`.sec-h`): its name and how
/// many of its changes show.
final class CodeHead extends CodeRow {
  const CodeHead(super.file, this.changes);

  final int changes;

  @override
  double get height => codeHeadHeight;

  @override
  Object get id => ('head', file.path);
}

/// The lines between two changes of a file, folded (`.fold`): at its
/// [side], from line [from] to line [to], and from [oldFrom] at the base,
/// which a click opens.
final class CodeFold extends CodeRow {
  const CodeFold(
    super.file, {
    required this.side,
    required this.from,
    required this.to,
    required this.oldFrom,
  });

  final CodeSide side;
  final int from;
  final int to;
  final int oldFrom;

  /// How many lines it folds.
  int get lines => to - from + 1;

  /// What names it among the folds of the review.
  String get key => '${file.path}:${side.name}:$from';

  /// Its lines once read, [read] from [from], as the lines around them
  /// stand: numbered at both ends, no change's.
  List<ReviewLine> linesOf(List<String> read) => [
    for (final (at, text) in read.indexed)
      ReviewLine(
        kind: ReviewLineKind.context,
        oldLine: oldFrom + at,
        newLine: side == CodeSide.head ? from + at : null,
        text: text,
      ),
  ];

  @override
  double get height => codeFoldHeight;

  @override
  Object get id => ('fold', key);
}

/// Lines growing open from their divider, [grown] of the way (motion.md,
/// *The review*: lines shown from a divider open downward from it): a
/// fold's, or a reviewed [change]'s; one row as tall as it has grown, its
/// lines cut at its foot.
final class CodeOpening extends CodeRow {
  const CodeOpening(super.file, this.lines, this.grown, {this.change});

  final List<ReviewLine> lines;
  final double grown;
  final ReviewChange? change;

  @override
  double get height =>
      codeFoldHeight + (lines.length * codeLineHeight - codeFoldHeight) * grown;

  @override
  Object get id => (
    'opening',
    file.path,
    change?.id,
    lines.firstOrNull?.oldLine,
    lines.firstOrNull?.newLine,
  );
}

/// A change you reviewed, folded into its divider (page 4's `.fold`, `4
/// lines, reviewed`; rule 5): how many lines it holds, which a click opens.
final class CodeReviewed extends CodeRow {
  const CodeReviewed(super.file, this.change);

  final ReviewChange change;

  /// How many lines it folds.
  int get lines => change.lines.length;

  /// What names it among what the code opened.
  String get key => reviewedKeyOf(change);

  @override
  double get height => codeFoldHeight;

  @override
  Object get id => ('reviewed', change.id);
}

/// What names a reviewed [change] among what the code opened.
String reviewedKeyOf(ReviewChange change) => 'reviewed:${change.id}';

/// A line of a change, the change's first one carrying its box; a line a
/// fold opened belongs to none. As its change, just reviewed, folds into
/// its divider, [folded] of the way (motion.md, *The review*), its first
/// line grows to the divider's height as the divider fades in over it, and
/// its others fold away under it, the code below gliding up.
final class CodeLine extends CodeRow {
  const CodeLine(
    super.file,
    this.change,
    this.line, {
    required this.first,
    this.folded = 0,
  });

  final ReviewChange? change;
  final ReviewLine line;
  final bool first;
  final double folded;

  @override
  double get height => first
      ? codeLineHeight + (codeFoldHeight - codeLineHeight) * folded
      : codeLineHeight * (1 - folded);

  @override
  Object get id => ('line', file.path, change?.id, line.oldLine, line.newLine);
}

/// The rows of [sections], each file's head first with [heads], as a lens
/// over several files shows them, and a fold between two changes that have
/// lines between them: its lines in its place once [opened] holds them, by
/// its key, while [growing] grows them open, by its key, of the way.
///
/// A change of [marked] stands folded into its divider, unless [unfolded]
/// names it; one [folding] holds folds into it, as far as it says.
List<CodeRow> codeRowsOf(
  List<ReviewSection> sections, {
  required bool heads,
  Set<String> marked = const {},
  Set<String> unfolded = const {},
  Map<String, double> folding = const {},
  Map<String, List<String>> opened = const {},
  (String, double)? growing,
}) {
  final rows = <CodeRow>[];
  void linesOf(ReviewFile file, ReviewChange change, {double folded = 0}) {
    for (final (at, line) in change.lines.indexed) {
      rows.add(CodeLine(file, change, line, first: at == 0, folded: folded));
    }
  }

  for (final ReviewSection(:file, :changes) in sections) {
    if (heads) rows.add(CodeHead(file, changes.length));
    ReviewChange? before;
    for (final change in changes) {
      if (before != null) {
        if (_foldBetween(file, before, change) case final fold?) {
          switch ((opened[fold.key], growing)) {
            case (final read?, (final key, final grown))
                when key == fold.key && grown < 1:
              rows.add(CodeOpening(file, fold.linesOf(read), grown));
            case (final read?, _):
              for (final line in fold.linesOf(read)) {
                rows.add(CodeLine(file, null, line, first: false));
              }
            case (null, _):
              rows.add(fold);
          }
        }
      }
      final reviewed = marked.contains(change.id);
      switch ((folding[change.id], growing)) {
        // Opening from its divider, as a click on it does.
        case (_, (final key, final grown))
            when reviewed && key == reviewedKeyOf(change) && grown < 1:
          rows.add(CodeOpening(file, change.lines, grown, change: change));
        case _ when !reviewed || unfolded.contains(change.id):
          linesOf(file, change);
        // Just reviewed: its lines settle, then fold into its divider.
        case (final folded?, _) when folded < 1:
          linesOf(file, change, folded: folded);
        case _:
          rows.add(CodeReviewed(file, change));
      }
      before = change;
    }
  }
  return rows;
}

/// The fold of [file]'s lines between [before] and [after], read from the
/// numbers of the lines around it, at the head, or at the base for a file
/// with none there; none for changes with no line between them.
CodeFold? _foldBetween(
  ReviewFile file,
  ReviewChange before,
  ReviewChange after,
) {
  int? last(Iterable<int?> numbers) => numbers.whereType<int>().lastOrNull;
  int? first(Iterable<int?> numbers) => numbers.whereType<int>().firstOrNull;
  final lastNew = last(before.lines.map((line) => line.newLine));
  final firstNew = first(after.lines.map((line) => line.newLine));
  final lastOld = last(before.lines.map((line) => line.oldLine));
  final firstOld = first(after.lines.map((line) => line.oldLine));
  if (lastNew != null && firstNew != null) {
    if (firstNew - lastNew <= 1) return null;
    return CodeFold(
      file,
      side: CodeSide.head,
      from: lastNew + 1,
      to: firstNew - 1,
      oldFrom: lastOld == null
          ? (firstOld ?? firstNew) - (firstNew - lastNew - 1)
          : lastOld + 1,
    );
  }
  if (lastOld != null && firstOld != null && firstOld - lastOld > 1) {
    return CodeFold(
      file,
      side: CodeSide.base,
      from: lastOld + 1,
      to: firstOld - 1,
      oldFrom: lastOld + 1,
    );
  }
  return null;
}

/// Where each of [rows] starts down the code, [codeTop] in, and, last, how
/// tall they all are with the room at their foot.
List<double> codeOffsetsOf(List<CodeRow> rows) {
  final offsets = <double>[];
  var y = codeTop;
  for (final row in rows) {
    offsets.add(y);
    y += row.height;
  }
  offsets.add(y + codeFoot);
  return offsets;
}

/// Lines of a file, from [first] to [last] at an end of the review, [side],
/// as a note's are: the head's, or the base's for lines a change removed;
/// the file named as it stands there ([pathAt]).
typedef CodeLines = ({String file, int first, int last, CodeSide side});

/// [line]'s number at [side]; none for a line that isn't there.
int? numberAt(ReviewLine line, CodeSide side) => switch (side) {
  CodeSide.head => line.newLine,
  CodeSide.base => line.oldLine,
};

/// The end a line is noted at: the head, unless a change removed it.
CodeSide sideOf(ReviewLine line) =>
    line.newLine == null ? CodeSide.base : CodeSide.head;

/// What [file] is called at [side]: at the base, what a rename moved it
/// from, as the server reads a note's file at its commit.
String pathAt(ReviewFile file, CodeSide side) =>
    side == CodeSide.base ? file.from ?? file.path : file.path;

/// The lines [note] is on, at the end of [review] its commit is: the
/// base's for a note written on the review's base, the head's else, as
/// the server reads a note's lines at its commit (SPEC §27); none for a
/// note on no lines.
CodeLines? codeLinesOf(PageNote note, Review? review) {
  final lines = reviewLinesOf(note.path);
  if (lines == null) return null;
  final base =
      review != null && note.address.isNotEmpty && note.address == review.base;
  return (
    file: lines.file,
    first: lines.first,
    last: lines.last,
    side: base ? CodeSide.base : CodeSide.head,
  );
}

/// Whether [row] is one of [lines].
bool isIn(CodeRow row, CodeLines? lines) {
  if (row is! CodeLine ||
      lines == null ||
      pathAt(row.file, lines.side) != lines.file) {
    return false;
  }
  final at = numberAt(row.line, lines.side);
  return at != null && at >= lines.first && at <= lines.last;
}

/// Whether [lines] fall in [row], a fold or a change folded into its
/// divider, so that opening it shows them.
bool foldsIn(CodeRow row, CodeLines lines) {
  if (pathAt(row.file, lines.side) != lines.file) return false;
  switch (row) {
    case CodeFold(:final side, :final from, :final to, :final oldFrom):
      final (low, high) = lines.side == side
          ? (from, to)
          : lines.side == CodeSide.base
          ? (oldFrom, oldFrom + to - from)
          : (-1, -1);
      return lines.first <= high && lines.last >= low;
    case CodeReviewed(:final change):
      return change.lines.any(
        (line) => switch (numberAt(line, lines.side)) {
          final at? => at >= lines.first && at <= lines.last,
          null => false,
        },
      );
    default:
      return false;
  }
}

/// The rows of a review's code, scrolling under its head (round 2's
/// `.cd-b`): [rows] at [offsets], each line's text in the code's font, its
/// ground an added or a removed line's, and its gutter: its box on a
/// change's first line, which [onMark] marks or takes back, its number and
/// its sign. A change you marked fades, but for its box; with [bright], a
/// lens's, the lines of the other commits fade further. The change in front
/// of you, [front], has the accent's bar at its start. The lines of the
/// thread whose card is focused or rested on are ringed, [ringed], and a
/// click on them opens the card, [onRinged]; those a new note takes,
/// [taken], are ringed on the accent's soft ground.
///
/// A drag down the gutter, over its numbers and signs, takes the lines it
/// passes for a new note, [onNote], as Ctrl+click on a line takes that
/// line, and a click does with [noting]; any other click puts its change in
/// front of you, [onStand]. A click on a fold, or on a reviewed change's
/// divider, opens it, [onOpen]. A line at the head is noted there; a line a
/// change removed, at the base.
class ReviewCode extends StatefulWidget {
  const ReviewCode({
    super.key,
    required this.rows,
    required this.offsets,
    required this.scroll,
    required this.marked,
    required this.onMark,
    required this.onNote,
    required this.onStand,
    required this.onOpen,
    this.bright,
    this.front,
    this.ringed,
    this.taken,
    this.noting = false,
    this.onRinged,
  });

  final List<CodeRow> rows;
  final List<double> offsets;
  final ScrollController scroll;
  final Set<String> marked;
  final Set<String>? bright;
  final String? front;
  final CodeLines? ringed;
  final CodeLines? taken;
  final bool noting;
  final void Function(ReviewChange change, bool marked) onMark;
  final void Function(CodeLines lines) onNote;
  final void Function(ReviewChange change) onStand;
  final ValueChanged<CodeRow> onOpen;
  final VoidCallback? onRinged;

  @override
  State<ReviewCode> createState() => _ReviewCodeState();
}

class _ReviewCodeState extends State<ReviewCode> {
  /// Where a drag down the gutter started and where it is, by the rows'
  /// indexes, while it goes.
  int? _from;
  int? _to;

  /// The row at [y] down the code, scrolled, or null past them.
  int? _rowAt(double y) {
    final offsets = widget.offsets;
    final down = y + (widget.scroll.hasClients ? widget.scroll.offset : 0);
    if (down < codeTop) return widget.rows.isEmpty ? null : 0;
    var low = 0, high = widget.rows.length - 1;
    if (high < 0) return null;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (offsets[middle] <= down) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  /// The lines of a file from row [a] to row [b], as a drag over them takes
  /// them: the file the first line is in, at the end that line is noted at,
  /// those of its lines that are there; null for none.
  CodeLines? _linesOf(int a, int b) {
    final from = a < b ? a : b, to = a < b ? b : a;
    final first = [
      for (var at = from; at <= to; at++) widget.rows[at],
    ].whereType<CodeLine>().firstOrNull;
    if (first == null) return null;
    final side = sideOf(first.line);
    int? low, high;
    for (var at = from; at <= to; at++) {
      final row = widget.rows[at];
      if (row is! CodeLine || row.file.path != first.file.path) continue;
      final number = numberAt(row.line, side);
      if (number == null) continue;
      low = low == null || number < low ? number : low;
      high = high == null || number > high ? number : high;
    }
    if (low == null || high == null) return null;
    return (file: pathAt(first.file, side), first: low, last: high, side: side);
  }

  /// Whether the last press went down the gutter, whose click is the drag's
  /// and no line's.
  var _dragged = false;

  void _down(PointerDownEvent event) {
    _dragged = false;
    if (event.buttons != kPrimaryButton) return;
    final x = event.localPosition.dx;
    if (x < _boxColumn || x >= _gutterEnd) return;
    final at = _rowAt(event.localPosition.dy);
    if (at == null || widget.rows[at] is! CodeLine) return;
    setState(() => _from = _to = at);
  }

  void _move(PointerMoveEvent event) {
    if (_from == null) return;
    final at = _rowAt(event.localPosition.dy);
    if (at != null && at != _to) setState(() => _to = at);
  }

  void _up(PointerUpEvent event) {
    final from = _from, to = _to;
    if (from == null || to == null) return;
    setState(() => _from = _to = null);
    _dragged = true;
    if (_linesOf(from, to) case final lines?) widget.onNote(lines);
  }

  void _cancel(PointerCancelEvent event) => setState(() => _from = _to = null);

  /// A click on [row]'s line, past the gutter, or on it with no drag.
  void _tap(CodeLine row) {
    if (_dragged) return;
    if (isIn(row, widget.ringed)) return widget.onRinged?.call();
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    if ((widget.noting || HardwareKeyboard.instance.isControlPressed) &&
        number != null) {
      return widget.onNote((
        file: pathAt(row.file, side),
        first: number,
        last: number,
        side: side,
      ));
    }
    if (row.change case final change?) widget.onStand(change);
  }

  /// [row]'s line as the code draws it, its change's marks, the lens's
  /// fade, the ring and the lines a note takes on it.
  ReviewLineRow _lineOf(CodeLine row, CodeLines? taken) {
    final change = row.change;
    return ReviewLineRow(
      row: row,
      marked: change != null && widget.marked.contains(change.id),
      // A lens fades the lines other commits wrote, never the lines around
      // them (page 4's `f`).
      faded:
          widget.bright != null &&
          row.line.kind != ReviewLineKind.context &&
          !widget.bright!.contains(row.line.commit),
      front: change != null && widget.front == change.id,
      ringed: isIn(row, widget.ringed),
      taken: isIn(row, taken),
      onMark: (marked) {
        if (change != null) widget.onMark(change, marked);
      },
      onTap: () => _tap(row),
    );
  }

  @override
  Widget build(BuildContext context) {
    final from = _from, to = _to;
    final dragged = from == null || to == null ? null : _linesOf(from, to);
    final taken = dragged ?? widget.taken;
    final rows = widget.rows;
    final places = {for (final (at, row) in rows.indexed) row.id: at};
    return Semantics(
      container: true,
      label: "The review's code",
      child: Listener(
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _cancel,
        child: Unselected(
          child: ListView.builder(
            controller: widget.scroll,
            padding: const EdgeInsets.only(top: codeTop, bottom: codeFoot),
            itemCount: rows.length,
            itemExtentBuilder: (index, _) =>
                index < rows.length ? rows[index].height : null,
            // Each row's element follows it as rows above it come and go.
            findChildIndexCallback: (key) =>
                key is ValueKey<Object> ? places[key.value] : null,
            itemBuilder: (context, index) => KeyedSubtree(
              key: ValueKey<Object>(rows[index].id),
              child: _drawnRow(rows[index], taken),
            ),
          ),
        ),
      ),
    );
  }

  /// [row] as the code draws it, [taken] the lines a new note takes.
  Widget _drawnRow(CodeRow row, CodeLines? taken) => switch (row) {
    final CodeHead head => ReviewHeadRow(head),
    final CodeFold fold => ReviewFoldRow(
      fold,
      onOpen: () => widget.onOpen(fold),
    ),
    final CodeReviewed reviewed => ReviewFoldRow(
      reviewed,
      onOpen: () => widget.onOpen(reviewed),
    ),
    // Growing open, its lines from its top, cut at its foot.
    final CodeOpening opening => ClipRect(
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: 0,
        maxHeight: opening.lines.length * codeLineHeight,
        child: Column(
          children: [
            for (final (at, line) in opening.lines.indexed)
              SizedBox(
                height: codeLineHeight,
                child: _lineOf(
                  CodeLine(
                    opening.file,
                    opening.change,
                    line,
                    first: opening.change != null && at == 0,
                  ),
                  taken,
                ),
              ),
          ],
        ),
      ),
    ),
    // A line stands in one way, folding or not, so that what it draws
    // keeps its own fades as its change folds into its divider: cut to its
    // height, the divider fading in over its first line.
    final CodeLine row => Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: 0,
          maxHeight: codeLineHeight,
          child: _lineOf(row, taken),
        ),
        if (row case CodeLine(first: true, folded: > 0, :final change?))
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: codeFoldHeight,
            child: Opacity(
              opacity: row.folded,
              child: ReviewFoldRow(
                CodeReviewed(row.file, change),
                onOpen: () {},
              ),
            ),
          ),
      ],
    ),
  };
}

/// A file's head in a lens (`.sec-h`): its name, bold in the code's font,
/// and how many of its changes show.
class ReviewHeadRow extends StatelessWidget {
  const ReviewHeadRow(this.head, {super.key});

  final CodeHead head;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
      child: Row(
        spacing: 8,
        children: [
          Flexible(
            child: Text(
              head.file.path,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: palette.ink,
              ),
            ),
          ),
          Text(
            changesLabel(head.changes),
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          ),
        ],
      ),
    );
  }
}

/// How many changes [count] is, as `3 changes`.
String changesLabel(int count) => '$count ${count == 1 ? 'change' : 'changes'}';

/// The lines between two changes, folded (`.fold`), or a change you
/// reviewed, folded into its divider (page 4's `4 lines, reviewed`): its
/// chevron and how many, on the surface; a click opens it, [onOpen].
class ReviewFoldRow extends StatelessWidget {
  const ReviewFoldRow(this.fold, {super.key, required this.onOpen});

  /// A [CodeFold] or a [CodeReviewed].
  final CodeRow fold;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (count, reviewed) = switch (fold) {
      CodeFold(:final lines) => (lines, false),
      CodeReviewed(:final lines) => (lines, true),
      _ => (0, false),
    };
    final words = [
      '$count ${count == 1 ? 'line' : 'lines'}',
      if (reviewed) 'reviewed',
    ].join(', ');
    return Semantics(
      button: true,
      label: words,
      excludeSemantics: true,
      onTap: onOpen,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          child: Container(
            color: palette.surface,
            padding: const EdgeInsets.fromLTRB(30, 0, 16, 0),
            child: Row(
              spacing: 8,
              children: [
                Glyph(Glyphs.chevronRight, size: 12, color: palette.ink4),
                Text(
                  words,
                  style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A line of a change (`.cl`): the change's box on its first line, its
/// number and its sign in the gutter, and its text, on an added or a
/// removed line's ground. A reviewed change's lines fade, but for its box,
/// as it's marked and back as the mark is taken back, at Motion.short.
class ReviewLineRow extends StatelessWidget {
  const ReviewLineRow({
    super.key,
    required this.row,
    required this.marked,
    required this.faded,
    required this.front,
    required this.ringed,
    required this.taken,
    required this.onMark,
    required this.onTap,
  });

  final CodeLine row;
  final bool marked;
  final bool faded;
  final bool front;
  final bool ringed;
  final bool taken;
  final ValueChanged<bool> onMark;
  final VoidCallback onTap;

  /// How much of their light a reviewed change's lines keep (`.cl.done`).
  static const reviewedLight = .45;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: marked ? reviewedLight : 1),
      duration: Motion.of(context).short,
      curve: Motion.curve,
      builder: (context, done, _) => _drawn(context, done),
    );
  }

  Widget _drawn(BuildContext context, double done) {
    final palette = Palette.of(context);
    final line = row.line;
    final ground = switch (line.kind) {
      _ when taken => palette.accentSoft,
      ReviewLineKind.added => addedGround(palette),
      ReviewLineKind.removed => removedGround(palette),
      ReviewLineKind.context => null,
    };
    final sign = switch (line.kind) {
      ReviewLineKind.added => ('+', palette.positive),
      ReviewLineKind.removed => ('−', palette.negative),
      ReviewLineKind.context => ('', palette.ink3),
    };
    final edge = ringed || taken;
    final code = Row(
      children: [
        SizedBox(
          width: _boxColumn,
          child: row.first
              ? Center(
                  child: _MarkBox(marked: marked, onMark: onMark),
                )
              : null,
        ),
        Opacity(
          opacity: done,
          child: Container(
            width: _numberColumn,
            height: codeLineHeight,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 8),
            // Ringed, as its thread's lines are (`.cl.ring > .no`).
            decoration: edge
                ? BoxDecoration(
                    border: PixelBorder.of(
                      context,
                      right: BorderSide(color: palette.accent, width: 2),
                    ),
                  )
                : null,
            child: Text(
              '${line.number ?? ''}',
              style: TextStyle(
                fontFamily: Fonts.code,
                fontSize: 11.5,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: edge ? palette.ink : palette.ink3,
              ),
            ),
          ),
        ),
        Opacity(
          opacity: done,
          child: SizedBox(
            width: _signColumn,
            child: Text(
              sign.$1,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: Fonts.code,
                fontSize: 12,
                color: sign.$2,
              ),
            ),
          ),
        ),
        Expanded(
          child: Opacity(
            opacity: done,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                line.text.isEmpty ? ' ' : line.text,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
                style: TextStyle(
                  fontFamily: Fonts.code,
                  fontSize: 12,
                  height: codeLineHeight / 12,
                  color: palette.ink,
                ),
              ),
            ),
          ),
        ),
      ],
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Opacity(
        // A lens's other lines (`.cl.fade`).
        opacity: faded ? .3 : 1,
        child: Container(
          color: ground,
          child: Stack(
            children: [
              code,
              // The change in front of you (`.cl.cur::before`).
              if (front)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 3,
                  child: ColoredBox(color: palette.accent),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An added line's ground and a removed one's (round 2's `--add` and
/// `--del`): the positive's and the negative's colours, faint.
Color addedGround(Palette palette) => palette.positive.withValues(alpha: .11);
Color removedGround(Palette palette) => palette.negative.withValues(alpha: .08);

/// A change's box (`.cbox`): the decision's checkbox, filled with the
/// positive's colour once marked; a click marks it or takes the mark back.
class _MarkBox extends StatelessWidget {
  const _MarkBox({required this.marked, required this.onMark});

  final bool marked;
  final ValueChanged<bool> onMark;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    checked: marked,
    label: marked ? 'Reviewed' : 'Mark reviewed',
    onTap: () => onMark(!marked),
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onMark(!marked),
        child: SizedBox.square(
          dimension: 13,
          child: ChoiceMark(
            several: true,
            picked: marked,
            color: Palette.of(context).positive,
          ),
        ),
      ),
    ),
  );
}

/// The pill at the code's foot (page 4's, round 2's `.pill`): ‹ and › to
/// the change left before and after the one in front of you, where it is
/// among them, as `2 of 3`, and Mark and go to the next: its icon alone,
/// with its words as its tip, where the code is too narrow for them
/// ([compact]), as docked beside its threads.
class ReviewPill extends StatelessWidget {
  const ReviewPill({
    super.key,
    required this.place,
    required this.left,
    required this.onStep,
    required this.onMarkAndGo,
    this.compact = false,
  });

  final int place;
  final int left;
  final ValueChanged<int> onStep;
  final VoidCallback onMarkAndGo;
  final bool compact;

  /// How wide the code is at the least for the pill's words.
  static const wordsFrom = 360.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      container: true,
      label: "The code's pill",
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: palette.line),
          boxShadow: Shadows.float(Theme.of(context).brightness),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            IconButtonGhost(
              glyph: Glyphs.back,
              label: 'The change before',
              onPressed: () => onStep(-1),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$place',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                    TextSpan(text: ' of $left'),
                  ],
                ),
                style: TextStyle(
                  fontSize: FontSizes.s,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: palette.ink3,
                ),
              ),
            ),
            IconButtonGhost(
              glyph: Glyphs.forward,
              label: 'The change after',
              onPressed: () => onStep(1),
            ),
            Container(
              width: 1,
              height: 18,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              color: palette.line2,
            ),
            if (compact)
              IconButtonGhost(
                glyph: Glyphs.check,
                label: 'Mark and go to the next',
                color: palette.accent,
                onPressed: onMarkAndGo,
              )
            else
              Button(
                label: 'Mark and go to the next',
                look: ButtonLook.primary,
                onPressed: onMarkAndGo,
              ),
          ],
        ),
      ),
    );
  }
}
