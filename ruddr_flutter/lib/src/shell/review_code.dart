import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:positioned_sliver_list/positioned_sliver_list.dart';

import '../shell.dart' show Shell;
import '../model/code_grammar.dart';
import '../model/highlight.dart';
import '../model/page.dart';
import '../model/review.dart';
import '../theme/highlight.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/floating.dart';
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import '../widgets/touch_target.dart';
import '../widgets/unselected.dart';
import '../widgets/view_swap.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/tip.dart';
import '../widgets/zoom.dart';
import 'code_layout.dart';
import 'code_peek.dart';
import 'decision_view.dart' show ChoiceMark;
import 'message_text.dart';
import 'on_its_way.dart' show OnItsWayLine, ViewFailed, useOnItsWay;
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

  /// What its height moves by, as it grows or folds (A133): its own motion
  /// alone, which the code follows with no build; none for a row that
  /// stands still.
  Iterable<Animation<double>> get motions => const [];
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

/// Lines growing open from their divider as [growth] goes (motion.md, *The
/// review*: lines shown from a divider open downward from it): a fold's, or
/// a reviewed [change]'s; one row as tall as it has grown, its lines cut at
/// its foot.
final class CodeOpening extends CodeRow {
  const CodeOpening(super.file, this.lines, this.growth, {this.change});

  final List<ReviewLine> lines;
  final Animation<double> growth;
  final ReviewChange? change;

  /// How far it has grown.
  double get grown => growth.value;

  @override
  double get height =>
      codeFoldHeight + (lines.length * codeLineHeight - codeFoldHeight) * grown;

  @override
  Iterable<Animation<double>> get motions => [growth];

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

/// A definition's peek under the line that names it, [under], as [growth]
/// goes (motion.md, *The review*: a peek grows from where it was asked and
/// folds back there); one row as tall as it has grown, cut at its foot. It
/// opens at once, at a definition's room ([peekRoom]), while its [read] is
/// on its way; once it comes, its height glides to its own as [settle]
/// goes, from [from], as its lines fade in (A133). [name] is the name it
/// was asked on, as the code spells it; [failed], once its reading failed,
/// which stands in its room, saying why (loading.md).
final class CodePeek extends CodeRow {
  const CodePeek(
    super.file,
    this.read,
    this.growth, {
    required this.under,
    required this.name,
    this.settle = kAlwaysCompleteAnimation,
    this.from,
    this.failed,
  });

  final CodePeekRead? read;
  final ViewFailed? failed;
  final Animation<double> growth;
  final Animation<double> settle;
  final Object under;
  final String name;

  /// How tall it stood before its read came, which it glides from; none
  /// for one that opened with it.
  final double? from;

  /// How tall it stands open.
  double get whole {
    final read = this.read;
    if (read == null) return peekRoom;
    final to = peekHeightOf(read);
    final from = this.from;
    return from == null ? to : from + (to - from) * settle.value;
  }

  @override
  double get height => whole * growth.value;

  @override
  Iterable<Animation<double>> get motions => [growth, settle];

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

/// How many lines a definition in the review's repository shows: 4 above
/// its own and 6 under it, as page 4 draws it.
const peekLines = 11;

/// How tall a peek stands open while its definition is on its way: a
/// definition's room in the review's repository ([peekLines]), with no foot.
const peekRoom =
    _peekTop +
    _peekHead +
    _peekActions +
    peekLines * codeLineHeight +
    _peekLinesFoot +
    _peekBottom;

/// What names a reviewed [change] among what the code opened.
String reviewedKeyOf(ReviewChange change) => 'reviewed:${change.id}';

/// A line of a change, the change's first one carrying its box; a line a
/// fold opened belongs to none. As its change, just reviewed, folds into
/// its divider as [folding] goes (motion.md, *The review*), its first line
/// grows to the divider's height as the divider fades in over it, and its
/// others fold away under it, the code below gliding up.
final class CodeLine extends CodeRow {
  const CodeLine(
    super.file,
    this.change,
    this.line, {
    required this.first,
    this.folding,
  });

  final ReviewChange? change;
  final ReviewLine line;
  final bool first;
  final Animation<double>? folding;

  /// How far it has folded.
  double get folded => folding?.value ?? 0;

  @override
  double get height => first
      ? codeLineHeight + (codeFoldHeight - codeLineHeight) * folded
      : codeLineHeight * (1 - folded);

  @override
  Iterable<Animation<double>> get motions => [?folding];

