import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:positioned_sliver_list/positioned_sliver_list.dart';

import '../shell.dart' show Shell;
import '../model/code_grammar.dart';
import '../model/highlight.dart';
import '../model/page.dart';
import '../model/review.dart';
import '../theme/motion.dart';
import '../theme/highlight.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/floating.dart';
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import '../widgets/touch_target.dart';
import '../widgets/unselected.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/tip.dart';
import '../widgets/zoom.dart';
import 'decision_view.dart' show ChoiceMark;
import 'message_text.dart';
import 'review_state.dart';
import 'window_keys.dart' show Keys;
import '../widgets/primary_key.dart';

// A review's code, drawn natively (review.md, *Built in Ruddr*; round 2 of
// design page 4's `.cd`): each line with its numbers and sign in the
// gutter, a box to mark each change, reviewed changes folded, a lens's other
// lines fainter still, the lines between changes folded, and the pill at
// its foot. Until A102 its text has no colours, only its font, its signs
// and its lines' grounds.

/// How many of the window's points a pixel of the code is: its rows draw
/// at real size inside the window's zoom ([Shell.zoom]), as the first design draws
/// its code and as a page is drawn at 100% (L204; the review's speed page,
/// p2 A). The sizes below the list's own are in the window's points, and a
/// row's are its own pixels, drawn through [CodeRealSize].
const codeScale = 1 / Shell.zoom;

/// How tall a line of the code is in its own pixels: the first design's type at
/// 12.5 on lines 1.65 of it (`.code`).
const codeLinePixels = 20.625;

/// How tall a line of a review's code is (round 2's `.cl`), a fold between
/// its changes (`.fold`), and a file's head in a lens (`.sec-h` with its
/// room), in the window's points: as drawn, at real size.
const codeLineHeight = codeLinePixels * codeScale;
const codeFoldHeight = 26 * codeScale;
const codeHeadHeight = 38 * codeScale;

/// The room above the code's first row, and below its last, where the pill
/// stands over it (`.cd-b`).
const codeTop = 6.0;
const codeFoot = 70.0;

/// The gutter's columns, in a line's own pixels: the box, the number and
/// the sign (`.cl`'s grid).
const _boxColumn = 26.0;
const _numberColumn = 38.0;
const _signColumn = 14.0;

/// Where the boxes' column ends across the code, in the window's points.
const _boxEnd = _boxColumn * codeScale;

/// How far in from the code's start a drag down the gutter starts a note:
/// past the box, over the numbers and the signs, in the window's points.
const _gutterEnd = (_boxColumn + _numberColumn + _signColumn) * codeScale;

/// [child], a row of the code, drawn at the code's real size inside the
/// window's zoom ([codeScale]): laid out in its own pixels, in the window's
/// points the list gives its row.
class CodeRealSize extends StatelessWidget {
  const CodeRealSize({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Zoom(factor: codeScale, child: child);
}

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
/// many of its changes show, and, a unit's file in a team's review (S131),
/// the round whose patch it is.
final class CodeHead extends CodeRow {
  const CodeHead(super.file, this.changes, {this.first, this.round});

  final int changes;
  final int? round;

  /// Its first change that shows, whose symbol it names, as no fold stands
  /// above it (A102).
  final ReviewChange? first;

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
    this.next,
  });

  final CodeSide side;
  final int from;
  final int to;
  final int oldFrom;

  /// The change after it, whose symbol it names (A102).
  final ReviewChange? next;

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

/// A generated file folded into one divider (S160): how many lines its
/// one change removes and adds, which a click opens, its lines read then.
final class CodeGenerated extends CodeRow {
  const CodeGenerated(super.file, this.changes);

  final List<ReviewChange> changes;

  /// How many lines it folds.
  int get lines =>
      changes.fold(0, (sum, change) => sum + change.oldCount + change.newCount);

  /// What names it among what the code opened.
  String get key => generatedKeyOf(file);

  @override
  double get height => codeFoldHeight;

  @override
  Object get id => ('generated', file.path);
}

/// What names generated [file]'s divider among what the code opened.
String generatedKeyOf(ReviewFile file) => 'generated:${file.path}';

/// A definition's peek as it opens (A102; page 4's `.peek`): where the name
/// is defined, and its lines from [first] with their tokens by their
/// numbers there, an SDK's definition its one line; whether its file is
/// one of the review's, which Open file shows, and whether its line is in
/// one of the review's changes, which Go to it in this diff goes to.
typedef CodePeekRead = ({
  ReviewDefinition place,
  int first,
  List<String> lines,
  CodeTokens tokens,
  bool inReview,
  bool inDiff,
});

/// A definition's peek under the line that names it, [under], [grown] of
/// the way (motion.md, *The review*: a peek grows from where it was asked
/// and folds back there); one row as tall as it has grown, cut at its
/// foot.
final class CodePeek extends CodeRow {
  const CodePeek(super.file, this.read, this.grown, {required this.under});

  final CodePeekRead read;
  final double grown;
  final Object under;

  /// How tall it stands open.
  double get whole => peekHeightOf(read);

  @override
  double get height => whole * grown;