  @override
  Object get id => ('line', file.path, change?.id, line.oldLine, line.newLine);
}

/// The rows of [sections], each file's head first with [heads], as a lens
/// over several files shows them, and a fold between two changes that have
/// lines between them: its lines in its place once [opened] holds them, by
/// its key, while [growing] grows them open, by its key, as its motion
/// goes. A generated file stands folded into one divider (S160), after its
/// head in a lens, until [unfolded] names it, by its key, and its lines are
/// read; its one change holds its hunks, with a fold where their numbers
/// jump.
///
/// A change of [marked] stands folded into its divider, unless [unfolded]
/// names it; one [folding] holds folds into it, as its motion goes.
List<CodeRow> codeRowsOf(
  List<ReviewSection> sections, {
  required bool heads,
  Set<String> marked = const {},
  Set<String> unfolded = const {},
  Map<String, Animation<double>> folding = const {},
  Map<String, List<String>> opened = const {},
  (String, Animation<double>)? growing,
  CodePeekDrawn? peek,
}) {
  final rows = <CodeRow>[];
  void foldOf(CodeFold fold) {
    switch ((opened[fold.key], growing)) {
      case (final read?, (final key, final growth)) when key == fold.key:
        rows.add(CodeOpening(fold.file, fold.linesOf(read), growth));
      case (final read?, _):
        for (final line in fold.linesOf(read)) {
          rows.add(CodeLine(fold.file, null, line, first: false));
        }
      case (null, _):
        rows.add(fold);
    }
  }

  void linesOf(
    ReviewFile file,
    ReviewChange change, {
    Animation<double>? folding,
  }) {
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
      rows.add(CodeLine(file, change, line, first: at == 0, folding: folding));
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
        case (final growing, final growth) when growing == key && read:
          rows.add(
            CodeOpening(file, [
              for (final change in changes) ...change.lines,
            ], growth),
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
        case (_, (final key, final growth))
            when reviewed && key == reviewedKeyOf(change):
          rows.add(CodeOpening(file, change.lines, growth, change: change));
        case _ when !reviewed || unfolded.contains(change.id):
          linesOf(file, change);
        // Just reviewed: its lines settle, then fold into its divider.
        case (final folding?, _):
          linesOf(file, change, folding: folding);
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
List<CodeRow> withPeek(List<CodeRow> rows, CodePeekDrawn? peek) {
  if (peek == null) return rows;
  final at = rows.indexWhere((row) => row.id == peek.under);
  if (at < 0) return rows;
  return [
    ...rows.take(at + 1),
    CodePeek(
      rows[at].file,
      peek.read,
      peek.growth,
      under: peek.under,
      name: peek.name,
      settle: peek.settle,
      from: peek.from,
      failed: peek.failed,
    ),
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

  /// What [file]'s lines at [side] take their tokens from, each the same
  /// until its colours change (A133): a line's tokens are worked out again
  /// only once one of them changed, for each colour version.
  CodeSources sourcesOf(ReviewFile file, CodeSide side) => (
    grammar: grammar[file.path],
    grammarOpened: grammarOpened[(file.path, side)],
    code: code[file.path],
    opened: opened[(file.path, side)],
  );
}

/// What a file's lines at an end take their tokens from ([CodeLanguage]).
typedef CodeSources = ({
  Object? grammar,
  Object? grammarOpened,
  Object? code,
  Object? opened,
});

/// Each line's tokens and its text's spans, kept with the line (A133), for
/// the desktop's code and the phone's alike: worked out again only once
/// the sources they come from, its text or the theme changed, as each
/// colour version comes; as many lines as a few screens hold, starting
/// again past them as a line comes.
class CodeLineCache {
  final _tokens = <Object, ({CodeSources sources, List<CodeToken> tokens})>{};
  final _spans =
      <
        (Object, Object),
        ({String text, List<CodeToken> tokens, Palette palette, TextSpan span})
      >{};

  /// How many lines it keeps at most, past which it starts again.
  static const kept = 1024;

  /// Keeps [value] for [key] in [held], starting it again once it holds
  /// [kept] lines and [key] is a new one.
  void _keep<K, V>(Map<K, V> held, K key, V value) {
    if (held.length >= kept && !held.containsKey(key)) held.clear();
    held[key] = value;
  }

  /// [row]'s tokens as [language] reads them: its grammar's, refined by its
  /// language's server's.
  List<CodeToken> tokensOf(CodeLanguage language, CodeLine row) {
    final sources = language.sourcesOf(row.file, sideOf(row.line));
    final keptTokens = _tokens[row.id];
    if (keptTokens != null && _same(keptTokens.sources, sources)) {
      return keptTokens.tokens;
    }
    final tokens = language.tokensOf(row.file, row.line);
    _keep(_tokens, row.id, (sources: sources, tokens: tokens));
    return tokens;
  }

  /// [row]'s text drawn in [look], as [draw] draws it from its [text] and
  /// its [tokens]' colours in [palette].
  TextSpan spanOf(
    CodeLine row,
    String text,
    List<CodeToken> tokens,
    Palette palette, {
    required Object look,
    required TextSpan Function() draw,
  }) {
    final key = (row.id, look);
    final keptSpan = _spans[key];
    if (keptSpan != null &&
        keptSpan.text == text &&
        identical(keptSpan.tokens, tokens) &&
        identical(keptSpan.palette, palette)) {
      return keptSpan.span;
    }
    final span = draw();
    _keep(_spans, key, (
      text: text,
      tokens: tokens,
      palette: palette,
      span: span,
    ));
    return span;
  }

  static bool _same(CodeSources a, CodeSources b) =>
      identical(a.grammar, b.grammar) &&
      identical(a.grammarOpened, b.grammarOpened) &&
      identical(a.code, b.code) &&
      identical(a.opened, b.opened);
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
/// `.cd-b`): [layout]'s rows, each line's text in the code's font, its
/// ground an added or a removed line's, and its gutter: its box on a
/// change's first line, which [onMark] marks or takes back, its number and
/// its sign. A change you marked fades, but for its box, as [lightOf] says;
/// with [bright], a lens's, the lines of the other commits fade further.
/// The change in front of you, [front], has the accent's bar at its start.
/// The lines of the thread whose card is focused or rested on are ringed,
/// [ringed], and a click on them opens the card, [onRinged]; those a new
/// note takes, [taken], are ringed on the accent's soft ground.
///
/// A drag down the gutter, over its numbers and signs, takes the lines it
/// passes for a new note, [onNote], as Ctrl+click on a line takes that
/// line, and a click does with [noting]; any other click puts its change in
/// front of you, [onStand], or, on a line of no change, as a file read
/// whole in Files (A118), puts the line in front of you, [onLine]. A click
/// on a fold, or on a reviewed change's divider, opens it, [onOpen]. A line
/// at the head is noted there; a line a change removed, at the base.
///
/// Its popups are [popups]' (A133), one at a time. With Ctrl held, ⌘ on
/// macOS, the name under the pointer is a link, as an editor shows it
/// (A129): underlined in the link's ink, the pointer a hand, and [onLink]
/// told, so that its definition is read ahead of the click that opens it,
/// [onName]. Resting on a name opens its tip, with what [hoverOf] says of
/// it; a definition's peek stands as a row, drawn by [peekOf]. A click
/// outside either closes it, as the app's popovers do.
///
/// Its rows are built once each as they come into view, and again only
/// once what they draw changes, each line's colours worked out once for
/// each colour version (A133); a row that moves moves its own height alone.
class ReviewCode extends StatefulWidget {
  const ReviewCode({
    super.key,
    required this.layout,
    required this.popups,
    required this.scroll,
    required this.marked,
    required this.onMark,
    required this.onNote,
    required this.onStand,
    required this.onOpen,
    this.lightOf,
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
    this.hoverOf,
    this.peekOf,
    this.onLine,
  });

  /// The rows, where they stand.
  final CodeLayout layout;

  /// The code's popups: the link, the tip and the definition.
  final CodePopups<Object?> popups;

  /// How much of its light a change's lines keep, as its marks move; whole
  /// for none.
  final Animation<double>? Function(ReviewChange change)? lightOf;

  /// A click on a line of no change.
  final ValueChanged<CodeLine>? onLine;

  /// Ctrl+click on a name of a line: its definition's peek (A102).
  final void Function(CodeLine row, CodeToken name)? onName;

  /// A name of a line Ctrl+hover shows as a link, which a click would open
  /// with [onName] (A129).
  final void Function(CodeLine row, CodeToken name)? onLink;

  /// What a name's language says of it, which resting on it shows.
  final Future<String?> Function(CodeLine row, CodeToken name)? hoverOf;

  /// A definition's peek as the code draws it under its line.
  final Widget Function(CodePeek peek)? peekOf;

  /// Each row's file's path as the row is built, shown (S161): a review
  /// asks its code then, as the server reads it only for files shown.
  final ValueChanged<String>? onShown;

  /// What the code's language reads of it: its tokens and its symbols.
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

  /// How much of their light a change's lines keep, marked or not, when
  /// no motion moves it.
  static const lit = AlwaysStoppedAnimation<double>(1);
  static const dimmed = AlwaysStoppedAnimation<double>(
    ReviewLineRow.reviewedLight,
  );

  @override
  State<ReviewCode> createState() => _ReviewCodeState();
}

class _ReviewCodeState extends State<ReviewCode> {
  /// Where a drag down the gutter started and where it is, by the rows'
  /// indexes, while it goes.
  int? _from;
  int? _to;

  /// Where the last press went down, which a click on a name reads.
  Offset? _downAt;

  /// Where the pointer is over the code, while it is.
  Offset? _pointer;

  /// Where the tip's name stood when last drawn, and what shows it while
  /// this code rested on it ([CodePopups.tipOwner]).
  Rect _tipAt = Rect.zero;
  final _tipPortal = OverlayPortalController();

  /// Each row as last built, with what it was built from: built again only
  /// once that changed (A133). Its lines' tokens and spans are kept with
  /// them, in the layout's [CodeLayout.lines].
  final _built = <Object, ({Object drawn, Widget widget})>{};

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_scrolled);
    widget.layout.addListener(_laid);
    widget.popups.addListener(_popped);
    HardwareKeyboard.instance.addHandler(_keyed);
  }

  @override
  void didUpdateWidget(ReviewCode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scroll != widget.scroll) {
      oldWidget.scroll.removeListener(_scrolled);
      widget.scroll.addListener(_scrolled);
    }
    if (oldWidget.layout != widget.layout) {
      oldWidget.layout.removeListener(_laid);
      widget.layout.addListener(_laid);
    }
    if (oldWidget.popups != widget.popups) {
      oldWidget.popups.removeListener(_popped);
      widget.popups.addListener(_popped);
    }
    // What the code reads of its names may have changed under a pointer
    // held still with Ctrl down, as its language's tokens come: the link
    // follows, as this build draws it, and is read ahead once it's drawn.
    final link = _linkFor(_pointer);
    final was = widget.popups.link;
    widget.popups.showLink(link?.link, tell: false);
    if (link != null && !CodePopups.sameName(link.link, was)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.popups.link == link.link) {
          widget.onLink?.call(link.row, link.link.name);
        }
      });
    }
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_scrolled);
    widget.layout.removeListener(_laid);
    widget.popups.removeListener(_popped);
    HardwareKeyboard.instance.removeHandler(_keyed);
    super.dispose();
  }

  /// The rows changed: those built stay for what they draw, as many as
  /// a few screens hold.
  void _laid() {
    if (!mounted) return;
    setState(() {
      if (_built.length > CodeLineCache.kept) _built.clear();
    });
  }

  /// The tip or the link changed: the tip shows while this code rested on
  /// its name.
  void _popped() {
    if (!mounted) return;
    final popups = widget.popups;
    if (popups.tip != null && identical(popups.tipOwner, this)) {
      _tipPortal.show();
    } else if (popups.tip == null || !identical(popups.tipOwner, this)) {
      _tipPortal.hide();
    }
    setState(() {});
  }

  /// The code moved under the pointer: the tip folds away, following its
  /// name as it goes, and what the pointer rests on is read again as it
  /// moves.
  void _scrolled() {
    _linkAt(_pointer);
    widget.popups.moved();
  }

  /// Ctrl went down or up, ⌘ on macOS: the name under the pointer shows as
  /// a link, or no longer does.
  bool _keyed(KeyEvent event) {
    if (isPrimary(event.logicalKey)) _linkAt(_pointer);
    return false;
  }

  /// The name at [at], by its row's id, and its line, while Ctrl is held
  /// there; none off every name, or with Ctrl up.
  ({CodeLine row, CodeName link})? _linkFor(Offset? at) {
    if (at == null || !primaryHeld() || widget.onName == null) return null;
    final index = _rowAt(at.dy);
    final row = index == null ? null : widget.layout.rows[index];
    if (row is! CodeLine) return null;
    final name = _nameAt(row, at.dx);
    return name == null ? null : (row: row, link: (row: row.id, name: name));
  }