  @override
  Object get id => ('peek', under);
}

/// The peek's room above and under it (`.peek`'s margin), its head
/// (`.peek-h`), its actions (`.peek-a`), the room under its lines and its
/// foot (`.peek-f`).
const _peekTop = 2.0;
const _peekBottom = 6.0;
const _peekHead = 28.0;
const _peekActions = 36.0;
const _peekLinesFoot = 4.0;
const _peekFoot = 34.0;

/// How tall [read]'s peek stands open: its head, its actions, its lines and
/// its foot, which only Go to it in this diff holds.
double peekHeightOf(CodePeekRead read) =>
    _peekTop +
    _peekHead +
    _peekActions +
    read.lines.length * codeLineHeight +
    _peekLinesFoot +
    (read.inDiff ? _peekFoot : 0) +
    _peekBottom;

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
/// its key, while [growing] grows them open, by its key, of the way. A
/// generated file stands folded into one divider (S160), after its head in
/// a lens, until [unfolded] names it, by its key, and its lines are read;
/// its one change holds its hunks, with a fold where their numbers jump.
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
  ({Object under, CodePeekRead read, double grown})? peek,
}) {
  final rows = <CodeRow>[];
  void foldOf(CodeFold fold) {
    switch ((opened[fold.key], growing)) {
      case (final read?, (final key, final grown))
          when key == fold.key && grown < 1:
        rows.add(CodeOpening(fold.file, fold.linesOf(read), grown));
      case (final read?, _):
        for (final line in fold.linesOf(read)) {
          rows.add(CodeLine(fold.file, null, line, first: false));
        }
      case (null, _):
        rows.add(fold);
    }
  }

  void linesOf(ReviewFile file, ReviewChange change, {double folded = 0}) {
    final lines = change.lines;
    var run = 0;
    int? lastOld;
    int? lastNew;
    for (final (at, line) in lines.indexed) {
      // A generated file's one change holds all its hunks (S160): where
      // their lines' numbers jump, the lines between them fold.
      final jumps =
          (line.newLine != null &&
              lastNew != null &&
              line.newLine! - lastNew > 1) ||
          (line.oldLine != null &&
              lastOld != null &&
              line.oldLine! - lastOld > 1);
      if (jumps) {
        if (_foldBetween(
              file,
              ReviewChange(id: change.id, lines: lines.sublist(run, at)),
              ReviewChange(id: change.id, lines: lines.sublist(at)),
            )
            case final fold?) {
          foldOf(fold);
        }
        run = at;
      }
      rows.add(CodeLine(file, change, line, first: at == 0, folded: folded));
      lastOld = line.oldLine ?? lastOld;
      lastNew = line.newLine ?? lastNew;
    }
  }

  for (final ReviewSection(:file, :changes, :round) in sections) {
    if (heads) {
      rows.add(
        CodeHead(
          file,
          changes.length,
          first: changes.firstOrNull,
          round: round,
        ),
      );
    }
    if (file.generated) {
      final key = generatedKeyOf(file);
      final read = changes.any((change) => change.lines.isNotEmpty);
      switch (growing) {
        // Opening from its divider once its lines are read, as a click on
        // it does.
        case (final growing, final grown)
            when growing == key && grown < 1 && read:
          rows.add(
            CodeOpening(file, [
              for (final change in changes) ...change.lines,
            ], grown),
          );
          continue;
        case _ when !read || !unfolded.contains(key):
          rows.add(CodeGenerated(file, changes));
          continue;
      }
    }
    ReviewChange? before;
    for (final change in changes) {
      if (before != null) {
        if (_foldBetween(file, before, change) case final fold?) {
          foldOf(fold);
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
  return withPeek(rows, peek);
}

/// [rows] with a definition's [peek] under the line that names it, while
/// that stands among them; as they are for none.
List<CodeRow> withPeek(
  List<CodeRow> rows,
  ({Object under, CodePeekRead read, double grown})? peek,
) {
  if (peek == null) return rows;
  final at = rows.indexWhere((row) => row.id == peek.under);
  if (at < 0) return rows;
  return [
    ...rows.take(at + 1),
    CodePeek(rows[at].file, peek.read, peek.grown, under: peek.under),
    ...rows.skip(at + 1),
  ];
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
      next: after,
    );
  }
  if (lastOld != null && firstOld != null && firstOld - lastOld > 1) {
    return CodeFold(
      file,
      side: CodeSide.base,
      from: lastOld + 1,
      to: firstOld - 1,
      oldFrom: lastOld + 1,
      next: after,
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

/// What the code's language reads of it (A102; A129): each file's tokens
/// at both ends and its changes' symbols, as its language's server read
/// them, and the tokens of the lines its folds opened, by their file's path
/// and end; and the same as their grammars read them, at once
/// ([CodeGrammar]), which the server's refine ([refinedBy]).
@immutable
class CodeLanguage {
  const CodeLanguage({
    this.code = const {},
    this.opened = const {},
    this.grammar = const {},
    this.grammarOpened = const {},
  });

  final Map<String, ReviewFileCode> code;
  final Map<(String, CodeSide), CodeTokens> opened;
  final Map<String, ReviewFileCode> grammar;
  final Map<(String, CodeSide), CodeTokens> grammarOpened;

  /// None read yet: the code draws plain.
  static const none = CodeLanguage();

  /// [line]'s tokens in [file], at the end it's noted at: its grammar's,
  /// refined by its language's server's; none for one not read, or of no
  /// grammar and no language.
  List<CodeToken> tokensOf(ReviewFile file, ReviewLine line) {
    final side = sideOf(line);
    final number = numberAt(line, side);
    if (number == null) return const [];
    return refinedBy(
      grammar[file.path]?.at(side, number) ??
          grammarOpened[(file.path, side)]?[number] ??
          const [],
      code[file.path]?.at(side, number) ??
          opened[(file.path, side)]?[number] ??
          const [],
    );
  }

  /// [change]'s enclosing symbol in [file], as `lockUserClock`; none for
  /// one in none, or not read yet.
  String? symbolOf(ReviewFile file, ReviewChange? change) =>
      change == null ? null : code[file.path]?.symbols[change.id];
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
/// base's for a note written on its file's base, its folder's in a chat's
/// work ([Review.endsOf]), the head's else, as the server reads a note's
/// lines at its commit (SPEC §27); none for a note on no lines.
CodeLines? codeLinesOf(PageNote note, Review? review) {
  final lines = reviewLinesOf(note.path);
  if (lines == null) return null;
  final base =
      review != null &&
      note.address.isNotEmpty &&
      note.address == review.endsOf(lines.file).base;
  return (
    file: lines.file,
    first: lines.first,
    last: lines.last,
    side: base ? CodeSide.base : CodeSide.head,
  );
}

/// Whether a lens that keeps [bright] bright fades [row]'s line: one
/// another commit wrote, by its key in its file's folder
/// ([ReviewFile.commitKey]), never a line around the changes (page 4's
/// `f`).
bool fadedIn(Set<String>? bright, CodeLine row) {
  final commit = row.line.commit;
  return bright != null &&
      row.line.kind != ReviewLineKind.context &&
      (commit == null || !bright.contains(row.file.commitKey(commit)));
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
    // Its lines unread, it folds every line of its file.
    case CodeGenerated(:final changes)
        when changes.every((change) => change.lines.isEmpty):
      return true;
    case CodeGenerated(:final changes):
      return changes.any(
        (change) => change.lines.any(
          (line) => switch (numberAt(line, lines.side)) {
            final at? => at >= lines.first && at <= lines.last,
            null => false,
          },
        ),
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
/// front of you, [onStand], or, on a line of no change, as a file read
/// whole in Files (A118), puts the line in front of you, [onLine]. A click
/// on a fold, or on a reviewed change's divider, opens it, [onOpen]. A line at the head is noted there; a line a
/// change removed, at the base.
///
/// With Ctrl held, ⌘ on macOS, the name under the pointer is a link, as an
/// editor shows it (A129): underlined in the link's ink, the pointer a
/// hand, and [onLink] told, so that its definition is read ahead of the
/// click that opens it.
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
    this.onShown,
    this.language = CodeLanguage.none,
    this.onName,
    this.onLink,
    this.onRest,
    this.hoverOf,
    this.peekOf,
    this.onLine,
  });

  /// A click on a line of no change.
  final ValueChanged<CodeLine>? onLine;

  /// Ctrl+click on a name of a line: its definition's peek (A102).
  final void Function(CodeLine row, CodeToken name)? onName;

  /// A name of a line Ctrl+hover shows as a link, which a click would open
  /// with [onName] (A129).
  final void Function(CodeLine row, CodeToken name)? onLink;

  /// Where the pointer rests: a name of a line, which F12 takes to its
  /// definition; none off every name.
  final ValueChanged<({CodeLine row, CodeToken name})?>? onRest;

  /// What a name's language says of it, which resting on it shows.
  final Future<String?> Function(CodeLine row, CodeToken name)? hoverOf;

  /// A definition's peek as the code draws it under its line.
  final Widget Function(CodePeek peek)? peekOf;

  final List<CodeRow> rows;
  final List<double> offsets;

  /// What the code's language reads of it: its tokens and its symbols.
  /// Each row's file's path as the row is built, shown (S161): a review
  /// asks its code then, as the server reads it only for files shown.
  final ValueChanged<String>? onShown;

  final CodeLanguage language;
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

class _ReviewCodeState extends State<ReviewCode> with TickerProviderStateMixin {
  /// Where a drag down the gutter started and where it is, by the rows'
  /// indexes, while it goes.
  int? _from;
  int? _to;

  /// Where the last press went down, which a click on a name reads.
  Offset? _downAt;

  /// The name the pointer rests on, by its row's id, which holds as rows
  /// come and go; what the hover shows once its language answers, and on
  /// which name; what waits the app's hover delay; what puts the hover away
  /// once the pointer has left both the name and it (A102).
  ({Object row, CodeToken name})? _restingOn;
  ({Object row, CodeToken name, String text})? _hover;

  /// Where the hover's name stood when last drawn.
  Rect _hoverAt = Rect.zero;
  Timer? _resting;
  Timer? _leaving;
  final _hoverPortal = OverlayPortalController();
  late final _hoverGrowth = AnimationController(vsync: this);
  late final _hoverGrowing = Motion.curved(_hoverGrowth);

  /// Where the pointer is over the code, while it is; and the name it
  /// shows as a link while Ctrl is held over it, by its row's id (A129).
  Offset? _pointer;
  ({Object row, CodeToken name})? _link;

  /// How far [_link] was shown as it became the link, which it comes on
  /// from; the names shown as links before it, each fading back from as far
  /// as it was shown then; and how far the motion between has gone, their
  /// colours turning over Motion.short (motion.md: what changes moves from
  /// where it was).
  double _linkFrom = 0;
  List<({({Object row, CodeToken name}) link, double from})> _linksFading =
      const [];
  late final _linkShowing = AnimationController(vsync: this, value: 1)
    ..addListener(_linkMoved);
  late final _linkShown = Motion.curved(_linkShowing);

  void _linkMoved() {
    if (mounted) setState(() {});
  }

  /// How far [link] is shown as a link now: [_link] coming on, one fading
  /// back, else none.
  double _shownOf(({Object row, CodeToken name})? link) {
    if (link == null) return 0;
    final moved = _linkShown.value;
    if (_sameName(link, _link)) return _linkFrom + (1 - _linkFrom) * moved;
    for (final fading in _linksFading) {
      if (_sameName(link, fading.link)) return fading.from * (1 - moved);
    }
    return 0;
  }

  /// [link] shows as the link from now on, coming on from as far as it's
  /// shown, as the one before it, and those still fading, fade back from
  /// where they are.
  void _showLink(({Object row, CodeToken name})? link) {
    final from = _shownOf(link);
    final fading = [
      for (final was in [?_link, for (final each in _linksFading) each.link])
        if (!_sameName(was, link) && _shownOf(was) > 0)
          (link: was, from: _shownOf(was)),
    ];
    _link = link;
    _linkFrom = from;
    _linksFading = fading;
    unawaited(_linkShowing.forward(from: 0));
  }

  /// The links [row]'s line shows, each as far as it's shown.
  List<CodeLinkShown> _linksOf(CodeLine row) => [
    if (_link case final link? when link.row == row.id)
      (name: link.name, shown: _shownOf(link)),
    for (final fading in _linksFading)
      if (fading.link.row == row.id)
        (name: fading.link.name, shown: _shownOf(fading.link)),
  ];

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_scrolled);
    HardwareKeyboard.instance.addHandler(_keyed);
  }

  @override
  void didUpdateWidget(ReviewCode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scroll != widget.scroll) {
      oldWidget.scroll.removeListener(_scrolled);
      widget.scroll.addListener(_scrolled);
    }
    // What the code reads of its names may have changed under a pointer
    // held still with Ctrl down, as its language's tokens come: the link
    // follows, as this build draws it, and is read ahead once it's drawn.
    final link = _linkFor(_pointer);
    if (_sameName(link?.link, _link)) {
      // The same name, read as another kind: it stays as far as it's shown.
      _link = link?.link;
    } else {
      _showLink(link?.link);
      if (link != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _link == link.link) {
            widget.onLink?.call(link.row, link.link.name);
          }
        });
      }
    }
  }

  /// Whether [a] and [b] are the same name on the same row, of whatever
  /// kind each reads it as.
  static bool _sameName(
    ({Object row, CodeToken name})? a,
    ({Object row, CodeToken name})? b,
  ) =>
      a?.row == b?.row &&
      a?.name.start == b?.name.start &&
      a?.name.length == b?.name.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hoverGrowth.duration = Motion.of(context).short;
    _linkShowing.duration = Motion.of(context).short;
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_scrolled);
    HardwareKeyboard.instance.removeHandler(_keyed);
    _resting?.cancel();
    _leaving?.cancel();
    _hoverGrowing.dispose();
    _hoverGrowth.dispose();
    _linkShown.dispose();
    _linkShowing.dispose();
    super.dispose();
  }

  /// The code moved under the pointer: the hover folds away, following its
  /// name as it goes, and what the pointer rests on is read again as it
  /// moves.
  void _scrolled() {
    _linkAt(_pointer);
    if (_restingOn == null && _hover == null) return;
    _restOn(null);
    _putHoverAway();
    if (_hover != null) setState(() {});
  }

  /// Ctrl went down or up, ⌘ on macOS: the name under the pointer shows as
  /// a link, or no longer does.
  bool _keyed(KeyEvent event) {
    if (isPrimary(event.logicalKey)) _linkAt(_pointer);
    return false;
  }

  /// The name at [at], by its row's id, and its line, while Ctrl is held
  /// there; none off every name, or with Ctrl up.
  ({CodeLine row, ({Object row, CodeToken name}) link})? _linkFor(Offset? at) {
    if (at == null || !primaryHeld() || widget.onName == null) return null;
    final index = _rowAt(at.dy);
    final row = index == null ? null : widget.rows[index];
    if (row is! CodeLine) return null;
    final name = _nameAt(row, at.dx);
    return name == null ? null : (row: row, link: (row: row.id, name: name));
  }

  /// The name at [at] shows as a link while Ctrl is held, and its
  /// definition is read ahead; none off every name, or with Ctrl up.
  void _linkAt(Offset? at) {
    if (!mounted) return;
    final link = _linkFor(at);
    if (_sameName(link?.link, _link)) return;
    setState(() => _showLink(link?.link));
    if (link != null) widget.onLink?.call(link.row, link.link.name);
  }

  /// [row]'s text laid out as it's drawn, to tell where a point of it is.
  TextPainter _painterOf(CodeLine row) => TextPainter(
    text: TextSpan(
      text: row.line.text,
      style: codeLineStyle(Palette.of(context)),
    ),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();

  /// The name of [row]'s line [x] across the code is on; none off its text,
  /// or off every name.
  CodeToken? _nameAt(CodeLine row, double x) {
    final tokens = widget.language.tokensOf(row.file, row.line);
    if (!tokens.any((token) => token.kind.isName)) return null;
    // Across the line's text, in its own pixels.
    final along = (x - _gutterEnd) / codeScale;
    if (along < 0) return null;
    final painter = _painterOf(row);
    try {
      if (along >= painter.width) return null;
      var at = painter.getPositionForOffset(Offset(along, codeLinePixels / 2));
      // The code unit the point is over, not the caret nearest it.
      if (painter.getOffsetForCaret(at, Rect.zero).dx > along) {
        at = TextPosition(offset: at.offset - 1);
      }
      return at.offset < 0 ? null : nameAt(tokens, at.offset);
    } finally {
      painter.dispose();
    }
  }

  /// Where [name] of the line at row [index] stands in the code, as it's
  /// scrolled.
  Rect _rectOf(int index, CodeToken name) {
    final row = widget.rows[index] as CodeLine;
    final painter = _painterOf(row);
    final from = painter.getOffsetForCaret(
      TextPosition(offset: name.start),
      Rect.zero,
    );
    final to = painter.getOffsetForCaret(
      TextPosition(offset: name.end),
      Rect.zero,
    );
    painter.dispose();
    final top =
        widget.offsets[index] -
        (widget.scroll.hasClients ? widget.scroll.offset : 0);
    return Rect.fromLTRB(
      _gutterEnd + from.dx * codeScale,
      top,
      _gutterEnd + to.dx * codeScale,
      top + codeLineHeight,
    );
  }

  void _hovered(PointerHoverEvent event) {
    _pointer = event.localPosition;
    final at = _rowAt(event.localPosition.dy);
    final row = at == null ? null : widget.rows[at];
    final name = row is CodeLine ? _nameAt(row, event.localPosition.dx) : null;
    _restOn(name == null || row == null ? null : (row: row.id, name: name));
    _linkAt(_pointer);
  }

  /// The pointer left the code: no name rests under it, and none is a link.
  void _left(PointerExitEvent event) {
    _pointer = null;
    _restOn(null);
    _linkAt(null);
  }

  /// The line the code shows as row [id]; none once it's gone, as when its
  /// change folded.
  CodeLine? _shownLine(Object id) =>
      switch (widget.rows.where((row) => row.id == id).firstOrNull) {
        final CodeLine line => line,
        _ => null,
      };

  /// The pointer comes to rest on [on], or off every name: after the app's
  /// hover delay, its language's words on it show under it, and the hover
  /// on another name goes; off it, the hover goes once the pointer hasn't
  /// crossed into it.
  void _restOn(({Object row, CodeToken name})? on) {
    if (on == _restingOn) return;
    _restingOn = on;
    _resting?.cancel();
    final row = on == null ? null : _shownLine(on.row);
    widget.onRest?.call(row == null ? null : (row: row, name: on!.name));
    if (on == null) return _leaveHover();
    if (_hover case final hover?) {
      // Back on the name the hover is on: it stays, as it was.
      if (hover.row == on.row && hover.name == on.name) return _keepHover();
      _putHoverAway();
    }
    final hoverOf = widget.hoverOf;
    if (hoverOf == null || row == null) return;
    _resting = Timer(Motion.hoverDelay, () async {
      final String? said;
      try {
        said = await hoverOf(row, on.name);
      } catch (_) {
        return;
      }
      // Its answer comes for the name still rested on, on a line the code
      // still shows.
      if (!mounted ||
          _restingOn != on ||
          _shownLine(on.row) == null ||
          said == null ||
          said.trim().isEmpty) {
        return;
      }
      _leaving?.cancel();
      setState(() => _hover = (row: on.row, name: on.name, text: said!));
      _hoverPortal.show();
      unawaited(_hoverGrowth.forward(from: 0));
    });
  }

  /// The pointer came back to the hover or to its name before it went: it
  /// stays, growing back whole if it was folding away.
  void _keepHover() {
    _leaving?.cancel();
    if (_hover == null) return;
    if (_hoverGrowth.status == AnimationStatus.reverse) {
      unawaited(_hoverGrowth.forward());
    }
  }

  /// The pointer left the name: the hover goes after a moment, unless the
  /// pointer crossed into it, as a tip's does.
  void _leaveHover() {
    _leaving?.cancel();
    if (_hover == null) return;
    _leaving = Timer(_leaveAfter, _putHoverAway);
  }

  /// How long the hover waits once the pointer leaves it or its name, as a
  /// tip does ([Popover]'s), so that it can cross between them.
  static const _leaveAfter = Duration(milliseconds: 100);

  /// Folds the hover back into its name, as what floats does (motion.md),
  /// then takes it away, unless it came again meanwhile.
  void _putHoverAway() {
    _leaving?.cancel();
    if (_hover == null || _hoverGrowth.status == AnimationStatus.reverse) {
      return;
    }
    _hoverGrowth.reverse().whenCompleteOrCancel(() {
      if (!mounted || _hoverGrowth.status != AnimationStatus.dismissed) {
        return;
      }
      _hoverPortal.hide();
      setState(() => _hover = null);
    });
  }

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
    _downAt = event.localPosition;
    if (event.buttons != kPrimaryButton) return;
    final x = event.localPosition.dx;
    if (x < _boxEnd || x >= _gutterEnd) return;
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
    // Ctrl+click on a name, ⌘-click on macOS, goes to its definition, as
    // an editor's go to definition does; anywhere else on the line it
    // starts a note.
    if (primaryHeld() && widget.onName != null && _downAt != null) {
      if (_nameAt(row, _downAt!.dx) case final name?) {
        return widget.onName!(row, name);
      }
    }
    if (isIn(row, widget.ringed)) return widget.onRinged?.call();
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    if ((widget.noting || primaryHeld()) && number != null) {
      return widget.onNote((
        file: pathAt(row.file, side),
        first: number,
        last: number,
        side: side,
      ));
    }
    if (row.change case final change?) return widget.onStand(change);
    widget.onLine?.call(row);
  }

  /// [row]'s line as the code draws it, its change's marks, the lens's
  /// fade, the ring and the lines a note takes on it, at real size.
  Widget _lineOf(CodeLine row, CodeLines? taken) {
    final change = row.change;
    return CodeRealSize(
      child: ReviewLineRow(
        row: row,
        marked: change != null && widget.marked.contains(change.id),
        faded: fadedIn(widget.bright, row),
        front: change != null && widget.front == change.id,
        ringed: isIn(row, widget.ringed),
        taken: isIn(row, taken),
        tokens: widget.language.tokensOf(row.file, row.line),
        links: _linksOf(row),
        onMark: (marked) {
          if (change != null) widget.onMark(change, marked);
        },
        onTap: () => _tap(row),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final from = _from, to = _to;
    final dragged = from == null || to == null ? null : _linesOf(from, to);
    final taken = dragged ?? widget.taken;
    final rows = widget.rows;
    final places = {for (final (at, row) in rows.indexed) row.id: at};
    // The name the hover is on, found by its row as rows come and go.
    final hover = _hover;
    final hoverRow = hover == null ? null : places[hover.row];
    final hoverAt = hover == null
        ? Rect.zero
        : hoverRow == null
        // Its line gone, it folds away where it stood.
        ? _hoverAt
        : _rectOf(hoverRow, hover.name);
    _hoverAt = hoverAt;
    // Its line gone, as when its change folded, it goes too.
    if (hover != null && hoverRow == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _putHoverAway());
    }
    return Semantics(
      container: true,
      label: "The review's code",
      child: Listener(
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _cancel,
        child: MouseRegion(
          onHover: _hovered,
          onExit: _left,
          // A name shown as a link takes a link's hand, as an editor's
          // does (A129).
          cursor: _link == null ? MouseCursor.defer : SystemMouseCursors.click,
          child: Stack(
            children: [
              Unselected(
                child: ListView.builder(
                  controller: widget.scroll,
                  padding: const EdgeInsets.only(
                    top: codeTop,
                    bottom: codeFoot,
                  ),
                  itemCount: rows.length,
                  itemExtentBuilder: (index, _) =>
                      index < rows.length ? rows[index].height : null,
                  // Each row's element follows it as rows above it come and
                  // go.
                  findChildIndexCallback: (key) =>
                      key is ValueKey<Object> ? places[key.value] : null,
                  itemBuilder: (context, index) {
                    widget.onShown?.call(rows[index].file.path);
                    return KeyedSubtree(
                      key: ValueKey<Object>(rows[index].id),
                      child: _drawnRow(rows[index], taken),
                    );
                  },
                ),
              ),
              // The name the hover is on, which it floats under (A102).
              Positioned.fromRect(
                rect: hoverAt,
                child: Floating(
                  controller: _hoverPortal,
                  place: const FloatBelow(gap: 4),
                  growth: _hoverGrowing,
                  floating: (context) => MouseRegion(
                    onEnter: (_) => _keepHover(),
                    onExit: (_) => _leaveHover(),
                    child: ReviewHover(hover?.text ?? ''),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// [row] as the code draws it, [taken] the lines a new note takes.
  Widget _drawnRow(CodeRow row, CodeLines? taken) => switch (row) {
    // Growing from under its line, cut at its foot.
    final CodePeek peek => ClipRect(
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: 0,
        maxHeight: peek.whole,
        child: widget.peekOf?.call(peek) ?? const SizedBox.shrink(),
      ),
    ),
    final CodeHead head => CodeRealSize(
      child: ReviewHeadRow(
        head,
        symbol: widget.language.symbolOf(head.file, head.first),
      ),
    ),
    final CodeFold fold => CodeRealSize(
      child: ReviewFoldRow(
        fold,
        symbol: widget.language.symbolOf(fold.file, fold.next),
        onOpen: () => widget.onOpen(fold),
      ),
    ),
    final CodeReviewed reviewed => CodeRealSize(
      child: ReviewFoldRow(
        reviewed,
        symbol: widget.language.symbolOf(reviewed.file, reviewed.change),
        onOpen: () => widget.onOpen(reviewed),
      ),
    ),
    final CodeGenerated generated => ReviewFoldRow(
      generated,
      onOpen: () => widget.onOpen(generated),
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
              child: CodeRealSize(
                child: ReviewFoldRow(
                  CodeReviewed(row.file, change),
                  symbol: widget.language.symbolOf(row.file, change),
                  onOpen: () {},
                ),
              ),
            ),
          ),
      ],
    ),
  };
}

/// A file's head in a lens (`.sec-h`): its name, bold in the code's font,
/// and how many of its changes show; a unit's file in a team's review, by
/// its path in its own repository, not the review's key, with the round
/// whose patch it is (S131; round 3's `.sec-h`).
class ReviewHeadRow extends StatelessWidget {
  const ReviewHeadRow(this.head, {super.key, this.symbol});

  final CodeHead head;

  /// Its first change's symbol, once its language read it (A102).
  final String? symbol;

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
              head.round == null
                  ? head.file.path
                  : head.file.folderPath ?? head.file.path,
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
            [
              changesLabel(head.changes),
              if (head.round case final round?) "round $round's patch",
            ].join(' · '),
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          ),
          if (symbol case final symbol?) Flexible(child: CodeSymbol(symbol)),
        ],
      ),
    );
  }
}