  /// The name at [at] shows as a link while Ctrl is held, and its
  /// definition is read ahead; none off every name, or with Ctrl up.
  void _linkAt(Offset? at) {
    if (!mounted) return;
    final link = _linkFor(at);
    if (CodePopups.sameName(link?.link, widget.popups.link)) return;
    widget.popups.showLink(link?.link);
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
    final tokens = _tokensOf(row);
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
    final row = widget.layout.rows[index] as CodeLine;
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
        widget.layout.offsetOf(index) -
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
    final row = at == null ? null : widget.layout.rows[at];
    final name = row is CodeLine ? _nameAt(row, event.localPosition.dx) : null;
    _restOn(row is CodeLine && name != null ? (row, name) : null);
    _linkAt(_pointer);
  }

  /// The pointer comes to rest on [on], a name of a line, or off every
  /// name ([CodePopups.restOn]).
  void _restOn((CodeLine, CodeToken)? on) => widget.popups.restOn(
    on == null ? null : (row: on.$1.id, name: on.$2),
    owner: this,
    row: on?.$1,
    read: widget.hoverOf,
    shown: (row) => _shownLine(row) != null,
  );

  /// The pointer left the code: no name rests under it, and none is a link.
  void _left(PointerExitEvent event) {
    _pointer = null;
    _restOn(null);
    _linkAt(null);
  }

  /// The line the code shows as row [id]; none once it's gone, as when its
  /// change folded.
  CodeLine? _shownLine(Object id) => switch (widget.layout.indexOf(id)) {
    final at? => switch (widget.layout.rows[at]) {
      final CodeLine line => line,
      _ => null,
    },
    null => null,
  };

  /// The row at [y] down the code, scrolled, or null past them.
  int? _rowAt(double y) => widget.layout.rowAt(
    y + (widget.scroll.hasClients ? widget.scroll.offset : 0),
  );

  /// The lines of a file from row [a] to row [b], as a drag over them takes
  /// them: the file the first line is in, at the end that line is noted at,
  /// those of its lines that are there; null for none.
  CodeLines? _linesOf(int a, int b) {
    final rows = widget.layout.rows;
    final from = a < b ? a : b, to = a < b ? b : a;
    final first = [
      for (var at = from; at <= to && at < rows.length; at++) rows[at],
    ].whereType<CodeLine>().firstOrNull;
    if (first == null) return null;
    final side = sideOf(first.line);
    int? low, high;
    for (var at = from; at <= to && at < rows.length; at++) {
      final row = rows[at];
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
    if (at == null || widget.layout.rows[at] is! CodeLine) return;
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

  /// [row]'s tokens: its grammar's, refined by its language's server's,
  /// worked out again only once one of their sources changed.
  List<CodeToken> _tokensOf(CodeLine row) =>
      widget.layout.lines.tokensOf(widget.language, row);

  /// [row]'s text as drawn, its tokens in their colours: worked out again
  /// only once its text, its tokens or the theme changed; with links, as
  /// far as each is shown now.
  TextSpan _spanOf(CodeLine row, Palette palette, {bool links = false}) {
    final text = row.line.text.isEmpty ? ' ' : row.line.text;
    final tokens = _tokensOf(row);
    if (links) {
      return codeSpan(
        text,
        tokens,
        codeLineStyle(palette),
        palette,
        links: widget.popups.linksOf(row.id),
      );
    }
    return widget.layout.lines.spanOf(
      row,
      text,
      tokens,
      palette,
      look: ReviewCode,
      draw: () => codeSpan(text, tokens, codeLineStyle(palette), palette),
    );
  }

  /// [row]'s line as the code draws it, its change's marks, the lens's
  /// fade, the ring and the lines a note takes on it, at real size.
  Widget _lineOf(CodeLine row, CodeLines? taken, Palette palette) {
    final change = row.change;
    final marked = change != null && widget.marked.contains(change.id);
    Widget drawn(TextSpan span) => CodeRealSize(
      child: ReviewLineRow(
        row: row,
        marked: marked,
        light: change == null
            ? ReviewCode.lit
            : widget.lightOf?.call(change) ??
                  (marked ? ReviewCode.dimmed : ReviewCode.lit),
        faded: fadedIn(widget.bright, row),
        front: change != null && widget.front == change.id,
        ringed: isIn(row, widget.ringed),
        taken: isIn(row, taken),
        span: span,
        onMark: (marked) {
          if (change != null) widget.onMark(change, marked);
        },
        onTap: () => _tap(row),
      ),
    );
    // A name shown as a link, or fading back, follows its motion alone.
    if (widget.popups.linksOn(row.id)) {
      return ListenableBuilder(
        listenable: widget.popups.linkShowing,
        builder: (context, _) => drawn(_spanOf(row, palette, links: true)),
      );
    }
    return drawn(_spanOf(row, palette));
  }

  /// What [row] is drawn from, beyond its id: built again only once that
  /// changes.
  Object _drawnFrom(CodeRow row, CodeLines? taken, Palette palette) {
    switch (row) {
      case CodeLine(:final change):
        final marked = change != null && widget.marked.contains(change.id);
        return (
          row.line,
          row.first,
          row.folding,
          marked,
          change == null ? null : widget.lightOf?.call(change),
          fadedIn(widget.bright, row),
          change != null && widget.front == change.id,
          isIn(row, widget.ringed),
          isIn(row, taken),
          _tokensOf(row),
          widget.popups.linksOn(row.id) ? Object() : null,
          palette,
          change == null ? null : widget.language.symbolOf(row.file, change),
        );
      case CodeOpening():
        return Object();
      case CodePeek():
        return Object();
      default:
        return (row, palette, widget.language);
    }
  }

  /// [row] as built last, while what it's drawn from stands; else built
  /// again.
  Widget _builtRow(CodeRow row, CodeLines? taken, Palette palette) {
    final drawn = _drawnFrom(row, taken, palette);
    final kept = _built[row.id];
    if (kept != null && kept.drawn == drawn) return kept.widget;
    final widget = KeyedSubtree(
      key: ValueKey<Object>(row.id),
      child: _drawnRow(row, taken, palette),
    );
    _built[row.id] = (drawn: drawn, widget: widget);
    return widget;
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final from = _from, to = _to;
    final dragged = from == null || to == null ? null : _linesOf(from, to);
    final taken = dragged ?? widget.taken;
    final layout = widget.layout;
    final rows = layout.rows;
    final popups = widget.popups;
    final tip = popups.tip;
    // Its line gone, as when its change folded, the tip goes too.
    if (tip != null && layout.indexOf(tip.row) == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => popups.putTipAway());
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
          cursor: popups.link == null
              ? MouseCursor.defer
              : SystemMouseCursors.click,
          child: Stack(
            children: [
              Unselected(
                child: CustomScrollView(
                  controller: widget.scroll,
                  semanticChildCount: rows.length,
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.only(
                        top: codeTop,
                        bottom: codeFoot,
                      ),
                      sliver: CodeRowsSliver(
                        layout: layout,
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            widget.onShown?.call(rows[index].file.path);
                            return _builtRow(rows[index], taken, palette);
                          },
                          childCount: rows.length,
                          // Each row's element follows it as rows above it
                          // come and go.
                          findChildIndexCallback: (key) =>
                              key is ValueKey<Object>
                              ? layout.indexOf(key.value)
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // The name the tip is on, which it floats under (A102),
              // following it as the rows above it move.
              ListenableBuilder(
                listenable: layout.moved,
                builder: (context, _) {
                  final at = tip == null ? null : layout.indexOf(tip.row);
                  if (tip != null && at != null) {
                    _tipAt = _rectOf(at, tip.name);
                  }
                  return Positioned.fromRect(
                    rect: tip == null ? Rect.zero : _tipAt,
                    child: Floating(
                      controller: _tipPortal,
                      place: const FloatBelow(gap: 4),
                      growth: popups.tipGrowing,
                      floating: (context) => MouseRegion(
                        onEnter: (_) => popups.keepTip(),
                        onExit: (_) => popups.leftTip(),
                        // A click outside it puts it away, as a popover's
                        // does (popover.dart).
                        child: TapRegion(
                          groupId: popups,
                          onTapOutside: (_) => popups.putTipAway(),
                          child: ReviewHover(
                            popups.tip?.text,
                            name: popups.tip?.spelled ?? '',
                            failed: popups.tip?.failed,
                          ),
                        ),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// [row] as the code draws it, [taken] the lines a new note takes.
  Widget _drawnRow(CodeRow row, CodeLines? taken, Palette palette) =>
      switch (row) {
        // Growing from under its line, cut at its foot, as tall as it
        // stands as it settles into what it read; a click outside it
        // closes it, as a popover's does.
        final CodePeek peek => TapRegion(
          groupId: widget.popups,
          onTapOutside: (_) => widget.popups.close(),
          child: ListenableBuilder(
            listenable: peek.settle,
            builder: (context, child) => ClipRect(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: 0,
                maxHeight: peek.whole,
                child: child,
              ),
            ),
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
                      palette,
                    ),
                  ),
              ],
            ),
          ),
        ),
        // A line stands in one way, folding or not, so that what it draws
        // keeps its own fades as its change folds into its divider: cut to
        // its height, the divider fading in over its first line.
        final CodeLine row => Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: 0,
              maxHeight: codeLineHeight,
              child: _lineOf(row, taken, palette),
            ),
            if (row case CodeLine(first: true, :final folding?, :final change?))
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: codeFoldHeight,
                child: FadeTransition(
                  opacity: folding,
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
/// number and its sign in the gutter, and its text, [span], on an added or
/// a removed line's ground. A reviewed change's lines fade, but for its
/// box, as it's marked and back as the mark is taken back, as [light] goes,
/// the code's one clock's (A133), with no build.
class ReviewLineRow extends StatelessWidget {
  const ReviewLineRow({
    super.key,
    required this.row,
    required this.marked,
    required this.light,
    required this.faded,
    required this.front,
    required this.ringed,
    required this.taken,
    required this.span,
    required this.onMark,
    required this.onTap,
  });

  final CodeLine row;
  final bool marked;
  final Animation<double> light;
  final bool faded;
  final bool front;
  final bool ringed;
  final bool taken;
  final ValueChanged<bool> onMark;
  final VoidCallback onTap;

  /// Its text as drawn, its tokens in their colours (A102), and the names
  /// of it Ctrl+hover shows as links (A129).
  final InlineSpan span;

  /// How much of their light a reviewed change's lines keep (`.cl.done`).
  static const reviewedLight = .45;

  @override
  Widget build(BuildContext context) {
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
        FadeTransition(
          opacity: light,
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
        FadeTransition(
          opacity: light,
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
          child: FadeTransition(
            opacity: light,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text.rich(
                span,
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
///
/// It opens at once (A133): while its definition, [read], is on its way,
/// Definition and Close alone, and, once the wait has held a while, the
/// line of what's on its way where its lines will come, reading [name]'s
/// definition (loading.md); its place, its lines and what goes with them
/// fade in as they come, as [settle] goes.
class ReviewPeek extends StatelessWidget {
  const ReviewPeek(
    this.read, {
    super.key,
    required this.name,
    required this.onClose,
    this.settle = kAlwaysCompleteAnimation,
    this.failed,
    this.onOpenFile,
    this.onGoTo,
  });

  final CodePeekRead? read;

  /// Its reading's failure, once it failed, which stands where its lines
  /// will come, saying why, the line reading it again (loading.md).
  final ViewFailed? failed;

  /// The name it was asked on, as the code spells it.
  final String name;
  final Animation<double> settle;
  final VoidCallback onClose;
  final VoidCallback? onOpenFile;
  final VoidCallback? onGoTo;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final read = this.read;
    final place = read?.place;
    final onGoTo = this.onGoTo;
    final onOpenFile = this.onOpenFile;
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
                        if (place != null)
                          Flexible(
                            child: FadeTransition(
                              opacity: settle,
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
                          ),
                        if (place != null && placeInRepository(place))
                          FadeTransition(
                            opacity: settle,
                            child: Text(
                              'this repo',
                              style: TextStyle(
                                fontSize: FontSizes.s,
                                color: palette.ink3,
                              ),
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
                        if (read != null && onOpenFile != null)
                          FadeTransition(
                            opacity: settle,
                            child: Button(
                              label: 'Open file',
                              look: ButtonLook.ghost,
                              small: true,
                              onPressed: onOpenFile,
                            ),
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
                if (read == null)
                  _PeekReading(name, failed: failed)
                else
                  FadeTransition(
                    opacity: settle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (at, line) in read.lines.indexed)
                          ReviewPeekLine(
                            number: read.first + at,
                            text: line,
                            tokens: read.tokens[read.first + at] ?? const [],
                            defined: read.first + at == read.place.line,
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Where a peek's lines will come while its definition is on its way:
/// nothing until the wait has held [onItsWayAfter], then the line of what's
/// on its way, reading [name]'s definition; once it failed, at once, what
/// failed and why, the line reading it again, and the line of what's on its
/// way at once as it's read again, the wait having held (loading.md).
class _PeekReading extends HookWidget {
  const _PeekReading(this.name, {this.failed});

  final String name;
  final ViewFailed? failed;

  @override
  Widget build(BuildContext context) {
    final failed = this.failed;
    final held = useOnItsWay(true) != null;
    if (failed == null && !held) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: failed == null
          ? OnItsWayLine(what: "Reading $name's definition")
          : OnItsWayLine.failed(failed),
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
/// name, scrolling what's longer. While [text] is on its way, the line of
/// what's on its way stands in it, reading [name] (A133; loading.md), and
/// the words fade in as they come; once its reading failed, what failed and
/// why stands in it, the line reading it again.
class ReviewHover extends StatelessWidget {
  const ReviewHover(this.text, {super.key, required this.name, this.failed});

  final String? text;
  final ViewFailed? failed;

  /// The name it's on, as the code spells it.
  final String name;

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
            child: ViewSwap(
              rise: 0,
              expand: false,
              child: switch ((text, failed)) {
                (final text?, _) => KeyedSubtree(
                  key: const ValueKey('said'),
                  child: _said(palette, text),
                ),
                (null, final failed?) => KeyedSubtree(
                  key: const ValueKey('failed'),
                  child: OnItsWayLine.failed(failed),
                ),
                (null, null) => KeyedSubtree(
                  key: const ValueKey('reading'),
                  child: OnItsWayLine(what: 'Reading $name'),
                ),
              },
            ),
          ),
        ),
      ),
    );
  }

  /// What its language says, then F12 for its definition.
  Widget _said(Palette palette, String text) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      MessageText(text),
      // F12 opens its definition, as Ctrl+click does (A102;
      // navigation.md, *Doors, menus and keys*, rule 5).
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          'Its definition (${keyName(Keys.definition)})',
          style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
        ),
      ),
    ],
  );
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
    this.lightOf,
    this.language = CodeLanguage.none,
    required this.lines,
  });

  /// What the code's language reads of it: its tokens and its symbols, as
  /// the desktop's code takes them.
  final CodeLanguage language;

  /// Its lines' tokens and spans, kept with them, as the desktop's are
  /// ([CodeLineCache]).
  final CodeLineCache lines;

  /// How much of its light a change's lines keep, as its marks move, as
  /// the desktop's ([ReviewCode.lightOf]); whole for none.
  final Animation<double>? Function(ReviewChange change)? lightOf;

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

  /// [row]'s text as the phone draws it, past its spaces under its own
  /// indent, its tokens in their colours: kept with the line ([lines]).
  TextSpan phoneSpanOf(CodeLine row, Palette palette) {
    final line = row.line;
    final text = line.text.trimLeft();
    final spaces = line.text.length - text.length;
    final tokens = lines.tokensOf(language, row);
    return lines.spanOf(
      row,
      line.text,
      tokens,
      palette,
      look: ReviewPhoneCode,
      draw: () => codeSpan(
        text.isEmpty ? ' ' : line.text,
        tokens,
        TextStyle(
          fontFamily: Fonts.code,
          fontSize: _size,
          height: _lineHeight / _size,
          color: palette.codeInks.ink,
        ),
        palette,
        from: text.isEmpty ? 0 : spaces,
      ),
    );
  }

  /// The thread of yours on [row]'s line, the first of them; none for none.
  String? _threadOn(CodeLine row) =>
      notes.where((each) => isIn(row, each.lines)).firstOrNull?.note;

  Widget _lineOf(CodeLine row, double indent, Palette palette) {
    final change = row.change;
    final reviewed = change != null && marked.contains(change.id);
    return ReviewPhoneLine(
      row: row,
      span: phoneSpanOf(row, palette),
      marked: reviewed,
      light: change == null
          ? ReviewCode.lit
          : lightOf?.call(change) ??
                (reviewed ? ReviewCode.dimmed : ReviewCode.lit),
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
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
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
              child: _drawnRow(rows[index], indent, palette),
            );
          },
        ),
      ),
    );
  }

  /// [row] as the phone's code draws it, [indent] a space of its type.
  Widget _drawnRow(CodeRow row, double indent, Palette palette) =>
      switch (row) {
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
          toward: ReverseAnimation(opening.growth),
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
                  palette,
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
          toward: row.folding ?? kAlwaysDismissedAnimation,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              _lineOf(row, indent, palette),
              if (row case CodeLine(
                first: true,
                :final folding?,
                :final change?,
              ))
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: _foldHeight,
                  child: FadeTransition(
                    opacity: folding,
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
/// lines into theirs (motion.md, *The review*). It follows [toward] as it
/// moves, laid out again with no build (A133).
class _Toward extends SingleChildRenderObjectWidget {
  const _Toward({
    required this.height,
    required this.toward,
    required Widget super.child,
  });

  final double height;
  final Animation<double> toward;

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

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _toward.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _toward.removeListener(markNeedsLayout);
    super.detach();
  }

  double _height;
  set height(double value) {
    if (value == _height) return;
    _height = value;
    markNeedsLayout();
  }

  Animation<double> _toward;
  set toward(Animation<double> value) {
    if (identical(value, _toward)) return;
    if (attached) {
      _toward.removeListener(markNeedsLayout);
      value.addListener(markNeedsLayout);
    }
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
      Size(constraints.maxWidth, _whole + (_height - _whole) * _toward.value),
    );
  }

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    if (_toward.value == 0) {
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
    required this.light,
    required this.span,
  });

  final CodeLine row;
  final bool marked;

  /// How much of its light it keeps, as its change's mark moves.
  final Animation<double> light;
  final bool faded;
  final String? thread;
  final bool taken;
  final double indent;

  /// Its text, highlighted as the desktop's line is (A102), past its spaces
  /// under its own indent: kept with the line ([ReviewPhoneCode.phoneSpanOf]).
  final TextSpan span;
  final ValueChanged<bool> onMark;
  final ValueChanged<String> onThread;
  final ValueChanged<CodeLines> onNote;

  /// A reviewed change's lines fade, but for its box, as it's marked and
  /// back as the mark is taken back, as the desktop's do ([light]).
  @override
  Widget build(BuildContext context) {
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
            child: FadeTransition(
              opacity: light,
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
            child: FadeTransition(
              opacity: light,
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
                    child: FadeTransition(
                      opacity: light,
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: spaces * indent,
                          right: 12,
                        ),
                        child: Text.rich(span),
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