/// A change's enclosing symbol (page 4's `.fold b.mono`), as
/// `lockUserClock`: in the code's type, its weight, the second ink.
class CodeSymbol extends StatelessWidget {
  const CodeSymbol(this.symbol, {super.key});

  final String symbol;

  @override
  Widget build(BuildContext context) => Text(
    symbol,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 11.5,
      fontWeight: FontWeight.w500,
      color: Palette.of(context).ink2,
    ),
  );
}

/// How many changes [count] is, as `3 changes`.
String changesLabel(int count) => '$count ${count == 1 ? 'change' : 'changes'}';

/// The lines between two changes, folded (`.fold`), or a change you
/// reviewed, folded into its divider (page 4's `4 lines, reviewed`): its
/// chevron and how many, on the surface; a click opens it, [onOpen].
class ReviewFoldRow extends StatelessWidget {
  const ReviewFoldRow(
    this.fold, {
    super.key,
    required this.onOpen,
    this.symbol,
  });

  /// A [CodeFold], a [CodeReviewed] or a [CodeGenerated].
  final CodeRow fold;
  final VoidCallback onOpen;

  /// The symbol of its change, a reviewed change's own, before its count,
  /// as page 4 draws it, or the change after a fold's, after its count
  /// (A102); none until its language read it.
  final String? symbol;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (count, reviewed) = switch (fold) {
      CodeFold(:final lines) => (lines, false),
      CodeReviewed(:final lines) => (lines, true),
      CodeGenerated(:final lines) => (lines, false),
      _ => (0, false),
    };
    final words = [
      '$count ${count == 1 ? 'line' : 'lines'}',
      if (reviewed) 'reviewed',
      if (fold is CodeGenerated) 'generated',
    ].join(', ');
    final symbol = this.symbol;
    return Semantics(
      button: true,
      label: switch (symbol) {
        null => words,
        _ when reviewed => '$symbol, $words',
        _ => '$words, $symbol',
      },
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
                if (reviewed && symbol != null)
                  Flexible(child: CodeSymbol(symbol)),
                Text(
                  words,
                  style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
                ),
                if (!reviewed && symbol != null)
                  Flexible(child: CodeSymbol(symbol)),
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
    this.tokens = const [],
    this.links = const [],
  });

  final CodeLine row;
  final bool marked;
  final bool faded;
  final bool front;
  final bool ringed;
  final bool taken;
  final ValueChanged<bool> onMark;
  final VoidCallback onTap;

  /// Its text's tokens, which draw it highlighted (A102); none draws it
  /// plain.
  final List<CodeToken> tokens;

  /// The names of it Ctrl+hover shows as links (A129), each as far as it's
  /// shown.
  final List<CodeLinkShown> links;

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
            height: codeLinePixels,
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
              child: Text.rich(
                codeSpan(
                  line.text.isEmpty ? ' ' : line.text,
                  tokens,
                  codeLineStyle(palette),
                  palette,
                  links: links,
                ),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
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

/// A desktop line's text (`.cl .t`): the code's type at the first design's 12.5, on
/// a line's height, in code's own ink, as VS Code draws code (A129), in a
/// line's own pixels ([CodeRealSize]).
TextStyle codeLineStyle(Palette palette) => TextStyle(
  fontFamily: Fonts.code,
  fontSize: codeTypeSize,
  height: codeLinePixels / codeTypeSize,
  color: palette.codeInks.ink,
);

/// The code's type size, in a line's own pixels (the first design's `.code`).
const codeTypeSize = 12.5;

/// A definition's peek under the line that names it (A102; page 4's
/// `.peek`): Definition, its file and line, and `this repo` for one of the
/// review's repository; its actions, Open file for one of the review's
/// files and Close; its lines, its own on the accent's soft ground; and
/// Go to it in this diff, at its foot, for a line one of the changes shows.
/// A card on the surface, outlined and raised, in from the code's left by
/// its boxes' column.
class ReviewPeek extends StatelessWidget {
  const ReviewPeek(
    this.read, {
    super.key,
    required this.onClose,
    this.onOpenFile,
    this.onGoTo,
  });

  final CodePeekRead read;
  final VoidCallback onClose;
  final VoidCallback? onOpenFile;
  final VoidCallback? onGoTo;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final place = read.place;
    final onGoTo = this.onGoTo;
    return Padding(
      padding: const EdgeInsets.fromLTRB(_boxEnd, _peekTop, 12, _peekBottom),
      child: Semantics(
        container: true,
        label: 'Definition',
        explicitChildNodes: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(color: palette.line),
            boxShadow: Shadows.float(Theme.of(context).brightness),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Radii.card),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: _peekHead,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      spacing: 8,
                      children: [
                        Text(
                          'Definition',
                          style: TextStyle(
                            fontSize: FontSizes.s,
                            fontWeight: FontWeight.w600,
                            color: palette.ink,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            '${place.path}:${place.line}',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: Fonts.mono,
                              fontSize: 11.5,
                              color: palette.ink2,
                            ),
                          ),
                        ),
                        if (placeInRepository(place))
                          Text(
                            'this repo',
                            style: TextStyle(
                              fontSize: FontSizes.s,
                              color: palette.ink3,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  height: _peekActions,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                    child: Row(
                      spacing: 4,
                      children: [
                        if (onOpenFile case final onOpenFile?)
                          Button(
                            label: 'Open file',
                            look: ButtonLook.ghost,
                            small: true,
                            onPressed: onOpenFile,
                          ),
                        Button(
                          label: 'Close',
                          look: ButtonLook.ghost,
                          small: true,
                          onPressed: onClose,
                        ),
                      ],
                    ),
                  ),
                ),
                for (final (at, line) in read.lines.indexed)
                  ReviewPeekLine(
                    number: read.first + at,
                    text: line,
                    tokens: read.tokens[read.first + at] ?? const [],
                    defined: read.first + at == place.line,
                  ),
                const SizedBox(height: _peekLinesFoot),
                if (read.inDiff && onGoTo != null)
                  Container(
                    height: _peekFoot,
                    padding: const EdgeInsets.fromLTRB(12, 7, 12, 10),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      border: PixelBorder.of(
                        context,
                        top: BorderSide(color: palette.line),
                      ),
                    ),
                    child: HeadLink(
                      label: 'Go to it in this diff',
                      onPressed: onGoTo,
                      child: Text(
                        'Go to it in this diff',
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          color: palette.ink2,
                          decoration: TextDecoration.underline,
                          decorationColor: palette.accent,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A line of a definition's peek (`.peek .cl`): its number, then its text,
/// highlighted as the code's; the definition's own on the accent's soft
/// ground (`.cl.at`). Not the code's [ReviewLineRow]: it has no change's
/// box, no sign and no ground of a change, and its number stands in the
/// peek's narrower column.
class ReviewPeekLine extends StatelessWidget {
  const ReviewPeekLine({
    super.key,
    required this.number,
    required this.text,
    required this.tokens,
    required this.defined,
  });

  final int number;
  final String text;
  final List<CodeToken> tokens;
  final bool defined;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      selected: defined,
      child: Container(
        height: codeLineHeight,
        color: defined ? palette.accentSoft : null,
        child: CodeRealSize(
          child: Row(
            children: [
              const SizedBox(width: 6),
              SizedBox(
                width: 40,
                child: Text(
                  '$number',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontFamily: Fonts.code,
                    fontSize: 11.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: defined ? palette.ink : palette.ink3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  codeSpan(
                    text.isEmpty ? ' ' : text,
                    tokens,
                    codeLineStyle(palette),
                    palette,
                  ),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a name's language says of it, under it as the pointer rests on it
/// (A102): its Markdown drawn as a message's is, on a card like the
/// peek's, no wider than [_widest], and no taller than the room under its
/// name, scrolling what's longer.
class ReviewHover extends StatelessWidget {
  const ReviewHover(this.text, {super.key});

  final String text;

  static const _widest = 480.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      container: true,
      label: 'Hover',
      explicitChildNodes: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _widest),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(color: palette.line),
            boxShadow: Shadows.float(Theme.of(context).brightness),
          ),
          // As long as the room under its name lets it be, what's longer
          // scrolling.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MessageText(text),
                // F12 opens its definition, as Ctrl+click does (A102;
                // navigation.md, *Doors, menus and keys*, rule 5).
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Its definition (${keyName(Keys.definition)})',
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      color: palette.ink3,
                    ),
                  ),
                ),
              ],
            ),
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
/// On the phone, it takes a finger's touch around it (A103).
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
    child: TouchTarget(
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
    ),
  );
}

/// The phone's code (A103; page 4's and round 2's `.pcode`): each line under
/// its 66-point gutter, its number and its sign, a change's box at the
/// gutter's start on its first line, and its text wrapped under its own
/// indent; a file's head in a lens, and the folds between changes, as the
/// desktop's. A reviewed change fades and folds into its divider, which a
/// tap opens again, and a lens fades the lines other commits wrote, as the
/// desktop's do. The lines of your threads, [notes], are ringed in the
/// gutter, and a tap on them opens their thread, [onThread]; a long press
/// on a line starts a note on it, [onNote], at the head, or at the base
/// for a line a change removed, its lines on the accent's soft ground while
/// it's written, [taken].
class ReviewPhoneCode extends StatelessWidget {
  const ReviewPhoneCode({
    super.key,
    required this.rows,
    required this.scroll,
    required this.marked,
    required this.notes,
    required this.onMark,
    required this.onNote,
    required this.onThread,
    required this.onOpen,
    this.bright,
    this.taken,
    this.list,
    this.onShown,
    this.language = CodeLanguage.none,
  });

  /// What the code's language reads of it: its tokens and its symbols, as
  /// the desktop's code takes them.
  final CodeLanguage language;

  /// Each row's file's path as the row is built, shown (S161): a review
  /// asks its code then, as the server reads it only for files shown.
  final ValueChanged<String>? onShown;

  final List<CodeRow> rows;
  final ScrollController scroll;

  /// What takes the code to a row, built or not.
  final ListController? list;

  final Set<String> marked;
  final Set<String>? bright;
  final List<({String note, CodeLines lines})> notes;
  final CodeLines? taken;
  final void Function(ReviewChange change, bool marked) onMark;
  final ValueChanged<CodeLines> onNote;
  final ValueChanged<String> onThread;
  final ValueChanged<CodeRow> onOpen;

  /// The gutter's width, and its sign's (`.pcode .cl`, `.g`).
  static const gutter = 66.0;
  static const _sign = 16.0;

  /// The code's type and its line's height (`.pcode`).
  static const _size = 12.5;

  /// How tall a fold is on the phone, which draws its code at the phone's
  /// own size, not the desktop's real size (L204).
  static const _foldHeight = 26.0;
  static const _lineHeight = 19.0;

  /// The thread of yours on [row]'s line, the first of them; none for none.
  String? _threadOn(CodeLine row) =>
      notes.where((each) => isIn(row, each.lines)).firstOrNull?.note;

  Widget _lineOf(CodeLine row, double indent) => ReviewPhoneLine(
    row: row,
    tokens: language.tokensOf(row.file, row.line),
    marked: row.change != null && marked.contains(row.change!.id),
    faded: fadedIn(bright, row),
    thread: _threadOn(row),
    taken: isIn(row, taken),
    indent: indent,
    onMark: (marked) {
      if (row.change case final change?) onMark(change, marked);
    },
    onThread: onThread,
    onNote: onNote,
  );

  @override
  Widget build(BuildContext context) {
    // A space of the code's type, which the indent of a wrapped line is
    // measured in (`1ch`).
    final space = TextPainter(
      text: const TextSpan(
        text: ' ',
        style: TextStyle(fontFamily: Fonts.code, fontSize: _size),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final indent = space.width;
    space.dispose();
    final places = {for (final (at, row) in rows.indexed) row.id: at};
    return Semantics(
      container: true,
      label: "The review's code",
      child: Unselected(
        // positioned_sliver_list's list, as the thread's, so that the code
        // goes to a row it hasn't built, whatever the heights above it.
        child: SuperListView.builder(
          controller: scroll,
          listController: list,
          padding: const EdgeInsets.only(top: 4, bottom: 24),
          itemCount: rows.length,
          // Each row's element follows it as rows above it come and go.
          findChildIndexCallback: (key) =>
              key is ValueKey<Object> ? places[key.value] : null,
          itemBuilder: (context, index) {
            onShown?.call(rows[index].file.path);
            return KeyedSubtree(
              key: ValueKey<Object>(rows[index].id),
              child: _drawnRow(rows[index], indent),
            );
          },
        ),
      ),
    );
  }

  /// [row] as the phone's code draws it, [indent] a space of its type.
  Widget _drawnRow(CodeRow row, double indent) => switch (row) {
    CodePeek() => const SizedBox.shrink(),
    final CodeHead head => ReviewHeadRow(
      head,
      symbol: language.symbolOf(head.file, head.first),
    ),
    final CodeFold fold => SizedBox(
      height: _foldHeight,
      child: ReviewFoldRow(
        fold,
        symbol: language.symbolOf(fold.file, fold.next),
        onOpen: () => onOpen(fold),
      ),
    ),
    final CodeReviewed reviewed => SizedBox(
      height: _foldHeight,
      child: ReviewFoldRow(
        reviewed,
        symbol: language.symbolOf(reviewed.file, reviewed.change),
        onOpen: () => onOpen(reviewed),
      ),
    ),
    final CodeGenerated generated => SizedBox(
      height: codeFoldHeight,
      child: ReviewFoldRow(generated, onOpen: () => onOpen(generated)),
    ),
    // Growing open from its divider's height to its lines' whole height,
    // its lines from its top, cut at its foot, as the desktop's grows.
    final CodeOpening opening => _Toward(
      height: _foldHeight,
      toward: 1 - opening.grown,
      child: Column(
        children: [
          for (final (at, line) in opening.lines.indexed)
            _lineOf(
              CodeLine(
                opening.file,
                opening.change,
                line,
                first: opening.change != null && at == 0,
              ),
              indent,
            ),
        ],
      ),
    ),
    // A line stands in one way, folding or not, so that what it draws
    // keeps its own fades as its change folds into its divider: its first
    // line from its own height to the divider's as the divider fades in
    // over it, the others down to none under it, each gliding between the
    // two so that the code below glides up to its rest.
    final CodeLine row => _Toward(
      height: row.first ? _foldHeight : 0,
      toward: row.folded,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _lineOf(row, indent),
          if (row case CodeLine(first: true, folded: > 0, :final change?))
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: _foldHeight,
              child: Opacity(
                opacity: row.folded,
                child: ReviewFoldRow(
                  CodeReviewed(row.file, change),
                  symbol: language.symbolOf(row.file, change),
                  onOpen: () {},
                ),
              ),
            ),
        ],
      ),
    ),
  };
}

/// Its child laid out whole, from its top, as tall as it is at [toward] 0
/// and [height] tall at 1, gliding between the two in between, and cut at
/// its foot: how the phone's code, whose lines wrap to any height, grows
/// a fold's lines open from its divider and folds a reviewed change's
/// lines into theirs (motion.md, *The review*).
class _Toward extends SingleChildRenderObjectWidget {
  const _Toward({
    required this.height,
    required this.toward,
    required Widget super.child,
  });

  final double height;
  final double toward;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderToward(height, toward);

  @override
  void updateRenderObject(BuildContext context, _RenderToward renderObject) =>
      renderObject
        ..height = height
        ..toward = toward;
}

class _RenderToward extends RenderProxyBox {
  _RenderToward(this._height, this._toward);

  double _height;
  set height(double value) {
    if (value == _height) return;
    _height = value;
    markNeedsLayout();
  }

  double _toward;
  set toward(double value) {
    if (value == _toward) return;
    _toward = value;
    markNeedsLayout();
  }

  /// How tall its child stands, laid out whole.
  double _whole = 0;

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.constrain(Size(constraints.maxWidth, _height));
      return;
    }
    child.layout(
      BoxConstraints.tightFor(width: constraints.maxWidth),
      parentUsesSize: true,
    );
    _whole = child.size.height;
    size = constraints.constrain(
      Size(constraints.maxWidth, _whole + (_height - _whole) * _toward),
    );
  }

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    if (_toward == 0) {
      _clip.layer = null;
      return context.paintChild(child!, offset);
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      size.contains(position) &&
      super.hitTestChildren(result, position: position);

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

/// A line of the phone's code (`.pcode .cl`): its gutter, the change's box
/// on its first line, its number and its sign, ringed while it's one of a
/// thread's lines (`.rng`); its text wrapped under its indent ([indent] a
/// space); on an added or a removed line's ground.
class ReviewPhoneLine extends StatelessWidget {
  const ReviewPhoneLine({
    super.key,
    required this.row,
    required this.marked,
    required this.faded,
    required this.thread,
    required this.taken,
    required this.indent,
    required this.onMark,
    required this.onThread,
    required this.onNote,
    this.tokens = const [],
  });

  final CodeLine row;
  final bool marked;
  final bool faded;
  final String? thread;
  final bool taken;
  final double indent;

  /// Its text's tokens, which draw it highlighted, as the desktop's line
  /// (A102); none draws it plain.
  final List<CodeToken> tokens;
  final ValueChanged<bool> onMark;
  final ValueChanged<String> onThread;
  final ValueChanged<CodeLines> onNote;

  /// A reviewed change's lines fade, but for its box, as it's marked and
  /// back as the mark is taken back, as the desktop's do.
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: marked ? ReviewLineRow.reviewedLight : 1),
    duration: Motion.of(context).short,
    curve: Motion.curve,
    builder: (context, done, _) => _drawn(context, done),
  );

  Widget _drawn(BuildContext context, double done) {
    final palette = Palette.of(context);
    final line = row.line;
    final text = line.text.trimLeft();
    final spaces = line.text.length - text.length;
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
    final thread = this.thread;
    final side = sideOf(line);
    final number = numberAt(line, side);
    final gutter = Container(
      width: ReviewPhoneCode.gutter,
      height: ReviewPhoneCode._lineHeight,
      padding: const EdgeInsets.only(left: 4),
      child: Row(
        children: [
          if (row.first)
            _MarkBox(marked: marked, onMark: onMark)
          else
            const SizedBox(width: 13),
          Expanded(
            child: Opacity(
              opacity: done,
              child: Text(
                '${line.number ?? ''}',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontFamily: Fonts.code,
                  fontSize: 11.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: palette.ink3,
                ),
              ),
            ),
          ),
          SizedBox(
            width: ReviewPhoneCode._sign,
            child: Opacity(
              opacity: done,
              child: Text(
                sign.$1,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: Fonts.code,
                  fontSize: 11.5,
                  color: sign.$2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: thread == null ? null : () => onThread(thread),
      onLongPress: number == null
          ? null
          : () => onNote((
              file: pathAt(row.file, side),
              first: number,
              last: number,
              side: side,
            )),
      child: Opacity(
        // A lens's other lines (`.cl.fade`).
        opacity: faded ? .3 : 1,
        child: Container(
          color: ground,
          child: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  gutter,
                  Expanded(
                    child: Opacity(
                      opacity: done,
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: spaces * indent,
                          right: 12,
                        ),
                        child: Text.rich(
                          codeSpan(
                            text.isEmpty ? ' ' : line.text,
                            tokens,
                            TextStyle(
                              fontFamily: Fonts.code,
                              fontSize: ReviewPhoneCode._size,
                              height:
                                  ReviewPhoneCode._lineHeight /
                                  ReviewPhoneCode._size,
                              color: palette.codeInks.ink,
                            ),
                            palette,
                            // Under its own indent, past its spaces.
                            from: text.isEmpty ? 0 : spaces,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // The lines of a thread of yours, down all their wrapped
              // height (`.pcode .cl.rng > .g`).
              if (thread != null)
                Positioned(
                  left: ReviewPhoneCode.gutter - 2,
                  top: 0,
                  bottom: 0,
                  width: 2,
                  child: ColoredBox(color: palette.ink3),
                ),
            ],
          ),
        ),
      ),
    );
  }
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
            Tip(
              tip: 'The change before',
              child: IconButtonGhost(
                glyph: Glyphs.back,
                label: 'The change before',
                onPressed: () => onStep(-1),
              ),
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
            Tip(
              tip: 'The change after',
              child: IconButtonGhost(
                glyph: Glyphs.forward,
                label: 'The change after',
                onPressed: () => onStep(1),
              ),
            ),
            Container(
              width: 1,
              height: 18,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              color: palette.line2,
            ),
            // Its tip names Space, which does it from the code (A112).
            Tip(
              tip: 'Mark and go to the next',
              keys: Keys.markAndGo,
              child: compact
                  ? IconButtonGhost(
                      glyph: Glyphs.check,
                      label: 'Mark and go to the next',
                      color: palette.accent,
                      onPressed: onMarkAndGo,
                    )
                  : Button(
                      label: 'Mark and go to the next',
                      look: ButtonLook.primary,
                      onPressed: onMarkAndGo,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
