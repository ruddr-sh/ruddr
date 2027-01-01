import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable, clampDouble;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, Ticker;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:ruddr_client/counts.dart';
import 'package:ruddr_client/github_lines.dart' show linesGitHubTakes;
import 'package:ruddr_client/markdown_file.dart' show FileLines;

import '../shell.dart' show Shell;
import '../model/code_brackets.dart';
import '../model/code_grammar.dart';
import '../model/count_label.dart';
import '../model/highlight.dart';
import '../model/page.dart';
import '../model/page_change.dart';
import '../model/review.dart';
import '../model/word_changes.dart';
import '../theme/form_factor.dart';
import '../theme/highlight.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import '../widgets/buttons.dart';
import '../widgets/control.dart';
import '../widgets/floating.dart';
import '../widgets/found_words.dart' show FoundWords;
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import '../widgets/middle_cut.dart' show StartCut;
import '../widgets/reported.dart';
import '../widgets/rows_ground.dart';
import '../widgets/shown_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/unselected.dart';
import '../widgets/view_swap.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/tip.dart';
import '../widgets/toast.dart' show ToastsKeepClear;
import '../widgets/zoom.dart';
import 'card_in_code.dart';
import 'code_cursor.dart';
import 'code_hold.dart';
import 'code_layout.dart';
import 'code_marks.dart';
import 'code_peek.dart';
import 'code_texts.dart';
import 'code_wrap.dart';
import 'decision_view.dart' show ChoiceMark;
import 'list_groups.dart' show ListButton;
import 'message_text.dart';
import 'on_its_way.dart'
    show
        OnItsWayFace,
        OnItsWayLine,
        ViewFailed,
        ViewNone,
        ViewWait,
        useOnItsWay;
import 'page_blocks.dart';
import 'page_links.dart' show PageLinkTap;
import 'page_row.dart';
import 'page_selection.dart';
import 'review_state.dart';
import 'window_keys.dart' show Keys;
import '../widgets/primary_key.dart';
import '../widgets/said_aloud.dart' show SaidAloud;
import '../widgets/state_fade.dart';
import '../widgets/still_bars.dart';

// A review's code, drawn natively (review.md, *Built in Ruddr*; round 2 of
// design page 4's `.cd`): each line with its numbers and sign in the
// gutter, a box to mark each change, reviewed changes folded, a lens's other
// lines fainter still, the lines between changes folded, and the pill at
// its foot. Until A102 its text has no colours, only its font, its signs
// and its lines' grounds.

/// How many of the window's points a pixel of the code is: its rows draw at
/// real size inside the window's zoom ([Shell.zoom]), as the review's first
/// design draws its code and as a page is drawn at 100% (L204; the review's
/// speed page, p2 A). The sizes below the list's own are in the window's
/// points, and a row's are its own pixels, drawn through [CodeRealSize], or,
/// a line's, by its one piece ([LinePaint.zoom]).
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

/// Where [row]'s gutter ends across the desktop's code: a page's block's
/// further in than a line's ([CodeGutter.page]), and past any other row the
/// lines'.
double _gutterEndOf(CodeRow? row) =>
    row is CodeBlock ? CodeGutter.page.textStart * codeScale : _gutterEnd;

/// What stands [around] a code's [rows], a sliver by its [key], in its one
/// scroll, the rows' pages alone selected; none with nothing around them.
List<Widget>? _around(
  List<Widget> Function(Widget rows)? around,
  Key key,
  Widget rows,
) => around == null
    ? null
    : [
        for (final sliver in around(
          PagesAmongOthers(
            child: KeyedSubtree(key: key, child: rows),
          ),
        ))
          NoPagesIn(child: sliver),
      ];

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

  /// Whether it has any [motions], told without listing them, as asked of
  /// each of a long file's rows.
  bool get moves => motions.isNotEmpty;

  /// Where it stands among the rows growing open with it, or folding back,
  /// from a fold's divider; none for one that stands.
  CodeOpens? get opens => null;

  /// The changes of whose box a Markdown file's page runs a bar past it, while
  /// one of them is in front of you: from the first block they change to the
  /// last, and what stands between (design page 143's `.now`). None for what
  /// they only have around them, nor for a row of the code.
  List<ReviewChange> get barred => const [];
  bool isBarredFor(String? change) => barred.any((each) => each.id == change);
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

/// A row its code's place draws itself among the code's rows
/// ([ReviewCode.asideOf], [ReviewPhoneCode.asideOf]), [height] tall, of its
/// [file], named by [key]: a commit's file's row in History, over its
/// lines (page 72's `.hf`; A296). While [growth] moves, the rows after it,
/// up to the next aside, grow open from under it, from none, as it goes
/// from 0 to 1, and fold back up into it as it goes back, the rows under
/// them gliding (motion.md, *The review*: what opens grows from where it
/// was asked, and folds back there): each as much of itself as stands
/// above where they all reach ([CodeLayout.heightAt]), cut at its foot.
/// An aside among those rows, deeper than it ([depth]), can open or fold
/// what stands under it meanwhile, by a [growth] of its own (A416).
/// One that says [words] stands as tall as they take, wrapped at the
/// pane's width ([CodeLayout.restOf]; A416): [height] with one line of
/// them.
final class CodeAside extends CodeRow {
  const CodeAside(
    super.file,
    this.key, {
    required this.height,
    this.growth,
    this.depth = 0,
    this.words,
    this.keeps = false,
  });

  final Object key;

  @override
  final double height;

  /// What it says in words that wrap at the pane's width; none for a row
  /// [height] tall at every width.
  final CodeAsideWords? words;

  /// How far the rows after it stand open, while they open or fold.
  final Animation<double>? growth;

  /// How deep it stands under the asides before it: 0 for one that starts
  /// its own rows; deeper, it stands among the rows of the last aside less
  /// deep, which open and fold with it, as History's box's room over and
  /// under a file's lines, or a file's tests under its head. Its own rows
  /// run up to the next aside no deeper than it.
  final int depth;

  /// Whether it stays at the view's top while its own rows are under it there,
  /// the next aside that isn't one of them pushing it up as it comes, as the head
  /// of a log's step does (A750; [CodeLayout.keptAt]).
  final bool keeps;

  /// Whether it stands among the rows of an aside before it.
  bool get within => depth > 0;

  @override
  Iterable<Animation<double>> get motions => [?growth];

  /// It stands still itself: what moves is the rows its [growth] opens.
  @override
  bool get moves => false;

  @override
  Object get id => ('aside', key);
}

/// What an aside says in words that wrap at its pane's width
/// ([CodeAside.words]; A416), as its place draws them. The layout measures
/// it as a line of code ([CodeLayout]): once for each width, by this, which
/// its place keeps while it says the same, and only as the code's view comes
/// within a few views of it; until then it stands as tall as its length
/// takes.
abstract class CodeAsideWords {
  const CodeAsideWords();

  /// How tall its aside stands in a pane [across] wide.
  double heightIn(double across);

  /// About how tall, as far as the length of what it says tells, reading
  /// nothing more of it.
  double estimateIn(double across);
}

/// Where a fold stands among its file's changes (review.md, *Round 5*'s
/// *The code*: every run of lines folds and opens the same way): above the
/// first, between two, or below the last.
enum CodeFoldAt { above, between, below }

/// What a click on a fold opens (round 5's `.cf.x`): the next lines down
/// from the change over it, the next up from the change under it, as many
/// as [codeFoldStep] at most, or all of them.
enum CodeFoldOpen { down, up, all }

/// How many lines a click on a fold opens toward its change, at most.
const codeFoldStep = 20;

/// How far a fold stands open: how many of its lines show from its top,
/// under the change over it, [down], and from its foot, over the change
/// under it, [up].
typedef CodeFoldOpened = ({int down, int up});

/// What a click on [fold], which stands for what's still folded of it,
/// opens as [how] says (review.md, *Round 5*'s *The code*): [codeFoldStep]
/// more lines toward the change over it or under it, or all of them, from
/// [first] to [last], and how far it then stands open from [was]; none for
/// a fold with no line left.
({int first, int last, CodeFoldOpened open})? codeFoldOpening(
  CodeFold fold,
  CodeFoldOpened was,
  CodeFoldOpen how,
) {
  final count = switch (how) {
    CodeFoldOpen.all => fold.lines,
    _ => math.min(codeFoldStep, fold.lines),
  };
  if (count <= 0) return null;
  return switch (how) {
    CodeFoldOpen.up => (
      first: fold.to - count + 1,
      last: fold.to,
      open: (down: was.down, up: was.up + count),
    ),
    _ => (
      first: fold.from,
      last: fold.from + count - 1,
      open: (down: was.down + count, up: was.up),
    ),
  };
}

/// A fold none of whose lines show.
const CodeFoldOpened codeFoldShut = (down: 0, up: 0);

/// A run of a file's lines, folded (`.cf.x`): at its [side], from line
/// [from] to line [to], and from [oldFrom] at the base, [at] its file's
/// changes, after [before], which a click opens, toward its change or all
/// at once ([CodeFoldOpen]). While its lines are read, [reading], it says
/// so, once the wait has held; once their reading failed, [failed], what
/// failed and why, which reads them again (loading.md). As it opens part
/// of the way, it stands for what's still folded, its [key] the same.
/// While its file's lines are on their way, [coming], it stands shut and
/// empty at its height beside their still bars, whatever opened it, and
/// comes with them, its [key] the same (review.md, *Round 6*'s *A file
/// opening*).
final class CodeFold extends CodeRow {
  const CodeFold(
    super.file, {
    required this.side,
    required this.from,
    required this.to,
    required this.oldFrom,
    this.at = CodeFoldAt.between,
    this.before,
    this.next,
    this.reading = false,
    this.failed,
    this.hides,
  });

  /// How many lines it hides, where it's among a page's blocks, which show
  /// whole: those of the blocks it hides alone. None among lines, which it
  /// hides each of.
  final int? hides;

  final CodeSide side;
  final int from;
  final int to;
  final int oldFrom;
  final CodeFoldAt at;
  final bool reading;
  final ViewFailed? failed;

  /// Whether its file's lines are on their way ([ReviewFile.linesComing]).
  bool get coming => file.linesComing;

  /// The change over it, none for one above its file's first.
  final ReviewChange? before;

  /// It as its lines' reading stands: [reading], or [failed].
  CodeFold readingAs({required bool reading, ViewFailed? failed}) => CodeFold(
    file,
    side: side,
    from: from,
    to: to,
    oldFrom: oldFrom,
    at: at,
    before: before,
    next: next,
    reading: reading,
    failed: failed,
    hides: hides,
  );

  /// The change after it, whose symbol it names (A102).
  final ReviewChange? next;

  /// How many lines it folds.
  int get lines => to - from + 1;

  /// What names it among the folds of the review, the same as it opens
  /// part of the way: its file, its end and the change over it.
  String get key => codeFoldKeyOf(file, side, before);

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

/// What names the fold of [file]'s lines at [side] after [before], the
/// change over it, none for one above its first change ([CodeFold.key]).
String codeFoldKeyOf(ReviewFile file, CodeSide side, ReviewChange? before) =>
    '${file.path}:${side.name}:${before?.id ?? '^'}';

/// Where a line stands among lines growing open, or folding back, as
/// [growth] goes (motion.md, *The review*: lines shown from a divider open
/// downward from it), a fold's, a reviewed change's or a folded file's:
/// the [at]th of [count], from 0, from the divider's height, [divider], as
/// the last of a fold's lines open, or from none, as a fold opens part of
/// the way and stands on under them. Each is a row of its own, so that
/// only those in view are built as they grow (A134), and no more of them
/// grow than the view shows (A163; [codeRowsOf]): together as tall as the
/// divider, or none, at first and as all of them at last, they show from
/// their top, each cut where the whole stands.
typedef CodeOpens = ({
  Animation<double> growth,
  int at,
  int count,
  bool divider,
});

/// How tall the line [opens] places stands as its lines grow open, each
/// [line] tall, from a divider [fold] tall, or from none: as much of it as
/// stands above where they all reach now, the last taking what's left, so
/// that all of them together glide from the divider's height to their own.
double openedHeightOf(
  CodeOpens opens, {
  required double line,
  required double fold,
}) => openedHeightIn(
  opens,
  own: line,
  above: opens.at * line,
  whole: opens.count * line,
  fold: fold,
);

/// How tall the line [opens] places stands as its lines grow open from a
/// divider [fold] tall, or from none, as they wrap (A134): [own] tall
/// itself, those before it [above] tall together, and all of them
/// [whole]; as much of it as stands above where they all reach now, the
/// last taking what's left.
double openedHeightIn(
  CodeOpens opens, {
  required double own,
  required double above,
  required double whole,
  required double fold,
}) {
  final from = opens.divider ? fold : 0.0;
  final reached = from + (whole - from) * opens.growth.value - above;
  if (opens.at == opens.count - 1) return math.max(0, reached);
  return reached.clamp(0, own);
}

/// A change you reviewed that only removes lines, its removed lines folded into
/// one row (round 4's *A check on each change*, as the first design's
/// `.ln.gone`: `3 removed lines, reviewed`), its check in the boxes' column and
/// show diff at its end, which opens them again; the lines around it stand.
final class CodeReviewed extends CodeRow {
  const CodeReviewed(super.file, this.change, {this.same});

  final ReviewChange change;

  /// In how many places of the review the same change as [change] stands
  /// (S201; [CodeLine.same]), which it says before show diff; none for a
  /// change made once.
  final int? same;

  /// How many lines it removes, which it folds.
  int get lines =>
      change.lines.where((line) => line.kind == ReviewLineKind.removed).length;

  @override
  double get height => codeFoldHeight;

  @override
  Object get id => ('reviewed', change.id);
}

/// A change's removed lines folding away together, or opening back, past
/// those the code's view can come to show while they're over a quarter of
/// their height (A163; [codeRowsOf]): one row as tall as they stand
/// together as [folding] goes, too thin to read by the time it comes into
/// the view, drawn as their ground, the band's tint with none of their
/// words ([ReviewFoldingGround]).
final class CodeFolding extends CodeRow {
  const CodeFolding(
    super.file,
    this.change,
    this.lines, {
    required this.folding,
  }) : assert(lines.length > 0);

  final ReviewChange change;

  /// Its lines, in their order.
  final List<ReviewLine> lines;
  final Animation<double> folding;

  /// How far they have folded.
  double get folded => folding.value;

  /// How tall it stands, a line each; as many rows as each wraps into, as
  /// its pane's layout has it ([CodeLayout.heightAt]).
  @override
  double get height => codeLineHeight * lines.length * (1 - folded);

  @override
  Iterable<Animation<double>> get motions => [folding];

  /// Its first line as a row of its own, whose look it takes ([lookOf]).
  CodeLine get first => CodeLine(file, change, lines.first, first: false);

  @override
  Object get id => ('folding', file.path, change.id, lines.first.oldLine);
}

/// How many views of a change's removed lines, above those the code's view
/// shows as they begin to fold away or open back and below them, fold as
/// rows of their own ([codeRowsOf]): those past them come into the view
/// only once they stand under a quarter of their height.
const codeViewsBeyond = 3;

/// A folded file in one divider ([ReviewFile.folded]; S160, S202),
/// generated code's or a change too long to show whole: how many lines
/// its one change removes and adds, which a click opens, its lines read
/// then.
final class CodeFoldedFile extends CodeRow {
  const CodeFoldedFile(super.file, this.changes);

  final List<ReviewChange> changes;

  /// How many lines it folds.
  int get lines => added + removed;

  /// How many lines its change adds, and removes.
  int get added => changes.fold(0, (sum, change) => sum + change.newCount);
  int get removed => changes.fold(0, (sum, change) => sum + change.oldCount);

  /// What names it among what the code opened.
  String get key => foldedKeyOf(file);

  @override
  double get height => codeFoldHeight;

  @override
  Object get id => ('folded', file.path);
}

/// What names folded [file]'s divider among what the code opened.
String foldedKeyOf(ReviewFile file) => 'folded:${file.path}';

/// Whether [row] is one of what a file's lines come as: a line, a fold
/// between them, a reviewed change's folded lines or lines folding
/// together; not its head, nor what stands around them.
bool comesWithLines(CodeRow row) => switch (row) {
  CodeLine() ||
  CodeBlock() ||
  CodeFold() ||
  CodeReviewed() ||
  CodeFolding() => true,
  _ => false,
};

/// A row of a change whose lines are on their way (review.md, *Round 5*'s
/// *Loading*; page 72's #code-d, rule 7), one for each row its change will
/// stand as once they come: still bars where its text will be, on a plain
/// ground, its gutter empty, so that its file stands at its full height
/// from the start and what comes paints the rows that stand. The [at]th of
/// its file's rows of lines; the first says why their reading failed, once
/// it did ([ReviewCode.comingFailedOf]).
final class CodeComing extends CodeRow {
  const CodeComing(super.file, this.change, this.at);

  /// The change whose row it stands for.
  final ReviewChange change;
  final int at;

  @override
  double get height => codeLineHeight;

  @override
  Object get id => ('coming', file.path, at);
}

/// The foot of a file whose last line shows (round 5's `.eof`): the room
/// past which it has no line, with no words in it (review-eof/p1 A), so the
/// next file's head stands under it; until its text has come, as its
/// length isn't known yet, the room the fold below its last change or its
/// end will take, with nothing in it either, [known] false.
final class CodeFileEnd extends CodeRow {
  const CodeFileEnd(super.file, {this.known = true, this.failed});

  final bool known;

  /// Why the lines under its file's last change couldn't be read to its
  /// end, while it isn't [known], as Whole file read them (A273).
  final ViewFailed? failed;

  @override
  double get height => codeFoldHeight;

  @override
  Object get id => ('end', file.path);
}

/// How many rows [change] of a file stands as once its lines come, from
/// its counts (S224; S410), as [codeRowsOf] lays them out at rest: a
/// marked change folded, its lines around it and those it adds, its
/// divider for one that only removes; any other, every line.
int comingRowsOf(ReviewChange change, {required bool accepted}) => accepted
    ? change.newCount + (change.added == 0 ? 1 : 0)
    : change.newCount + change.removed;

/// The first line of [change] at the head, its first line, or the one
/// after where it stands for one that has none there; and the line after
/// its last.
int headFirstOf(ReviewChange change) =>
    change.newCount == 0 ? change.newStart + 1 : change.newStart;
int headAfterOf(ReviewChange change) =>
    change.newCount == 0 ? change.newStart + 1 : change.newEnd;

/// The same at the base.
int baseFirstOf(ReviewChange change) =>
    change.oldCount == 0 ? change.oldStart + 1 : change.oldStart;
int baseAfterOf(ReviewChange change) => change.oldCount == 0
    ? change.oldStart + 1
    : change.oldStart + change.oldCount;

/// A definition's peek as it opens (A102; page 4's `.peek`): where the name
/// is defined, and its lines from [first] with their tokens by their
/// numbers there, an SDK's definition its one line; whether its file is
/// one of the review's, which Open file shows, and whether its line is in
/// one of the review's changes, which Go to it in this diff goes to.
///
/// Or, with [CodePeekUses], the places that use the name declared at its
/// place, or implement it (A136): each place's line, trimmed, among its
/// [lines] from [first], 1, and their tokens.
typedef CodePeekRead = ({
  ReviewDefinition place,
  int first,
  List<String> lines,
  CodeTokens tokens,
  bool inReview,
  bool inDiff,
  CodePeekUses? uses,
});

/// Whether the definition [read] shows is a class's or a method's, by its
/// name's token on its line: what Implementations lists the implementations
/// of (A136).
bool implementable(CodePeekRead read) {
  final place = read.place;
  final token = (read.tokens[place.line] ?? const <CodeToken>[])
      .where((token) => token.start == place.start)
      .firstOrNull;
  return token != null &&
      (token.kind == CodeKind.type || token.kind == CodeKind.method);
}

/// What a peek lists of a name (A136): its usages or its implementations,
/// the name as the code spells it, and their places, in order.
typedef CodePeekUses = ({CodeUses kind, String name, List<CodeUse> places});

/// A definition's peek under the line that names it, [under], as [growth]
/// goes (motion.md, *The review*: a peek grows from where it was asked and
/// folds back there); one row as tall as it has grown, cut at its foot. It
/// opens at once, at a definition's room ([peekRoom]), while its [read] is
/// on its way; once it comes, its height glides to its own as [settle]
/// goes, from [from], as its lines fade in (A133). [name] is the name it
/// was asked on, as the code spells it; [failed], once its reading failed,
/// which stands in its room, saying why (loading.md); [none], once it read
/// that [name] has nothing to show (A251).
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
    this.none = false,
    this.finding,
  });

  final CodePeekRead? read;
  final ViewFailed? failed;
  final bool none;

  /// What it finds of [name] while it reads, its usages or implementations;
  /// its definition for none.
  final CodeUses? finding;
  final Animation<double> growth;
  final Animation<double> settle;
  final Object under;
  final String name;

  /// How tall it stood before its read came, which it glides from; none
  /// for one that opened with it.
  final double? from;

  /// How tall it stands open, its lines in [rows] as its card wraps them
  /// (L216), else each in one row, as it glides from where it stood into
  /// what it reads, or read.
  double wholeIn([List<CodeRows>? rows]) {
    final to = settledIn(rows);
    final from = this.from;
    return from == null ? to : from + (to - from) * settle.value;
  }

  /// How tall it stands open once it has settled into what it read, its
  /// lines in [rows] as its card wraps them, else each in one row; a
  /// definition's room while that's on its way.
  double settledIn([List<CodeRows>? rows]) => switch (read) {
    final read? => peekHeightOf(read, rows),
    null => peekRoom,
  };

  /// How tall it stands as it grows open, its lines in [rows] as its card
  /// wraps them, else each in one row.
  double heightIn([List<CodeRows>? rows]) => wholeIn(rows) * growth.value;

  /// Its height with each of its lines in one row: its pane's layout
  /// counts the rows they wrap into ([CodeLayout.restOf]).
  @override
  double get height => heightIn();

  @override
  Iterable<Animation<double>> get motions => [growth, settle];

  @override
  Object get id => ('peek', under);
}

/// A thread inline under the last of its lines the code shows (review.md,
/// *Threads inline*, p1 B; A151): folded, its one line (round 4's
/// `.th-fold`), or open, its card whole (`.th-in`), the code under it
/// moved down, as [growth] goes from 0, folded, to 1, open (motion.md, *The
/// review*: a thread under its lines opens down from its folded line as the
/// code below glides down, and folds back up into it). With no [note], the
/// box of a new note on [lines], opening from nothing under them and
/// folding back there, or from its row there and back into it, once it holds
/// words of yours, [kept] (A704). How tall it stands open is its card's, as
/// its pane's layout measures it ([CodeLayout.measured]).
final class CodeThread extends CodeRow {
  const CodeThread(
    super.file, {
    required this.note,
    required this.lines,
    required this.under,
    required this.growth,
    this.kept = true,
    this.shown = kAlwaysCompleteAnimation,
    this.onPage = false,
  });

  /// Whether it stands among a page's blocks, level with their words.
  final bool onPage;

  /// Its note's number on the page, as `n3`, or what a note you've begun goes
  /// by; none for a new note's box.
  final String? note;

  /// Whether it stands folded to its line: every thread, and a new note's box
  /// once it holds words.
  final bool kept;
  final CodeLines lines;
  final Object under;
  final Animation<double> growth;

  /// How far it stands shown: one outdated, in its file's pile
  /// ([CodePile]), as far as the pile has opened, growing from nothing
  /// under it as the code below glides down, and folding back up into it;
  /// one under its lines, all of it.
  final Animation<double> shown;

  /// How tall it stands folded: its line with the room around it, or
  /// nothing, a new note's.
  double get folded => kept ? threadFoldHeight : 0;

  /// How tall it stands as far as it has grown, [whole] tall open; folded
  /// until its card is measured; as far as it's [shown] of that.
  double heightIn(double? whole) =>
      (folded + ((whole ?? folded) - folded) * growth.value) * shown.value;

  /// Its height folded: its pane's layout measures it open.
  @override
  double get height => heightIn(null);

  @override
  Iterable<Animation<double>> get motions => [
    growth,
    if (!identical(shown, kAlwaysCompleteAnimation)) shown,
  ];

  @override
  Object get id => ('thread', note);
}

/// A folded thread's line with the room above and under it (`.th-fold`'s
/// height and margin); and how wide a thread inline stands at most, folded
/// or open (`.th-fold` and `.th-in .th-card`).
const threadFoldHeight = 34.0;
const threadWidest = 760.0;

/// The room a pane of code [tall], its rows standing as [metrics] has them, has
/// for a thread's card, short of a line of the code over it and one under it.
double threadRoomIn(double tall, CodeMetrics metrics) => math.max(
  threadFoldHeight,
  tall - metrics.top - metrics.foot - 2 * threadFoldHeight,
);

/// What [withThreads] places: a thread inline at its [lines], by its
/// [note], or a new note's box, with none, open as far as [growth] goes, and
/// folded to its line where it's [kept] ([CodeThread.kept]).
typedef CodeThreadAt = ({
  String? note,
  CodeLines lines,
  Animation<double> growth,
  bool kept,
});

/// Where [thread]'s card starts across the desktop's code: level with the text
/// of the line it's under, or the words of the page's block.
double _threadStart(CodeThread thread) =>
    thread.onPage ? CodeGutter.page.textStart * codeScale : _gutterEnd;

/// [rows] with each of [threads] under the last of its lines they show
/// ([CodeThread]), in order, those under one line one under another; one
/// whose lines none of them shows under what hides them, a fold or an
/// accepted change ([foldsIn]), whose opening shows them (A151's answer);
/// one they can't reach, nowhere: it stands in the list's Threads alone. On a
/// page, under the block that holds the last of its lines, or what hides that
/// one, whatever shows of the others (review.md, *A Markdown file reads as its
/// page*).
List<CodeRow> withThreads(List<CodeRow> rows, List<CodeThreadAt> threads) {
  if (threads.isEmpty) return rows;
  final pages = {
    for (final row in rows)
      if (row is CodeBlock || (row is CodeLine && row.onPage)) row.file.path,
  };
  final placed = <int, List<CodeThreadAt>>{};
  int under(CodeLines lines) {
    final at = rows.lastIndexWhere((row) => isIn(row, lines));
    return at < 0 ? rows.lastIndexWhere((row) => foldsIn(row, lines)) : at;
  }

  for (final thread in threads) {
    final (:file, first: _, :last, :side) = thread.lines;
    final onLast = under((file: file, first: last, last: last, side: side));
    final at = onLast >= 0 && pages.contains(rows[onLast].file.path)
        ? onLast
        : under(thread.lines);
    if (at >= 0) (placed[at] ??= []).add(thread);
  }
  return [
    for (final (at, row) in rows.indexed) ...[
      row,
      for (final thread in placed[at] ?? const <CodeThreadAt>[])
        CodeThread(
          row.file,
          note: thread.note,
          lines: thread.lines,
          under: row.id,
          growth: thread.growth,
          onPage: pages.contains(row.file.path),
          kept: thread.kept,
        ),
    ],
  ];
}

/// A file's outdated threads, piled at its foot (S284; review.md, *A
/// GitHub thread*: "A file's outdated threads pile at the margin's foot";
/// round 2's `.more`, pin 5): a line saying how many, [count], whose click
/// opens them, each standing under it as a thread inline does
/// ([CodeThread]), and folds them again; [open] while it does.
final class CodePile extends CodeRow {
  const CodePile(super.file, {required this.count, required this.open});

  final int count;
  final bool open;

  @override
  double get height => threadFoldHeight;

  @override
  Object get id => pileIdOf(file.path);
}

/// What names the pile at the foot of the file at [path] among the code's
/// rows ([CodePile]).
Object pileIdOf(String path) => ('pile', path);

/// What [withPiles] places: the outdated threads of the review's file at
/// [file], by its path, piled at its foot, [open] or not, [shown] as far
/// as it has opened, each grown as far as its own growth goes.
typedef CodePileAt = ({
  String file,
  List<CodeThreadAt> threads,
  bool open,
  Animation<double> shown,
});

/// [rows] with each of [piles] under its file's last row, past the
/// threads under it ([CodePile]), and its threads under it while it stands
/// open, or opens or folds; one whose file none of them shows, nowhere.
List<CodeRow> withPiles(List<CodeRow> rows, List<CodePileAt> piles) {
  if (piles.isEmpty) return rows;
  final under = <int, CodePileAt>{};
  for (final pile in piles) {
    final at = rows.lastIndexWhere((row) => row.file.path == pile.file);
    if (at >= 0) under[at] = pile;
  }
  return [
    for (final (at, row) in rows.indexed) ...[
      row,
      if (under[at] case final pile?) ...[
        CodePile(row.file, count: pile.threads.length, open: pile.open),
        if (!pile.shown.isDismissed)
          for (final thread in pile.threads)
            CodeThread(
              row.file,
              note: thread.note,
              lines: thread.lines,
              under: pileIdOf(pile.file),
              growth: thread.growth,
              kept: thread.kept,
              shown: pile.shown,
            ),
      ],
    ],
  ];
}

/// A file's pile of outdated threads at its foot ([CodePile]; round 2's
/// `.more`): its chevron, turning as it opens, and how many it holds, as
/// their lines since changed, a click opening it or folding it, [onTap].
class ReviewPileRow extends HookWidget {
  const ReviewPileRow({super.key, required this.pile, required this.onTap});

  final CodePile pile;
  final VoidCallback onTap;

  /// What it says of [count] outdated threads.
  static String labelOf(int count) => count == 1
      ? '1 outdated thread: its lines have changed'
      : '$count outdated threads: their lines have changed';

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final label = labelOf(pile.count);
    return ListButton(
      hovered: useState(false),
      label: label,
      expanded: pile.open,
      onTap: onTap,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            AnimatedRotation(
              turns: pile.open ? .5 : 0,
              duration: Motion.of(context).medium,
              curve: Motion.curve,
              child: Glyph(Glyphs.chevronDown, size: 11, color: palette.ink3),
            ),
            Text(
              label,
              style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
            ),
          ],
        ),
      ),
    );
  }
}

/// A thread inline as far as it has grown ([CodeThread]): folded, at rest,
/// its line, [fold]; open, its [card] with the room above and under it
/// (`.th-in`), the folded line fading out over its top as the card fades in
/// under it, as [growth] goes, the card standing as one all along, so that
/// its box keeps what you write as it opens and folds.
class ReviewThreadInline extends StatelessWidget {
  const ReviewThreadInline({
    super.key,
    required this.growth,
    required this.fold,
    this.card,
  });

  final Animation<double> growth;
  final Widget fold;
  final Widget? card;

  /// The room above and under an open card (`.th-in`'s padding).
  static const cardTop = 8.0;
  static const cardBottom = 12.0;

  @override
  Widget build(BuildContext context) {
    final card = this.card;
    if (card == null) return fold;
    return AnimatedBuilder(
      animation: growth,
      child: Padding(
        padding: const EdgeInsets.only(top: cardTop, bottom: cardBottom),
        child: card,
      ),
      builder: (context, open) {
        final t = growth.value;
        return Stack(
          children: [
            Opacity(opacity: t, child: open),
            if (t < 1)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: IgnorePointer(
                  child: Opacity(opacity: 1 - t, child: fold),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A thread as the code shows it under its lines ([ReviewCode.threadOf]):
/// how it's drawn, and what it's drawn [from], by which the code keeps it
/// built, as it does a line; none for one drawn again each time, as a new
/// note's box, which follows what you write.
typedef InlineThread = ({Object? from, Widget Function() draw});

/// The peek's room above and under it (`.peek`'s margin), its head
/// (`.peek-h`), its actions (`.peek-a`), the room under its lines and its
/// foot (`.peek-f`).
const _peekTop = 2.0;
const _peekBottom = 6.0;
const _peekHead = 28.0;
const _peekActions = 36.0;
const _peekLinesFoot = 4.0;
const _peekFoot = 34.0;

/// How tall [read]'s peek stands open: its head, its actions, its lines,
/// each as many rows tall as [rows] has it (L216), else one, a list's
/// places as many as a definition's lines at most ([peekLines]), the rest
/// scrolling (L382), and its foot, which only Go to it in this diff holds.
double peekHeightOf(CodePeekRead read, [List<CodeRows>? rows]) {
  final count = rows == null
      ? read.lines.length
      : rows.fold(0, (count, line) => count + line.count);
  return _peekTop +
      _peekHead +
      _peekActions +
      (read.uses == null ? count : math.min(count, peekLines)) *
          codeLineHeight +
      _peekLinesFoot +
      (read.inDiff ? _peekFoot : 0) +
      _peekBottom;
}

/// Lines of a definition's file a peek reads as it scrolls (L382): from
/// [first], with their tokens by their numbers; none past the file's end.
typedef CodePeekLines = ({int first, List<String> lines, CodeTokens tokens});

/// How many lines a peek reads of its file at once, as its lines scroll
/// past those it holds (L382).
const peekWindow = 40;

/// The room on the right of the peek's card, past the code's, in the
/// window's points; and, in a line's own pixels, where a line's text starts
/// in it, past its number (`.peek .cl`), and the room past its text, as the
/// code's lines leave ([RenderCodeLine.textEnd]).
const _peekEnd = 12.0;
const _peekNumberStart = 6.0;
const _peekNumberColumn = 40.0;
const _peekNumberGap = 8.0;
const _peekTextStart = _peekNumberStart + _peekNumberColumn + _peekNumberGap;
const _peekTextEnd = RenderCodeLine.textEnd;

/// How a definition's card wraps its lines in a pane whose code's lines
/// wrap as [code] has it, past their [gutter] (L216): as they do, at the room its card leaves
/// its lines' text, past the boxes' column, its number and its edges.
CodeWrap peekWrapOf(CodeWrap code, [CodeGutter gutter = CodeGutter.desktop]) =>
    !code.width.isFinite
    ? code
    : CodeWrap(
        wraps: code.wraps,
        width: math.max(
          0,
          code.width +
              gutter.textStart +
              gutter.end -
              _boxColumn -
              _peekEnd / codeScale -
              _peekTextStart -
              _peekTextEnd,
        ),
        advance: code.advance,
        style: code.style,
        scaler: code.scaler,
        zoom: code.zoom,
      );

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

/// A line of a change, or one a fold opened, which belongs to none.
///
/// The line that carries its change's box, [first], is its first changed
/// line (round 4's *A check on each change*); once its change is
/// [accepted], marked with its diff folded away, its first added line,
/// whose end says show diff. An accepted change keeps its added lines,
/// faded on a band, and its removed lines fold away (A150). While its
/// change is [marked], accepted or its diff shown again, the line of its
/// check says show diff or hide diff at its end ([saysDiff]), taking the
/// room it needs there as far as [endsRoom] stands: a row more where its
/// text's last row hasn't that room ([CodeLayout.endsRowOf]), which comes
/// and goes as its change's diff and mark move, never at once.
///
/// A removed line folds away in place as [folding] goes, from 0, open, to
/// 1, gone, and opens back as it goes back (motion.md, *The review*), the
/// code below gliding; one that only removes lines folds into its divider
/// ([CodeReviewed]) over its first removed line, the [divider], which grows
/// to the divider's height as the divider fades in over it. As a fold
/// opens, it grows open with the lines around it, where [opens] places it.
///
/// It stands [inset] in from the code's sides, its left and right alone,
/// its ground, its gutter and its text alike, its text wrapping at the room
/// left ([CodeWrap.within]), and cut to [corners] (A365): a test's lines in
/// their box under their row (page 94's `.tcode`). The code's own lines
/// stand across it.
final class CodeLine extends CodeRow {
  const CodeLine(
    super.file,
    this.change,
    this.line, {
    required this.first,
    this.marked = false,
    this.accepted = false,
    this.folding,
    this.divider = false,
    this.opens,
    this.endsRoom,
    this.same,
    this.edited = false,
    this.inset = EdgeInsets.zero,
    this.corners = BorderRadius.zero,
    this.onPage = false,
    this.barred = const [],
    this.failed = false,
  }) : assert(folding == null || opens == null);

  final ReviewChange? change;
  final ReviewLine line;
  final bool first;
  final bool marked;
  final bool accepted;
  final EdgeInsets inset;
  final BorderRadius corners;

  /// Whether you changed it, in a Markdown page's whole Markdown (A268;
  /// design page 73's `.cr.chl`): marked at its start as the change in
  /// front of you is, on the accent's faint ground ([editedGround]).
  final bool edited;

  /// Whether it stands among a Markdown file's blocks ([CodeBlock]), as what a
  /// page can't draw does: it wraps, whether its pane's lines do or not.
  final bool onPage;
  @override
  final List<ReviewChange> barred;

  /// Whether it says why a check failed, in its log (A750; page 149's `.er`):
  /// its number in the negative's ink, on its faint ground ([failedGround]).
  final bool failed;

  /// In how many places of the review the same change as its change's
  /// stands (S201; [ReviewChange.same]), on its change's first line, whose
  /// end says it ([endsOf]); none on any other line, nor for a change made
  /// once.
  final int? same;

  /// Whether its end says show diff or hide diff ([endsOf]): the line of a
  /// marked change's check.
  bool get saysDiff => first && marked;

  /// What stands at its end, where its place shows [diffs] or not: all that
  /// [endsOf] draws, and draws from.
  CodeLineSays says({required bool diffs}) => (
    same: same,
    shown: diffs && change != null && saysDiff ? accepted : null,
  );

  /// All that its line draws of it, beyond its [id]: what the desktop's code
  /// and the phone's both keep its line as built by, with what each draws of
  /// its own. A thing more it draws goes here.
  Object drawn({required bool diffs}) => (
    line,
    first,
    marked,
    accepted,
    folding,
    divider,
    edited,
    onPage,
    failed,
    inset,
    corners,
    says(diffs: diffs),
  );
  final Animation<double>? folding;
  final bool divider;
  @override
  final CodeOpens? opens;

  /// How far it takes show diff's or hide diff's room past its text, from
  /// 0 to 1, on the lines of its change that can say them, its first added
  /// line and its first changed line; none on any other.
  final Animation<double>? endsRoom;

  /// How far it has folded.
  double get folded => folding?.value ?? 0;

  /// How tall it stands as one row; as many as its line wraps into, as its
  /// pane's layout has it ([CodeLayout.heightAt]).
  @override
  double get height => switch (opens) {
    final opens? => openedHeightOf(
      opens,
      line: codeLineHeight,
      fold: codeFoldHeight,
    ),
    null when divider =>
      codeLineHeight + (codeFoldHeight - codeLineHeight) * folded,
    null => codeLineHeight * (1 - folded),
  };

  @override
  Iterable<Animation<double>> get motions => [
    ?folding,
    ?opens?.growth,
    if (endsRoom case final _EndsRoom room) room,
  ];

  @override
  bool get moves => folding != null || opens != null || endsRoom is _EndsRoom;

  @override
  Object get id => ('line', file.path, change?.id, line.oldLine, line.newLine);
}

/// A block of a Markdown file's page, with its change in it (review.md, *A
/// Markdown file reads as its page*; design page 143): what one [part] of its
/// [page] draws, in the place of the lines it stands on, which it answers for
/// at each end ([linesAt]). Its marks, its folds, its motions and its place are
/// a line's ([CodeLine]); what a page can't draw stays lines.
///
/// One edited stands once: its diff, what went beside what came, or, its change
/// [accepted], as it reads now, the two crossing as [folding] goes. One gone
/// folds away as a removed line does, and one new stays, on the band.
final class CodeBlock extends CodeRow implements PageRowDrawn {
  const CodeBlock(
    super.file,
    this.page,
    this.part, {
    this.change,
    this.changes = const [],
    this.boxed = const [],
    this.marked = false,
    this.accepted = false,
    this.folding,
    this.marking,
    this.divider = false,
    this.opens,
    this.saysShow = false,
    this.saysHide = false,
    this.same,
    this.barred = const [],
  }) : assert(folding == null || opens == null);

  final PageChange page;
  @override
  final PagePart part;

  @override
  Null get colours => null;
  @override
  Null get held => null;
  @override
  List<PagePart> get cardParts => page.cards[part.card] ?? [part];

  /// The changes it's in, or around, of those the code shows: none for one
  /// between two, or two, where they meet in one paragraph.
  final List<ReviewChange> changes;

  /// The one of them it stands in, whose marks it shows: the first of its box's,
  /// which are marked, and shown again, together ([boxesOnPage]).
  final ReviewChange? change;

  /// Those its box marks, where it carries one, as a change's first line does
  /// ([CodeLine.first]).
  final List<ReviewChange> boxed;
  @override
  bool get first => boxed.isNotEmpty;

  @override
  final List<ReviewChange> barred;

  /// Whether its box marks [change], by its id.
  bool marks(String? change) => boxed.any((each) => each.id == change);
  final bool marked;
  final bool accepted;
  final Animation<double>? folding;
  final Animation<double>? marking;

  /// Whether its change folds into its divider over it ([CodeLine.divider]).
  final bool divider;
  @override
  final CodeOpens? opens;

  /// Whether it's where its change says show diff once it's accepted, and
  /// where it says hide diff while its diff shows again.
  @override
  final bool saysShow;
  @override
  final bool saysHide;
  @override
  final int? same;

  /// How it stands among its changes, as a line's kind has it: one edited as
  /// one that came, which stays; one between changes as the head reads.
  @override
  PageStands get stands => changes.isEmpty ? PageStands.same : part.stands;
  @override
  bool get asLines => false;
  ReviewLineKind get kind => switch (stands) {
    PageStands.same => ReviewLineKind.context,
    PageStands.gone => ReviewLineKind.removed,
    PageStands.edited || PageStands.came => ReviewLineKind.added,
  };

  /// The lines it answers for at [side].
  FileLines? linesAt(CodeSide side) => part.linesAt(side);

  /// The end a note on it is on, and its own first line there.
  @override
  CodeSide get side => part.now == null ? CodeSide.base : CodeSide.head;
  int get number => part.block.lines.first;

  /// Whether its end says show diff or hide diff ([CodeLine.saysDiff]).
  @override
  bool get saysDiff => first && marked && (saysShow || saysHide);

  CodeLineSays says({required bool diffs}) =>
      (same: same, shown: diffs && saysDiff ? accepted : null);

  /// How far its diff has folded away, from 0 to 1.
  @override
  double get folded => folding?.value ?? (accepted ? 1 : 0);

  /// How far its change stands marked, from 0 to 1.
  @override
  double get markedBy => marking?.value ?? (marked ? 1 : 0);

  /// All that it draws of itself, beyond its [id] ([CodeLine.drawn]).
  Object drawn({required bool diffs}) => (
    part,
    first,
    marked,
    accepted,
    folding,
    marking,
    divider,
    says(diffs: diffs),
  );

  /// Its height is its words', as its pane's layout measures them
  /// ([CodeLayout.restOf]).
  @override
  double get height => codeLineHeight;

  @override
  Iterable<Animation<double>> get motions => [
    ?folding,
    ?marking,
    ?opens?.growth,
  ];

  @override
  bool get moves => folding != null || marking != null || opens != null;

  @override
  Object get id => (
    'block',
    file.path,
    change?.id,
    part.was?.lines.first,
    part.now?.lines.first,
  );
}

/// How a review reads a Markdown file where its code shows: as its [page], none
/// while its texts are read into one, its rows on their way meanwhile. A file
/// with none of these reads as its lines.
typedef PageRead = ({PageChange? page});

/// How far a change's line takes show diff's room, [shows], or hide diff's,
/// [hides], or both on one line, as its change's diff folds away,
/// [accepting], from 0, its diff shown, to 1, and its mark moves,
/// [marking], from 0 to 1, marked: show diff's while it's accepted, hide
/// diff's while it's marked with its diff shown again.
class _EndsRoom extends CompoundAnimation<double> {
  _EndsRoom(
    Animation<double> accepting,
    Animation<double> marking, {
    required this.shows,
    required this.hides,
  }) : super(first: accepting, next: marking);

  final bool shows;
  final bool hides;

  @override
  double get value {
    final accepted = first.value;
    final shown = shows ? accepted : 0.0;
    final hidden = hides ? next.value * (1 - accepted) : 0.0;
    return (shown + hidden).clamp(0.0, 1.0);
  }
}

/// A line's ends' room at rest: all of it, on the line of a marked change's
/// check.
const _endsRoomed = AlwaysStoppedAnimation<double>(1);

/// The first line of [change] at [side]: its lines', once read, else its
/// counts' (S224; S410); none for a change neither places.
int? firstAt(ReviewChange change, CodeSide side) {
  for (final line in change.lines) {
    if (numberAt(line, side) case final number?) return number;
  }
  if (change.oldCount == 0 && change.newCount == 0) return null;
  return side == CodeSide.head ? headFirstOf(change) : baseFirstOf(change);
}

/// The line after [change]'s last at [side], as [firstAt] reads it.
int? afterAt(ReviewChange change, CodeSide side) {
  for (final line in change.lines.reversed) {
    if (numberAt(line, side) case final number?) return number + 1;
  }
  if (change.oldCount == 0 && change.newCount == 0) return null;
  return side == CodeSide.head ? headAfterOf(change) : baseAfterOf(change);
}

/// The fold of [file]'s lines at [side] after [before] and over [after]
/// ([codeRowsOf]): above its first change with no [before], below its last
/// with no [after], to its text's end, [length]; none where no line stands
/// between them, or where where they stand isn't known.
CodeFold? codeFoldOf(
  ReviewFile file,
  CodeSide side,
  ReviewChange? before,
  ReviewChange? after, {
  int? length,
}) {
  final from = before == null ? 1 : afterAt(before, side);
  final to = switch (after) {
    final after? => switch (firstAt(after, side)) {
      final first? => first - 1,
      null => null,
    },
    null => length,
  };
  if (from == null || to == null || to < from) return null;
  return CodeFold(
    file,
    side: side,
    from: from,
    to: to,
    oldFrom: switch ((before, after)) {
      (null, _) => 1,
      (final before?, _) when afterAt(before, CodeSide.base) != null => afterAt(
        before,
        CodeSide.base,
      )!,
      // One over it with no line at the base, as one that adds lines
      // alone, counts back from the change under it.
      (_, final after?) when firstAt(after, CodeSide.base) != null =>
        firstAt(after, CodeSide.base)! - (to - from + 1),
      _ => from,
    },
    at: before == null
        ? CodeFoldAt.above
        : after == null
        ? CodeFoldAt.below
        : CodeFoldAt.between,
    before: before,
    next: after,
  );
}

/// The end [file]'s lines fold at: its head, a removed file's base.
CodeSide foldSideOf(ReviewFile file) =>
    file.status == ReviewFileStatus.removed ? CodeSide.base : CodeSide.head;

/// How far the folds of a code's files stand open as they move (motion.md,
/// *The review*): where each fold whose lines grow open or fold back, by
/// its key, stood before, [from], those past it moving as [growth] goes,
/// from 0 to 1 as they open and back as they fold; a folded file's opening,
/// by its key ([foldedKeyOf]), with any.
typedef CodeGrowing = ({
  Map<String, CodeFoldOpened> from,
  Animation<double> growth,
});

/// The rows of [sections], each file's head first with [heads], as a lens
/// over several files shows them (review.md, *Round 5*: one code view).
/// Every run of a file's lines its changes don't show folds the same way,
/// above its first change, between two and below its last ([CodeFold]),
/// each open as far as [opened] says, by its key, the lines it shows read
/// from its file's text at its end, [textOf], or from those read for it,
/// [readLines], by its file's path and end; a file [whole] names, by its
/// path, shows every one of them open. A file's text ends where [textOf]'s
/// does, else where a read for it came short, [readEnds], by its path and
/// end. While [growing] moves, the lines
/// each fold it names, by its key, shows past where it stood, as its
/// [CodeGrowing.from] says, grow open, or fold back as it goes back. Under
/// a file's last line, once it shows, its end ([CodeFileEnd]); while its
/// text hasn't come, the room it or the fold over it will take.
///
/// A file whose changes' lines are on their way stands at its full height
/// from the start (review.md, *Round 5*'s *Loading*): a row for each its
/// changes will stand as ([CodeComing]), between the folds their counts
/// tell, so that what comes paints the rows that stand and adds none.
///
/// A folded file stands folded into one divider (S160, S202), after its
/// head in a lens, until [unfolded] names it, by its key, and its lines are
/// read; its one change holds its hunks, with a fold where their numbers
/// jump.
///
/// A change of [marked] is accepted (round 4's *A check on each change*;
/// A150): its added lines stay, its removed lines fold away, and one that
/// only removes lines stands as one row ([CodeReviewed]), unless
/// [unfolded] names it, by its id, which shows its diff again. While
/// [folding] holds a change's motion, by its id, its removed lines stand,
/// folding away or opening back as it goes; while [marking] holds how far
/// its mark has gone, by its id ([markedOf]), the room show diff and hide
/// diff take moves with it too ([CodeLine.endsRoom]).
///
/// A run of lines that moves together stands as rows of its own only
/// where the code's view, [inView] lines tall, can show them (A163): each
/// row of it in the list's view is built, and as the run stands thin, all
/// of them are. A fold's or a folded file's lines growing open from their
/// divider stand as their first [inView] lines, those past them, below the
/// view's foot by the time the first fill it, standing once the run comes
/// to rest, as its rows at rest do. A change's removed lines folding away
/// or opening back stand as rows of their own from [aboveView] of them, by
/// its id, those that stood above the view as they began, and as many as
/// [codeViewsBeyond] views of them more above and below; those past them
/// stand as a few rows each side ([CodeFolding]), each of twice the lines
/// of the one nearer, as tall as they stand, so that the code around them
/// moves as it would. With no [inView], all of them move as rows of their
/// own.
///
/// A fold whose lines [reading] names, by its key, says it reads them; one
/// [failed] holds, why their reading failed. Each of [threads] stands
/// inline under its lines ([withThreads]), each of [piles] at its file's
/// foot ([withPiles]), a definition's [peek] right under the line it was
/// asked on. A Markdown file that reads as its page ([pageOf]) stands as its
/// blocks in place of its lines ([CodeBlock]), its folds, its marks and its
/// changes the same; while the page is read, as one whose lines are on their
/// way. Each change's first line holds its box, a review's mark, but
/// with no [boxes], as a commit's file in History, which no mark reviews.
List<CodeRow> codeRowsOf(
  List<ReviewSection> sections, {
  required bool heads,
  bool boxes = true,
  Set<String> marked = const {},
  Set<String> unfolded = const {},
  Map<String, Animation<double>> folding = const {},
  Map<String, Animation<double>> marking = const {},
  List<String>? Function(ReviewFile file, CodeSide side)? textOf,
  Map<(String, CodeSide), Map<int, String>> readLines = const {},
  Map<(String, CodeSide), int> readEnds = const {},
  Map<String, CodeFoldOpened> opened = const {},
  Set<String> whole = const {},
  CodeGrowing? growing,
  CodePeekDrawn? peek,
  List<CodeThreadAt> threads = const [],
  List<CodePileAt> piles = const [],
  Set<String> reading = const {},
  Map<String, ViewFailed> failed = const {},
  Map<String, int> same = const {},
  int? inView,
  Map<String, int> aboveView = const {},
  PageRead? Function(ReviewFile file)? pageOf,
}) {
  final rows = <CodeRow>[];
  // The [of] rows from [from] up to [to] growing open as [growth] goes, from
  // their divider's height or from none, as many of them as the view shows.
  void opening(
    _RowsIn of,
    int from,
    int to,
    Animation<double> growth, {
    bool divider = true,
  }) {
    final count = math.min(to - from, inView ?? to - from);
    for (var at = 0; at < count; at++) {
      rows.add(
        of(from + at, (growth: growth, at: at, count: count, divider: divider)),
      );
    }
  }

  // The [of] rows from [from] up to [to], standing still.
  void standing(_RowsIn of, int from, int to) {
    for (var at = from; at < to; at++) {
      rows.add(of(at, null));
    }
  }

  // Line [number] of [file] at [side], its text's, or as read for it.
  String? textAt(ReviewFile file, CodeSide side, int number) {
    final text = textOf?.call(file, side);
    if (text != null) {
      return number >= 1 && number <= text.length ? text[number - 1] : null;
    }
    return readLines[(file.path, side)]?[number];
  }

  // Line [number] of [fold], numbered as the lines around it stand.
  ReviewLine foldLine(CodeFold fold, int number, String text) => ReviewLine(
    kind: ReviewLineKind.context,
    oldLine: fold.oldFrom + number - fold.from,
    newLine: fold.side == CodeSide.head ? number : null,
    text: text,
  );

  // [fold], open as far as [opened] has it, or whole for a file [whole]
  // names: the lines it shows from its top, then what's still folded, then
  // the lines it shows from its foot; folded whole while any line it would
  // show isn't there to read, or while its file's lines are on their way,
  // its text read or not, so that none of it shows before them. A page's
  // folds its [blocks], each whole, shown with any of its lines; a fold of
  // one alone would save nothing, so it stands open.
  void foldOf(CodeFold fold, {_PageRows? blocks}) {
    final lines = fold.lines;
    if (lines <= 0) return;
    if (fold.coming) {
      return rows.add(_foldAsRead(fold, reading: reading, failed: failed));
    }
    final count = blocks?.length ?? lines;
    if (count == 0) return;
    CodeFoldOpened within(CodeFoldOpened open) {
      final down = open.down.clamp(0, lines);
      final up = open.up.clamp(0, lines - down);
      if (blocks == null) return (down: down, up: up);
      final shown = blocks.shownIn(fold, down: down, up: up);
      return count - shown.down - shown.up == 1
          ? (down: shown.down + 1, up: shown.up)
          : shown;
    }

    final open = whole.contains(fold.file.path)
        ? (down: count, up: 0)
        : within(opened[fold.key] ?? codeFoldShut);
    final from = switch (growing?.from[fold.key]) {
      final from? => within(from),
      null => open,
    };
    final shut = count - open.down - open.up;
    final foot = count - open.up;
    // The texts of the lines it shows, by their places in it.
    final texts = <int, String>{};
    if (blocks == null) {
      for (var at = 0; at < count; at++) {
        if (at >= open.down && at < foot) {
          at = foot - 1;
          continue;
        }
        final text = textAt(fold.file, fold.side, fold.from + at);
        if (text == null) {
          return rows.add(_foldAsRead(fold, reading: reading, failed: failed));
        }
        texts[at] = text;
      }
    }
    CodeRow row(int at, CodeOpens? opens) =>
        blocks?.row(at, opens) ??
        CodeLine(
          fold.file,
          null,
          foldLine(fold, fold.from + at, texts[at]!),
          first: false,
          opens: opens,
        );
    final growth = growing?.growth;
    // Those from [start] up to [end], standing still, or growing open.
    void standOrGrow(int start, int end, {required bool divider}) =>
        growth == null || start >= end
        ? standing(row, start, end)
        : opening(row, start, end, growth, divider: divider);

    // Every line shows: those it showed stand, those under them grow open
    // from its divider's height, as one run.
    if (shut <= 0) {
      final stood = math.min(from.down, count);
      final stoodFoot = math.min(from.up, count - stood);
      standing(row, 0, stood);
      standOrGrow(stood, count - stoodFoot, divider: true);
      return standing(row, count - stoodFoot, count);
    }
    final stood = math.min(from.down, open.down);
    standing(row, 0, stood);
    standOrGrow(stood, open.down, divider: false);
    rows.add(
      _foldAsRead(
        blocks == null
            ? CodeFold(
                fold.file,
                side: fold.side,
                from: fold.from + open.down,
                to: fold.to - open.up,
                oldFrom: fold.oldFrom + open.down,
                at: fold.at,
                before: fold.before,
                next: fold.next,
              )
            : blocks.left(
                fold,
                opened[fold.key] ?? codeFoldShut,
                from: open.down,
                to: foot,
              ),
        reading: reading,
        failed: failed,
      ),
    );
    // Those under it, the nearest it first, grow open from it.
    final growsFoot = open.up - math.min<int>(from.up, open.up);
    standOrGrow(foot, foot + growsFoot, divider: false);
    standing(row, foot + growsFoot, count);
  }

  // [file]'s foot under [last], its last change: the fold below it, and its
  // end once its last line shows; the room they'll take while its text
  // hasn't come. A page's folds its [blocks].
  void footOf(
    ReviewFile file,
    CodeSide side,
    ReviewChange last, {
    _PageRows? blocks,
  }) {
    // An added file's lines, or a removed one's, are all its changes', its
    // end where the last stops; another's is its text's.
    final length = switch (file.status) {
      ReviewFileStatus.added ||
      ReviewFileStatus.removed => (afterAt(last, side) ?? 1) - 1,
      _ => textOf?.call(file, side)?.length ?? readEnds[(file.path, side)],
    };
    if (length == null) {
      rows.add(
        CodeFileEnd(
          file,
          known: false,
          failed: failed[codeFoldKeyOf(file, side, last)],
        ),
      );
      return;
    }
    final below = codeFoldOf(file, side, last, null, length: length);
    final before = rows.length;
    if (below != null) foldOf(below, blocks: blocks);
    final shows = rows.length == before || rows.last is! CodeFold;
    if (shows) rows.add(CodeFileEnd(file));
  }

  // [file]'s [page] with [changes], those the code shows of its own: each
  // change's blocks, and between two what stands, folded as its lines are. A
  // change the code doesn't show stands as the head reads.
  void pageRowsOf(
    ReviewFile file,
    List<ReviewChange> changes,
    PageChange page,
  ) {
    final side = foldSideOf(file);
    final parts = page.parts;
    final shown = _placesIn(file, changes);
    _PageRows between(int from, int to) => _PageRows(
      file,
      page,
      [
        for (final part in parts.getRange(from, to))
          if (part.now != null || side == CodeSide.base) part,
      ],
      side: side,
      textAt: (number) => textAt(file, side, number) ?? '',
    );
    var at = 0;
    ReviewChange? before;
    for (final box in page.boxesOf(shown.keys)) {
      final its = [for (final place in box.changes) shown[place]!];
      if (codeFoldOf(file, side, before, its.first) case final fold?) {
        foldOf(fold, blocks: between(at, box.from));
      }
      _changeOnPage(
        rows,
        _PageRows(
          file,
          page,
          parts.sublist(box.from, box.to),
          side: side,
          textAt: (number) => textAt(file, side, number) ?? '',
          shown: shown,
        ),
        its,
        box: box.at - box.from,
        marked: marked,
        unfolded: unfolded,
        folding: folding[its.first.id],
        marking: marking[its.first.id],
        same: same[its.first.same],
        boxes: boxes,
      );
      at = box.to;
      before = its.last;
    }
    if (before != null) {
      footOf(file, side, before, blocks: between(at, parts.length));
    }
  }

  // [change]'s lines, [accepted] or not, its removed lines folding as
  // [folding] goes, show diff's and hide diff's room as it and [marking]
  // go.
  void linesOf(
    ReviewFile file,
    ReviewChange change, {
    bool marked = false,
    bool accepted = false,
    Animation<double>? folding,
    Animation<double>? marking,
  }) {
    final lines = change.lines;
    final adds = lines.any((line) => line.kind == ReviewLineKind.added);
    // Show diff's line, its first added line, and hide diff's, its first
    // changed line, each taking their room as far as the change stands.
    final saysShow = lines.indexWhere(
      (line) => line.kind == ReviewLineKind.added,
    );
    final saysHide = lines.indexWhere(
      (line) => line.kind != ReviewLineKind.context,
    );
    Animation<double>? roomOf(int at) => _roomed(
      folding,
      marking,
      marked: marked,
      accepted: accepted,
      shows: at == saysShow,
      hides: at == saysHide,
    );

    // Its removed lines gone at rest once it's accepted; one that only
    // removes lines in its divider, at its first.
    final hides = accepted && folding == null;
    var divided = false;
    final box = switch (lines.indexWhere(
      (line) => accepted && adds
          ? line.kind == ReviewLineKind.added
          : line.kind != ReviewLineKind.context,
    )) {
      -1 => 0,
      final at => at,
    };
    var run = 0;
    int? lastOld;
    int? lastNew;
    // Which of its removed lines fold as rows of their own, counted from
    // its first: those the view can show while they stand over a quarter
    // of their height.
    final rowsOwn = switch ((folding, inView)) {
      (_?, final inView?) => (
        from: (aboveView[change.id] ?? 0) - codeViewsBeyond * inView,
        to: (aboveView[change.id] ?? 0) + (1 + codeViewsBeyond) * inView,
      ),
      _ => null,
    };
    var removed = 0;
    // Its removed lines past them, as rows of a few of them each, each
    // row twice the lines of the one nearer them: the list keeps what it
    // shows in place by the first row it lays out above the view, which
    // must move as the lines it stands for would (motion.md, *The review*:
    // its removed lines fold away in place). One row for all of them,
    // whose top stands still, left the view past the code's foot as they
    // folded under it.
    final together = <ReviewLine>[];
    int? piece;
    void standTogether() {
      if (together.isEmpty) return;
      rows.add(CodeFolding(file, change, [...together], folding: folding!));
      together.clear();
    }

    int pieceOf(int removed, ({int from, int to}) own, int inView) {
      final above = removed < own.from;
      final away = above ? own.from - 1 - removed : removed - own.to;
      final piece = (away ~/ inView + 1).bitLength;
      return above ? -piece : piece;
    }

    for (final (at, line) in lines.indexed) {
      // A folded file's one change holds all its hunks (S160): where their
      // lines' numbers jump, the lines between them fold.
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
              // Named by where it jumps, so that each fold of its one
              // change keeps a key of its own.
              ReviewChange(
                id: '${change.id}@$at',
                lines: lines.sublist(run, at),
              ),
              ReviewChange(id: change.id, lines: lines.sublist(at)),
            )
            case final fold?) {
          standTogether();
          foldOf(fold);
        }
        run = at;
      }
      lastOld = line.oldLine ?? lastOld;
      lastNew = line.newLine ?? lastNew;
      if (line.kind != ReviewLineKind.removed) {
        standTogether();
        rows.add(
          CodeLine(
            file,
            change,
            line,
            first: boxes && at == box,
            marked: marked,
            accepted: accepted,
            endsRoom: roomOf(at),
            same: boxes && at == box ? same[change.same] : null,
          ),
        );
        continue;
      }
      if (hides) {
        if (!adds && !divided) {
          rows.add(CodeReviewed(file, change, same: same[change.same]));
        }
        divided = true;
        continue;
      }
      // Its divider, its box's line and those that say show diff or hide
      // diff stand on their own wherever they are.
      final own =
          rowsOwn == null ||
          (!adds && !divided) ||
          at == box ||
          at == saysShow ||
          at == saysHide ||
          (removed >= rowsOwn.from && removed < rowsOwn.to);
      if (!own) {
        final of = pieceOf(removed++, rowsOwn, inView!);
        if (of != piece) standTogether();
        piece = of;
        together.add(line);
        continue;
      }
      removed++;
      standTogether();
      rows.add(
        CodeLine(
          file,
          change,
          line,
          first: boxes && at == box,
          marked: marked,
          accepted: accepted,
          folding: folding,
          divider: !adds && folding != null && !divided,
          endsRoom: roomOf(at),
          same: boxes && at == box ? same[change.same] : null,
        ),
      );
      divided = true;
    }
    standTogether();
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
    if (file.folded) {
      final key = foldedKeyOf(file);
      final read = changes.any((change) => change.lines.isNotEmpty);
      switch (growing) {
        // Opening from its divider once its lines are read, as a click on
        // it does.
        case final growing? when growing.from.containsKey(key) && read:
          final lines = [for (final change in changes) ...change.lines];
          opening(
            (at, opens) =>
                CodeLine(file, null, lines[at], first: false, opens: opens),
            0,
            lines.length,
            growing.growth,
          );
          continue;
        case _ when !read || !unfolded.contains(key):
          rows.add(CodeFoldedFile(file, changes));
          continue;
      }
    }
    final side = foldSideOf(file);
    // A binary file's, one renamed with no line changed, or a folded one,
    // whose text is never read (S202), has no line to fold, nor an end to
    // show.
    final folds =
        !file.binary &&
        !file.folded &&
        changes.any((change) => firstAt(change, side) != null);
    // Its lines on their way, read as it shows (S224): a row for each; one
    // for a file whose changes count none, as one renamed with no line
    // changed, so that it shows, and reads them.
    // One that reads as its page comes with it.
    final read = file.folded || file.binary ? null : pageOf?.call(file);
    if (read?.page case final page? when !file.linesComing) {
      pageRowsOf(file, changes, page);
      continue;
    }
    final coming = file.linesComing || read != null;
    final none =
        coming &&
        changes.every(
          (change) =>
              comingRowsOf(
                change,
                accepted:
                    marked.contains(change.id) && !unfolded.contains(change.id),
              ) ==
              0,
        );
    var at = 0;
    ReviewChange? before;
    for (final change in changes) {
      if (folds) {
        if (codeFoldOf(file, side, before, change) case final fold?) {
          foldOf(fold);
        }
      }
      final accepted =
          marked.contains(change.id) && !unfolded.contains(change.id);
      if (coming) {
        final count = none && at == 0
            ? 1
            : comingRowsOf(change, accepted: accepted);
        for (var row = 0; row < count; row++) {
          rows.add(CodeComing(file, change, at++));
        }
      } else {
        linesOf(
          file,
          change,
          marked: marked.contains(change.id),
          accepted: accepted,
          folding: folding[change.id],
          marking: marking[change.id],
        );
      }
      before = change;
    }
    if (folds && before != null) footOf(file, side, before);
  }
  return withPeek(withPiles(withThreads(rows, threads), piles), peek);
}

/// What makes the row at a place of a run, growing open where it's given.
typedef _RowsIn = CodeRow Function(int at, CodeOpens? opens);

/// A run of a [page]'s parts of its [file], as the code's rows: a block's own,
/// and lines for what a page can't draw. [shown] holds the changes the code
/// shows, by their places in the file; a run between two has none, and stands
/// as the file reads at its [side].
final class _PageRows {
  const _PageRows(
    this.file,
    this.page,
    this.parts, {
    required this.side,
    required this.textAt,
    this.shown = const {},
  });

  final ReviewFile file;
  final PageChange page;
  final List<PagePart> parts;
  final CodeSide side;

  /// A line of the file at its [side], by its number.
  final String Function(int number) textAt;
  final Map<int, ReviewChange> shown;

  int get length => parts.length;

  /// How many blocks [fold] shows from its top, [down] of its lines open there,
  /// and from its foot, [up] of them: each whole that any of them is in.
  CodeFoldOpened shownIn(CodeFold fold, {required int down, required int up}) {
    var over = 0;
    while (down > 0 &&
        over < length &&
        _linesOf(parts[over]).first < fold.from + down) {
      over++;
    }
    var under = 0;
    while (up > 0 &&
        over + under < length &&
        _linesOf(parts[length - 1 - under]).last > fold.to - up) {
      under++;
    }
    return (down: over, up: under);
  }

  /// What's left of [fold] with [open] of its lines open, hiding the blocks
  /// from [from] up to [to].
  CodeFold left(
    CodeFold fold,
    CodeFoldOpened open, {
    required int from,
    required int to,
  }) {
    final down = open.down.clamp(0, fold.lines - 1);
    final up = open.up.clamp(0, fold.lines - 1 - down);
    return CodeFold(
      fold.file,
      side: fold.side,
      from: fold.from + down,
      to: fold.to - up,
      oldFrom: fold.oldFrom + down,
      at: fold.at,
      before: fold.before,
      next: fold.next,
      hides: parts
          .getRange(from, to)
          .fold<int>(0, (sum, part) => sum + _countOf(_linesOf(part))),
    );
  }

  FileLines _linesOf(PagePart part) => part.block.lines;
  static int _countOf(FileLines lines) => lines.last - lines.first + 1;

  /// The changes [part] is in, of those the code shows.
  List<ReviewChange> changesOf(PagePart part) => [
    for (final at in part.changes) ?shown[at],
  ];

  /// [change]'s lines by their numbers at the end they're read at.
  static Map<(CodeSide, int), ReviewLine> _placesOf(ReviewChange change) => {
    for (final line in change.lines)
      if (numberAt(line, sideOf(line)) case final number?)
        (sideOf(line), number): line,
  };

  /// The row of the part at [at], between two changes.
  CodeRow row(int at, CodeOpens? opens) {
    final part = parts[at];
    return part.block.written
        ? CodeLine(
            file,
            null,
            line(part),
            first: false,
            opens: opens,
            onPage: true,
          )
        : CodeBlock(file, page, part, opens: opens);
  }

  /// The line [part] is, one a page can't draw: [among], its change's own by
  /// their places ([_placesOf]), where they hold it, so that its words are
  /// marked as the code marks them.
  ReviewLine line(
    PagePart part, [
    Map<(CodeSide, int), ReviewLine> among = const {},
  ]) {
    final was = part.wasLines == null ? null : part.was?.lines.first;
    final now = part.now?.lines.first;
    final its = now != null
        ? among[(CodeSide.head, now)]
        : among[(CodeSide.base, was!)];
    if (its != null) return its;
    final number = now ?? was!;
    return ReviewLine(
      kind: ReviewLineKind.context,
      oldLine: now == null ? was : part.wasLines?.first,
      newLine: now,
      text: textAt(number),
    );
  }
}

/// [changes], those a review shows of [file], by their places among its own.
Map<int, ReviewChange> _placesIn(ReviewFile file, List<ReviewChange> changes) {
  final places = {
    for (final (at, change) in file.changes.indexed) change.id: at,
  };
  return {for (final change in changes) ?places[change.id]: change};
}

/// [changes], those a review shows of [file], as the boxes of its [page] mark
/// them, and Mark and go to the next: each alone, or with those that change a
/// block with it ([PageChange.boxesOf]).
List<List<ReviewChange>> boxesOnPage(
  ReviewFile file,
  PageChange page,
  List<ReviewChange> changes,
) {
  final shown = _placesIn(file, changes);
  return [
    for (final box in page.boxesOf(shown.keys))
      [for (final place in box.changes) shown[place]!],
  ];
}

/// Adds to [rows] those of [boxed], the changes of one box, which are marked and
/// shown again together, their parts of the page [blocks], as their lines would
/// stand ([codeRowsOf]): marked, their diff folded away, or shown again, by
/// [marked] and [unfolded]; what went goes as [folding] does, or folds into its one row where they only remove; and what
/// came stays. Their box stands on the part at [box] ([PageChange.boxesOf]), or
/// on the first that stays, once it's gone.
void _changeOnPage(
  List<CodeRow> rows,
  _PageRows blocks,
  List<ReviewChange> boxed, {
  required int box,
  required Set<String> marked,
  required Set<String> unfolded,
  required Animation<double>? folding,
  required Animation<double>? marking,
  required int? same,
  required bool boxes,
}) {
  final change = boxed.first;
  final parts = blocks.parts;
  final marks = marked.contains(change.id);
  final accepted = marks && !unfolded.contains(change.id);
  final hides = accepted && folding == null;
  final hidesAt = parts[box].stands.changed ? box : -1;
  final showsAt = hidesAt < 0
      ? -1
      : parts.indexWhere(
          (part) => part.stands.changed && part.now != null,
          hidesAt,
        );
  final stays = showsAt >= 0;
  final boxAt = accepted && stays ? showsAt : box;
  // One of blank lines alone changes no block: its bar is beside its box's.
  final barsFrom = parts.indexWhere((part) => part.stands.changed);
  final barsTo = parts.lastIndexWhere((part) => part.stands.changed);
  final lines = parts.any((part) => part.block.written)
      ? {for (final change in boxed) ..._PageRows._placesOf(change)}
      : const <(CodeSide, int), ReviewLine>{};
  var divided = false;
  for (final (at, part) in parts.indexed) {
    final gone = part.stands == PageStands.gone;
    if (gone && hides) {
      if (!stays && !divided) {
        rows.add(CodeReviewed(blocks.file, change, same: same));
      }
      divided = true;
      continue;
    }
    final first = boxes && at == boxAt;
    final barred = barsFrom < 0 ? at == box : at >= barsFrom && at <= barsTo;
    final divider = gone && !stays && folding != null && !divided;
    if (gone) divided = true;
    if (part.block.written) {
      rows.add(
        CodeLine(
          blocks.file,
          change,
          blocks.line(part, lines),
          first: first,
          marked: marks,
          accepted: accepted,
          folding: gone ? folding : null,
          divider: divider,
          endsRoom: at == hidesAt || at == showsAt
              ? _roomed(
                  folding,
                  marking,
                  marked: marks,
                  accepted: accepted,
                  shows: at == showsAt,
                  hides: at == hidesAt,
                )
              : null,
          same: first ? same : null,
          onPage: true,
          barred: barred ? boxed : const [],
        ),
      );
      continue;
    }
    rows.add(
      CodeBlock(
        blocks.file,
        blocks.page,
        part,
        change: change,
        changes: switch (blocks.changesOf(part)) {
          final held when held.isNotEmpty => held,
          _ => boxed,
        },
        boxed: first ? boxed : const [],
        marked: marks,
        accepted: accepted,
        folding: part.stands.changed ? folding : null,
        marking: part.stands.changed ? marking : null,
        divider: divider,
        saysShow: at == showsAt,
        saysHide: at == hidesAt,
        same: first ? same : null,
        barred: barred ? boxed : const [],
      ),
    );
  }
}

/// How far a line where a change says show diff, [shows], or hide diff,
/// [hides], takes its room: as its [folding] and its [marking] go, or at rest;
/// none for one that takes none.
Animation<double>? _roomed(
  Animation<double>? folding,
  Animation<double>? marking, {
  required bool marked,
  required bool accepted,
  required bool shows,
  required bool hides,
}) {
  if (!shows && !hides) return null;
  if (folding == null && marking == null) {
    final roomed = (shows && accepted) || (hides && marked && !accepted);
    return roomed ? _endsRoomed : null;
  }
  return _EndsRoom(
    // At rest as their motion would, so that the room moves only as they do.
    folding ??
        (accepted ? kAlwaysCompleteAnimation : kAlwaysDismissedAnimation),
    marking ?? (marked ? kAlwaysCompleteAnimation : kAlwaysDismissedAnimation),
    shows: shows,
    hides: hides,
  );
}

/// [fold] saying it reads its lines while [reading] names it, by its key,
/// or why their reading failed, as [failed] holds it; as it is else.
CodeFold _foldAsRead(
  CodeFold fold, {
  required Set<String> reading,
  required Map<String, ViewFailed> failed,
}) => reading.contains(fold.key) || failed.containsKey(fold.key)
    ? fold.readingAs(
        reading: reading.contains(fold.key),
        failed: failed[fold.key],
      )
    : fold;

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
      none: peek.none,
      finding: peek.finding,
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
      before: before,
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
      before: before,
      next: after,
    );
  }
  return null;
}

/// What the code's language reads of it (A102; A129), every line's from
/// one place, its file's at its end (review.md, *Round 5*'s *The code*):
/// each file's tokens at both ends, every line's (S410), and its changes'
/// symbols, as its language's server read them; and each file's colours as
/// their grammars read them ([CodeGrammar]), its whole text once the review
/// holds it, which the server's refine ([refinedBy]). A change's line, a
/// fold's and Whole file's colour the same.
@immutable
class CodeLanguage {
  const CodeLanguage({this.code = const {}, this.grammar = const {}});

  final Map<String, ReviewFileCode> code;
  final Map<String, ReviewFileCode> grammar;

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
      grammar[file.path]?.at(side, number) ?? const [],
      code[file.path]?.at(side, number) ?? const [],
    );
  }

  /// [change]'s enclosing symbol in [file], as `lockUserClock`; none for
  /// one in none, or not read yet.
  String? symbolOf(ReviewFile file, ReviewChange? change) =>
      change == null ? null : code[file.path]?.symbols[change.id];

  /// What [file]'s lines take their tokens from, each the same until its
  /// colours change (A133): a line's tokens are worked out again only once
  /// one of them changed, for each colour version.
  CodeSources sourcesOf(ReviewFile file, CodeSide side) =>
      (grammar: grammar[file.path], code: code[file.path]);
}

/// What a file's lines take their tokens from ([CodeLanguage]).
typedef CodeSources = ({Object? grammar, Object? code});

/// Each line's tokens and its text's spans, kept with the line (A133), for
/// the desktop's code and the phone's alike: worked out again only once
/// the sources they come from, its text or the theme changed, as each
/// colour version comes; as many lines as a few screens hold ([keep]).
class CodeLineCache {
  final _tokens = <Object, ({CodeSources sources, List<CodeToken> tokens})>{};
  final _spans =
      <
        (Object, Object),
        ({
          String text,
          List<CodeToken> tokens,
          List<WordRange> words,
          List<CodeBracket> brackets,
          Palette palette,
          TextSpan span,
        })
      >{};

  /// How many lines each of what's kept with them holds at most.
  static const kept = 1024;

  /// The rows the widest line of was last worked out, at the wrap it was,
  /// and how wide it stands.
  (List<CodeRow>, CodeWrap, double)? _widest;

  /// How wide the widest of [rows]' lines stands whole, as [wrap] measures
  /// it: worked out once for each rows and wrap.
  double widestOf(List<CodeRow> rows, CodeWrap wrap) {
    if (_widest case (
      final had,
      final at,
      final width,
    ) when identical(had, rows) && at == wrap) {
      return width;
    }
    var widest = 0.0;
    for (final row in rows) {
      if (row is CodeLine) {
        widest = math.max(widest, lineRowsOf(row.line.text, wrap).width);
      }
    }
    _widest = (rows, wrap, widest);
    return widest;
  }

  /// Keeps [value] for [key] in [held], for no more than [kept] lines: past
  /// them, the one kept longest ago goes as this one comes, however far the
  /// code scrolls with its rows the same.
  static void keep<K, V>(Map<K, V> held, K key, V value) {
    held
      ..remove(key)
      ..[key] = value;
    if (held.length > kept) held.remove(held.keys.first);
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
    keep(_tokens, row.id, (sources: sources, tokens: tokens));
    return tokens;
  }

  /// [row]'s text drawn in [look], as [draw] draws it from its [text], its
  /// [tokens]' colours in [palette] and the [words] it changes.
  TextSpan spanOf(
    CodeLine row,
    String text,
    List<CodeToken> tokens,
    Palette palette, {
    required Object look,
    required TextSpan Function() draw,
    List<WordRange> words = const [],
    List<CodeBracket> brackets = const [],
  }) {
    final key = (row.id, look);
    final keptSpan = _spans[key];
    if (keptSpan != null &&
        keptSpan.text == text &&
        identical(keptSpan.tokens, tokens) &&
        identical(keptSpan.words, words) &&
        identical(keptSpan.brackets, brackets) &&
        identical(keptSpan.palette, palette)) {
      return keptSpan.span;
    }
    final span = draw();
    keep(_spans, key, (
      text: text,
      tokens: tokens,
      words: words,
      brackets: brackets,
      palette: palette,
      span: span,
    ));
    return span;
  }

  static bool _same(CodeSources a, CodeSources b) =>
      identical(a.grammar, b.grammar) && identical(a.code, b.code);
}

/// Lines of a file, from [first] to [last] at an end of the review, [side],
/// as a note's are: the head's, or the base's for lines a change removed;
/// the file named as it stands there ([pathAt]).
typedef CodeLines = ({String file, int first, int last, CodeSide side});

/// What the cursor's line ends with past its text, as its blame (A153), the
/// room it takes there whole, in the code's own pixels at the text's
/// scale, and the room its first words take ([CodeLayout.endCursor]).
typedef CodeCursorEnd = ({Widget end, double room, double lead});

/// [line]'s number at [side]; none for a line that isn't there.
int? numberAt(ReviewLine line, CodeSide side) => switch (side) {
  CodeSide.head => line.newLine,
  CodeSide.base => line.oldLine,
};

/// The end a line is noted at: the head, unless a change removed it.
CodeSide sideOf(ReviewLine line) =>
    line.newLine == null ? CodeSide.base : CodeSide.head;

/// How many scopes the code keeps over its top at most, scrolled
/// [scrolledDown] past its rows' top (A298): up to three, no more than the
/// lines it has scrolled down, so that none covers a line it can't scroll
/// out from under them; at its top, none.
int codeScopesMost(double scrolledDown) =>
    math.min(3, math.max(0.0, scrolledDown / codeLineHeight).floor());

/// The scopes the code keeps over its top while line [line] of a file is
/// its top line, [most] of them at most ([codeScopesMost]): those of the
/// file's [symbols] holding it that open on a line above it
/// ([scopesOver]), each on a line the file's [text] holds; none while its
/// text hasn't come.
List<CodeSymbol> codeScopesKept(
  List<CodeSymbol> symbols,
  int line,
  CodeText? text, {
  required int most,
}) => text == null || most == 0
    ? const []
    : [
        for (final scope in scopesOver(symbols, line, most: most))
          if (scope.line <= text.lines.length) scope,
      ];

/// What [file] is called at [side]: at the base, what a rename moved it
/// from, as the server reads a note's file at its commit.
String pathAt(ReviewFile file, CodeSide side) =>
    side == CodeSide.base ? file.from ?? file.path : file.path;

/// The path of each of [files] by what it's called at each end, the first
/// that is.
Map<(String, CodeSide), String> pathsIn(List<ReviewFile> files) {
  final named = <(String, CodeSide), String>{};
  for (final file in files) {
    for (final side in CodeSide.values) {
      named.putIfAbsent((pathAt(file, side), side), () => file.path);
    }
  }
  return named;
}

/// The lines [note] is on now, at an end of [review]: where the server
/// placed it (S284), carried to its folder's head or base from an older
/// commit, their numbers and their file as they stand there; none once
/// it's outdated, its lines changed or its file gone ([Review.state]'s
/// [ReviewState.outdated]). One not placed yet stands on its lines as
/// written: the base's for a note written on its file's base, its
/// folder's in a chat's work ([Review.endsOf]), the head's else, as the
/// server reads a note's lines at its commit (SPEC §27). None for a note
/// on no lines.
CodeLines? codeLinesOf(PageNote note, Review? review) {
  final lines = reviewLinesOf(note.path);
  if (lines == null) return null;
  if (review?.state.places[note.id] case (:final path, :final side)) {
    return switch (reviewLinesOf(path ?? '')) {
      (:final file, :final first, :final last) => (
        file: file,
        first: first,
        last: last,
        side: side,
      ),
      null => null,
    };
  }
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

/// Of [lines], at an end of [review], those GitHub takes a comment on (A723):
/// the ones its diff shows, in one hunk ([linesGitHubTakes]), as their file's
/// changes have it, each with the lines around it; null for none, as in a file
/// the review doesn't change. [lines] themselves where the review can't tell,
/// as for a file shown folded, whose changes come as one: the server looks
/// again as you post.
CodeLines? linesOnGitHub(CodeLines lines, Review review) {
  final file = review.files
      .where((each) => pathAt(each, lines.side) == lines.file)
      .firstOrNull;
  if (file == null) return null;
  if (file.folded || file.binary) return lines;
  final shown = linesGitHubTakes(lines.first, lines.last, [
    for (final change in file.changes)
      switch (lines.side) {
        CodeSide.base => (start: change.oldStart, count: change.oldCount),
        CodeSide.head => (start: change.newStart, count: change.newCount),
      },
  ]);
  return shown == null
      ? null
      : (
          file: lines.file,
          first: shown.first,
          last: shown.last,
          side: lines.side,
        );
}

/// Whether GitHub takes a comment on none of the lines [note] is on now
/// ([linesOnGitHub]; [codeLinesOf]): never before the review is read, nor for
/// one outdated, whose lines Post says changed.
bool offGitHub(PageNote note, Review? review) => switch (review) {
  null => false,
  final review => switch (codeLinesOf(note, review)) {
    final lines? => linesOnGitHub(lines, review) == null,
    null => false,
  },
};

/// The file of [review] whose foot [note] piles at, outdated (S284;
/// review.md, *A GitHub thread*: "A file's outdated threads pile at the
/// margin's foot"): the one its lines were in as it was written, by what
/// the file is called at either end, while the head holds its text; none
/// for a note that isn't outdated, or whose file left the head, removed or
/// binary there, or left the review, which opens alone in the code's place.
ReviewFile? outdatedFileOf(PageNote note, Review? review) {
  if (review == null || !review.state.outdated(note.id)) return null;
  final file = reviewLinesOf(note.path)?.file;
  if (file == null) return null;
  return review.files
      .where(
        (each) =>
            (each.path == file || each.from == file) &&
            each.status != ReviewFileStatus.removed &&
            !each.binary,
      )
      .firstOrNull;
}

/// Whether [note]'s thread opens alone in the code's place, its lines as
/// written (review.md, *Round 5*'s *Threads*): one on the review itself
/// (S206), but a PR's, which opens at Conversation's top (S258; review.md,
/// *Note*); one outdated with no file to pile at ([outdatedFileOf]); or one
/// whose lines are in no file of the review, as once a later commit took
/// its file's changes back out of it.
bool opensAlone(PageNote note, Review? review) {
  if (onReviewItself(note.path)) return !(review?.ofPull ?? false);
  if (review == null) return false;
  if (review.state.outdated(note.id)) {
    return outdatedFileOf(note, review) == null;
  }
  return switch (codeLinesOf(note, review)) {
    (:final file, :final side, first: _, last: _) => !review.files.any(
      (each) => pathAt(each, side) == file,
    ),
    null => false,
  };
}

/// Whether [note]'s card quotes its lines as they were written (A196): one
/// outdated, or one whose lines no file of the review holds, which opens
/// alone, as no line of the code is them; never one on the review itself,
/// on no lines.
bool quotesItsLines(PageNote note, Review? review) =>
    review != null &&
    !onReviewItself(note.path) &&
    (review.state.outdated(note.id) || opensAlone(note, review));

/// Whether a lens that keeps [bright] bright fades [row]'s line: one
/// another commit wrote, by its key in its file's folder
/// ([ReviewFile.commitKey]), as [written] says beside its lines when they
/// came bare (S517), never a line around the changes (page 4's `f`), nor
/// one whose file's commits haven't come, or failed to, which it can't
/// tell apart ([ReviewWritten.knows]).
bool fadedIn(Set<String>? bright, CodeLine row, ReviewWritten written) {
  if (bright == null ||
      row.line.kind == ReviewLineKind.context ||
      !written.knows(row.file)) {
    return false;
  }
  final commit = written.of(row.file, row.line);
  return commit == null || !bright.contains(row.file.commitKey(commit));
}

/// Whether that lens fades [row], a page's block, as it does its lines: one
/// that holds none of a line its commits wrote.
bool blockFadedIn(Set<String>? bright, CodeBlock row, ReviewWritten written) {
  if (bright == null || !row.stands.changed) return false;
  var knows = false;
  for (final change in row.changes) {
    for (final line in change.lines) {
      if (line.kind == ReviewLineKind.context) continue;
      final number = numberAt(line, sideOf(line));
      final own = row.linesAt(sideOf(line));
      if (number == null || own == null) continue;
      if (number < own.first || number > own.last) continue;
      final code = CodeLine(row.file, change, line, first: false);
      if (!fadedIn(bright, code, written)) return false;
      knows = true;
    }
  }
  return knows;
}

/// How a lens's other lines fade as the commits that wrote them come
/// after them (S517; motion.md, *The rule*: a colour's change at
/// [Motion.short] on the one curve): those of the files whose commits came
/// last, from whole to faded, as they stand; any other's at once, as a
/// lens's pick fades them ([fadedIn]). Its code's state owns it.
final class WrittenCame {
  WrittenCame(TickerProvider vsync)
    : _in = AnimationController(vsync: vsync, value: 1) {
    _curved = Motion.curved(_in);
  }

  final AnimationController _in;
  late final CurvedAnimation _curved;
  Set<String> _came = const {};

  /// The code's [now] after [was]: the files whose commits came between
  /// them fade in [motion]'s time.
  void moved(ReviewWritten was, ReviewWritten now, Motion motion) {
    final came = {
      for (final path in was.coming)
        if (!now.coming.contains(path) && now.lines.containsKey(path)) path,
    };
    if (came.isEmpty) return;
    _came = came;
    _in.duration = motion.short;
    unawaited(_in.forward(from: 0));
  }

  /// How far the fade of a line of the file at [path] has come.
  Animation<double> of(String path) =>
      _came.contains(path) ? _curved : kAlwaysCompleteAnimation;

  void dispose() {
    _curved.dispose();
    _in.dispose();
  }
}

/// Whether [row]'s change holds any of [lines], at their file and end: a
/// line, or a page's block, a new note's card can widen to ([ReviewCode]);
/// none of one of no change, nor any other row.
bool inChangeOf(CodeRow row, CodeLines lines) {
  if (pathAt(row.file, lines.side) != lines.file) return false;
  final changes = switch (row) {
    CodeLine(:final change?) => [change],
    CodeBlock(:final changes) => changes,
    _ => const <ReviewChange>[],
  };
  return changes.any(
    (change) => change.lines.any(
      (line) => switch (numberAt(line, lines.side)) {
        final at? => at >= lines.first && at <= lines.last,
        null => false,
      },
    ),
  );
}

/// Where a code whose top row is [row] reads from ([CodeCursor.where]): its
/// line, or its page's block's first; none for any other row.
CodeWhere? codeWhereOf(CodeRow row) => switch (row) {
  CodeLine(:final file, :final line) => (
    file: file,
    side: sideOf(line),
    line: numberAt(line, sideOf(line))!,
    offset: null,
  ),
  CodeBlock(:final file, :final side, :final number) => (
    file: file,
    side: side,
    line: number,
    offset: null,
  ),
  _ => null,
};

/// The lines a note on [row] takes at [side], a line's one or a page's block's
/// own; none for any other row, nor for one that isn't at that end.
FileLines? notedAt(CodeRow row, CodeSide side) => switch (row) {
  CodeLine(:final line) => switch (numberAt(line, side)) {
    final number? => (first: number, last: number),
    null => null,
  },
  CodeBlock(:final part) => part.ownAt(side),
  _ => null,
};

/// The end a note on [row] is at, a line's or a page's block's; none for any
/// other row.
CodeSide? notedSideOf(CodeRow row) => switch (row) {
  CodeLine(:final line) => sideOf(line),
  CodeBlock(:final side) => side,
  _ => null,
};

/// Whether [row] is one of [lines].
bool isIn(CodeRow row, CodeLines? lines) {
  if (lines == null || pathAt(row.file, lines.side) != lines.file) return false;
  switch (row) {
    case CodeLine(:final line):
      final at = numberAt(line, lines.side);
      return at != null && at >= lines.first && at <= lines.last;
    // A block, by any of the lines it answers for.
    case CodeBlock():
      final own = row.linesAt(lines.side);
      return own != null && own.first <= lines.last && own.last >= lines.first;
    default:
      return false;
  }
}

/// Whether [file]'s code reaches [lines]: as every run of its lines folds
/// and opens the same way, above its first change, between two and below
/// its last (review.md, *Round 5*'s *The code*), any line of a file whose
/// lines fold; a folded file's, or one with no line to fold, those its
/// changes hold alone, from the first to the last.
bool reachedIn(ReviewFile file, CodeLines lines) {
  final side = foldSideOf(file);
  if (!file.folded &&
      !file.binary &&
      lines.first >= 1 &&
      file.changes.any((change) => firstAt(change, side) != null)) {
    return true;
  }
  int? low;
  int? high;
  for (final change in file.changes) {
    for (final line in change.lines) {
      final at = numberAt(line, lines.side);
      if (at == null) continue;
      if (low == null || at < low) low = at;
      if (high == null || at > high) high = at;
    }
  }
  return low != null &&
      high != null &&
      lines.first >= low &&
      lines.last <= high;
}

/// Whether [change] removes any of [lines].
bool _removesIn(ReviewChange change, CodeLines lines) => change.lines.any(
  (line) =>
      line.kind == ReviewLineKind.removed &&
      switch (numberAt(line, lines.side)) {
        final at? => at >= lines.first && at <= lines.last,
        null => false,
      },
);

/// Whether [lines] fall in [row], a fold, an accepted change whose removed
/// lines folded away, on the line that carries its check, or one folded
/// into its divider, so that opening it shows them.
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
    case CodeReviewed(:final change) ||
        CodeLine(first: true, accepted: true, :final ReviewChange change):
      return _removesIn(change, lines);
    case CodeBlock(first: true, accepted: true, :final boxed):
      return boxed.any((change) => _removesIn(change, lines));
    // Its lines unread, it folds every line of its file.
    case CodeFoldedFile(:final changes)
        when changes.every((change) => change.lines.isEmpty):
      return true;
    case CodeFoldedFile(:final changes):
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
/// its sign. A change you marked is accepted (round 4's *A check on each
/// change*; A150): its box a green check, its changed lines' text faded as
/// [lightOf] says, its added lines on the band as [diffOf] says, and show
/// diff at the end of its check's line, which [onDiff] tells, as hide diff
/// once its diff shows again; with [bright], a lens's, the lines of the
/// other commits fade further.
/// The change in front of you, [front], wears the accent's ring on its
/// box, the box Mark and go to the next checks (review.md, *The code*).
/// The lines of the thread open, of the one rested on and of each standing
/// open are ringed, [ringed], and a click on any's opens it, [onRinged]
/// told which;
/// those a new note takes, [taken], are
/// ringed on the accent's soft ground. A thread stands inline under its
/// lines (review.md, *Threads inline*; A151), drawn by [threadOf], the
/// code's text's start in, never taller than the code's pane.
///
/// A drag down the gutter, over its numbers and signs, takes the lines it
/// passes for a new note, [onNote], as Ctrl+click on a line takes that
/// line (round 4's *Note*), and as the + the line under the pointer shows
/// in its gutter does (review.md, *Round 6*'s *Under the pointer*); with a
/// new note's card open, Shift and a click on another line of its change
/// widen its lines to there. A line under the pointer takes a faint ground,
/// unless it has its own. Where no note starts, as in a page's Markdown,
/// [onNote] is none: no +, and the gutter takes no lines. Any other click
/// puts its change in front of you, [onStand], or, on a line of no change,
/// as a file read whole in Files (A118), puts the line in front of you,
/// [onLine]. A click on a fold, or on a reviewed change's divider, opens
/// it, [onOpen]. A line at the head is noted there; a line a change
/// removed, at the base.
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
    required this.ground,
    required this.marked,
    required this.onMark,
    this.onNote,
    required this.onStand,
    required this.onOpen,
    this.onDiff,
    this.lightOf,
    this.diffOf,
    this.bright,
    this.written = ReviewWritten.none,
    this.front,
    this.ringed = const [],
    this.taken,
    this.composing = false,
    this.takenKind = ReviewBox.note,
    this.threadOf,
    this.asideOf,
    this.onPile,
    this.onRinged,
    this.onShown,
    this.language = CodeLanguage.none,
    this.onName,
    this.onPageLink,
    this.onNoteWords,
    this.quotes = const [],
    this.onLink,
    this.hoverOf,
    this.namesWait = false,
    this.peekOf,
    this.comingOf,
    this.onFold,
    this.riseOf,
    this.onLine,
    this.wraps = true,
    this.cursor,
    this.focus,
    this.places,
    this.textOf,
    this.symbolsOf,
    this.onScope,
    this.onCursor,
    this.cursorEndOf,
    this.around,
    this.indent = EdgeInsets.zero,
    this.metrics = CodeMetrics.desktop,
    this.gutter = CodeGutter.desktop,
    this.finds = false,
  });

  /// Its lines' gutter: a log's holds their numbers alone.
  final CodeGutter gutter;

  /// Whether a Find around it looks in its lines, by their numbers
  /// ([FoundScope]), and lights what it finds there.
  final bool finds;

  /// The rows, where they stand.
  final CodeLayout layout;

  /// What its rows stand among, in its one scroll, given the sliver its
  /// rows are: as History's commit, its files and the rest of its line
  /// stand around a commit's file (review.md, *Round 5*'s *Commits*;
  /// A296), what it pins over them covering their top. With none, its rows
  /// are all it scrolls.
  final List<Widget> Function(Widget rows)? around;

  /// How far in from the pane's sides its rows stand among what's
  /// [around] them, each line wrapping at the room left.
  final EdgeInsets indent;

  /// How its rows stand: the desktop's, or a box's under a row.
  final CodeMetrics metrics;

  /// The cursor that reads the code (A152; round 4's *A cursor that
  /// reads*): a click past the gutter puts it on a line, a drag or a
  /// Shift+click selects, and the keys its pane gives it move it
  /// ([CodeCursor.keyed]). It's drawn, with its line's edges, while the
  /// code has [focus]; none for none.
  final CodeCursor? cursor;
  final FocusNode? focus;

  /// The places of the symbol at the cursor, boxed, its writes darker;
  /// none for none.
  final CodePlaces? places;

  /// A file's whole text at an end, once read ([CodeText]): its brackets,
  /// each line's in its depth's colour, the guides of their blocks, and
  /// the lines of the scopes kept over the code.
  final CodeText? Function(ReviewFile file, CodeSide side)? textOf;

  /// The symbols a file declares at an end, as a tree, whose scopes around
  /// the code's top line stay over it, up to three, the innermost last
  /// (round 4's *The outer scopes stay*); a click on one, [onScope], goes
  /// to it.
  final List<CodeSymbol> Function(ReviewFile file, CodeSide side)? symbolsOf;
  final ValueChanged<CodeWhere>? onScope;

  /// A click put the cursor in the code.
  final VoidCallback? onCursor;

  /// What the cursor's line, [row], ends with past its text while the code
  /// has the focus, as its blame (A153; round 4's *Blame on the cursor's
  /// line*), and its room, its text at [scaler]; none for none. Unwrapped,
  /// the lines scroll sideways as far as it reaches; wrapped, its line takes
  /// a row more where its last row doesn't hold its first words.
  final CodeCursorEnd? Function(CodeLine row, TextScaler scaler)? cursorEndOf;

  /// Whether its long lines wrap at its width; else each line is one row,
  /// and the code scrolls sideways (review-speed/p4 n3).
  final bool wraps;

  /// The code's popups: the link, the tip and the definition.
  final CodePopups<Object?> popups;

  /// How much of its light a change's lines keep, as its marks move; whole
  /// for none.
  final Animation<double>? Function(ReviewChange change)? lightOf;

  /// How far a change's diff has folded away, as its mark or show diff
  /// moves it ([codeRowsOf]'s `folding`): its added lines' look, from the
  /// diff's, 0, to the band's, 1; none while it rests.
  final Animation<double>? Function(ReviewChange change)? diffOf;

  /// A click on show diff, at an accepted change's end, or hide diff: its
  /// diff shown again, or folded away.
  final void Function(ReviewChange change, bool shows)? onDiff;

  /// A click on a line of no change.
  final ValueChanged<CodeLine>? onLine;

  /// Ctrl+click on a name of a line: its definition's peek (A102); any click on
  /// a file a log names ([CodeKind.place]; A750).
  final void Function(CodeLine row, CodeToken name)? onName;

  /// A name of a line Ctrl+hover shows as a link, which a click would open
  /// with [onName] (A129).
  final void Function(CodeLine row, CodeToken name)? onLink;

  /// A click on a link of a Markdown file's page.
  final PageLinkTap? onPageLink;

  /// Starts a note on words selected of a page, on the lines they're in; none
  /// where [onNote] is none (A706).
  final ValueChanged<PageQuoted>? onNoteWords;

  /// The words of its pages that a note open is on, or a new one, which stay
  /// marked.
  final List<PageQuoted> quotes;

  /// What a name's language says of it, which resting on it shows.
  final Future<String?> Function(CodeLine row, CodeToken name)? hoverOf;

  /// Whether its names wait for its packages to be prepared (S961): none is
  /// pointed at or a link, as none says what it is or goes anywhere yet, and
  /// [onName] says so of any, those its grammar leaves plain too
  /// ([plainNameAt]).
  final bool namesWait;

  /// A definition's peek as the code draws it under its line.
  final Widget Function(CodePeek peek)? peekOf;

  /// How the rows of the file at a path whose lines are on their way stand
  /// ([ReviewComingRow]): whether their still bars show, the wait having
  /// held ([onItsWayAfter]), and why its lines couldn't be read, which its
  /// first row says, none while they're read. With none, the bars show.
  final CodeComingOf? comingOf;

  /// A click on a fold's button: what of [CodeFold]'s lines it opens
  /// ([CodeFoldOpen]); with none, [onOpen] opens all of them.
  final void Function(CodeFold fold, CodeFoldOpen how)? onFold;

  /// How the rows that came with the lines of the file at a path fade in
  /// where its still bars stood ([comesWithLines]), as they came after they
  /// showed (review.md, *Round 5*'s *Loading*; page 72's #code-d, rule 7);
  /// null for rows that stand. Its head, which stood already, stands.
  final Animation<double>? Function(String path)? riseOf;

  /// Each row's file's path as the row is built, shown (S161): a review
  /// asks its code then, as the server reads it only for files shown.
  final ValueChanged<String>? onShown;

  /// What the code's language reads of it: its tokens and its symbols.
  final CodeLanguage language;
  final ScrollController scroll;

  /// The code's ground, under its lines, its gutter and the scopes kept
  /// over it: the surface's in Files and in a review alike (code-ground/p1
  /// A).
  final Color ground;

  final Set<String> marked;
  final Set<String>? bright;

  /// Who wrote its files' lines that came bare, as their commits came
  /// after them ([Review.written]; S517): what a lens fades their lines by
  /// ([fadedIn]).
  final ReviewWritten written;
  final String? front;
  final List<CodeRing> ringed;
  final CodeLines? taken;

  /// Whether a new note's card is open, as its place holds it, on lines,
  /// [taken], or on none, as one on the review itself: Shift and a click
  /// then asks it first, never opening a thread nor taking lines for
  /// another note, and widens it only on a line of [taken]'s change
  /// (review.md, *Round 6*'s *Under the pointer*).
  final bool composing;

  /// The kind of the new note that takes [taken], whose colour shades its
  /// lines and rings them ([kindColourOf]).
  final ReviewBox takenKind;

  /// What a thread inline shows, folded and open ([CodeThread]).
  final InlineThread Function(CodeThread thread)? threadOf;

  /// What a row its place draws itself shows ([CodeAside]): History's row
  /// of a commit's file (A296).
  final Widget Function(CodeAside aside)? asideOf;

  /// A click on a file's pile of outdated threads, by the file's path,
  /// which opens it or folds it ([CodePile]).
  final ValueChanged<String>? onPile;
  final void Function(ReviewChange change, bool marked) onMark;
  final void Function(CodeLines lines)? onNote;
  final void Function(ReviewChange change) onStand;
  final ValueChanged<CodeRow> onOpen;
  final ValueChanged<CodeLines>? onRinged;

  /// How much of their light a change's lines keep, marked or not, when
  /// no motion moves it.
  static const lit = AlwaysStoppedAnimation<double>(1);
  static const dimmed = AlwaysStoppedAnimation<double>(
    ReviewLineRow.reviewedLight,
  );

  /// How an added line shows, at rest: as its diff's, or accepted, on the
  /// band.
  static const asDiff = AlwaysStoppedAnimation<double>(0);
  static const asAccepted = AlwaysStoppedAnimation<double>(1);

  @override
  State<ReviewCode> createState() => _ReviewCodeState();
}

/// [sliver], a code's rows, telling [onPlaced] how far down their top
/// what's pinned over them reaches, each time they're laid out among what's
/// around them ([ReviewCode.around]); where they start down its scroll is
/// the layout's ([CodeLayout.startsAt]).
class _RowsPlaced extends SingleChildRenderObjectWidget {
  const _RowsPlaced({required this.onPlaced, required Widget sliver})
    : super(child: sliver);

  final void Function(double under)? onPlaced;

  @override
  _RenderRowsPlaced createRenderObject(BuildContext context) =>
      _RenderRowsPlaced(onPlaced);

  @override
  void updateRenderObject(BuildContext context, _RenderRowsPlaced rows) =>
      rows.onPlaced = onPlaced;
}

class _RenderRowsPlaced extends RenderProxySliver {
  _RenderRowsPlaced(this.onPlaced);

  void Function(double under)? onPlaced;

  @override
  void performLayout() {
    super.performLayout();
    onPlaced?.call(constraints.overlap);
  }
}

/// A row a jump goes to, named by what it is, never by where it stands
/// among the code's rows (A164; team/p23 A): found again as the rows stand
/// anew, so that a fold, a mark or a wrap before it can't move the jump
/// off it ([goToCodeRow]).
@immutable
sealed class CodeRowKey {
  const CodeRowKey();

  /// Where it stands among [layout]'s rows; null for nowhere.
  int? indexIn(CodeLayout layout);
}

/// A row by its id ([CodeRow.id]): a line's, as a link, a symbol, a note's
/// lines, a commit's place or Files' Go to take it; the caret's
/// ([CodeCaret.row]); the line a peek stands under ([CodePeek.under]).
final class CodeRowOf extends CodeRowKey {
  const CodeRowOf(this.id);

  final Object id;

  @override
  int? indexIn(CodeLayout layout) => layout.indexOf(id);

  @override
  bool operator ==(Object other) => other is CodeRowOf && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// The row a go takes the code to, [now]: another one once another text of
/// its file comes meanwhile ([FileStands.go]).
final class CodeRowGoing extends CodeRowKey {
  const CodeRowGoing(this.now);

  final CodeRowKey Function() now;

  @override
  int? indexIn(CodeLayout layout) => now().indexIn(layout);
}

/// The first row of change [change] of the file at [path], as Space,
/// next and previous, and the change picker go to it: one of its lines,
/// its reviewed row ([CodeReviewed]) or its lines folding away
/// ([CodeFolding]), else the divider of the folded file it's of
/// ([CodeFoldedFile]), or a row of its own while its lines are on their
/// way ([CodeComing]; S224).
final class CodeChangeRow extends CodeRowKey {
  const CodeChangeRow(this.path, this.change);

  final String path;
  final String change;

  /// Whether [row] is one of its change's.
  bool holds(CodeRow row) =>
      row.file.path == path &&
      switch (row) {
        CodeLine(change: final of?) ||
        CodeReviewed(change: final of) ||
        CodeFolding(change: final of) => of.id == change,
        CodeBlock(:final changes) => changes.any((of) => of.id == change),
        CodeComing(change: final of) => of.id == change,
        CodeFoldedFile(:final changes) => changes.any((of) => of.id == change),
        _ => false,
      };

  @override
  int? indexIn(CodeLayout layout) => switch (layout.rows.indexWhere(holds)) {
    < 0 => null,
    final at => at,
  };

  @override
  bool operator ==(Object other) =>
      other is CodeChangeRow && other.path == path && other.change == change;

  @override
  int get hashCode => Object.hash(path, change);
}

/// The [place]th row, from 0, of those [change] stands as ([CodeChangeRow
/// .holds]): one of the rows its lines on their way stand as
/// ([CodeComing]), one for each row they'll stand as, or, once they've
/// come, the row that took its place, however many rows the folds around
/// them stand as meanwhile, as Whole file opens them as the lines come.
final class CodeChangeRowAt extends CodeRowKey {
  const CodeChangeRowAt(this.change, this.place);

  /// [row]'s, a row of a change whose lines are on their way, the rows of
  /// its change over it in [rows], where it stands [at], counted.
  factory CodeChangeRowAt.of(CodeComing row, List<CodeRow> rows, int at) {
    final change = CodeChangeRow(row.file.path, row.change.id);
    var place = 0;
    for (var each = at - 1; each >= 0; each--) {
      final above = rows[each];
      if (above.file.path != row.file.path) break;
      if (change.holds(above)) place++;
    }
    return CodeChangeRowAt(change, place);
  }

  final CodeChangeRow change;
  final int place;

  @override
  int? indexIn(CodeLayout layout) {
    final rows = layout.rows;
    var each = 0;
    for (var at = 0; at < rows.length; at++) {
      if (!change.holds(rows[at])) continue;
      if (each == place) return at;
      each++;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is CodeChangeRowAt &&
      other.change == change &&
      other.place == place;

  @override
  int get hashCode => Object.hash(change, place);
}

/// The first row of the file at [path], as a note whose lines its code
/// doesn't reach goes to it.
final class CodeFileRow extends CodeRowKey {
  const CodeFileRow(this.path);

  final String path;

  @override
  int? indexIn(CodeLayout layout) =>
      switch (layout.rows.indexWhere((row) => row.file.path == path)) {
        < 0 => null,
        final at => at,
      };

  @override
  bool operator ==(Object other) => other is CodeFileRow && other.path == path;

  @override
  int get hashCode => path.hashCode;
}

/// Line [number] of the file at [path], at [side], its row's [id] once it
/// shows, wherever it stands among the code's rows: its own row, else the
/// fold it's folded into, as Whole file opens the folds around it, or
/// folds them back over it (A360).
final class CodeLineAt extends CodeRowKey {
  const CodeLineAt(
    this.id, {
    required this.path,
    required this.side,
    required this.number,
  });

  /// [line]'s, a row of the file at [path] as the code draws it.
  CodeLineAt.of(CodeLine line)
    : this(
        line.id,
        path: line.file.path,
        side: sideOf(line.line),
        number: numberAt(line.line, sideOf(line.line))!,
      );

  /// [block]'s [line], or its first: where its file reads as its lines, or as
  /// its page again, what stands there of it.
  CodeLineAt.ofBlock(CodeBlock block, {CodeLines? line})
    : this(
        block.id,
        path: block.file.path,
        side: line?.side ?? block.side,
        number: line?.first ?? block.number,
      );

  /// [fold]'s first line, which stands in its place once it opens.
  CodeLineAt.firstOf(CodeFold fold)
    : this(
        (
          'line',
          fold.file.path,
          null,
          fold.oldFrom,
          fold.side == CodeSide.head ? fold.from : null,
        ),
        path: fold.file.path,
        side: fold.side,
        number: fold.from,
      );

  final Object id;
  final String path;
  final CodeSide side;
  final int number;

  @override
  int? indexIn(CodeLayout layout) {
    if (layout.indexOf(id) case final at?) return at;
    final rows = layout.rows;
    for (var at = 0; at < rows.length; at++) {
      if (rows[at].file.path != path) continue;
      final here = switch (rows[at]) {
        final CodeFold fold =>
          fold.side == side && fold.from <= number && number <= fold.to,
        final CodeBlock block => switch (block.linesAt(side)) {
          final own? => own.first <= number && number <= own.last,
          null => false,
        },
        // A block's, now that its file reads as its lines.
        final CodeLine line =>
          id is (String, String, String?, int?, int?) &&
              (id as (String, String, String?, int?, int?)).$1 == 'block' &&
              numberAt(line.line, side) == number,
        _ => false,
      };
      if (here) return at;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is CodeLineAt &&
      other.id == id &&
      other.path == path &&
      other.side == side &&
      other.number == number;

  @override
  int get hashCode => Object.hash(id, path, side, number);
}

/// What finds row [at] of [rows] again as the rows stand anew around it,
/// as folds open or fold back, or its file's lines come: a line by its
/// number, which a fold opening over it or folding back takes in its place
/// ([CodeLineAt]); a fold by its first line, which stands in its place as
/// it opens; a row of a change whose lines are on their way by its place
/// among its change's rows, which the row that takes its place keeps
/// ([CodeChangeRowAt]); any other row by its own ([CodeRowOf]). The one
/// way a row is kept in the view, held under the bar as Whole file opens
/// ([holdCodeRow]) or where you read it as the rows around it change
/// ([CodeLayout.staysBy]).
///
/// With [line], one of those a page's block answers for, the block by it, for
/// its file's lines to stand there by the one you read ([CodeLayout.keyOf]).
CodeRowKey codeRowKeyOf(List<CodeRow> rows, int at, {CodeLines? line}) =>
    switch (rows[at]) {
      final CodeLine line => CodeLineAt.of(line),
      final CodeBlock block => CodeLineAt.ofBlock(
        block,
        line: isIn(block, line) ? line : null,
      ),
      final CodeFold fold => CodeLineAt.firstOf(fold),
      final CodeComing coming => CodeChangeRowAt.of(coming, rows, at),
      final row => CodeRowOf(row.id),
    };

/// Takes the code's view to the row [key] names among [layout]'s rows, the
/// one way every jump to a row goes, in Files and Review, the desktop's and
/// the phone's (A164): the lines within a few views of the row measured
/// first, whatever else moves; then the view lands on it, its leading edge
/// [alignment] down the view plus [offset] ([CodeLayout.scrollFor]), within
/// the code's bounds, and holds it there as the code's rows lay it out
/// ([holdCodeRow]), so that where its rows measured decides where the view
/// ends. From further than [jumpsFrom], a jump to [Motion.landingGlide]
/// short of it on the side it comes from, then a glide the rest of the way
/// over [glide] (motion.md, *The review*), which a scroll of yours stops; at
/// once with no [glide]. With [lands], which says for the row's index now how
/// far down the view it stands, null for as far as [alignment] has it, it's
/// read again on each frame too: as for a thread's card, whose height is known
/// only once it's laid out near the view (A708). The row is found by [key]
/// again on each frame of
/// the glide and as it lands: where rows that fold away or grow open before
/// it, or its own that become others, put it elsewhere, the landing goes on
/// to it there, over what is left of the glide; once [key] finds none, it
/// lands where it last found it (team/p23 A). Nothing for a [key] that finds
/// no row. Its future ends as it lands.
Future<void> goToCodeRow(
  CodeLayout layout,
  ScrollController scroll,
  CodeRowKey key, {
  double alignment = 1 / 3,
  double offset = 0,
  double? Function(int index)? lands,
  required Duration glide,
  double jumpsFrom = Motion.landingGlide,
}) async {
  if (!scroll.hasClients) return;
  final index = key.indexIn(layout);
  if (index == null) return;
  final from = scroll.position;
  final tall = from.viewportDimension;
  layout.measureAround(index, tall);
  final down = alignment * tall + offset;
  var at = index;
  // Where the top of the view, scrolled by [position], lands for the row as it
  // stands now. Each frame reads the position anew: the code's view moves into
  // a selection as its file comes to read as its page, which gives the scroll
  // another position, and lets this one go.
  double landing(ScrollPosition position) {
    at = key.indexIn(layout) ?? at;
    return layout
        .scrollFor(at, lands?.call(at) ?? down)
        .clamp(position.minScrollExtent, layout.reach(position));
  }

  if (glide > Duration.zero && from is ScrollActivityDelegate) {
    final to = landing(from);
    if ((to - from.pixels).abs() > jumpsFrom) {
      from.jumpTo(
        to > from.pixels ? to - Motion.landingGlide : to + Motion.landingGlide,
      );
    }
    if (!await _glide(from, landing, glide, leaps: lands != null)) return;
  }
  double? landed;
  for (var pass = 0; pass <= _landsAgain; pass++) {
    if (!scroll.hasClients) return;
    // It lands where it stands as the rows are laid out, held there for
    // that frame: the view jumps as far as its extent, as last laid out,
    // lets it, and the rows take it the rest of the way as they're laid out,
    // as a file's that just opened, never past its end, where a scroll that
    // springs back would end as they're laid out.
    final position = scroll.position;
    final to = landing(position);
    if (landed != null && (to - landed).abs() < .5) return;
    landed = to;
    position.jumpTo(
      position.hasContentDimensions
          ? math.min(to, position.maxScrollExtent)
          : to,
    );
    holdCodeRow(
      layout,
      scroll,
      key,
      at: layout.inView(at, to),
      until: Future<void>.value(),
    );
    await SchedulerBinding.instance.endOfFrame;
    // What it lands by may be known only now, its card laid out.
    if (lands == null) return;
  }
}

/// How many frames more at the most a landing goes on, as what it lands by is
/// laid out ([goToCodeRow]).
const _landsAgain = 2;

/// Glides [position] to where [landing] has the view's top, as it has it
/// on each frame, over [over], on the motions' curve: true once it's there,
/// false where a scroll of yours, or another, stopped it first.
Future<bool> _glide(
  ScrollPosition position,
  double Function(ScrollPosition position) landing,
  Duration over, {
  bool leaps = false,
}) {
  final done = Completer<bool>();
  final tall = position.viewportDimension;
  final to = landing(position);
  final from = position.pixels;
  // From further than two views, a view short of it first, as the code's
  // list did, so that a glide builds no more than a view's rows.
  if (tall > 0 && (to - from).abs() > 2 * tall) {
    position.jumpTo(to - (to - from).sign * tall);
  }
  position.beginActivity(
    _CodeGlide(
      position as ScrollActivityDelegate,
      vsync: position.context.vsync,
      landing: landing,
      over: over,
      leaps: leaps,
      direction: (to - position.pixels).sign,
      done: (landed) {
        if (!done.isCompleted) done.complete(landed);
      },
    ),
  );
  return done.future;
}

/// A glide of the code's view to a row ([goToCodeRow]), its end read again
/// on each frame, as the rows' heights it crosses are measured or move: the
/// gap left closes by the share of the curve left, so that an end that
/// moves is followed smoothly, never back the way it came; one that [leaps]
/// goes near an end that moved far, as a landing from far off does. Any scroll
/// stops
/// it where it is, and nothing under it hears the pointer while it glides,
/// as a driven scroll's.
class _CodeGlide extends ScrollActivity {
  _CodeGlide(
    super.delegate, {
    required TickerProvider vsync,
    required this.landing,
    required this.over,
    required this.leaps,
    required this.direction,
    required this.done,
  }) {
    _ticker = vsync.createTicker(_tick)..start();
  }

  /// The view's position now, which takes the glide over from one that goes.
  ScrollPosition get position => delegate as ScrollPosition;
  final double Function(ScrollPosition position) landing;
  final Duration over;
  final bool leaps;
  double direction;
  final void Function(bool landed) done;

  late final Ticker _ticker;
  var _was = 0.0;
  var _at = Duration.zero;
  var _velocity = 0.0;
  var _landed = false;

  void _tick(Duration elapsed) {
    final to = landing(position);
    final t = math.min(1.0, elapsed.inMicroseconds / over.inMicroseconds);
    final curved = Motion.curve.transform(t);
    var now = position.pixels;
    if (leaps && (to - now).abs() > Motion.landingGlide + .5) {
      direction = (to - now).sign;
      now = to - direction * Motion.landingGlide;
    }
    var next = to;
    if (t < 1 && 1 - _was > 1e-9) {
      next = to - (to - now) * (1 - curved) / (1 - _was);
      if ((next - now) * direction < 0) next = now;
    }
    final dt = (elapsed - _at).inMicroseconds / 1e6;
    if (dt > 0) _velocity = (next - now) / dt;
    _at = elapsed;
    _was = curved;
    delegate.setPixels(next);
    if (t >= 1) {
      _landed = true;
      _velocity = 0;
      delegate.goBallistic(0);
    }
  }

  @override
  bool get shouldIgnorePointer => true;

  @override
  bool get isScrolling => true;

  @override
  double get velocity => _velocity;

  @override
  void dispose() {
    _ticker.dispose();
    done(_landed);
    super.dispose();
  }
}

/// Holds the row [key] names [at] down the code's view, its leading edge
/// there ([CodeLayout.inView]), as the rows around it stand anew and move
/// (A360; the owner, 2026-12-17: Whole file opens where you were, not at
/// the file's top): the code's rows lay it out there ([CodeLayout.held];
/// [CodeRowsSliver]), exactly, on each frame they move and each time they stand
/// anew, in the room past the code's end where the rows leave too little
/// code under it ([CodeRoomPast]), never above the code's start. It holds
/// until [until] ends and the rows have stood once more, or until a scroll
/// moves the view, or [CodeRowHold.release], or another holds a row in its
/// place; nothing while [key] finds no row.
///
/// With [past], as a row that a click opens or folds (A416), it stands there
/// however little code the rows leave under it, and once let go: the room
/// its view stands in past the code's end stays until a later scroll takes
/// it back, on a [CodeScrollController].
CodeRowHold holdCodeRow(
  CodeLayout layout,
  ScrollController scroll,
  CodeRowKey key, {
  required double at,
  required Future<void> until,
  bool past = false,
}) => CodeRowHold._(layout, scroll, CodeHeld(key, at, past: past), until);

/// A row held where it stands in the code's view ([holdCodeRow]).
class CodeRowHold {
  CodeRowHold._(
    this._layout,
    ScrollController scroll,
    this._held,
    Future<void> until,
  ) {
    _layout.held = _held;
    if (scroll.hasClients) {
      _hears(scroll);
    } else {
      // Held as its view is made, which has a scroll to hear once it's laid
      // out, this frame.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (held && scroll.hasClients) _hears(scroll);
      });
    }
    unawaited(
      until.whenComplete(() {
        if (!held) return;
        // Once the rows have stood as it ended, laid out this frame.
        SchedulerBinding.instance
          ..addPostFrameCallback((_) => release())
          ..ensureVisualUpdate();
      }),
    );
  }

  final CodeLayout _layout;
  final CodeHeld _held;
  ValueListenable<bool>? _scrolling;

  /// Whether it holds its row still.
  bool get held => identical(_layout.held, _held);

  void _hears(ScrollController scroll) =>
      _scrolling = scroll.position.isScrollingNotifier..addListener(_scrolled);

  void _scrolled() {
    if (_scrolling?.value ?? false) release();
  }

  /// It lets its row go, the view standing where it is.
  void release() {
    _scrolling?.removeListener(_scrolled);
    if (held) _layout.held = null;
  }
}

/// The room past a code's end, as VS Code's scroll past the last line:
/// as tall as its view less its last line's last row and what stands under
/// it, its file's end and the room at its foot ([CodeLayout.fromLastRow]),
/// so that its last line can stand at the view's top, and
/// every landing lands where it says however near the end its row stands,
/// ↑ and ↓ under the bar and the pill a third down, as Whole file keeps the
/// line under the bar as the folds shut under it (A360's question). Blank,
/// and the same at every scroll: after the rows, it ends their list's
/// clamping of its landings to its own end. None where the code's rows
/// stand among others' ([ReviewCode.around]), nor where the code, its rows
/// and their room over and under them, fits its view whole: every row of a
/// short file in sight, no landing moves it; but as much as brings its end
/// over what covers its view's foot, [covered] tall as it moves, as the
/// phone's sheet does (L617).
class CodeRoomPast extends StatelessWidget {
  const CodeRoomPast(this.layout, {super.key, this.covered});

  final CodeLayout layout;
  final ValueListenable<double>? covered;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final view = constraints.viewportMainAxisExtent;
      final covered = this.covered;
      return SliverToBoxAdapter(
        child: switch (constraints.precedingScrollExtent <= view) {
          true when covered != null => ValueListenableBuilder(
            valueListenable: covered,
            builder: (context, covered, _) => SizedBox(height: covered),
          ),
          true => const SizedBox.shrink(),
          false => SizedBox(height: math.max(0, view - layout.fromLastRow)),
        },
      );
    },
  );
}

/// What measures a code's lines ahead of its view (A164), the desktop's
/// code and the phone's alike: the lines within a few views of where its
/// view stands are measured before its rows are laid out ([CodeRowsSliver]), so
/// that few are measured as they come into view.
mixin CodeMeasuredAhead<T extends StatefulWidget> on State<T> {
  /// The layout whose lines it measures, and what its view is scrolled by.
  CodeLayout get followed;
  ScrollController get followedScroll;

  /// How wide its widest line measured stood as its rows were last built,
  /// which its sideways scroll takes ([CodeLayout.widest]); none while a
  /// build is asked for a wider one.
  double? _builtWidest;

  /// Its rows are built, its view [tall]: the lines its view can come to
  /// show are measured first ([viewed]).
  void listBuilt(double tall) {
    viewed(tall);
    _builtWidest = followed.widest;
  }

  /// The code's view stands where it's scrolled, [tall], else as tall as
  /// it was laid out: the lines within a few views of it are measured
  /// before its rows are laid out.
  void viewed([double? tall]) {
    final scroll = followedScroll;
    final position = scroll.hasClients ? scroll.position : null;
    final height =
        tall ??
        (position != null && position.hasViewportDimension
            ? position.viewportDimension
            : null);
    if (height == null) return;
    final layout = followed;
    layout.viewAt(
      (position != null && position.hasPixels ? position.pixels : 0) -
          layout.startsAt,
      height,
    );
    // A wider line come near as it scrolled widens its sideways scroll,
    // built again once this frame is drawn: most often before the line
    // shows, as lines are measured a few views ahead of it.
    final built = _builtWidest;
    if (tall == null && built != null && layout.widest != built) {
      _builtWidest = null;
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted) setState(() {});
        })
        ..ensureVisualUpdate();
    }
  }
}

class _ReviewCodeState extends State<ReviewCode>
    with TickerProviderStateMixin, CodeMeasuredAhead {
  /// Where its lines' text starts across it, in the window's points, and where
  /// [row]'s does: a page's block's further in ([_gutterEndOf]).
  double get _textAt => widget.gutter.textStart * codeScale;
  double _textAtOf(CodeRow? row) =>
      row is CodeBlock ? _gutterEndOf(row) : _textAt;

  /// How its lines fade as their commits come after them (S517): made as
  /// it starts, so that it goes with it, drawn or not.
  late final WrittenCame _came;

  /// The clock of the cursor's end's row more, growing open and folding
  /// away ([_endCursor]).
  late final CodeClock _clock;

  /// Where a drag down the gutter started, by its row's id, as rows may
  /// come and go under it, as a commit comes, and where it is, by the
  /// rows' index, while it goes.
  Object? _from;
  int? _to;

  /// Where the drag down the gutter started among the rows as they stand
  /// now; none with no drag, or once its line is gone.
  int? get _fromIndex => switch (_from) {
    final id? => widget.layout.indexOf(id),
    null => null,
  };

  /// The line under the pointer, by its row's id, which takes a faint
  /// ground and shows its + ([ReviewLineRow.under]); none off the lines.
  final _under = ValueNotifier<Object?>(null);

  /// Where the last press went down, which a click on a name reads.
  Offset? _downAt;

  /// How far down its rows' top what its pane pins over them reaches, as
  /// they were last laid out among what's [ReviewCode.around] them; none
  /// alone.
  double _rowsUnder = 0;

  /// Where the pointer is over the code, while it is.
  Offset? _pointer;

  /// Where the tip's name stood when last drawn, and what shows it while
  /// this code rested on it ([CodePopups.tipOwner]).
  Rect _tipAt = Rect.zero;
  final _tipPortal = OverlayPortalController();

  /// Each row as last built, with what it was built from: built again only
  /// once that changed (A133), as many as a few screens hold
  /// ([CodeLineCache.keep]). Its lines' tokens and spans are kept with
  /// them, in the layout's [CodeLayout.lines].
  final _built = <Object, ({Object drawn, Widget widget})>{};

  /// What scrolls its lines sideways while they don't wrap.
  final _sideways = WheelGlideController();

  @override
  CodeLayout get followed => widget.layout;
  @override
  ScrollController get followedScroll => widget.scroll;

  /// The width of a column of the code's type, as last measured, at the
  /// text's scale it was measured at; and the room show diff takes, at the
  /// scale and in the type it was measured in.
  (TextScaler, double)? _advanced;
  (TextScaler, TextStyle, CodeEnds)? _endsMeasured;

  /// The words selected of its pages, and where those of a note open stand.
  late final _selection = PageSelection((row) => widget.layout.indexOf(row));
  final _quotes = PageQuotes();

  /// Its rows as they stand in its place, whichever holds them: its pages' words
  /// selected, or, with no page among them, no words of theirs.
  final _rowsKey = GlobalKey();
  final _sliverKey = GlobalKey();
  final _pages = PagesAmong();

  /// Whether [event]'s press goes down on a page's words, past the gutter.
  bool _onWords(PointerDownEvent event) => switch (_pressedRow(event)) {
    final CodeBlock row => _inRows(event.localPosition).dx >= _textAtOf(row),
    _ => false,
  };

  bool _inCard(PointerDownEvent event) => _pressedRow(event) is CodeThread;

  CodeRow? _pressedRow(PointerDownEvent event) {
    final at = event.localPosition;
    final index = _underKept(at) ? null : _rowAt(at.dy);
    return index == null ? null : widget.layout.rows[index];
  }

  /// What Ctrl C copies before the cursor's line: a page's words selected.
  String? _copiedWords() => _selection.copied;

  @override
  void initState() {
    super.initState();
    _clock = CodeClock(this);
    _came = WrittenCame(this);
    widget.cursor?.words = _copiedWords;
    widget.scroll.addListener(_scrolled);
    _sideways.addListener(_scrolled);
    widget.layout.addListener(_laid);
    widget.popups.addListener(_popped);
    widget.cursor?.addListener(_cursorMoved);
    widget.focus?.addListener(_focusMoved);
    HardwareKeyboard.instance.addHandler(_keyed);
  }

  @override
  void didUpdateWidget(ReviewCode oldWidget) {
    super.didUpdateWidget(oldWidget);
    _came.moved(oldWidget.written, widget.written, Motion.of(context));
    if (oldWidget.cursor != widget.cursor) {
      oldWidget.cursor
        ?..removeListener(_cursorMoved)
        ..words = null;
      widget.cursor
        ?..addListener(_cursorMoved)
        ..words = _copiedWords;
    }
    if (oldWidget.focus != widget.focus) {
      oldWidget.focus?.removeListener(_focusMoved);
      widget.focus?.addListener(_focusMoved);
    }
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
    // One under a pointer held still is pointed at no more once none tells.
    if (!_namesTell) _pointed = null;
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
    widget.cursor?.removeListener(_cursorMoved);
    if (widget.cursor?.words == _copiedWords) widget.cursor?.words = null;
    widget.focus?.removeListener(_focusMoved);
    HardwareKeyboard.instance.removeHandler(_keyed);
    _sideways.dispose();
    _clock.dispose();
    _stops.dispose();
    _under.dispose();
    _came.dispose();
    super.dispose();
  }

  /// The cursor moved: the lines it leaves and those it comes to draw it
  /// again, and the code scrolls to keep it in sight, under the scopes
  /// kept over it.
  void _cursorMoved() {
    if (!mounted) return;
    setState(() {});
    if (widget.cursor?.takeKeyMoved() ?? false) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  /// The code took the focus, or lost it: the cursor shows only while it
  /// has it, and nothing else it draws changes with it, so a code with no
  /// cursor builds nothing, as a review given the window takes the keys
  /// (A353).
  void _focusMoved() {
    if (!mounted) return;
    // A page's words selected go with the keys, as Flutter's selection does
    // with its own, but as you leave the app's window for another.
    if (!(widget.focus?.hasFocus ?? true) &&
        SchedulerBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      _selection.clear();
    }
    if (_cursorNow != null) setState(() {});
  }

  /// Scrolls the cursor's line into sight, under the kept scopes and over
  /// the code's foot, and, its lines unwrapped, the cursor across into
  /// sight past the gutter, as little as each takes.
  void _reveal() {
    final at = widget.cursor?.at;
    final scroll = widget.scroll;
    if (!mounted || at == null || !scroll.hasClients) return;
    final layout = widget.layout;
    final index = layout.indexOf(at.row);
    if (index == null) return;
    // Its lines around it measured first, as far as it goes.
    layout.measureAround(index, scroll.position.viewportDimension);
    final row = layout.rows[index];
    if (row is CodeLine) _revealAcross(row, at);
    // The row of its line the caret stands on, as it wraps, not its line
    // whole, which can stand taller than the code.
    final within = row is CodeLine ? layout.rowsAt(row).rowOf(at.offset) : 0;
    final rowTop = layout.offsetOf(index);
    final top = rowTop + within * codeLineHeight;
    final bottom = row is CodeLine
        ? top + codeLineHeight
        : top + layout.heightAt(index);
    final position = scroll.position;
    final over = _scrolledDown + _rowsUnder + _keptHeight;
    final under =
        _scrolledDown + position.viewportDimension - widget.metrics.foot;
    // Through the one path to a row ([goToCodeRow]): its row anchored so
    // that the caret's stands under the kept scopes and what its pane pins
    // over it, or over the foot.
    if (top < over) {
      unawaited(
        goToCodeRow(
          layout,
          scroll,
          CodeRowOf(at.row),
          alignment: 0,
          offset: _rowsUnder + _keptHeight - (top - rowTop),
          glide: Duration.zero,
        ),
      );
    } else if (bottom > under) {
      unawaited(
        goToCodeRow(
          layout,
          scroll,
          CodeRowOf(at.row),
          alignment: 1,
          offset: -widget.metrics.foot - (bottom - rowTop),
          glide: Duration.zero,
        ),
      );
    }
  }

  /// Scrolls [at], the cursor on [row]'s line, across into sight while the
  /// lines don't wrap: between the gutter, which stands over the text, and
  /// the code's end, a column of room kept past it.
  void _revealAcross(CodeLine row, CodeCaret at) {
    if (widget.wraps || !_sideways.hasClients) return;
    final text = row.line.text;
    final painter = _painterOf(text);
    final double x;
    try {
      x =
          painter
              .getOffsetForCaret(
                TextPosition(offset: math.min(at.offset, text.length)),
                Rect.zero,
              )
              .dx *
          codeScale;
    } finally {
      painter.dispose();
    }
    final position = _sideways.position;
    final room = widget.layout.wrap.advance * codeScale;
    final shown =
        position.viewportDimension -
        widget.indent.horizontal -
        row.inset.horizontal -
        _textAt -
        room;
    final double to;
    if (x < position.pixels) {
      to = x - room;
    } else if (x > position.pixels + shown) {
      to = x - shown;
    } else {
      return;
    }
    _sideways.jumpTo(
      to.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
  }

  /// Its lines wrap at [width], the code's, past the gutter, as
  /// [ReviewCode.wraps] has it, each column of their type as wide as it's
  /// measured at the text's scale.
  void _wrapAt(double width) {
    final scaler = MediaQuery.textScalerOf(context);
    widget.layout.wrapAt(
      CodeWrap(
        wraps: widget.wraps,
        width: math.max(
          0,
          width / codeScale - widget.gutter.textStart - widget.gutter.end,
        ),
        advance: _advanceAt(scaler),
        style: codeMeasureStyle,
        scaler: scaler,
        zoom: codeScale,
      ),
      metrics: widget.metrics,
      gutter: widget.gutter,
      ends: _endsAt(scaler, DefaultTextStyle.of(context).style),
      across: width,
      page: PageLook(
        palette: Palette.of(context),
        scaler: scaler,
        ends: _endsAt(scaler, DefaultTextStyle.of(context).style),
        pictures: widget.layout.pictures,
      ),
    );
  }

  double _advanceAt(TextScaler scaler) {
    if (_advanced case (final at, final advance) when at == scaler) {
      return advance;
    }
    final advance = codeAdvanceOf(codeMeasureStyle, scaler);
    _advanced = (scaler, advance);
    return advance;
  }

  /// The room what a line says at its end takes past its text
  /// ([codeEndsIn]), in a line's own pixels, measured once for each scale
  /// and type.
  CodeEnds _endsAt(TextScaler scaler, TextStyle around) {
    if (_endsMeasured case (
      final at,
      final type,
      final room,
    ) when at == scaler && type == around) {
      return room;
    }
    final room = codeEndsIn(around, scaler);
    _endsMeasured = (scaler, around, room);
    return room;
  }

  /// The rows changed: those built stay for what they draw.
  void _laid() {
    if (!mounted) return;
    setState(() {});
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
  /// moves; the lines it comes near are measured before they're laid out.
  void _scrolled() {
    viewed();
    _linkAt(_pointer);
    widget.popups.moved();
    // The name it was on moved from under it.
    _point(null);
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
    if (at == null || !primaryHeld()) return null;
    if (widget.onName == null || widget.namesWait) return null;
    final index = _rowAt(at.dy);
    final row = index == null ? null : widget.layout.rows[index];
    if (row is! CodeLine) return null;
    final name = _nameAt(row, at);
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

  /// How far the code stands scrolled down past its rows' top, where the
  /// layout has them start ([CodeLayout.startsAt]; [CodeLayout.inView]),
  /// and across while its lines don't wrap, in the window's points.
  double get _scrolledDown =>
      (widget.scroll.hasClients ? widget.scroll.offset : 0) -
      widget.layout.startsAt;
  double get _across =>
      !widget.wraps && _sideways.hasClients ? _sideways.offset : 0;

  /// How tall the scopes kept over the code stand, as last drawn; none
  /// while none is kept.
  double _keptHeight = 0;

  /// Told as each scroll of the code ends, as its position ends it, so that
  /// where the code reads from is told once it stops (A298).
  final _stops = ValueNotifier(0);

  /// Where the cursor stood as the code last told where it reads from at
  /// rest: a scroll under way holds what it told until it stops, unless the
  /// cursor moves from here, as a key, a click or a Go to moves it.
  CodeCaret? _toldAt;

  /// [text], a row of a line, laid out as it's drawn, to tell where a point
  /// of it is.
  TextPainter _painterOf(String text) => TextPainter(
    text: TextSpan(text: text, style: codeLineStyle(Palette.of(context))),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();

  /// The name of [row]'s line the point [at] of the code is on: on the row
  /// of it [at] is down, as it wraps, across its text as it's scrolled;
  /// none off its text, or off every name.
  CodeToken? _nameAt(CodeLine row, Offset at) {
    // The gutter stands over the text scrolled across under it.
    if (at.dx < _textAt) return null;
    final tokens = _tokensOf(row);
    final plain = widget.namesWait && leavesNamesPlain(row.file.path);
    if (!plain && !tokens.any((token) => token.kind.isName)) return null;
    final layout = widget.layout;
    final index = layout.indexOf(row.id);
    if (index == null) return null;
    final rows = layout.rowsAt(row);
    final within =
        ((at.dy + _scrolledDown - layout.offsetOf(index)) / codeLineHeight)
            .floor()
            .clamp(0, rows.count - 1);
    final (from, to) = rows.rangeOf(within, row.line.text);
    // Across the row's text, in its own pixels.
    final along =
        (at.dx - _textAt + _across) / codeScale - (within > 0 ? rows.hang : 0);
    if (along < 0) return null;
    final painter = _painterOf(row.line.text.substring(from, to));
    try {
      return nameUnder(
        Offset(along, codeLinePixels / 2),
        width: painter.width,
        positionOf: painter.getPositionForOffset,
        caretOf: (position) => painter.getOffsetForCaret(position, Rect.zero),
        tokens: tokens,
        from: from,
        plainIn: plain ? row.line.text : null,
      );
    } finally {
      painter.dispose();
    }
  }

  /// Where the caret goes for a click at [at] on [row]'s line: before the
  /// character nearest it, on the row of the line it's down, as it wraps;
  /// none for a row gone.
  int? _caretAt(CodeLine row, Offset at) {
    final layout = widget.layout;
    final index = layout.indexOf(row.id);
    if (index == null) return null;
    final rows = layout.rowsAt(row);
    final within =
        ((at.dy + _scrolledDown - layout.offsetOf(index)) / codeLineHeight)
            .floor()
            .clamp(0, rows.count - 1);
    final text = row.line.text;
    final (from, to) = rows.rangeOf(within, text);
    final along =
        (at.dx - _textAt + _across) / codeScale - (within > 0 ? rows.hang : 0);
    if (along <= 0) return from;
    final painter = _painterOf(text.substring(from, to));
    try {
      final position = painter.getPositionForOffset(
        Offset(along, codeLinePixels / 2),
      );
      return from + position.offset.clamp(0, to - from);
    } finally {
      painter.dispose();
    }
  }

  /// Where [name] of the line at row [index] stands in the code, as it's
  /// scrolled, on the row of its line it starts on.
  Rect _rectOf(int index, CodeToken name) {
    final row = widget.layout.rows[index] as CodeLine;
    final rows = widget.layout.rowsAt(row);
    final within = rows.rowOf(name.start);
    final (from, to) = rows.rangeOf(within, row.line.text);
    final painter = _painterOf(row.line.text.substring(from, to));
    final left = painter.getOffsetForCaret(
      TextPosition(offset: name.start - from),
      Rect.zero,
    );
    final right = painter.getOffsetForCaret(
      TextPosition(offset: math.min(name.end, to) - from),
      Rect.zero,
    );
    painter.dispose();
    final top =
        widget.layout.offsetOf(index) - _scrolledDown + within * codeLineHeight;
    final start =
        row.inset.left +
        _textAt +
        (within > 0 ? rows.hang : 0) * codeScale -
        _across;
    return Rect.fromLTRB(
      start + left.dx * codeScale,
      top,
      start + right.dx * codeScale,
      top + codeLineHeight,
    );
  }

  /// [at], down and across the pane, as its rows stand in from its side,
  /// and the line at it from there ([CodeLine.inset]; A365).
  Offset _inRows(Offset at) {
    final index = _underKept(at) ? null : _rowAt(at.dy);
    final inset = switch (index == null ? null : widget.layout.rows[index]) {
      final CodeLine line => line.inset.left,
      _ => 0.0,
    };
    return at.translate(-widget.indent.left - inset, 0);
  }

  void _hovered(PointerHoverEvent event) {
    final local = _inRows(event.localPosition);
    _pointer = local;
    final at = _underKept(local) ? null : _rowAt(local.dy);
    final row = at == null ? null : widget.layout.rows[at];
    // Off the lines, as on a fold or a thread, no line stands under it,
    // whichever it left as it went (ReviewLineRow.under).
    if (row is! CodeLine && row is! CodeBlock) _under.value = null;
    final name = row is CodeLine ? _nameAt(row, local) : null;
    _restOn(
      row is CodeLine && name != null ? (row, name) : null,
      at: event.position,
    );
    _point(row is CodeLine && name != null ? (row: row.id, name: name) : null);
    _linkAt(_pointer);
  }

  /// The name under the pointer, by its row's id, underlined at once in
  /// its own colour on a faint ground (review.md, *Round 6*'s *Under the
  /// pointer*); none off every name, as the code moves from under it, or in
  /// code whose names neither say what they are nor go to their
  /// definitions.
  CodeName? _pointed;

  /// Whether its names say what they are, or go to their definitions.
  bool get _namesTell =>
      !widget.namesWait && (widget.hoverOf != null || widget.onName != null);

  /// The pointer came onto [name], or off every name ([_pointed]): the
  /// lines it leaves and comes to draw it again.
  void _point(CodeName? name) {
    final now = _namesTell ? name : null;
    if (CodePopups.sameName(now, _pointed)) return;
    setState(() => _pointed = now);
  }

  /// The name of [row]'s line under the pointer ([_pointed]); none for a
  /// line it's off.
  CodeToken? _pointedOn(CodeLine row) => switch (_pointed) {
    final pointed? when pointed.row == row.id => pointed.name,
    _ => null,
  };

  /// The pointer moves, at [at] in the window, onto [on], a name of a line,
  /// or off every name ([CodePopups.restOn]).
  void _restOn((CodeLine, CodeToken)? on, {required Offset at}) =>
      widget.popups.restOn(
        on == null ? null : (row: on.$1.id, name: on.$2),
        at: at,
        owner: this,
        row: on?.$1,
        read: widget.hoverOf,
        shown: (row) => _shownLine(row) != null,
      );

  /// The pointer left the code: no name rests under it, none is a link, and
  /// no line stands under it.
  void _left(PointerExitEvent event) {
    _pointer = null;
    _under.value = null;
    _restOn(null, at: event.position);
    _point(null);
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

  /// The row at [y] down the code, scrolled, or null past them: none
  /// among what's around them, nor under what its pane pins over them.
  int? _rowAt(double y) {
    final down = y + _scrolledDown;
    if (widget.around != null &&
        (down < 0 ||
            down >= widget.layout.extent ||
            y < math.max(0.0, -_scrolledDown) + _rowsUnder)) {
      return null;
    }
    return widget.layout.rowAt(down);
  }

  /// The lines of a file from row [began] to row [to], as a drag over them
  /// takes them ([linesOfRows]).
  CodeLines? _linesOf(int began, int to) =>
      linesOfRows(widget.layout.rows, began, to);

  /// Whether the last press went down the gutter, whose click is the drag's
  /// and no line's.
  var _dragged = false;

  /// Whether a press past the gutter put the cursor down, a drag from it
  /// selecting as it goes.
  var _selecting = false;

  /// The lines a press with Shift held widens the new note's card to, as
  /// its click ends ([_widenedTo]); none for none.
  CodeLines? _widening;

  /// Whether [at] stands on the scopes kept over the code, which no line
  /// under them hears.
  bool _underKept(Offset at) =>
      _keptHeight > 0 && at.dy < widget.metrics.top + _keptHeight;

  /// The line of the code at [at], one the cursor stands on; none off them.
  CodeLine? _readableAt(Offset at) {
    if (_underKept(at)) return null;
    final index = _rowAt(at.dy);
    final row = index == null ? null : widget.layout.rows[index];
    return row is CodeLine && CodeCursor.readable(row) ? row : null;
  }

  void _down(PointerDownEvent event) {
    _dragged = false;
    _selecting = false;
    _fromPlus = false;
    final local = _inRows(event.localPosition);
    _downAt = local;
    if (event.buttons != kPrimaryButton) return;
    // A press off a page's words lets go of those selected; and what one with
    // Ctrl held on them notes, before it lets go of them too.
    _noted = primaryHeld() && _selection.isOn(event.position)
        ? _selection.quoted
        : null;
    if (!_onWords(event)) _selection.clear();
    // With a new note's card open, Shift and a click on another line of
    // its change, in the gutter or past it, widen its lines to there as
    // the click ends, as a drag down the gutter takes its lines, and the
    // click is no line's.
    _widening = HardwareKeyboard.instance.isShiftPressed
        ? _widenedTo(local)
        : null;
    if (_widening != null) {
      _dragged = true;
      return;
    }
    final x = local.dx;
    final at = _rowAt(local.dy);
    final pressed = at == null ? null : widget.layout.rows[at];
    // Past the gutter, a press puts the cursor down, Shift running its
    // selection on from where it stood.
    if (x >= _textAtOf(pressed)) {
      final cursor = widget.cursor;
      final row = cursor == null ? null : _readableAt(local);
      if (cursor == null || row == null) return;
      if (_caretAt(row, local) case final offset?) {
        cursor.put((
          row: row.id,
          offset: offset,
        ), extend: HardwareKeyboard.instance.isShiftPressed);
        _selecting = true;
        widget.onCursor?.call();
      }
      return;
    }
    if (x < _boxEnd || widget.onNote == null) return;
    // Shift held with a new note's card open, whatever it stands on, the
    // gutter of a line it can't widen to takes no lines, and its click is
    // no line's: the card stays on its own.
    if (HardwareKeyboard.instance.isShiftPressed && widget.composing) {
      _dragged = true;
      return;
    }
    if (at == null || pressed == null || notedSideOf(pressed) == null) return;
    _fromPlus = _onPlus(at, local);
    setState(() {
      _from = pressed.id;
      _to = at;
    });
  }

  /// Whether the drag down the gutter went down on its line's + ([NotePlus]),
  /// which takes no lines past its change (review.md, *Round 6*'s *Under the
  /// pointer*), as the number's drag does.
  var _fromPlus = false;

  /// Whether [at], down and across the rows, stands on the + of row
  /// [index], where [NotePlus] stands on its first row, or its first line.
  bool _onPlus(int index, Offset at) {
    final down = switch ((widget.layout.rows[index], widget.layout.page)) {
      (final CodeBlock block, final page?) => page.levelOf(
        block,
        widget.layout.across,
        NotePlus.side,
      ),
      _ => NotePlus.top,
    };
    final top =
        widget.layout.offsetOf(index) - _scrolledDown + down * codeScale;
    return Rect.fromLTWH(
      NotePlus.left * codeScale,
      top,
      NotePlus.side * codeScale,
      NotePlus.side * codeScale,
    ).contains(at);
  }

  /// How far a drag from row [from]'s + reaches toward row [at]: as far as
  /// the lines of its line's change go, past what stands among them, as a
  /// thread; for a line of no change, as far as the lines of none around it.
  int _withinChange(int from, int at) {
    final rows = widget.layout.rows;
    final start = rows[from];
    final of = switch (start) {
      CodeLine(:final change) || CodeBlock(:final change) => change,
      _ => null,
    };
    if (notedSideOf(start) == null) return from;
    final step = at < from ? -1 : 1;
    var reached = from;
    for (var index = from + step; index != at + step; index += step) {
      final row = rows[index];
      final stays = switch (row) {
        CodeLine(:final change) ||
        CodeBlock(:final change) => change?.id == of?.id,
        _ => null,
      };
      if (stays == null) continue;
      if (!stays || row.file.path != start.file.path) break;
      reached = index;
    }
    return reached;
  }

  /// The lines of the new note's card, [ReviewCode.taken], widened to the
  /// line at [at], when it's a line of their change at their end (review.md,
  /// *Round 6*'s *Under the pointer*); none with no card open, nor for a
  /// line of another change, or none, whose click stays the cursor's.
  CodeLines? _widenedTo(Offset at) {
    final taken = widget.taken;
    if (taken == null || widget.onNote == null || _underKept(at)) return null;
    final index = _rowAt(at.dy);
    final row = index == null ? null : widget.layout.rows[index];
    if (row == null || !inChangeOf(row, taken)) return null;
    final own = notedAt(row, taken.side);
    if (own == null) return null;
    return (
      file: taken.file,
      first: math.min(taken.first, own.first),
      last: math.max(taken.last, own.last),
      side: taken.side,
    );
  }

  void _move(PointerMoveEvent event) {
    final local = _inRows(event.localPosition);
    if (_selecting) {
      final row = _readableAt(local);
      if (row == null) return;
      if (_caretAt(row, local) case final offset?) {
        widget.cursor?.put((row: row.id, offset: offset), extend: true);
      }
      return;
    }
    final from = _fromIndex;
    if (from == null) return;
    final at = switch (_rowAt(local.dy)) {
      final at? when _fromPlus => _withinChange(from, at),
      final at => at,
    };
    if (at != null && at != _to) setState(() => _to = at);
  }

  void _up(PointerUpEvent event) {
    _selecting = false;
    if (_widening case final lines?) {
      _widening = null;
      if (lines != widget.taken) widget.onNote?.call(lines);
      return;
    }
    if (_from == null) return;
    final from = _fromIndex, to = _to;
    setState(() => _from = _to = null);
    _dragged = true;
    // Its line gone under it, the drag takes no lines.
    if (from == null || to == null) return;
    if (_linesOf(from, to) case final lines?) widget.onNote?.call(lines);
  }

  void _cancel(PointerCancelEvent event) {
    _selecting = false;
    _widening = null;
    setState(() => _from = _to = null);
  }

  /// A click on [row]'s line, past the gutter, or on it with no drag.
  void _tap(CodeLine row) {
    if (_dragged) return;
    // Ctrl+click on a name, ⌘-click on macOS, goes to its definition, as
    // an editor's go to definition does; anywhere else on the line it
    // starts a note.
    if (primaryHeld() && widget.onName != null && _downAt != null) {
      if (_nameAt(row, _downAt!) case final name?) {
        return widget.onName!(row, name);
      }
    }
    // A file a log names opens on any click.
    if (_downAt case final at? when widget.onName != null) {
      if (_nameAt(row, at) case final name? when name.kind == CodeKind.place) {
        return widget.onName!(row, name);
      }
    }
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    if (primaryHeld() && number != null) {
      return widget.onNote?.call((
        file: pathAt(row.file, side),
        first: number,
        last: number,
        side: side,
      ));
    }
    // Shift held with a new note's card open, whatever it stands on, a
    // click on another thread's lines runs the selection on alone, and the
    // card stays on its own (review.md, *Round 6*'s *Under the pointer*).
    final widening =
        HardwareKeyboard.instance.isShiftPressed && widget.composing;
    _lineAction(row, widening: widening)?.call();
  }

  /// The words selected that the last press went down on with Ctrl held; null
  /// for one off them.
  PageQuoted? _noted;

  /// A click on [row], a page's block, past its gutter: Ctrl+click, ⌘-click on
  /// macOS, starts a note on the words selected, inside them, as on a page
  /// (docs.md, *A note on words*), else on its lines; any other does as on a
  /// line.
  void _tapBlock(CodeBlock row) {
    if (_dragged) return;
    if (primaryHeld()) {
      if ((_noted, widget.onNoteWords) case (final on?, final onNote?)) {
        _noted = null;
        _selection.clear();
        return onNote(on);
      }
      if (linesOfRows([row], 0, 0) case final lines?) {
        widget.onNote?.call(lines);
      }
      return;
    }
    _blockAction(
      row,
      widening: HardwareKeyboard.instance.isShiftPressed && widget.composing,
    )?.call();
  }

  VoidCallback? _lineAction(CodeLine row, {bool widening = false}) {
    if (_ringedOf(row) case (:final lines, kind: _)? when !widening) {
      final open = widget.onRinged;
      return open == null ? null : () => open(lines);
    }
    if (row.change case final change?) return () => widget.onStand(change);
    final open = widget.onLine;
    return open == null ? null : () => open(row);
  }

  /// A click on [fold]'s button, which opens what [how] says of its lines:
  /// all of them with no [ReviewCode.onFold].
  void _openFold(CodeFold fold, CodeFoldOpen how) => switch (widget.onFold) {
    final onFold? => onFold(fold, how),
    null => widget.onOpen(fold),
  };

  /// The line that opens the scope [fold] hides, as its file's text at its
  /// end holds it, the scope as its language's server read its symbols
  /// there ([scopeHolding]); none for lines no symbol holds whole, or
  /// until both came.
  String? _scopeOf(CodeFold fold) {
    final text = widget.textOf?.call(fold.file, fold.side)?.lines;
    if (text == null) return null;
    final scope = scopeHolding(
      widget.symbolsOf?.call(fold.file, fold.side) ?? const [],
      fold.from,
      fold.to,
    );
    if (scope == null || scope.line > text.length) return null;
    return text[scope.line - 1];
  }

  /// The ringed lines [row] is in, the first given; none for none.
  CodeRing? _ringedOf(CodeRow row) =>
      widget.ringed.where((ring) => isIn(row, ring.lines)).firstOrNull;

  /// The colour [row]'s ring stands in, its kind's, or the accent's for a
  /// ring of no kind; none for a row no ring holds.
  Color? _ringOf(CodeRow row, Palette palette) => switch (_ringedOf(row)) {
    (lines: _, kind: final kind?) => kindColourOf(kind, palette),
    (lines: _, kind: null) => palette.accent,
    null => null,
  };

  /// [row]'s tokens: its grammar's, refined by its language's server's,
  /// worked out again only once one of their sources changed.
  List<CodeToken> _tokensOf(CodeLine row) =>
      widget.layout.lines.tokensOf(widget.language, row);

  /// [row]'s text as drawn, its tokens in their colours: worked out again
  /// only once its text, its tokens or the theme changed; with links, as
  /// far as each is shown now, and with the name under the pointer,
  /// [pointed], each time.
  TextSpan _spanOf(
    CodeLine row,
    Palette palette, {
    bool links = false,
    CodeToken? pointed,
  }) {
    final text = row.line.text.isEmpty ? ' ' : row.line.text;
    final tokens = _tokensOf(row);
    final words = wordsChangedOn(row);
    final ground = wordsGroundOf(row.line, palette);
    final brackets = _bracketsOn(row);
    if (links || pointed != null) {
      return codeSpan(
        text,
        tokens,
        codeLineStyle(palette),
        palette,
        links: links ? widget.popups.linksOf(row.id) : const [],
        words: words,
        wordsGround: ground,
        brackets: brackets,
        pointed: pointed,
      );
    }
    return widget.layout.lines.spanOf(
      row,
      text,
      tokens,
      palette,
      look: ReviewCode,
      words: words,
      brackets: brackets,
      draw: () => codeSpan(
        text,
        tokens,
        codeLineStyle(palette),
        palette,
        words: words,
        wordsGround: ground,
        brackets: brackets,
      ),
    );
  }

  /// [row]'s brackets, each by its depth, once its file's text at its end
  /// is read; none before.
  List<CodeBracket> _bracketsOn(CodeLine row) {
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    if (number == null) return const [];
    return widget.textOf?.call(row.file, side)?.brackets.on(number) ?? const [];
  }

  /// Where the cursor stands as this build draws it: its row, its line's
  /// end and number there, its file's text there, and the pair of
  /// brackets around it and the block it's in, by their indexes in that
  /// text's pairs; none while it isn't on a line shown.
  ({
    int index,
    CodeLine row,
    int offset,
    CodeSide side,
    int number,
    CodeText? text,
    int? pair,
    int? block,
  })?
  _cursorIn() {
    final at = widget.cursor?.at;
    if (at == null) return null;
    final index = widget.layout.indexOf(at.row);
    if (index == null) return null;
    final row = widget.layout.rows[index];
    if (row is! CodeLine) return null;
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    if (number == null) return null;
    final text = widget.textOf?.call(row.file, side);
    return (
      index: index,
      row: row,
      offset: at.offset,
      side: side,
      number: number,
      text: text,
      pair: text?.brackets.around(number, at.offset),
      block: text?.brackets.blockAround(number, at.offset),
    );
  }

  /// The cursor as this build reads it ([_cursorIn]).
  ({
    int index,
    CodeLine row,
    int offset,
    CodeSide side,
    int number,
    CodeText? text,
    int? pair,
    int? block,
  })?
  _cursorNow;

  /// What [row]'s line draws of the cursor, at [index]: the caret and its
  /// line's edges while the code has the focus, what it selects, the places
  /// of the symbol at it, the pair of brackets around it, and the guides of
  /// the blocks it's in: the cursor's block's in its brackets' colour,
  /// joined to both its brackets as VS Code joins its bracket pair's, every
  /// other one gray (L301, A355).
  CodeLineMarks _marksOf(CodeLine row, int index, Palette palette) {
    final cursor = widget.cursor;
    if (cursor == null) return CodeLineMarks.none;
    final focused = widget.focus?.hasFocus ?? false;
    final now = _cursorNow;
    final inks = palette.codeInks;
    final side = sideOf(row.line);
    final mine = now != null && now.index == index;
    // Whether [row] shows line [line] of [path] at [at], as a line of
    // that end or one around the changes.
    bool shows(String path, CodeSide at, int line) =>
        pathAt(row.file, at) == path &&
        numberAt(row.line, at) == line &&
        (side == at || row.line.kind == ReviewLineKind.context);
    final boxes = <CodeBox>[];
    if (widget.places case final places?) {
      for (final place in places.places) {
        if (!shows(places.path, places.side, place.line)) continue;
        boxes.add((
          start: place.start,
          end: place.length > 0
              ? place.start + place.length
              : row.line.text.length,
          fill: place.write ? inks.placeWritten : inks.place,
          edge: inks.placeEdge,
        ));
      }
    }
    if (now != null && now.text != null) {
      final path = pathAt(now.row.file, now.side);
      if (now.pair case final at?) {
        final pair = now.text!.brackets.pairs[at];
        final colour = inks.bracketAt(pair.depth);
        for (final (line, offset) in [
          (pair.openLine, pair.open),
          (pair.closeLine, pair.close),
        ]) {
          if (!shows(path, now.side, line)) continue;
          boxes.add((
            start: offset,
            end: offset + 1,
            fill: colour.withValues(alpha: colour.a * .1),
            edge: colour,
          ));
        }
      }
    }
    final guides = <CodeGuideDrawn>[];
    CodeGuideJoin? joins;
    // A line around the changes stands at both ends: it reads at the
    // cursor's while the cursor's in its file, as its brackets' boxes do,
    // so the cursor's block's guide meets them there too (A355).
    final reads =
        now != null &&
            row.line.kind == ReviewLineKind.context &&
            pathAt(now.row.file, now.side) == pathAt(row.file, now.side)
        ? now.side
        : side;
    final number = numberAt(row.line, reads);
    if (number != null) {
      final text = widget.textOf?.call(row.file, reads);
      final block =
          now != null &&
              pathAt(now.row.file, now.side) == pathAt(row.file, reads) &&
              now.side == reads
          ? now.block
          : null;
      // The cursor's block's guide, where VS Code stands its bracket
      // pair's (A355), in their colour: down the lines between its
      // brackets, over any gray one at its column, and meeting each of
      // them on its line. Its gray one gives way to it, a block around it
      // at that column keeping its own.
      final brackets = text?.brackets;
      final pair = block == null ? null : brackets?.pairs[block];
      final column = block == null ? null : brackets?.blockColumnOf(block);
      final between =
          pair != null && pair.openLine < number && number < pair.closeLine;
      for (final guide
          in brackets?.guidesOn(number, without: block) ?? const []) {
        if (between && guide.column == column) continue;
        guides.add((column: guide.column, colour: inks.guide, hangs: false));
      }
      if ((brackets, block, pair, column) case (
        final brackets?,
        final block?,
        final pair?,
        final column?,
      )) {
        final colour = inks.bracketAt(pair.depth);
        if (between) {
          guides
            ..add((column: column, colour: colour, hangs: true))
            ..sort((a, b) => a.column.compareTo(b.column));
        }
        if (number == pair.openLine || number == pair.closeLine) {
          final opens = number == pair.openLine;
          joins = (
            column: column,
            bracket: opens ? pair.open : pair.close,
            opens: opens,
            foot: opens || brackets.closesAfterWords(block),
            colour: colour,
          );
        }
      }
    }
    final marks = CodeLineMarks(
      caret: focused && mine ? now.offset : null,
      selects: cursor.selectedOn(widget.layout, index, row.line.text),
      boxes: boxes,
      guides: guides,
      joins: joins,
      cursorLine: focused && mine,
    );
    return marks.isEmpty ? CodeLineMarks.none : marks;
  }

  /// [row]'s line as the code draws it, its change's marks, the lens's
  /// fade, the ring and the lines a note takes on it, at real size.
  Widget _lineOf(
    CodeLine row,
    CodeLines? taken,
    Palette palette, {
    Widget? over,
  }) {
    final index = widget.layout.indexOf(row.id);
    final marks = index == null
        ? CodeLineMarks.none
        : _marksOf(row, index, palette);
    final change = row.change;
    final marked = change != null && widget.marked.contains(change.id);
    final look = lookOf(
      row,
      marked: marked,
      lightOf: widget.lightOf,
      diffOf: widget.diffOf,
    );
    final ends = [
      ...endsOf(
        row.says(diffs: widget.onDiff != null),
        onDiff: (shows) {
          if (change != null) widget.onDiff?.call(change, shows);
        },
      ),
      if (marks.cursorLine)
        ?widget.cursorEndOf?.call(row, MediaQuery.textScalerOf(context))?.end,
    ];
    Widget drawn(TextSpan span) => _found(
      widget.finds,
      row,
      ReviewLineRow(
        gutter: widget.gutter,
        over: over,
        row: row,
        marked: marked,
        light: look.light,
        accepted: look.accepted,
        check: look.check,
        ends: ends,
        faded: fadedIn(widget.bright, row, widget.written),
        fading: _came.of(row.file.path),
        front: (change != null && widget.front == change.id) || row.edited,
        barred: row.isBarredFor(widget.front),
        ringed: _ringOf(row, palette),
        taken: isIn(row, taken)
            ? kindColourOf(widget.takenKind, palette)
            : null,
        span: span,
        rows: widget.layout.rowsAt(row),
        sideways: widget.wraps || row.onPage ? null : _sideways,
        marks: marks,
        advance: widget.layout.wrap.advance,
        under: _under,
        notes: widget.onNote != null,
        onMark: (marked) {
          if (change != null) widget.onMark(change, marked);
        },
        onTap: () => _tap(row),
        // Worked out as it's pressed, as a click's is: a line kept as it was
        // built can come to stand under another thread (A629).
        onActivate: _lineAction(row) == null
            ? null
            : () => _lineAction(row)?.call(),
      ),
    );
    // A name shown as a link, or fading back, follows its motion alone.
    final pointed = _pointedOn(row);
    return widget.popups.linksOn(row.id)
        ? ListenableBuilder(
            listenable: widget.popups.linkShowing,
            builder: (context, _) =>
                drawn(_spanOf(row, palette, links: true, pointed: pointed)),
          )
        : drawn(_spanOf(row, palette, pointed: pointed));
  }

  /// What [row] is drawn from, beyond its id: built again only once that
  /// changes.
  Object _drawnFrom(CodeRow row, CodeLines? taken, Palette palette) {
    switch (row) {
      case CodeLine(:final change):
        final marked = change != null && widget.marked.contains(change.id);
        return (
          row.drawn(diffs: widget.onDiff != null),
          marked,
          change == null ? null : widget.lightOf?.call(change),
          change == null ? null : widget.diffOf?.call(change),
          fadedIn(widget.bright, row, widget.written),
          _came.of(row.file.path),
          change != null && widget.front == change.id,
          row.isBarredFor(widget.front),
          _ringOf(row, palette),
          isIn(row, taken) ? widget.takenKind : null,
          _tokensOf(row),
          widget.popups.linksOn(row.id) ? Object() : null,
          _pointedOn(row),
          palette,
          widget.layout.rowsAt(row),
          widget.wraps,
          switch (widget.layout.indexOf(row.id)) {
            final index? => _marksOf(row, index, palette),
            null => null,
          },
          _bracketsOn(row),
          // The cursor's line's end, its blame, built again each time.
          _endsWithCursor(row) ? Object() : null,
        );
      case CodeBlock(:final change):
        return (
          row.drawn(diffs: widget.onDiff != null),
          change != null && widget.marked.contains(change.id),
          change == null ? null : widget.lightOf?.call(change),
          change == null ? null : widget.diffOf?.call(change),
          blockFadedIn(widget.bright, row, widget.written),
          _came.of(row.file.path),
          row.isBarredFor(widget.front),
          row.marks(widget.front),
          _ringOf(row, palette),
          isIn(row, taken) ? widget.takenKind : null,
          widget.layout.page,
          widget.layout.across,
          _quotes.on(widget.layout.rows, widget.quotes)[row.id],
          widget.layout.pictures?.drawnFrom(row),
        );
      // Its place draws it, as it stands each time the code builds.
      case CodePeek() || CodeAside():
        return Object();
      // And a thread, by what its place draws it from.
      case CodeThread(:final growth):
        final from = widget.threadOf?.call(row).from;
        return from == null
            ? Object()
            : (from, growth, _threadRoom, _paneHeight, palette);
      // Its bars, by its place, as the rows of a file whose lines are on
      // their way are laid out again, as each change of the review lays
      // them out, built again for none of that (A273's measure); the first
      // says why its lines couldn't be read, once they couldn't.
      case CodeComing(:final at, :final file):
        final coming = widget.comingOf?.call(file.path);
        return (
          row.id,
          palette,
          coming?.shown,
          at == 0 ? coming?.failed?.words : null,
          at == 0 ? coming?.failed?.why : null,
        );
      case CodeFileEnd(:final known, :final failed):
        return (row.id, known, failed?.words, failed?.why, palette);
      // Its box ringed while its change is the one in front of you.
      case CodeFoldedFile(:final changes):
        return (
          row,
          palette,
          widget.language,
          widget.front == changes.singleOrNull?.id,
        );
      // And the line it reads as, once its file's text and symbols came.
      case CodeFold():
        return (row, palette, _scopeOf(row));
      default:
        return (row, palette, widget.language);
    }
  }

  /// [row], a page's block, as the code draws it, in its change's marks as a
  /// line is ([_lineOf]).
  Widget _blockOf(
    CodeBlock row,
    CodeLines? taken,
    Palette palette, {
    Widget? over,
  }) {
    final page = widget.layout.page;
    if (page == null) return const SizedBox.shrink();
    final change = row.change;
    final marked = change != null && widget.marked.contains(change.id);
    final look = lookIn(
      change,
      row.kind,
      marked: marked,
      accepted: row.accepted,
      lightOf: widget.lightOf,
      diffOf: widget.diffOf,
    );
    return ReviewBlockRow(
      row: row,
      look: page,
      across: widget.layout.across,
      over: over,
      marked: marked,
      light: look.light,
      accepted: look.accepted,
      check: look.check,
      ends: endsOf(
        row.says(diffs: widget.onDiff != null),
        onDiff: (shows) => widget.onDiff?.call(change!, shows),
      ),
      faded: blockFadedIn(widget.bright, row, widget.written),
      fading: _came.of(row.file.path),
      boxInFront: row.marks(widget.front),
      barred: row.isBarredFor(widget.front),
      ringed: _ringOf(row, palette),
      taken: isIn(row, taken) ? kindColourOf(widget.takenKind, palette) : null,
      under: _under,
      notes: widget.onNote != null,
      selection: _selection,
      quotes: _quotes.on(widget.layout.rows, widget.quotes)[row.id],
      onMark: (marked) => widget.onMark(change!, marked),
      // Ctrl+click notes the block, on a link of it too.
      onLink: (side, address) => primaryHeld()
          ? _tapBlock(row)
          : widget.onPageLink?.call(row, side, address),
      onTap: () => _tapBlock(row),
      onActivate: _blockAction(row) == null
          ? null
          : () => _blockAction(row)?.call(),
    );
  }

  /// What a click on [row], a page's block, does, as on a line of its change
  /// ([_lineAction]).
  VoidCallback? _blockAction(CodeBlock row, {bool widening = false}) {
    if (_ringedOf(row) case (:final lines, kind: _)? when !widening) {
      final open = widget.onRinged;
      return open == null ? null : () => open(lines);
    }
    return switch (row.change) {
      final change? => () => widget.onStand(change),
      null => null,
    };
  }

  /// What the cursor's line ends with takes past its text, as the layout
  /// stands its rows and their sideways scroll for it
  /// ([CodeLayout.endCursor]); none while it ends with none. A row more it
  /// takes grows open, and the one of the line it left folds away, on the
  /// code's clock, as long as motion.md's medium.
  void _endCursor() {
    final row = _cursorNow?.row;
    final end = row == null || !_endsWithCursor(row)
        ? null
        : widget.cursorEndOf?.call(row, MediaQuery.textScalerOf(context));
    final on = row == null || end == null ? null : row.id;
    final time = Motion.of(context).medium;
    widget.layout.endCursor(
      on == null || end == null
          ? null
          : (id: on, room: end.room, lead: end.lead),
      move: (id, {required opens}) => _clock.move(
        ('cursor end', id),
        from: opens ? 0 : 1,
        to: opens ? 1 : 0,
        duration: time,
      ),
    );
  }

  /// Whether [row] is the cursor's line, ending with what
  /// [ReviewCode.cursorEndOf] gives while the code has the focus.
  bool _endsWithCursor(CodeRow row) =>
      widget.cursorEndOf != null &&
      row is CodeLine &&
      (widget.focus?.hasFocus ?? false) &&
      _cursorNow?.index == widget.layout.indexOf(row.id);

  /// The room the code has for a thread's card, short of a line of the code
  /// over it and one under it ([threadRoomIn]).
  double get _threadRoom => threadRoomIn(_paneHeight, widget.metrics);

  /// How far down the code's view what's kept over its rows reaches, the
  /// scopes around its top line and what its pane pins there.
  double get _coveredTo => _rowsUnder + widget.layout.keptOver;

  /// How far down the code's view what stands over the words of the card row
  /// [id] shows reaches: what's kept over the rows, and the card's head while
  /// that's kept in sight.
  double _coveredIn(Object id) {
    final layout = widget.layout;
    final at = layout.indexOf(id);
    final head = layout.cardIn(id)?.headFoot ?? 0;
    return at == null || head == 0 || !widget.scroll.hasClients
        ? _coveredTo
        : layout.inView(at, widget.scroll.position.pixels) + head;
  }

  /// What stands over the code's view at its ends for what you write in the
  /// thread row [id] shows: over it, its card's head too, where it stays in
  /// sight; under it, the pill.
  EdgeInsets _coveredFor(Object id) {
    final card = widget.layout.cardIn(id)?.front;
    final head = card != null && card.tall > _threadRoom ? card.headTall : 0.0;
    return EdgeInsets.only(
      top: _rowsUnder + _keptHeight + head,
      bottom: codeFoot,
    );
  }

  /// A click on the head of the card row [id] shows folds it: with its top gone
  /// over the view, its head kept in sight there, the view goes to its top as
  /// it folds, its head standing where you clicked it (A708). One that folds
  /// nothing away, as you only leave its thread, stays where it is. With a
  /// [part], that card of the row's folds alone, its head standing there the
  /// same way.
  void _headFolds(Object id, {int? part}) {
    final layout = widget.layout;
    final at = layout.indexOf(id);
    if (at == null || !widget.scroll.hasClients) return;
    final was = layout.cardIn(id);
    final down = part == null ? 0.0 : was?.ofPart(part)?.top ?? 0.0;
    final top = layout.inView(at, widget.scroll.position.pixels) + down;
    if (top >= _coveredTo) return;
    final tall = was?.tall ?? 0;
    final glide = Motion.of(context).medium;
    // Once the frame that starts the fold is laid out, for the glide to go with
    // it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final now = layout.indexOf(id);
      if (!mounted || now == null) return;
      final folds = switch (layout.rows[now]) {
        CodeThread(:final growth) =>
          growth.isDismissed || growth is CodeMotion && growth.falls,
        _ => false,
      };
      final card = layout.cardIn(id);
      final shorter = card != null && card != was && card.tall < tall;
      if (part == null && !folds && !shorter) return;
      unawaited(
        goToCodeRow(
          layout,
          widget.scroll,
          CodeRowOf(id),
          lands: (_) => _coveredTo - down,
          glide: glide,
        ),
      );
    });
  }

  /// [row] as built last, while what it's drawn from stands; else built
  /// again.
  Widget _builtRow(CodeRow row, CodeLines? taken, Palette palette) {
    final drawn = _drawnFrom(row, taken, palette);
    final kept = _built[row.id];
    if (kept != null && kept.drawn == drawn) return kept.widget;
    final key = ValueKey<Object>(row.id);
    final built = switch (row) {
      // As tall as it has grown, its card measured as it's laid out.
      // Its box kept in sight over the pill while it has your cursor.
      final CodeThread thread => BoxesCarried(
        key: key,
        view: _paneHeight,
        footOf: (field) => widget.layout.cardIn(row.id)?.footOf(field),
        covered: () => _coveredFor(row.id),
        child: CodeThreadBox(
          layout: widget.layout,
          id: row.id,
          child: Padding(
            padding: EdgeInsets.only(left: _threadStart(thread), right: 28),
            // As tall as what it shows, never the room it's given.
            child: Align(
              alignment: Alignment.topLeft,
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  // Its end level with one's under a line.
                  maxWidth: threadWidest - (_threadStart(thread) - _textAt),
                ),
                child: CardInCode(
                  layout: widget.layout,
                  id: row.id,
                  room: _threadRoom,
                  under: () => _coveredTo,
                  covered: () => _coveredIn(row.id),
                  onFold: () => _headFolds(row.id),
                  onPartFold: (part) => _headFolds(row.id, part: part),
                  child:
                      widget.threadOf?.call(thread).draw() ??
                      const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      ),
      // As tall as the layout has it, as it moves too.
      _ => CodeRowBox(
        key: key,
        layout: widget.layout,
        id: row.id,
        rest: widget.layout.restOf(row),
        whole: _standsWhole(row),
        over: _foldsIntoDivider(row) ? codeFoldHeight : 0,
        // Its lines fade in where its still bars stood; its head stands.
        rise: comesWithLines(row) ? widget.riseOf?.call(row.file.path) : null,
        child: _drawnRow(row, taken, palette),
      ),
    };
    CodeLineCache.keep(_built, row.id, (drawn: drawn, widget: built));
    return built;
  }

  /// [built], the code's row [row] at [index], as its list holds it:
  /// painted apart and placed for screen readers, as a list's own children
  /// are. A thread's box stays built while it asks, as its composer does
  /// while it holds the focus, so that its words, its focus and its caret
  /// stay as the code scrolls it away (A317); any other row holds nothing
  /// of its own, and is built again as it comes back.
  ///
  /// A page's block stays built too, while it holds some of what's selected
  /// ([SelectionLines.keeps]); any other row's words are no part of it.
  Widget _listed(int index, CodeRow row, Widget built, {required bool pages}) {
    final keeps = row is CodeThread || row is CodeBlock;
    final listed = IndexedSemantics(
      key: keeps ? null : built.key,
      index: index,
      child: RepaintBoundary(
        // A thread's either way, so that its box stays as a page comes or goes.
        child: row is CodeThread || (pages && row is! CodeBlock)
            ? SelectionContainer.disabled(child: built)
            : built,
      ),
    );
    return keeps ? AutomaticKeepAlive(key: built.key, child: listed) : listed;
  }

  /// How tall the code's pane stands, as it was last laid out.
  double _paneHeight = 0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final from = _fromIndex, to = _to;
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
    _cursorNow = _cursorIn();
    final pages = _pages.among(rows);
    Widget selected(Widget code) => pages
        ? PageWordsSelected(
            selection: _selection,
            onWords: _onWords,
            inCard: _inCard,
            quoted: () => _selection.quoted,
            onNote: widget.onNoteWords,
            keys: widget.focus,
            child: code,
          )
        : Unselected(child: code);
    return Semantics(
      container: true,
      label: "The review's code",
      child: ColoredBox(
        color: widget.ground,
        child: Listener(
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _cancel,
          child: MouseRegion(
            onHover: _hovered,
            onExit: _left,
            // A name shown as a link takes a link's hand, as an editor's
            // does (A129), and a file a log names always.
            cursor: popups.link == null && _pointed?.name.kind != CodeKind.place
                ? MouseCursor.defer
                : SystemMouseCursors.click,
            child: Stack(
              children: [
                selected(
                  // Its lines wrap at its width, worked out as it's laid out
                  // at one, before its rows are.
                  LayoutBuilder(
                    key: _rowsKey,
                    builder: (context, room) {
                      _wrapAt(room.maxWidth - widget.indent.horizontal);
                      _endCursor();
                      _paneHeight = room.maxHeight;
                      listBuilt(room.maxHeight);
                      final code = _RowsPlaced(
                        onPlaced: widget.around == null
                            ? null
                            : (under) => _rowsUnder = under,
                        sliver: SliverPadding(
                          padding: EdgeInsets.only(
                            top: widget.metrics.top,
                            bottom: widget.metrics.foot,
                          ),
                          // Each row where the layout places it, as the
                          // phone's (A367).
                          sliver: CodeRowsSliver(
                            layout: layout,
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                widget.onShown?.call(rows[index].file.path);
                                return _listed(
                                  index,
                                  rows[index],
                                  _builtRow(rows[index], taken, palette),
                                  pages: pages,
                                );
                              },
                              childCount: rows.length,
                              // Each row's element follows it as rows above
                              // it come and go.
                              findChildIndexCallback: (key) =>
                                  key is ValueKey<Object>
                                  ? layout.indexOf(key.value)
                                  : null,
                              // Each row as [_listed] holds it: a thread's
                              // box alone stays built as it asks.
                              addAutomaticKeepAlives: false,
                              addRepaintBoundaries: false,
                              addSemanticIndexes: false,
                            ),
                          ),
                        ),
                      );
                      final list = CustomScrollView(
                        controller: widget.scroll,
                        semanticChildCount: rows.length,
                        slivers:
                            _around(widget.around, _sliverKey, code) ??
                            [code, CodeRoomPast(layout)],
                      );
                      // Its lines unwrapped, it scrolls sideways as far as its
                      // widest, the cursor's line with its blame among them;
                      // wrapped, not at all. The list stands in the same
                      // place either way, so that its scroll stays as its
                      // wrap changes.
                      return CodeSideways(
                        controller: _sideways,
                        width: widget.wraps
                            ? 0
                            : (layout.widest +
                                          widget.gutter.textStart +
                                          widget.gutter.end) *
                                      codeScale +
                                  widget.indent.horizontal,
                        // Its own scroll's end, not one of what its rows
                        // hold.
                        child: NotificationListener<ScrollEndNotification>(
                          onNotification: (end) {
                            if (end.depth == 0) _stops.value++;
                            return false;
                          },
                          child: CodeRestsOn(layout: layout, child: list),
                        ),
                      );
                    },
                  ),
                ),
                // The scopes around the top line, kept over it as the code
                // scrolls, and where the code reads from, as it moves.
                ListenableBuilder(
                  listenable: Listenable.merge([
                    widget.scroll,
                    layout.moved,
                    layout,
                    _stops,
                  ]),
                  builder: (context, _) => _kept(palette),
                ),
                // The name the tip is on, which it floats under (A102), or
                // over where there's more room (L714), following it as the
                // rows above it move.
                ListenableBuilder(
                  listenable: layout.moved,
                  builder: (context, _) {
                    final at = tip == null ? null : layout.indexOf(tip.row);
                    if (tip != null && at != null) {
                      _tipAt = _rectOf(at, tip.name);
                    }
                    return Positioned.fromRect(
                      rect: tip == null
                          ? Rect.zero
                          : _tipAt.translate(widget.indent.left, 0),
                      child: Floating(
                        controller: _tipPortal,
                        place: (_) => FloatBelow(
                          gap: 0,
                          orAbove: true,
                          needs: ReviewHover.needs,
                          side: popups.tipSide,
                        ),
                        growth: popups.tipGrowing,
                        floating: (context) => MouseRegion(
                          onEnter: (_) => popups.keepTip(),
                          onExit: (_) => popups.leftTip(),
                          // A click outside it puts it away, as a popover's
                          // does (popover.dart).
                          child: TapRegion(
                            groupId: popups,
                            onTapOutside: (_) => popups.putTipAway(),
                            // The room between it and its name is its own,
                            // on either side, so that the pointer crosses
                            // it without coming onto a name of the line
                            // there, which would put it away.
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: ReviewHover(
                                popups.tip?.text,
                                name: popups.tip?.spelled ?? '',
                                failed: popups.tip?.failed,
                                grammar: at == null
                                    ? null
                                    : grammarOf(layout.rows[at].file.path),
                              ),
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
      ),
    );
  }

  /// The line at [y] down the code's pane, or the first under it; none
  /// past them.
  int? _lineUnder(double y) {
    final rows = widget.layout.rows;
    final at = _rowAt(y);
    if (at == null) return null;
    for (var index = at; index < rows.length; index++) {
      if (CodeCursor.readable(rows[index]) || rows[index] is CodeBlock) {
        return index;
      }
    }
    return null;
  }

  /// The code's top line, the first under the scopes kept over it, and
  /// those scopes (round 4's `.cv-stk`): the symbols around it opening on
  /// a line above it, up to three, the innermost last, each of a line its
  /// file's text holds; read again for as many as it keeps, which cover
  /// the lines under them. No more of them than the code has scrolled
  /// lines down, so that none covers a line it can't scroll out from under
  /// them, as a change's first lines inside a function: at the code's top,
  /// none.
  ({int index, List<CodeSymbol> scopes, CodeText? text})? _topOf() {
    var kept = 0;
    final most = codeScopesMost(_scrolledDown);
    ({int index, List<CodeSymbol> scopes, CodeText? text})? top;
    for (var pass = 0; pass < 3; pass++) {
      final index = _lineUnder(widget.metrics.top + kept * codeLineHeight);
      if (index == null) return null;
      final row = widget.layout.rows[index];
      // A page keeps no scope over its blocks: its headings scroll as they are.
      if (row is! CodeLine) return (index: index, scopes: const [], text: null);
      final side = sideOf(row.line);
      final number = numberAt(row.line, side)!;
      final text = widget.textOf?.call(row.file, side);
      final scopes = codeScopesKept(
        widget.symbolsOf?.call(row.file, side) ?? const [],
        number,
        text,
        most: most,
      );
      top = (index: index, scopes: scopes, text: text);
      if (scopes.length == kept) break;
      kept = scopes.length;
    }
    return top;
  }

  /// The scopes kept over the code, each its line as the code draws it,
  /// with its number, on the code's own ground over a hairline where the
  /// code goes under them (A298; scroll.md, *A line where something goes
  /// under*); a click on one
  /// goes to it ([ReviewCode.onScope]). And where the code reads from, told
  /// to the cursor ([CodeCursor.where]): the cursor's line, else the top's.
  Widget _kept(Palette palette) {
    final top = _topOf();
    final rows = widget.layout.rows;
    final cursor = widget.cursor;
    final now = _cursorIn();
    final CodeWhere? where = switch ((now, top)) {
      (final now?, _) => (
        file: now.row.file,
        side: now.side,
        line: now.number,
        offset: now.offset,
      ),
      (null, final top?) => codeWhereOf(rows[top.index]),
      _ => null,
    };
    // As the code scrolls, what it reads from is told once it stops, so
    // that the path bar's symbols don't change on the scroll's frames; a
    // cursor that moves tells its own at once (A298; review.md, *The path,
    // then the symbols*).
    final scrolling =
        widget.scroll.hasClients &&
        widget.scroll.position.isScrollingNotifier.value;
    if (!scrolling) _toldAt = cursor?.at;
    final held = scrolling && cursor?.at == _toldAt;
    if (cursor != null && !held && cursor.where.value != where) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) cursor.where.value = where;
      });
    }
    final scopes = top?.scopes ?? const <CodeSymbol>[];
    _keptHeight = scopes.length * codeLineHeight;
    cursor?.keptOver = _keptHeight;
    widget.layout.keptOver = scopes.isEmpty
        ? 0
        : widget.metrics.top + _keptHeight;
    // The head of a log's step, over its lines (A750).
    if (widget.scroll.hasClients) {
      if (_keptAside(
            widget.layout,
            widget.scroll.offset,
            ground: widget.ground,
            asideOf: widget.asideOf,
          )
          case (:final height, :final drawn)?) {
        _keptHeight = height;
        cursor?.keptOver = height;
        widget.layout.keptOver = height;
        return drawn;
      }
    }
    final text = top?.text;
    if (top == null || text == null || scopes.isEmpty) {
      return const SizedBox.shrink();
    }
    final row = rows[top.index] as CodeLine;
    final side = sideOf(row.line);
    // From the code's very top, so that no line shows over them through
    // the room above the first.
    return Positioned(
      top: 0,
      left: widget.indent.left,
      right: widget.indent.right,
      child: Semantics(
        label: 'Scopes kept over the code',
        container: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: widget.ground,
            border: PixelBorder.of(
              context,
              bottom: BorderSide(color: palette.line),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.only(top: widget.metrics.top),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final scope in scopes)
                  _keptLine(row.file, side, scope, text, palette),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// [scope]'s first line, of [file] at [side], as a line of the code draws
  /// it, kept over the code.
  Widget _keptLine(
    ReviewFile file,
    CodeSide side,
    CodeSymbol scope,
    CodeText text,
    Palette palette,
  ) {
    final words = text.lines[scope.line - 1];
    final line = CodeLine(
      file,
      null,
      ReviewLine(
        kind: ReviewLineKind.context,
        oldLine: side == CodeSide.base ? scope.line : null,
        newLine: side == CodeSide.head ? scope.line : null,
        text: words,
      ),
      first: false,
    );
    final onScope = widget.onScope;
    final activate = onScope == null
        ? null
        : () => onScope((
            file: file,
            side: side,
            line: scope.nameLine,
            offset: scope.nameStart,
          ));
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: ReviewLineRow(
        row: line,
        marked: false,
        light: ReviewCode.lit,
        faded: false,
        front: false,
        ringed: null,
        taken: null,
        span: codeSpan(
          words.isEmpty ? ' ' : words,
          text.tokens[scope.line] ?? const [],
          codeLineStyle(palette),
          palette,
          brackets: text.brackets.on(scope.line),
        ),
        onMark: (_) {},
        onTap: activate,
        onActivate: activate,
      ),
    );
  }

  /// [row] as the code draws it, [taken] the lines a new note takes; a
  /// thread inline its box draws ([_builtRow]).
  Widget _drawnRow(
    CodeRow row,
    CodeLines? taken,
    Palette palette,
  ) => switch (row) {
    CodeThread() => const SizedBox.shrink(),
    final CodeAside aside =>
      widget.asideOf?.call(aside) ?? const SizedBox.shrink(),
    // At a thread's indent, as tall as a folded thread's line.
    final CodePile pile => Padding(
      padding: EdgeInsets.only(left: _textAt, right: 28),
      child: ReviewPileRow(
        pile: pile,
        onTap: () => widget.onPile?.call(pile.file.path),
      ),
    ),
    // A change's removed lines too thin to read as they fold, past
    // those the view can show, drawn as their ground (A163).
    final CodeFolding folding => CodeRealSize(
      child: ReviewFoldingGround(
        row: folding,
        stands: (widget.layout.restOf(folding) / widget.layout.metrics.line)
            .round(),
        light: lookOf(
          folding.first,
          marked: widget.marked.contains(folding.change.id),
          lightOf: widget.lightOf,
          diffOf: widget.diffOf,
        ).light,
        faded: fadedIn(widget.bright, folding.first, widget.written),
        fading: _came.of(folding.first.file.path),
      ),
    ),
    // Growing from under its line, cut at its foot, as tall as it
    // stands as it settles shorter into what it read, and as tall as
    // what it read as it settles taller; a click outside it closes it,
    // as a popover's does.
    final CodePeek peek => TapRegion(
      groupId: widget.popups,
      onTapOutside: (_) => widget.popups.close(),
      child: ListenableBuilder(
        listenable: peek.settle,
        builder: (context, child) => ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: 0,
            maxHeight: widget.layout.cardOf(peek),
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
        rise: widget.riseOf?.call(head.file.path),
      ),
    ),
    final CodeFold fold => CodeRealSize(
      child: ReviewFoldRow(
        fold,
        ground: widget.ground,
        scope: _scopeOf(fold),
        pointer: true,
        onOpen: (how) => _openFold(fold, how),
      ),
    ),
    final CodeComing coming => CodeRealSize(
      child: ReviewComingRow(
        coming,
        of: widget.comingOf?.call(coming.file.path),
      ),
    ),
    final CodeFileEnd end => CodeRealSize(child: ReviewFileEndRow(end)),
    final CodeReviewed reviewed => CodeRealSize(
      child: ReviewRemovedRow(
        reviewed,
        onMark: (marks) => widget.onMark(reviewed.change, marks),
        onDiff: () => widget.onOpen(reviewed),
      ),
    ),
    final CodeFoldedFile folded => CodeRealSize(
      child: ReviewFoldRow(
        folded,
        ground: widget.ground,
        box: _boxOf(
          folded,
          marked: widget.marked,
          front: widget.front,
          onMark: widget.onMark,
        ),
        onOpen: (_) => widget.onOpen(folded),
      ),
    ),
    // A page's block, as a line does: what moves of it is cut to its
    // height, the divider fading in over the one it folds into.
    final CodeBlock row => _blockIn(
      row,
      rest: widget.layout.restOf(row),
      block: () => _blockOf(
        row,
        taken,
        palette,
        over: _dividerOver(
          row,
          (reviewed) => InZoom(
            factor: codeScale,
            child: ReviewRemovedRow(reviewed, onMark: (_) {}, onDiff: () {}),
          ),
        ),
      ),
    ),
    // A line stands in one way, folding, opening or not, so that what
    // it draws keeps its own fades as it folds away or into its divider
    // and stays built as a fold opens: cut to its height, the divider
    // fading in over the line it folds into; at its inset.
    final CodeLine row => _lineIn(
      row,
      rest: widget.layout.restOf(row),
      line: () => _lineOf(
        row,
        taken,
        palette,
        over: _dividerOver(
          row,
          (reviewed) => InZoom(
            factor: codeScale,
            child: ReviewRemovedRow(reviewed, onMark: (_) {}, onDiff: () {}),
          ),
        ),
      ),
    ),
  };
}

/// [line], [row]'s as its code draws it, whose words a Find around the code
/// lights by its number, where it [finds] there (A750).
Widget _found(bool finds, CodeLine row, Widget line) => finds
    ? FoundWords(
        item: '${row.line.number}',
        whole: () => row.line.text,
        child: line,
      )
    : line;

/// The aside [layout] keeps at the view's top as it's scrolled by [pixels]
/// ([CodeLayout.keptAt]), as its place draws it, on the code's [ground], and how
/// far down the view it reaches: the next one's push cuts it at the top. None
/// while none is kept.
({double height, Widget drawn})? _keptAside(
  CodeLayout layout,
  double pixels, {
  required Color ground,
  required Widget Function(CodeAside aside)? asideOf,
}) {
  final kept = layout.keptAt(pixels);
  if (kept == null) return null;
  final (:row, :top) = kept;
  return (
    height: row.height + top,
    drawn: Positioned(
      top: top,
      left: 0,
      right: 0,
      height: row.height,
      child: Semantics(
        label: 'Kept over the code',
        container: true,
        child: ColoredBox(
          color: ground,
          child: asideOf?.call(row) ?? const SizedBox.shrink(),
        ),
      ),
    ),
  );
}

/// Whether [row] stands in from its code's edges, or with corners of its
/// own ([_insetLine]).
bool _isInset(CodeLine row) =>
    row.inset != EdgeInsets.zero || row.corners != BorderRadius.zero;

/// Whether [row]'s box holds its line whole ([CodeRowBox.whole]): any line
/// but one growing open with its fold, which waits for room to be built
/// ([CodeOpened]), or one inset.
bool _standsWhole(CodeRow row) =>
    row is CodeLine && row.opens == null && !_isInset(row);

/// [line], [row]'s, as its box holds it, [rest] tall at rest: as it is where
/// it [_standsWhole]; else drawn whole from the row's top, built once a fold
/// that opens gives it room, at its inset.
Widget _lineIn(
  CodeLine row, {
  required double rest,
  required Widget Function() line,
}) {
  if (_standsWhole(row)) return line();
  Widget whole() => OverflowBox(
    alignment: Alignment.topCenter,
    minHeight: 0,
    maxHeight: rest,
    child: line(),
  );
  return _insetLine(
    row,
    row.opens == null ? whole() : CodeOpened(builder: whole),
  );
}

/// [block], [row]'s, a page's, as its box holds it, [rest] tall at rest: as it
/// is, or, while it moves, drawn whole from the row's top and cut at its foot,
/// built once a fold that opens gives it room.
Widget _blockIn(
  CodeBlock row, {
  required double rest,
  required Widget Function() block,
}) {
  if (!row.moves) return block();
  Widget whole() => ClipRect(
    child: OverflowBox(
      alignment: Alignment.topCenter,
      minHeight: 0,
      maxHeight: math.max(rest, codeFoldHeight),
      child: block(),
    ),
  );
  return row.opens == null ? whole() : CodeOpened(builder: whole);
}

/// Whether [row] is the line its change's divider fades in over as the
/// change folds into it.
bool _foldsIntoDivider(CodeRow row) => switch (row) {
  CodeLine(divider: true, folding: _?, change: _?) ||
  CodeBlock(divider: true, folding: _?, change: _?) => true,
  _ => false,
};

/// The divider [row]'s change folds into, as [draw] draws it, fading in over
/// the line, or the page's block; none for any other row.
Widget? _dividerOver(CodeRow row, Widget Function(CodeReviewed) draw) =>
    switch (row) {
      CodeLine(divider: true, :final folding?, :final change?, :final same) ||
      CodeBlock(
        divider: true,
        :final folding?,
        :final change?,
        :final same,
      ) => _DividerOver(
        folding: folding,
        child: draw(CodeReviewed(row.file, change, same: same)),
      ),
      _ => null,
    };

/// [drawn], [row] as the code draws it, [CodeLine.inset] in from the code's
/// sides and cut to its [CodeLine.corners] (A365); as it is for a line
/// standing across the code, as the code's own do.
Widget _insetLine(CodeLine row, Widget drawn) {
  if (!_isInset(row)) return drawn;
  return Padding(
    padding: EdgeInsets.only(left: row.inset.left, right: row.inset.right),
    child: row.corners == BorderRadius.zero
        ? drawn
        : ClipRRect(borderRadius: row.corners, child: drawn),
  );
}

/// What the code's head says of a file git reads as binary, in a review and
/// in Files.
const binaryFile = 'Binary';

/// Why [file] of a review shows no lines, as its head in a lens says it:
/// binary, or renamed with no line changed; null for one that shows some.
String? noLinesOf(ReviewFile file) => switch (file) {
  ReviewFile(binary: true) => binaryFile,
  ReviewFile(renamedAlone: true) => file.status.label,
  _ => null,
};

/// Why [file] shows no lines ([noLinesOf]), in their place, where its head
/// is a row of its list, as History's: in the look of a lens's head.
class NoLines extends StatelessWidget {
  const NoLines(this.file, {super.key});

  final ReviewFile file;

  /// How tall it stands, at [context]'s text size.
  static double heightOf(BuildContext context) =>
      TextSize.line(context, FontSizes.s).ceilToDouble();

  /// How a file's head says what stands after its name, in [palette].
  static TextStyle styleIn(Palette palette) =>
      TextStyle(fontSize: FontSizes.s, color: palette.ink3);

  @override
  Widget build(BuildContext context) => Text(
    noLinesOf(file) ?? '',
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: styleIn(Palette.of(context)),
  );
}

/// A file's head in a lens (`.sec-h`): its name, bold in the code's font,
/// why it shows no lines, for one that shows none ([noLinesOf]), and how
/// many of its changes show; a unit's file in a team's review, by its path
/// in its own repository, not the review's key, with the round whose patch
/// it is (S131; round 3's `.sec-h`).
///
/// Its first change's symbol stands only once its file's lines came, and
/// fades in with them as they [rise] where their still bars stood: no name
/// shows before its code (review.md, *Round 6*'s *A file opening*).
class ReviewHeadRow extends StatelessWidget {
  const ReviewHeadRow(this.head, {super.key, this.symbol, this.rise});

  final CodeHead head;

  /// Its first change's symbol, once its language read it (A102).
  final String? symbol;

  /// How its file's lines fade in where their still bars stood, as they
  /// came after those showed; none for lines that stand.
  final Animation<double>? rise;

  /// The room over its words and under them, and its path's type.
  static const room = 8.0;
  static const pathStyle = TextStyle(
    fontFamily: Fonts.mono,
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
  );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, room - 2, 16, 2),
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
              style: pathStyle.copyWith(color: palette.ink),
            ),
          ),
          Text(
            [
              ?noLinesOf(head.file),
              changesLabel(head.changes),
              if (head.round case final round?) "round $round's patch",
            ].join(' · '),
            style: NoLines.styleIn(palette),
          ),
          if (symbol case final symbol? when !head.file.linesComing)
            Flexible(
              child: switch (rise) {
                final rise? => FadeTransition(
                  opacity: rise,
                  child: SymbolName(symbol),
                ),
                null => SymbolName(symbol),
              },
            ),
        ],
      ),
    );
  }
}

/// A change's enclosing symbol (page 4's `.fold b.mono`), as
/// `lockUserClock`: in the code's type, its weight, the second ink.
class SymbolName extends StatelessWidget {
  const SymbolName(this.symbol, {super.key});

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
String changesLabel(int count) => countLabel(count, 'change');

/// A run of a file's lines, folded (round 5's `.cf.x`), or a folded
/// file's (S160, S202), on the surface. A fold's buttons open its lines
/// toward its change, [codeFoldStep] at a time, and all of them, as
/// [onOpen] tells ([CodeFoldOpen]): above a file's first change, those over
/// it, "↑ 9 lines", or "↑ 20 more" and "All 26 lines"; below its last,
/// those under it, "↓"; between two, "↓ 20 more" under the one over it,
/// "↑ 20 more" over the one under it, and "All 26 lines", or all of them
/// alone where they're as few as a click opens. A folded file's divider,
/// its chevron and how many, opens on a click; a change too long to show
/// whole says so, and with [box], has its box in the boxes' column, which
/// marks it.
///
/// Where a pointer reaches it, [pointer], a fold reads as the line that
/// opens the scope it hides, [scope], else as how many lines it folds,
/// muted and uncoloured in the code's type, after its chevron, which opens
/// it all; its buttons, "↓ 20 lines", "↑ 20 lines" and "All 26 lines",
/// show only under the pointer, at its right end, each a pill on the
/// raised hover's ground (review.md, *Round 6*'s *Under the pointer*;
/// page 93's #code-e). On the phone, which has none, its buttons stay in
/// view.
class ReviewFoldRow extends StatelessWidget {
  const ReviewFoldRow(
    this.fold, {
    super.key,
    required this.ground,
    required this.onOpen,
    this.symbol,
    this.box,
    this.scope,
    this.pointer = false,
  });

  /// A [CodeFold] or a [CodeFoldedFile].
  final CodeRow fold;

  /// The code's ground, which it stands on, as its lines do (review.md,
  /// *Round 6*).
  final Color ground;
  final ValueChanged<CodeFoldOpen> onOpen;

  /// Its change's box, marked or not, ringed while its change is the one
  /// in front of you, and what a click on it marks.
  final ({bool marked, bool front, ValueChanged<bool> onMark})? box;

  /// The symbol of the change after a fold, after its count (A102); none
  /// until its language read it.
  final String? symbol;

  /// The line that opens the scope a fold hides, as its file's text holds
  /// it, which it reads as where a pointer reaches it; none for lines no
  /// symbol holds whole, or until its text and symbols came.
  final String? scope;

  /// Whether a pointer reaches it: it reads as [scope], its buttons
  /// showing only under the pointer.
  final bool pointer;

  /// The room between a fold's buttons, and how far in the first stands
  /// (`.cf.x`), in a line's own pixels.
  static const _gap = 4.0;
  static const _buttonsIndent = 22.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final fold = this.fold;
    if (fold is CodeFold) return _foldOf(context, fold, palette);
    final count = switch (fold) {
      CodeFoldedFile(:final lines) => lines,
      _ => 0,
    };
    final words = switch (fold) {
      CodeFoldedFile(:final file, :final added, :final removed)
          when !file.generated =>
        [
          if (added > 0)
            '${withThousands(added)} ${nounOf(added, 'line')} added',
          if (removed > 0)
            added > 0
                ? '${withThousands(removed)} removed'
                : '${withThousands(removed)} ${nounOf(removed, 'line')} removed',
          'too many to show at once',
        ].join(', '),
      _ => '${countLabel(count, 'line')}, generated',
    };
    final box = this.box;
    final folded = Control(
      says: ControlSays.label,
      label: words,
      onTap: () => onOpen(CodeFoldOpen.all),
      opaque: true,
      least: 0,
      child: Container(
        color: ground,
        // Its chevron where the folds' stand, past the boxes' column.
        padding: EdgeInsets.fromLTRB(
          box == null ? _foldIndent : _foldIndent - _boxColumn,
          0,
          16,
          0,
        ),
        child: Row(
          spacing: 8,
          children: [
            Glyph(Glyphs.chevronRight, size: 12, color: palette.ink4),
            // Cut where a narrow pane ends, as a change too long to
            // show whole says so at length.
            Flexible(
              child: Text(
                words,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
              ),
            ),
          ],
        ),
      ),
    );
    if (box == null) return folded;
    return ColoredBox(
      color: ground,
      child: Row(
        children: [
          SizedBox(
            width: _boxColumn,
            child: Center(
              child: ReviewMarkBox(
                marked: box.marked,
                front: box.front,
                onMark: box.onMark,
              ),
            ),
          ),
          Expanded(child: folded),
        ],
      ),
    );
  }

  /// [fold]'s buttons, or, while its lines are read or once their reading
  /// failed, what it says of them; nothing while its file's lines are on
  /// their way, as their rows stand empty until their bars show.
  Widget _foldOf(BuildContext context, CodeFold fold, Palette palette) {
    if (fold.coming) return const SizedBox.expand();
    final count = fold.hides ?? fold.lines;
    final lines = '${withThousands(count)} ${nounOf(count, 'line')}';
    final few = count <= codeFoldStep;
    // A step's words: how many lines it opens, where a pointer reaches the
    // fold (page 93's #code-e), else how many more.
    final step = pointer ? '$codeFoldStep lines' : '$codeFoldStep more';
    final buttons = [
      ...switch ((fold.at, few)) {
        (CodeFoldAt.above, true) => [(CodeFoldOpen.up, lines)],
        (CodeFoldAt.below, true) => [(CodeFoldOpen.down, lines)],
        (CodeFoldAt.between, true) => [(CodeFoldOpen.all, lines)],
        (CodeFoldAt.above, false) => [(CodeFoldOpen.up, step)],
        (CodeFoldAt.below, false) => [(CodeFoldOpen.down, step)],
        (CodeFoldAt.between, false) => [
          (CodeFoldOpen.down, step),
          (CodeFoldOpen.up, step),
        ],
      },
      if (!few) (CodeFoldOpen.all, 'All $lines'),
    ];
    if (pointer) {
      final read = _FoldUnderPointer(
        lines: lines,
        scope: scope,
        ground: ground,
        buttons: buttons,
        onOpen: onOpen,
      );
      if (!fold.reading && fold.failed == null) return read;
      return _FoldReading(
        words: lines,
        reading: fold.reading,
        failed: fold.failed,
        ground: ground,
        child: read,
      );
    }
    final symbol = this.symbol;
    // With the phone's text larger, its buttons alone, all of them within
    // the code's width, a little smaller than their text where they must.
    final larger = TextSize.larger(context);
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (at, (how, words)) in buttons.indexed) ...[
          if (at > 0)
            Container(
              width: 1,
              height: 14,
              margin: const EdgeInsets.symmetric(horizontal: _gap + 4),
              color: palette.line2,
            ),
          _FoldButton(how: how, words: words, onTap: () => onOpen(how)),
        ],
        if (symbol != null && !larger) ...[
          const SizedBox(width: 8),
          ExcludeSemantics(child: SymbolName(symbol)),
        ],
      ],
    );
    // Cut where a narrow pane ends, as a docked review's is; read as how
    // many lines it folds and the symbol after it, then its buttons.
    final buttonsRow = Semantics(
      container: true,
      explicitChildNodes: true,
      label: symbol == null ? lines : '$lines, $symbol',
      child: Container(
        color: ground,
        padding: const EdgeInsets.fromLTRB(_buttonsIndent, 0, 16, 0),
        child: ClipRect(
          child: larger
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: row,
                )
              : OverflowBox(
                  alignment: Alignment.centerLeft,
                  maxWidth: double.infinity,
                  child: row,
                ),
        ),
      ),
    );
    if (!fold.reading && fold.failed == null) return buttonsRow;
    return _FoldReading(
      words: lines,
      reading: fold.reading,
      failed: fold.failed,
      ground: ground,
      child: buttonsRow,
    );
  }
}

/// A fold's button (`.cf.x .xb`): its arrow, toward its change, or the
/// mark of all of its lines, then its [words], on the raised hover's ground
/// while the pointer rests on it; a click opens what it says, [onTap]. As a
/// [pill], a fold's under the pointer (page 93's `.xs.new .xb`), it stands
/// on that ground, its ends round, its words in the ink under the pointer.
class _FoldButton extends StatelessWidget {
  const _FoldButton({
    required this.how,
    required this.words,
    required this.onTap,
    this.pill = false,
  });

  final CodeFoldOpen how;
  final String words;
  final VoidCallback onTap;
  final bool pill;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final tall = TextSize.box(context, 22);
    return Control(
      says: ControlSays.label,
      label: switch (how) {
        CodeFoldOpen.down => '$words, down',
        CodeFoldOpen.up => '$words, up',
        CodeFoldOpen.all => words,
      },
      onTap: onTap,
      opaque: true,
      least: 0,
      // Page 72's `.xb`, and `.xb.hv` as hovered: its words from the second ink
      // to the ink, on the raised hover's ground, which a pill stands on
      // throughout.
      builder: (context, look, _) => Container(
        height: tall,
        padding: pill
            ? const EdgeInsets.fromLTRB(7, 0, 9, 0)
            : const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: pill
              ? palette.hoverRaised
              : palette.hoverRaised.withValues(
                  alpha: palette.hoverRaised.a * look.hover,
                ),
          borderRadius: BorderRadius.circular(
            pill ? Radii.round : Radii.control(tall),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Glyph(
              switch (how) {
                CodeFoldOpen.down => Glyphs.arrowDown,
                CodeFoldOpen.up => Glyphs.arrowUp,
                CodeFoldOpen.all => Glyphs.unfold,
              },
              size: 13,
              color: palette.ink3,
            ),
            Text(
              words,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: FontSizes.s,
                color: Color.lerp(palette.ink2, palette.ink, look.hover),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A fold where a pointer reaches it (review.md, *Round 6*'s *Under the
/// pointer*; page 93's #code-e): its chevron, which opens it all, then the
/// line that opens the scope it hides, [scope], else how many [lines] it
/// folds, muted and uncoloured in the code's type, where its lines' text
/// stands; and its [buttons] at its right end, which fade in under the
/// pointer over motion.md's quickest change, its [ground], the code's,
/// rising a step with them, and fade back as it leaves. Faded out, they still take a click,
/// as nothing but a pointer shows them, and screen readers still find them.
class _FoldUnderPointer extends HookWidget {
  const _FoldUnderPointer({
    required this.lines,
    required this.scope,
    required this.ground,
    required this.buttons,
    required this.onOpen,
  });

  final String lines;
  final String? scope;
  final Color ground;
  final List<(CodeFoldOpen, String)> buttons;
  final ValueChanged<CodeFoldOpen> onOpen;

  /// How far in its chevron stands, and how wide; the room between its
  /// buttons, and how far in from its right end the last stands, in a
  /// line's own pixels (page 93's `.cf .chev` and `.xs.new`).
  static const _chevronIn = 4.4;
  static const _chevron = 20.0;
  static const _buttonsGap = 6.0;
  static const _buttonsIn = 13.0;

  /// How much of the ink its ground takes under the pointer (`.cf:hover`).
  static const _groundInk = 0.03;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final time = Motion.of(context).quick;
    final under = useState(false);
    final showing = useAnimationController(duration: time);
    // Reduced motion reaches a fade that starts after it.
    showing.duration = time;
    final shown = useMemoized(() => Motion.curved(showing), [showing]);
    useEffect(() => shown.dispose, [shown]);
    useEffect(() {
      under.value ? showing.forward() : showing.reverse();
      return null;
    }, [under.value]);
    final raised = Color.alphaBlend(
      palette.ink.withValues(alpha: _groundInk),
      ground,
    );
    final scope = this.scope;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: scope == null ? lines : '$lines, ${scope.trim()}',
      child: MouseRegion(
        onEnter: (_) => under.value = true,
        onExit: (_) => under.value = false,
        child: AnimatedBuilder(
          animation: shown,
          builder: (context, child) => ColoredBox(
            color: Color.lerp(ground, raised, shown.value)!,
            child: child,
          ),
          child: Stack(
            children: [
              Positioned(
                left: RenderCodeLine.textStart,
                right: 0,
                top: 0,
                bottom: 0,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ExcludeSemantics(child: _FoldWords(scope ?? lines)),
                ),
              ),
              Positioned(
                left: _chevronIn,
                top: 0,
                bottom: 0,
                // The pointer's alone: what it opens has a button by its name.
                child: Center(
                  child: ExcludeSemantics(
                    child: _FoldChevron(onTap: () => onOpen(CodeFoldOpen.all)),
                  ),
                ),
              ),
              Positioned(
                right: _buttonsIn,
                top: 0,
                bottom: 0,
                // Screen readers find them faded out too, and take their
                // press.
                child: FadeTransition(
                  opacity: shown,
                  alwaysIncludeSemantics: true,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: _buttonsGap,
                    children: [
                      for (final (how, words) in buttons)
                        _FoldButton(
                          how: how,
                          words: words,
                          pill: true,
                          onTap: () => onOpen(how),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a fold reads as ([_FoldUnderPointer]): [words] on one line, muted and
/// uncoloured in the code's type, the [phone]'s in its code's.
class _FoldWords extends StatelessWidget {
  const _FoldWords(this.words, {this.phone = false});

  final String words;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final style = phone ? ReviewPhoneCode.measureStyle : codeLineStyle(palette);
    return Text(
      words,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.clip,
      style: style.copyWith(color: palette.ink4),
    );
  }
}

/// Where something the code leaves out stood in it, as [words] say, "11
/// tests" in a group's own code (review.md, *Reviewing them*; L769): as a
/// fold reads, where its lines' text stands, with no chevron and nothing to
/// press.
class ReviewStoodRow extends StatelessWidget {
  const ReviewStoodRow(this.words, {super.key, required this.phone});

  final String words;

  /// Whether it stands in the phone's code ([ReviewPhoneCode]).
  final bool phone;

  /// How tall it stands, as a fold does: the [phone]'s grows with its type, as
  /// [scaler] draws it.
  static double heightIn(TextScaler scaler, {required bool phone}) {
    if (!phone) return codeFoldHeight;
    const size = ReviewPhoneCode._size;
    return ReviewPhoneCode.foldHeight * math.max(1, scaler.scale(size) / size);
  }

  @override
  Widget build(BuildContext context) {
    final gutter = phone
        ? CodeGutter.phone.grownBy(
            TextSize.times(context, ReviewPhoneCode._size),
          )
        : CodeGutter.desktop;
    final row = Padding(
      padding: EdgeInsets.only(left: gutter.textStart),
      child: Align(
        alignment: Alignment.centerLeft,
        child: _FoldWords(words, phone: phone),
      ),
    );
    return phone ? row : CodeRealSize(child: row);
  }
}

/// A fold's chevron (page 93's `.cf .chev`): its glyph in the third ink,
/// in the ink on the raised hover's ground under the pointer; a click opens
/// all of its lines, [onTap].
class _FoldChevron extends StatelessWidget {
  const _FoldChevron({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    const side = _FoldUnderPointer._chevron;
    return Control(
      onTap: onTap,
      opaque: true,
      least: 0,
      builder: (context, look, _) => Container(
        width: side,
        height: side,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.hoverRaised.withValues(
            alpha: palette.hoverRaised.a * look.hover,
          ),
          borderRadius: BorderRadius.circular(Radii.control(side)),
        ),
        child: Glyph(
          Glyphs.chevronRight,
          size: 11,
          color: Color.lerp(palette.ink3, palette.ink, look.hover),
        ),
      ),
    );
  }
}

/// A file's end (round 5's `.eof`): its room under its last line, with no
/// words in it (review-eof/p1 A, the owner, 2026-12-16: "Is there a better
/// way than using this uggly text to mark EOF?"), as while its text hasn't
/// come ([CodeFileEnd.known]); once the lines under its last change
/// couldn't be read to it, what failed and why, the words reading them
/// again ([CodeFileEnd.failed]).
class ReviewFileEndRow extends StatelessWidget {
  const ReviewFileEndRow(
    this.end, {
    super.key,
    this.gutter = CodeGutter.desktop,
  });

  final CodeFileEnd end;
  final CodeGutter gutter;

  @override
  Widget build(BuildContext context) {
    if (end.failed case final failed? when !end.known) {
      return Padding(
        padding: EdgeInsets.only(left: gutter.textStart),
        child: Align(
          alignment: Alignment.centerLeft,
          child: OnItsWayLine.failed(failed),
        ),
      );
    }
    return const SizedBox.expand();
  }
}

/// How the rows of a file whose lines are on their way stand
/// ([ReviewCode.comingOf]): whether their still bars [shown], the wait
/// having held, which each row hears by itself, so that the code and its
/// rows build nothing again as they show (A273's measure); and why its
/// lines couldn't be read, [failed], once they couldn't.
typedef CodeComingStands = ({ValueListenable<bool> shown, ViewFailed? failed});

/// What [ReviewCode.comingOf] gives for a file's path.
typedef CodeComingOf = CodeComingStands Function(String path);

/// A row of a change whose lines are on their way ([CodeComing]; page 72's
/// #code-d, rule 7): nothing until the wait has held, [of]'s `shown`, then
/// a still bar where its text will be, its length as its place among its
/// file's rows has it, on a plain ground, its gutter empty; the file's
/// first, once its lines' reading failed, what failed and why, the words
/// reading them again, the bars under it still. With no [of], its bar
/// shows.
class ReviewComingRow extends StatelessWidget {
  const ReviewComingRow(
    this.row, {
    super.key,
    this.of,
    this.gutter = CodeGutter.desktop,
  });

  final CodeComing row;
  final CodeComingStands? of;
  final CodeGutter gutter;

  @override
  Widget build(BuildContext context) {
    final failed = row.at == 0 ? of?.failed : null;
    if (failed != null) {
      return Padding(
        padding: EdgeInsets.only(left: gutter.textStart),
        child: Align(
          alignment: Alignment.centerLeft,
          child: OnItsWayLine.failed(failed),
        ),
      );
    }
    final bars = LayoutBuilder(
      builder: (context, room) => StillBars(
        count: 1,
        rowHeight: room.maxHeight,
        start: gutter.textStart,
        from: row.at,
      ),
    );
    return switch (of?.shown) {
      final shown? => ValueListenableBuilder(
        valueListenable: shown,
        builder: (context, shown, bars) =>
            shown ? bars! : const SizedBox.expand(),
        child: bars,
      ),
      null => bars,
    };
  }
}

/// A change you reviewed that only removes lines, as one row
/// ([CodeReviewed]; the first design's `.ln.gone`, round 4's *A check on each
/// change*): its green check in the boxes' column, which [onMark] takes
/// back, then how many lines it removes, `3 removed lines, reviewed`, where
/// a line's text starts, and after them, in how many places its same
/// change stands, if anywhere else and if the row holds it beside show
/// diff (S201), then show diff, which [onDiff] tells; on the band of an
/// accepted change, in its device's [gutter].
class ReviewRemovedRow extends StatelessWidget {
  const ReviewRemovedRow(
    this.reviewed, {
    super.key,
    required this.onMark,
    required this.onDiff,
    this.gutter = CodeGutter.desktop,
  });

  final CodeReviewed reviewed;
  final ValueChanged<bool> onMark;
  final VoidCallback onDiff;
  final CodeGutter gutter;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final lines = reviewed.lines;
    final said =
        '${withThousands(lines)} removed ${nounOf(lines, 'line')}, reviewed';
    final style = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    return ColoredBox(
      color: acceptedBand(palette),
      child: Row(
        children: [
          SizedBox(width: gutter.boxFrom),
          SizedBox(
            width: gutter.box,
            child: Center(child: ReviewMarkBox(marked: true, onMark: onMark)),
          ),
          SizedBox(width: gutter.number + gutter.sign),
          Flexible(
            child: LayoutBuilder(
              builder: (context, room) {
                final words = Text.rich(
                  withEnds(TextSpan(text: said), [
                    if (_sameIn(context, said, style, room.maxWidth)
                        case final count?)
                      CodeSameChange(count: count),
                    CodeDiffSwitch(shows: true, onTap: onDiff),
                  ]),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                  style: style,
                );
                // Whole, show diff with it, where the phone's text is larger.
                return TextSize.larger(context)
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: words,
                      )
                    : words;
              },
            ),
          ),
        ],
      ),
    );
  }

  /// The count of places its same change says, if it has one and [room]
  /// holds it with [said], in [style], and show diff after it: a row of
  /// one line, it can't give its ends a row of their own as a line does,
  /// so the count gives way to show diff, which a click needs.
  int? _sameIn(
    BuildContext context,
    String said,
    TextStyle style,
    double room,
  ) {
    final count = reviewed.same;
    if (count == null) return null;
    final around = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      text: TextSpan(text: said, style: around),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    final ends = codeEndsIn(around, scaler);
    return width + ends.sameOf(count) + ends.diff <= room ? count : null;
  }
}

/// A [CodeReviewed]'s row fading in over the line a change folds into as
/// it folds into it, and out as it opens from it, as [folding] goes: drawn
/// alone, taking no click.
class _DividerOver extends StatelessWidget {
  const _DividerOver({required this.folding, required this.child});

  final Animation<double> folding;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: FadeTransition(opacity: folding, child: child),
    ),
  );
}

/// How far in a fold's chevron stands, in a line's own pixels.
const _foldIndent = 30.0;

/// Folded [file]'s box on its divider, [marked] or not, ringed while its
/// change is the one in front of you, [front], which [onMark] marks
/// (S202): a change too long to show whole counts as any, and is marked
/// there; generated code's has none, as it stands apart.
({bool marked, bool front, ValueChanged<bool> onMark})? _boxOf(
  CodeFoldedFile folded, {
  required Set<String> marked,
  String? front,
  required void Function(ReviewChange change, bool marked) onMark,
}) {
  final change = folded.changes.singleOrNull;
  if (folded.file.generated || change == null) return null;
  return (
    marked: marked.contains(change.id),
    front: front == change.id,
    onMark: (marks) => onMark(change, marks),
  );
}

/// A fold whose lines are on their way (loading.md, *Inside a view that
/// already shows something*): as it stood, [child], its buttons, until the
/// wait has held [onItsWayAfter], then the line of what's on its way where
/// its lines will come, reading its [words]; once their reading [failed],
/// at once, what failed and why, the line reading them again.
class _FoldReading extends HookWidget {
  const _FoldReading({
    required this.words,
    required this.reading,
    required this.failed,
    required this.ground,
    required this.child,
  });

  final String words;
  final bool reading;
  final ViewFailed? failed;
  final Color ground;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final failed = this.failed;
    final held = useOnItsWay(reading ? true : null) != null;
    if (failed == null && !held) return child;
    return Container(
      color: ground,
      padding: const EdgeInsets.fromLTRB(_foldIndent, 0, 16, 0),
      alignment: Alignment.centerLeft,
      child: switch (failed) {
        final failed? => OnItsWayLine.failed(failed),
        null => OnItsWayLine(what: 'Reading $words'),
      },
    );
  }
}

/// A line of a change (`.cl`): the change's box on its first line, its
/// number and its sign in the gutter, and its text, [span], on an added or
/// a removed line's ground. A reviewed change's lines fade, but for its
/// box, as it's marked and back as the mark is taken back, as [light] goes,
/// the code's one clock's (A133), with no build.
///
/// The change in front of you, [front], wears the accent's ring on its box
/// (round 5's `.ck.front`).
///
/// It's drawn as one piece ([LinePaint]; A134, A604), at the code's real size
/// inside the window's zoom ([codeScale]): itself, the piece and its text,
/// and its box on its first line, so that a line coming into view builds a
/// few widgets, not some twenty.
///
/// Under the pointer, as the code's lines are, [under], it takes a faint
/// ground at once where it has none of its own, and, where a note starts,
/// [notes], its + in its gutter ([NotePlus]; review.md, *Round 6*'s *Under
/// the pointer*).
class ReviewLineRow extends HookWidget {
  const ReviewLineRow({
    super.key,
    required this.row,
    required this.marked,
    required this.light,
    required this.faded,
    this.fading = kAlwaysCompleteAnimation,
    required this.front,
    this.barred = false,
    required this.ringed,
    required this.taken,
    required this.span,
    required this.onMark,
    required this.onTap,
    required this.onActivate,
    this.accepted = ReviewCode.asDiff,
    this.check,
    this.ends = const [],
    this.rows = const CodeRows([], width: 0),
    this.sideways,
    this.marks = CodeLineMarks.none,
    this.advance = 0,
    this.under,
    this.notes = false,
    this.over,
    this.gutter = CodeGutter.desktop,
  });

  /// Its change's divider, fading in over it as its change folds into it;
  /// none for a line that folds into none.
  final Widget? over;

  final CodeGutter gutter;

  final CodeLine row;
  final bool marked;
  final Animation<double> light;
  final bool faded;

  /// How far its lens's fade has come ([LinePaint.fading]).
  final Animation<double> fading;
  final bool front;

  /// Whether a bar runs down its gutter, as down a Markdown file's page's blocks
  /// about it ([CodeRow.barred]).
  final bool barred;

  /// The colour its ring stands in at the gutter's edge, as a thread's
  /// lines are ringed (`.cl.ring > .no`): its thread's kind's in a review
  /// ([kindColourOf]); none for no ring.
  final Color? ringed;

  /// The colour of the kind of the new note that takes it, its lines
  /// shaded in it and ringed in it ([notedGround]); none for a line no new
  /// note takes.
  final Color? taken;
  final ValueChanged<bool> onMark;
  final VoidCallback? onTap;
  final VoidCallback? onActivate;

  /// How far it shows as accepted, an added line's: on the band, with no
  /// sign (A150).
  final Animation<double> accepted;

  /// How far its box, on its change's first line, stands checked as its
  /// mark moves ([lookOf]); as [marked] says for none.
  final Animation<double>? check;

  /// What stands at its text's end, as show diff on its change's check's
  /// line ([withEnds]).
  final List<Widget> ends;

  /// Its text as drawn, its tokens in their colours (A102), and the names
  /// of it Ctrl+hover shows as links (A129).
  final InlineSpan span;

  /// The rows its text stands in as its pane wraps it (A134); and, while
  /// its pane's lines don't wrap, what scrolls its text sideways.
  final CodeRows rows;
  final ScrollController? sideways;

  /// What it draws of the cursor (A152), and how wide a column of its type
  /// stands, where its guides stand by.
  final CodeLineMarks marks;
  final double advance;

  /// The row of its code's line under the pointer, by its id, which it
  /// sets as the pointer comes onto it and clears as it leaves: held by its
  /// code, not by it, so that it stands under the pointer still as it's
  /// built anew, as when Ctrl shows a name of it as a link; none for a line
  /// the pointer takes no ground on, as the scopes kept over the code.
  final ValueNotifier<Object?>? under;

  /// Whether its + shows under the pointer, where a note starts.
  final bool notes;

  /// How much of its light a reviewed change's changed lines keep in their
  /// text, accepted or with their diff shown again (round 4's `.cl.acc` and
  /// `.cl.rv`), and how much of its ground a shown diff keeps (`.cl.rv`).
  static const reviewedLight = .5;
  static const reviewedGround = .45;

  /// The sign of a line of [kind] in the gutter, as drawn.
  static String signOf(ReviewLineKind kind) => switch (kind) {
    ReviewLineKind.added => '+',
    ReviewLineKind.removed => '−',
    ReviewLineKind.context => '',
  };

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final under = this.under;
    final hovered = useListenableSelector(under, () => under?.value == row.id);
    final plussed = notes && hovered;
    final line = row.line;
    final edge = taken ?? ringed;
    // What's a widget in it knows the screen at the code's real size.
    Widget atRealSize(Widget part) => InZoom(factor: codeScale, child: part);
    final ends = [for (final end in this.ends) atRealSize(end)];
    final over = this.over;
    return LinePaint(
      zoom: codeScale,
      gutter: gutter,
      marks: marks.isEmpty
          ? CodeMarks.none
          : CodeMarks(
              marks: marks,
              caret: palette.ink,
              selection: palette.codeInks.selection,
              advance: advance,
              rows: rows,
              text: line.text,
            ),
      onTap: onTap,
      onActivate: onActivate,
      button: onActivate != null,
      onHover: under == null
          ? null
          : (on) {
              if (on) {
                under.value = row.id;
              } else if (under.value == row.id) {
                under.value = null;
              }
            },
      letsThrough: true,
      boxed: row.first,
      plussed: plussed,
      over: over == null ? 0 : codeFoldHeight / codeScale,
      gestures: MediaQuery.maybeGestureSettingsOf(context),
      // The cursor's line takes its two faint edges, its number in ink
      // (L723), and no ground of its own (round 5's `.cl2`); one with none
      // takes the pointer's.
      ground:
          lineGroundOf(line, palette, taken: taken) ??
          (row.edited ? editedGround(palette) : null) ??
          (row.failed ? failedGround(palette) : null) ??
          (hovered ? palette.codeInks.hovered : null),
      cursorEdge: marks.cursorLine ? palette.codeInks.cursorEdge : null,
      fadesGround: taken == null,
      band: bandOf(line, palette, taken: taken != null),
      accepted: accepted,
      number: TextSpan(
        text: '${line.number ?? ''}',
        style: TextStyle(
          fontFamily: Fonts.code,
          fontSize: 11.5,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: edge != null || marks.cursorLine
              ? palette.ink
              : row.failed
              ? palette.negative
              : palette.ink3,
        ),
      ),
      sign: TextSpan(
        text: signOf(line.kind),
        style: TextStyle(
          fontFamily: Fonts.code,
          fontSize: 12,
          color: switch (line.kind) {
            ReviewLineKind.added => palette.positive,
            ReviewLineKind.removed => palette.negative,
            ReviewLineKind.context => palette.ink3,
          },
        ),
      ),
      style: DefaultTextStyle.of(context).style,
      textScaler: MediaQuery.textScalerOf(context),
      // Ringed, as its thread's lines are (`.cl.ring > .no`), in its
      // kind's colour.
      edge: switch (edge) {
        final edge? => PixelBorder.of(
          context,
          zoom: codeScale,
          right: BorderSide(color: edge, width: 2),
        ),
        null => null,
      },
      bar: barred ? palette.ink3 : null,
      light: light,
      faded: faded,
      fading: fading,
      texts: rows.count,
      hang: rows.hang,
      children: [
        if (sideways case final sideways?)
          CodeAcross(
            controller: sideways,
            factor: 1 / codeScale,
            child: Text.rich(
              withEnds(span, ends),
              maxLines: 1,
              softWrap: false,
            ),
          )
        else if (rows.count == 1)
          Text.rich(
            withEnds(span, ends),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
          )
        else
          for (var at = 0; at < rows.count; at++)
            Text.rich(
              switch (codeSliceOf(span, rows.rangeOf(at, row.line.text))) {
                final slice when at == rows.count - 1 => withEnds(slice, ends),
                final slice => slice,
              },
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.clip,
            ),
        if (row.first)
          atRealSize(
            ReviewMarkBox(
              marked: marked,
              front: front,
              fill: check,
              onMark: onMark,
            ),
          ),
        // Its + over its gutter, as it stands under the pointer; a click or
        // a drag from it is the gutter's.
        if (plussed) atRealSize(const NotePlus()),
        ?over,
      ],
    );
  }
}

/// A line's + in its gutter while the line stands under the pointer (page
/// 93's `.plus`; review.md, *Round 6*'s *Under the pointer*): a note's
/// pink, its kind's colour, its + in the page's colour, a grab's hand over
/// it, and raised a little while the pointer is on it, at [Motion.quick]. A
/// click on it starts a note on its line, and a drag from it widens it as it
/// goes, as the gutter's ([ReviewCode]). Its line places it
/// ([LinePaint.plussed]).
class NotePlus extends HookWidget {
  const NotePlus({super.key});

  /// How big it stands, how round, and where on its line, in a line's own
  /// pixels: page 93's 16.4 square, 4.5 round, 47 in, at the code's real
  /// size, level in its line's first row.
  static const side = 16.4 * Shell.zoom;
  static const radius = 4.5 * Shell.zoom;
  static const left = 47 * Shell.zoom;
  static const top = (codeLinePixels - side) / 2;

  /// How much it grows under the pointer (`.plus:hover`).
  static const raised = 1.12;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final on = useState(false);
    final plus = MouseRegion(
      cursor: SystemMouseCursors.grab,
      onEnter: (_) => on.value = true,
      onExit: (_) => on.value = false,
      child: AnimatedScale(
        scale: on.value ? raised : 1,
        duration: Motion.of(context).quick,
        curve: Motion.curve,
        child: Container(
          width: side,
          height: side,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: palette.kind3,
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              cssBoxShadow(
                0,
                1 * Shell.zoom,
                4 * Shell.zoom,
                const Color.fromRGBO(0, 0, 0, .5),
              ),
            ],
          ),
          child: Text(
            '+',
            style: TextStyle(
              fontFamily: Fonts.ui,
              fontSize: 12.7 * Shell.zoom,
              fontWeight: FontWeight.w700,
              height: 1,
              color: palette.page,
            ),
          ),
        ),
      ),
    );
    return plus;
  }
}

/// A change's removed lines too thin to read as they fold away or open
/// back, past those the code's view can show ([CodeFolding]; A163), drawn
/// down all of them as their first line's ground: the band's tint, fading
/// with their [light] as a changed line's does, with none of their words,
/// numbers or signs.
/// Lines too thin to read are each drawn whole from where they stand, over
/// each other, so their grounds lie as deep at each point as cover it: its
/// ground lies so too ([LinePaint.stands]).
class ReviewFoldingGround extends StatelessWidget {
  const ReviewFoldingGround({
    super.key,
    required this.row,
    required this.stands,
    required this.light,
    required this.faded,
    this.fading = kAlwaysCompleteAnimation,
    this.gutter = CodeGutter.desktop,
  });

  final CodeFolding row;

  /// How many rows its lines stand in at rest, as they wrap.
  final int stands;
  final Animation<double> light;
  final bool faded;
  final Animation<double> fading;
  final CodeGutter gutter;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final line = row.lines.first;
    return LinePaint(
      stands: stands,
      gutter: gutter,
      ground: lineGroundOf(line, palette),
      fadesGround: true,
      band: bandOf(line, palette, taken: false),
      number: const TextSpan(),
      sign: const TextSpan(),
      style: DefaultTextStyle.of(context).style,
      textScaler: MediaQuery.textScalerOf(context),
      edge: null,
      light: light,
      faded: faded,
      fading: fading,
      texts: 0,
      children: const [],
    );
  }
}

/// [span] with [ends] after it, each where its text ends, in the middle of
/// its line (round 4's `.tx .sd`); [span] itself for none.
InlineSpan withEnds(InlineSpan span, List<Widget> ends) => ends.isEmpty
    ? span
    : TextSpan(
        children: [
          span,
          for (final end in ends)
            AmongWords(alignment: PlaceholderAlignment.middle, child: end),
        ],
      );

/// In how many places of the review the same change stands (S201; review.md,
/// Round 4: "The same change in several places counts as one"), at the end of
/// its change's first line, before show diff: `same change ×3`, a tag in the
/// app's type, small, in the third ink, past the text, never a button.
class CodeSameChange extends StatelessWidget {
  const CodeSameChange({super.key, required this.count});

  final int count;

  /// What it says before its count, and in what type: its figures as wide
  /// as each other, so its room is its digits'.
  static const _words = 'same change ×';
  static const _style = TextStyle(
    fontFamily: Fonts.ui,
    fontSize: FontSizes.xs,
    height: 1,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// How much room it takes past a line's text before its count, in
  /// [around], its line's type, at [scaler].
  static double roomIn(TextStyle around, TextScaler scaler) =>
      (CodeDiffSwitch.gap + _widthOf(_words, around)) *
      AmongWords.times(around, scaler);

  /// How much room each digit of its count takes.
  static double digitIn(TextStyle around, TextScaler scaler) =>
      _widthOf('0', around) * AmongWords.times(around, scaler);

  static double _widthOf(String text, TextStyle around) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: around.merge(_style)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: CodeDiffSwitch.gap),
    child: Text(
      '$_words$count',
      style: _style.copyWith(color: Palette.of(context).ink3),
    ),
  );
}

/// Show diff at the end of an accepted change's check's line (round 4's
/// `.tx .sd`, the first design's `show diff`), or hide diff once its diff shows
/// again: in the app's type, small, in the third ink, past the text; a
/// click shows its diff, or folds it away again, [onTap].
class CodeDiffSwitch extends StatelessWidget {
  const CodeDiffSwitch({super.key, required this.shows, required this.onTap});

  /// Whether a click shows its diff, as show diff; else hide diff.
  final bool shows;
  final VoidCallback onTap;

  /// How far past the text it stands.
  static const gap = 18.0;

  /// What it says, and in what type.
  static const _words = ['show diff', 'hide diff'];
  static const _style = TextStyle(
    fontFamily: Fonts.ui,
    fontSize: FontSizes.xs,
    height: 1,
  );

  /// How much room it takes past a line's text, saying the longer of its
  /// words in [around], its line's type, at [scaler]: what its pane's
  /// lines scroll sideways to take in, as the widest's text does.
  static double roomIn(TextStyle around, TextScaler scaler) {
    var widest = 0.0;
    for (final words in _words) {
      final painter = TextPainter(
        text: TextSpan(text: words, style: around.merge(_style)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return (gap + widest) * AmongWords.times(around, scaler);
  }

  @override
  Widget build(BuildContext context) {
    final words = shows ? _words.first : _words.last;
    return Padding(
      padding: const EdgeInsets.only(left: gap),
      child: Control(
        says: ControlSays.label,
        label: words,
        onTap: onTap,
        opaque: true,
        least: 0,
        child: Text(
          words,
          style: _style.copyWith(color: Palette.of(context).ink3),
        ),
      ),
    );
  }
}

/// A line of code drawn as one piece ([ReviewLineRow], [ReviewPhoneLine]),
/// by its render object, [RenderCodeLine]: what never moves apart is that
/// one object, its ground, its gutter, its marks, its size on
/// the screen and what a press or the pointer on it does (A134, A604). Its
/// [children] are what's a widget still: its text's rows; then its change's
/// box on its first line, once [boxed]; its + under the pointer, once
/// [plussed]; and its change's divider fading in over it, once [over] tall.
class LinePaint extends MultiChildRenderObjectWidget {
  const LinePaint({
    super.key,
    required this.ground,
    required this.number,
    required this.sign,
    required this.style,
    required this.textScaler,
    required this.edge,
    required this.light,
    required this.faded,
    required super.children,
    this.fading = kAlwaysCompleteAnimation,
    this.fadesGround = false,
    this.band,
    this.accepted = ReviewCode.asDiff,
    this.texts = 1,
    this.hang = 0,
    this.lead = 0,
    this.gutter = CodeGutter.desktop,
    this.bar,
    this.cursorEdge,
    this.stands = 0,
    this.zoom = 1,
    this.marks = CodeMarks.none,
    this.boxed = false,
    this.plussed = false,
    this.over = 0,
    this.block,
    this.pieces,
    this.selects = false,
    this.onTap,
    this.onDown,
    this.onActivate,
    this.button = false,
    this.onHold,
    this.onHover,
    this.letsThrough = false,
    this.gestures,
  });

  /// What a page's block stands on, that goes on into the rows about it; null for
  /// a line, and a block on nothing.
  final RowPieces? pieces;

  /// How a block of a page stands in it, in place of a line's rows: how
  /// [LineBlock.tall], its one text as tall as it; and its first line, which
  /// its box, its sign and its + stand level with. None for a line.
  final LineBlock? block;

  /// Whether its words are selected around it, as a page's block's: its tap is
  /// then the pointer's going down and up on it, heard beside the gestures and
  /// not among them, where it would take a double click's first click, and the
  /// word it selects, from the selection.
  final bool selects;

  final Color? ground;
  final TextSpan number;
  final TextSpan sign;
  final TextStyle style;
  final TextScaler textScaler;
  final Border? edge;
  final Animation<double> light;

  /// Whether it fades whole, as a lens's other lines do (`.cl.fade`), and
  /// how far that fade has come: at once as a lens is picked, over its
  /// motion as the commits that wrote it came after it ([WrittenCame]).
  final bool faded;
  final Animation<double> fading;

  /// How much of it shows now as it fades whole ([faded], [fading]).
  double get wholeOpacity => RenderCodeLine.wholeOpacityOf(faded, fading);

  /// Whether its [ground] is its diff's, which fades with its text as its
  /// change is marked ([reviewedGroundOf]), a note's lines' never.
  final bool fadesGround;

  /// The band it takes as its change is accepted, as far as [accepted]
  /// goes, its sign fading out as it does; none for a line that never
  /// does (A150).
  final Color? band;
  final Animation<double> accepted;

  /// How many of its [children] are its text's rows, each a row of it as
  /// its pane wraps it, those after the first [hang] in.
  final int texts;
  final double hang;

  /// How far in its first row stands, as the phone's stands past its
  /// spaces.
  final double lead;

  /// Its gutter's columns and its rows' height, as its device draws them.
  final CodeGutter gutter;

  /// The bar down its gutter, as the phone's lines of a thread of yours have it,
  /// and a Markdown file's page beside the change in front of you; none for none.
  final Color? bar;

  /// The edges over and under it while the cursor stands on it (A152;
  /// round 4's `.cl.cur`); none for none.
  final Color? cursorEdge;

  /// How many rows of lines too thin to read it stands for, its height
  /// apart in all, each drawn whole from where it stands, over each other,
  /// as such lines are ([ReviewFoldingGround]); none for a line's own.
  final int stands;

  /// How many times its size it's drawn, as a [Zoom] draws what's in it: the
  /// code's real size inside the window's zoom ([codeScale]), its own
  /// pixels on the phone. What's a widget in it takes the screen's measure
  /// there from an [InZoom].
  final double zoom;

  /// What it draws of the cursor, under and over its text.
  final CodeMarks marks;

  final bool boxed;
  final bool plussed;
  final double over;

  /// What a tap on it does, off its box and its +; and what a pointer going
  /// down on it tells; none for neither.
  final VoidCallback? onTap;
  final PointerDownEventListener? onDown;

  /// What a screen reader's press on it does, and whether it's a button
  /// there; none for a line a press does nothing on, whatever a tap does.
  final VoidCallback? onActivate;
  final bool button;

  /// What a screen reader's long press on it does.
  final VoidCallback? onHold;

  /// Told as the pointer comes onto it, and as it leaves.
  final ValueChanged<bool>? onHover;

  /// Whether what stands behind it is under the pointer too, as under the
  /// desktop's lines.
  final bool letsThrough;

  /// How far a touch of the device moves before it's no tap.
  final DeviceGestureSettings? gestures;

  @override
  RenderCodeLine createRenderObject(BuildContext context) => RenderCodeLine(
    ground: ground,
    number: number,
    sign: sign,
    style: style,
    textScaler: textScaler,
    edge: edge,
    light: light,
    faded: faded,
    fading: fading,
    fadesGround: fadesGround,
    band: band,
    accepted: accepted,
    texts: texts,
    hang: hang,
    lead: lead,
    gutter: gutter,
    bar: bar,
    cursorEdge: cursorEdge,
    stands: stands,
    zoom: zoom,
    marks: marks,
    boxed: boxed,
    plussed: plussed,
    over: over,
    block: block,
    on: pieces,
    selects: selects,
    onTap: onTap,
    onDown: onDown,
    onActivate: onActivate,
    button: button,
    onHold: onHold,
    onHover: onHover,
    letsThrough: letsThrough,
    gestures: gestures,
  );

  @override
  void updateRenderObject(BuildContext context, RenderCodeLine renderObject) =>
      renderObject
        ..zoom = zoom
        ..marks = marks
        ..boxed = boxed
        ..plussed = plussed
        ..over = over
        ..block = block
        ..on = pieces
        ..selects = selects
        ..onTap = onTap
        ..onDown = onDown
        ..onActivate = onActivate
        ..button = button
        ..onHold = onHold
        ..onHover = onHover
        ..letsThrough = letsThrough
        ..gestures = gestures
        ..stands = stands
        ..texts = texts
        ..hang = hang
        ..lead = lead
        ..gutter = gutter
        ..bar = bar
        ..cursorEdge = cursorEdge
        ..ground = ground
        ..number = number
        ..sign = sign
        ..style = style
        ..textScaler = textScaler
        ..edge = edge
        ..light = light
        ..faded = faded
        ..fading = fading
        ..fadesGround = fadesGround
        ..band = band
        ..accepted = accepted;
}

/// How a page's block stands as a line's one piece ([LinePaint.block]), in its
/// own pixels: its height, and where its first line stands down it, and how
/// tall.
typedef LineBlock = ({double tall, double first, double line});

class _LineSlot extends ContainerBoxParentData<RenderBox> {}

/// The pointer on a line, which [presses] it but on its +, whose press is
/// the gutter's; on what of it takes a press of its own, [taken], as a link, a
/// box or a button.
class _LineHit extends BoxHitTestEntry {
  _LineHit(
    RenderCodeLine super.target,
    super.localPosition, {
    required this.presses,
    required this.taken,
  });

  final bool presses;
  final bool taken;
}

/// A line's gutter and rows as its device draws them ([RenderCodeLine]),
/// in a line's own pixels: its change's box, centred in its column
/// [boxFrom] in; its number, right-aligned [numberPad] before its column's
/// end; its sign, centred in its own; each row of its text [row] tall,
/// past them; and the room after its text.
@immutable
class CodeGutter {
  const CodeGutter._({
    required this.boxFrom,
    required this.box,
    required this.number,
    required this.numberPad,
    required this.sign,
    required this.row,
    required this.end,
    this.past = 0,
    this.barWide = 2,
    this.barPast = 0,
  });

  /// None at all, its words from the row's edge, as a page's where you read it or
  /// type in it (`PageRows`).
  static const none = CodeGutter._(
    boxFrom: 0,
    box: 0,
    number: 0,
    numberPad: 0,
    sign: 0,
    row: codeLinePixels,
    end: 0,
  );

  /// A Markdown file's page's on the desktop (design page 143's `.bk`): the
  /// code's box, the sign in the numbers' place, with no number, and its words
  /// further in; the bar of the change in front of you before the sign.
  static const page = CodeGutter._(
    boxFrom: 0,
    box: _boxColumn,
    number: 32,
    numberPad: 0,
    sign: _signColumn,
    past: 12,
    row: codeLinePixels,
    end: 20,
    barWide: 1.4,
    barPast: 26,
  );

  /// The same page's on the phone: the phone's box, the sign after it, and its
  /// words from there, with none of the room its lines leave their numbers, for
  /// the words to have its width.
  static const phonePage = CodeGutter._(
    boxFrom: 4,
    box: 13,
    number: 2,
    numberPad: 0,
    sign: ReviewPhoneCode.signColumn,
    past: 5,
    row: ReviewPhoneCode.lineHeight,
    end: 12,
  );

  /// The desktop's (`.cl`), at the review's real size ([codeScale]). Its bar, on
  /// what a Markdown file's page can't draw, stands where [page]'s does.
  static const desktop = CodeGutter._(
    boxFrom: 0,
    box: _boxColumn,
    number: _numberColumn,
    numberPad: 8,
    sign: _signColumn,
    row: codeLinePixels,
    end: RenderCodeLine.textEnd,
    barWide: 1.4,
    barPast: 20,
  );

  /// The phone's (`.pcode .cl`, `.g`), at its own size.
  static const phone = CodeGutter._(
    boxFrom: 4,
    box: 13,
    number: ReviewPhoneCode.gutter - 4 - 13 - ReviewPhoneCode.signColumn,
    numberPad: 0,
    sign: ReviewPhoneCode.signColumn,
    row: ReviewPhoneCode.lineHeight,
    end: 12,
  );

  /// A log's on the desktop (design page 149's `.lns`): its numbers alone, no
  /// box or sign beside them.
  static const log = CodeGutter._(
    boxFrom: 0,
    box: 0,
    number: 50.6,
    numberPad: 0,
    sign: 0,
    past: 15.4,
    row: codeLinePixels,
    end: 15.4,
  );

  /// The same on the phone.
  static const phoneLog = CodeGutter._(
    boxFrom: 0,
    box: 0,
    number: 38,
    numberPad: 0,
    sign: 0,
    past: 10,
    row: ReviewPhoneCode.lineHeight,
    end: 12,
  );

  final double boxFrom;
  final double box;
  final double number;
  final double numberPad;
  final double sign;

  /// The room between its sign and its text.
  final double past;
  final double row;
  final double end;

  /// How wide its bar stands ([LinePaint.bar]), and how far before its text it
  /// ends.
  final double barWide;
  final double barPast;

  /// Where its text starts across the line.
  double get textStart => boxFrom + box + number + sign + past;

  /// This with its numbers' and signs' columns and its rows [times] as
  /// large, as the phone's text grows; its box stays.
  CodeGutter grownBy(double times) => times == 1
      ? this
      : CodeGutter._(
          boxFrom: boxFrom,
          box: box,
          number: number * times,
          numberPad: numberPad,
          sign: sign * times,
          past: past,
          row: row * times,
          end: end,
          barWide: barWide,
          barPast: barPast,
        );
}

/// A desktop line of code as one render object (A134; `.cl`), in a line's
/// own pixels: its ground; in its gutter, its number, right-aligned, and
/// its sign, which it paints itself, on its first row, and its change's
/// box, its last child; its text, its first children, one for each row it
/// wraps into, those after the first under its indent, each cut at its
/// end. Its text takes [light], its diff's ground fading with it, and its
/// ground goes to its band as far as [accepted] goes, its sign fading out
/// (A150), each followed as it moves with no layout; a lens's other lines
/// fade whole ([faded]). It draws itself at its size on the screen
/// ([LinePaint.zoom]), what it draws of the cursor too, and
/// takes the presses and the pointer on it, for a screen reader's as well.
///
/// What it shares with the rows about it is its list's to draw while it stands
/// still in one, once for all of them ([RowsGround]): its ground, the box and the
/// bars under a page's words, its ring, its bar, its guides and what's selected.
/// As it moves, and out of a list, it draws them itself.
class RenderCodeLine extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _LineSlot>,
        RenderBoxContainerDefaultsMixin<RenderBox, _LineSlot>
    implements MouseTrackerAnnotation {
  RenderCodeLine({
    required this._ground,
    required TextSpan number,
    required TextSpan sign,
    required TextStyle style,
    required TextScaler textScaler,
    required this._edge,
    required this._light,
    required this._faded,
    this._fading = kAlwaysCompleteAnimation,
    this._fadesGround = false,
    this._band,
    this._accepted = ReviewCode.asDiff,
    this._texts = 1,
    this._hang = 0,
    this._lead = 0,
    this._gutter = CodeGutter.desktop,
    this._bar,
    this._cursorEdge,
    this._stands = 0,
    this._zoom = 1,
    this._marks = CodeMarks.none,
    this._boxed = false,
    this._plussed = false,
    this._over = 0,
    this._block,
    this._on,
    this.selects = false,
    this.onTap,
    this.onDown,
    this._onActivate,
    this._button = false,
    this._onHold,
    this.onHover,
    this.letsThrough = false,
    this._gestures,
  }) : _style = style,
       _number = TextPainter(
         text: TextSpan(style: style, children: [number]),
         textDirection: TextDirection.ltr,
         textScaler: textScaler,
         maxLines: 1,
       ),
       _sign = TextPainter(
         text: TextSpan(style: style, children: [sign]),
         textDirection: TextDirection.ltr,
         textAlign: TextAlign.center,
         textScaler: textScaler,
         maxLines: 1,
       ),
       _numberSpan = number,
       _signSpan = sign;

  final TextPainter _number;
  final TextPainter _sign;
  TextSpan _numberSpan;
  TextSpan _signSpan;

  /// Its number and its sign, as drawn: none once it shows accepted.
  String get numberShown => _numberSpan.toPlainText();
  String get signShown => _accepted.value >= 1 ? '' : _signSpan.toPlainText();

  /// How much of its light its text keeps now, and whether it fades whole.
  double get light => _light.value;
  bool get faded => _faded;

  /// Its ground as drawn now; none for none.
  Color? get groundShown => _groundAt(_light.value, _accepted.value);

  Color? _ground;
  set ground(Color? value) {
    if (value == _ground) return;
    _ground = value;
    _groundMoved();
  }

  bool _fadesGround;
  set fadesGround(bool value) {
    if (value == _fadesGround) return;
    _fadesGround = value;
    _groundMoved();
  }

  Color? _band;
  set band(Color? value) {
    if (value == _band) return;
    _band = value;
    _groundMoved();
  }

  /// [LinePaint.pieces].
  RowPieces? _on;
  set on(RowPieces? value) {
    if (value == _on) return;
    _on = value;
    _groundMoved();
  }

  /// The list of rows it stands in, and the row of it; null out of one, and in
  /// what fades within its row, as a peek's lines, which takes its ground along.
  RenderCodeRowsSliver? _list;
  RenderCodeRowBox? _row;

  /// Whether its list draws what's under it, as the list last laid its rows out:
  /// while it stands as tall as its row, and none before it reaches over it.
  bool _isLaid = false;
  bool get isLaid => _isLaid;
  set isLaid(bool value) {
    if (value == _isLaid) return;
    _isLaid = value;
    _groundMoved();
  }

  void _findList() {
    final fades = <Animation<double>>[];
    for (RenderObject? up = parent; up != null; up = up.parent) {
      if (up is RenderAnimatedOpacityMixin) fades.add(up.opacity);
      if (up is RenderCodeRowBox) {
        final rise = up.rise;
        if (fades.any((each) => !identical(each, rise))) return;
        _row = up;
      }
      if (up is! RenderCodeRowsSliver) continue;
      if (_row case final row? when _stands == 0) {
        row.line = this;
        _list = up;
        _isLaid = true;
        up.markNeedsPaint();
      }
      return;
    }
  }

  void _leaveList() {
    if (_row case final row? when row.line == this) row.line = null;
    if (_list case final list? when list.attached) list.markNeedsPaint();
    _row = null;
    _list = null;
    _isLaid = false;
  }

  /// What it stands on changed, which it draws or its list does.
  void _groundMoved() {
    super.markNeedsPaint();
    _list?.markNeedsPaint();
  }

  /// What its list draws of the cursor on it goes with its text, as that scrolls
  /// sideways.
  @override
  void markNeedsPaint() =>
      _marks.isEmpty ? super.markNeedsPaint() : _groundMoved();

  /// Its row fades in, and what its list draws for it with it.
  void rowRose() => _list?.markNeedsPaint();

  /// How tall it stands, in its row's own measure.
  double get tall => _own.height * _zoom;

  /// Lays what's under it on [ground], its row at [row].
  void layGround(RowsGround ground, Rect row) {
    if (!_isLaid) return;
    var from = 0.0;
    var corners = BorderRadius.zero;
    for (RenderObject up = this; up != _row; up = up.parent!) {
      if (up.parentData case BoxParentData(:final offset)) from += offset.dx;
      if (up case RenderClipRRect(:final borderRadius)) {
        corners = borderRadius.resolve(TextDirection.ltr);
      }
    }
    final at = Rect.fromLTWH(row.left + from, row.top, size.width, row.height);
    final light = _light.value;
    final whole = wholeOpacityOf(_faded, _fading) * _row!.risen;
    if (_groundAt(light, _accepted.value) case final color?) {
      ground.lay(at, RowsGround.fadedTo(color, whole), corners: corners);
    }
    _layOver(ground, at, zoom: _zoom, whole: whole, light: light);
  }

  /// Lays what stands on its ground on [ground], itself at [at], [zoom] times its
  /// own pixels: its ring and its bar, with [whole] of their light; what a page's
  /// block stands on, and what's selected of it and its guides, with its text's
  /// [light] too.
  void _layOver(
    RowsGround ground,
    Rect at, {
    double zoom = 1,
    double whole = 1,
    double light = 1,
  }) {
    if (_edge?.right case final side? when side.width > 0) {
      final gutter = _gutter;
      final right = gutter.boxFrom + gutter.box + gutter.number;
      final edge = _edge;
      final isSharp = edge is PixelBorder;
      final wide = isSharp
          ? lineOnWholePixels(side.width, edge.ratio)
          : side.width;
      ground.layStrip(
        Rect.fromLTRB(
          at.left + (right - wide) * zoom,
          at.top,
          at.left + right * zoom,
          at.bottom,
        ),
        RowsGround.fadedTo(side.color, whole),
        sharp: isSharp,
      );
    }
    if (_bar case final bar?) {
      final end = _gutter.textStart - _gutter.barPast;
      ground.layStrip(
        Rect.fromLTRB(
          at.left + (end - _gutter.barWide) * zoom,
          at.top,
          at.left + end * zoom,
          at.bottom,
        ),
        RowsGround.fadedTo(bar, whole),
      );
    }
    final opacity = light * whole;
    if (opacity <= 0) return;
    if (_on case final on?) {
      ground.layPieces(
        on,
        Rect.fromLTRB(
          at.left + _gutter.textStart * zoom,
          at.top,
          at.right,
          at.bottom,
        ),
        zoom: zoom,
        opacity: opacity,
      );
    }
    if (_marks.isEmpty) return;
    for (final (:text, :down) in _down) {
      // Cut where its text is, as it scrolls sideways.
      final across = text is RenderCodeAcross ? text.across : 0.0;
      final from = (text.parentData! as _LineSlot).offset.dx;
      Rect? placed(Rect mark) {
        var (left, right) = (mark.left - across, mark.right - across);
        if (text is RenderCodeAcross) {
          left = math.max(left, from);
          right = math.min(right, from + text.size.width);
        }
        return right <= left
            ? null
            : Rect.fromLTRB(
                at.left + left * zoom,
                at.top + mark.top * zoom,
                at.left + right * zoom,
                at.top + mark.bottom * zoom,
              );
      }

      for (final each in down.selected) {
        if (placed(each) case final mark?) {
          ground.laySelected(
            mark,
            RowsGround.fadedTo(_marks.selection, opacity),
          );
        }
      }
      for (final (at: guide, :colour) in down.guides) {
        if (placed(guide) case final mark?) {
          ground.layStrip(mark, RowsGround.fadedTo(colour, opacity));
        }
      }
    }
  }

  /// What of the cursor each of its text's rows shares with the ones about it
  /// ([CodeMarks.downIn]), in its own pixels, its text not scrolled sideways: read
  /// once for as long as it's laid out so.
  List<({RenderBox text, CodeMarksDown down})> get _down => _downKept ??= [
    for (final (row, text) in _rows.indexed)
      if (_paragraphIn(text) case final paragraph?)
        (
          text: text,
          down: _marks.downIn(
            paragraph,
            row: row,
            at:
                (text.parentData! as _LineSlot).offset +
                paragraph.localToGlobal(Offset.zero, ancestor: text) +
                Offset(text is RenderCodeAcross ? text.across : 0, 0),
            rowHeight: _gutter.row,
          ),
        ),
  ];
  List<({RenderBox text, CodeMarksDown down})>? _downKept;

  Animation<double> _accepted;
  set accepted(Animation<double> value) {
    if (identical(value, _accepted)) return;
    if (attached) {
      _accepted.removeListener(_moved);
      value.addListener(_moved);
    }
    _accepted = value;
    _moved();
  }

  /// Whether it paints a layer of its own now: while it fades whole, while
  /// its text keeps less than all its light, or while its sign fades out.
  /// It asks for compositing then, as an opacity does, so that its size on
  /// the screen ([LinePaint.zoom]) takes its layer in.
  bool get _layered {
    final accepted = _accepted.value;
    return _faded || _light.value < 1 || (accepted > 0 && accepted < 1);
  }

  late bool _wasLayered = _layered;

  @override
  bool get alwaysNeedsCompositing => _layered;

  /// Its fades moved: drawn again, and composited once it comes to paint a
  /// layer, or no longer does.
  void _moved() {
    final layered = _layered;
    if (layered != _wasLayered) {
      _wasLayered = layered;
      markNeedsCompositingBitsUpdate();
    }
    _groundMoved();
  }

  /// Its ground with its text's [light], its diff's fading with it, gone
  /// to its band as far as [accepted].
  Color? _groundAt(double light, double accepted) {
    var ground = _ground;
    if (ground != null && _fadesGround) {
      ground = ground.withValues(alpha: ground.a * reviewedGroundOf(light));
    }

    final band = _band;
    if (band == null || accepted <= 0) return ground;
    return Color.lerp(ground ?? band.withValues(alpha: 0), band, accepted);
  }

  set number(TextSpan value) {
    if (value == _numberSpan) return;
    _numberSpan = value;
    _number.text = TextSpan(style: _style, children: [value]);
    markNeedsLayout();
  }

  set sign(TextSpan value) {
    if (value == _signSpan) return;
    _signSpan = value;
    _sign.text = TextSpan(style: _style, children: [value]);
    markNeedsLayout();
  }

  TextStyle _style;
  set style(TextStyle value) {
    if (value == _style) return;
    _style = value;
    _number.text = TextSpan(style: value, children: [_numberSpan]);
    _sign.text = TextSpan(style: value, children: [_signSpan]);
    markNeedsLayout();
  }

  set textScaler(TextScaler value) {
    if (value == _number.textScaler) return;
    _number.textScaler = value;
    _sign.textScaler = value;
    markNeedsLayout();
  }

  Border? _edge;
  set edge(Border? value) {
    if (value == _edge) return;
    _edge = value;
    _groundMoved();
  }

  Animation<double> _light;
  set light(Animation<double> value) {
    if (identical(value, _light)) return;
    if (attached) {
      _light.removeListener(_moved);
      value.addListener(_moved);
    }
    _light = value;
    _moved();
  }

  bool _faded;
  set faded(bool value) {
    if (value == _faded) return;
    _faded = value;
    _moved();
  }

  Animation<double> _fading;
  set fading(Animation<double> value) {
    if (identical(value, _fading)) return;
    if (attached) {
      _fading.removeListener(_moved);
      value.addListener(_moved);
    }
    _fading = value;
    _moved();
  }

  /// How much of a lens's other line shows (`.cl.fade`).
  static const lensOpacity = .3;

  /// How much of a line shows as it fades whole ([faded]), as far as
  /// [fading] has come.
  static double wholeOpacityOf(bool faded, Animation<double> fading) =>
      faded ? 1 - (1 - lensOpacity) * fading.value : 1;

  /// How many of its children are its text's rows; how far in those after
  /// the first stand.
  int _texts;
  set texts(int value) {
    if (value == _texts) return;
    _texts = value;
    markNeedsLayout();
  }

  double _hang;
  set hang(double value) {
    if (value == _hang) return;
    _hang = value;
    markNeedsLayout();
  }

  /// How far in its first row stands.
  double _lead;
  set lead(double value) {
    if (value == _lead) return;
    _lead = value;
    markNeedsLayout();
  }

  CodeGutter _gutter;
  set gutter(CodeGutter value) {
    if (value == _gutter) return;
    _gutter = value;
    markNeedsLayout();
  }

  Color? _bar;
  set bar(Color? value) {
    if (value == _bar) return;
    _bar = value;
    _groundMoved();
  }

  Color? _cursorEdge;
  set cursorEdge(Color? value) {
    if (value == _cursorEdge) return;
    _cursorEdge = value;
    markNeedsPaint();
  }

  int _stands;
  set stands(int value) {
    if (value == _stands) return;
    _stands = value;
    markNeedsPaint();
  }

  double _zoom;
  set zoom(double value) {
    if (value == _zoom) return;
    _zoom = value;
    markNeedsLayout();
  }

  CodeMarks _marks;
  set marks(CodeMarks value) {
    if (value == _marks) return;
    _marks = value;
    _downKept = null;
    _groundMoved();
  }

  bool _boxed;
  set boxed(bool value) {
    if (value == _boxed) return;
    _boxed = value;
    markNeedsLayout();
  }

  bool _plussed;
  set plussed(bool value) {
    if (value == _plussed) return;
    _plussed = value;
    markNeedsLayout();
  }

  double _over;
  set over(double value) {
    if (value == _over) return;
    _over = value;
    markNeedsLayout();
  }

  LineBlock? _block;
  set block(LineBlock? value) {
    if (value == _block) return;
    _block = value;
    markNeedsLayout();
  }

  /// How far down it what's in its gutter stands, [tall] itself: level with a
  /// line's first row, or a block's first line.
  double _levelOf(double tall) => switch (_block) {
    (tall: _, :final first, :final line) => first + (line - tall) / 2,
    null => (_gutter.row - tall) / 2,
  };

  /// [LinePaint.selects].
  bool selects;
  VoidCallback? onTap;
  PointerDownEventListener? onDown;

  VoidCallback? _onActivate;
  set onActivate(VoidCallback? value) {
    final said = (value == null) != (_onActivate == null);
    _onActivate = value;
    if (said) markNeedsSemanticsUpdate();
  }

  bool _button;
  set button(bool value) {
    if (value == _button) return;
    _button = value;
    markNeedsSemanticsUpdate();
  }

  VoidCallback? _onHold;
  set onHold(VoidCallback? value) {
    final said = (value == null) != (_onHold == null);
    _onHold = value;
    if (said) markNeedsSemanticsUpdate();
  }

  ValueChanged<bool>? onHover;
  bool letsThrough;

  DeviceGestureSettings? _gestures;
  set gestures(DeviceGestureSettings? value) {
    _gestures = value;
    _tap?.gestureSettings = value;
  }

  /// Its tap, begun as a pointer first goes down on it.
  TapGestureRecognizer? _tap;

  @override
  PointerEnterEventListener? get onEnter => switch (onHover) {
    final onHover? => (_) => onHover(true),
    null => null,
  };

  @override
  PointerExitEventListener? get onExit => switch (onHover) {
    final onHover? => (_) => onHover(false),
    null => null,
  };

  @override
  MouseCursor get cursor => MouseCursor.defer;

  @override
  bool get validForMouseTracker => attached;

  /// Its size in its own pixels, as it's laid out and drawn before its
  /// [LinePaint.zoom].
  Size _own = Size.zero;

  Matrix4 get _zoomed => Matrix4.diagonal3Values(_zoom, _zoom, 1);

  /// Where a desktop line's text starts across it, and the room after it.
  static const textStart = _boxColumn + _numberColumn + _signColumn;
  static const textEnd = 12.0;

  /// Its text's rows, in order.
  Iterable<RenderBox> get _rows sync* {
    var child = firstChild;
    for (var at = 0; at < _texts && child != null; at++) {
      yield child;
      child = childAfter(child);
    }
  }

  /// What stands past its text's rows, in order: its change's box, but on a
  /// change's first line none; its +; and its change's divider over it.
  ({RenderBox? box, RenderBox? plus, RenderBox? over}) get _parts {
    var next = firstChild;
    for (var at = 0; at < _texts && next != null; at++) {
      next = childAfter(next);
    }
    RenderBox? take(bool stands) {
      final part = stands ? next : null;
      if (part != null) next = childAfter(part);
      return part;
    }

    return (box: take(_boxed), plus: take(_plussed), over: take(_over > 0));
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _LineSlot) child.parentData = _LineSlot();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _light.addListener(_moved);
    _accepted.addListener(_moved);
    _fading.addListener(_moved);
    _findList();
  }

  @override
  void detach() {
    _leaveList();
    _light.removeListener(_moved);
    _accepted.removeListener(_moved);
    _fading.removeListener(_moved);
    super.detach();
  }

  @override
  void performLayout() {
    _downKept = null;
    final gutter = _gutter;
    final row = gutter.row;
    final within = _zoom == 1 ? constraints : constraints / _zoom;
    final block = _block;
    _own = within.constrain(Size(within.maxWidth, block?.tall ?? _texts * row));
    size = _zoom == 1 ? _own : constraints.constrain(_own * _zoom);
    _number.layout();
    _sign.layout(minWidth: gutter.sign, maxWidth: gutter.sign);
    // Each row as wide as the room after the gutter, as a row's expanded
    // text, its first past its [_lead], those after it under its indent.
    final room = math.max(0.0, _own.width - gutter.textStart - gutter.end);
    for (final (at, text) in _rows.indexed) {
      if (block != null) {
        text.layout(BoxConstraints.tight(Size(room, block.tall)));
        (text.parentData! as _LineSlot).offset = Offset(gutter.textStart, 0);
        continue;
      }
      final inset = math.min(at == 0 ? _lead : _hang, room);
      text.layout(
        BoxConstraints.tightFor(width: room - inset),
        parentUsesSize: true,
      );
      (text.parentData! as _LineSlot).offset = Offset(
        gutter.textStart + inset,
        at * row + (row - text.size.height) / 2,
      );
    }
    final (:box, :plus, :over) = _parts;
    if (box != null) {
      box.layout(
        BoxConstraints.loose(Size(gutter.box, row)),
        parentUsesSize: true,
      );
      (box.parentData! as _LineSlot).offset = Offset(
        gutter.boxFrom + (gutter.box - box.size.width) / 2,
        _levelOf(box.size.height),
      );
    }
    if (plus != null) {
      plus.layout(const BoxConstraints(), parentUsesSize: true);
      (plus.parentData! as _LineSlot).offset = Offset(
        NotePlus.left,
        _levelOf(NotePlus.side),
      );
    }
    over?.layout(BoxConstraints.tight(Size(_own.width, _over)));
  }

  /// Its own hit, under the topmost of what stands in it there.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    final plus = _parts.plus;
    var onPlus = false;
    var taken = false;
    for (var child = lastChild; child != null; child = childBefore(child)) {
      final before = result.path.length;
      if (!_hitsIn(child, result, position)) continue;
      onPlus = child == plus;
      taken = selects && result.path.skip(before).any(_takesPress);
      break;
    }
    result.add(_LineHit(this, position, presses: !onPlus, taken: taken));
    return !letsThrough;
  }

  static bool _takesPress(HitTestEntry entry) => switch (entry.target) {
    TextSpan(:final recognizer) => recognizer != null,
    RenderPointerListener(:final onPointerDown) => onPointerDown != null,
    _ => false,
  };

  bool _hitsIn(RenderBox child, BoxHitTestResult result, Offset position) {
    final at = (child.parentData! as _LineSlot).offset;
    bool within(BoxHitTestResult result, Offset position) =>
        child.hitTest(result, position: position);
    if (_zoom == 1) {
      return result.addWithPaintOffset(
        offset: at,
        position: position,
        hitTest: within,
      );
    }
    return result.addWithPaintTransform(
      transform: _zoomed..translateByDouble(at.dx, at.dy, 0, 1),
      position: position,
      hitTest: within,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_zoom != 1) transform.multiply(_zoomed);
    super.applyPaintTransform(child, transform);
  }

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    assert(debugHandleEvent(event, entry));
    if (selects && event is! PointerDownEvent) return _pressGoesOn(event);
    if (event is! PointerDownEvent) return;
    if (entry is! _LineHit || !entry.presses) return;
    if (selects) {
      _press = entry.taken || event.buttons != kPrimaryButton ? null : event;
    } else if (onTap != null) {
      (_tap ??= TapGestureRecognizer(debugOwner: this)
            ..onTap = (() => onTap?.call())
            ..gestureSettings = _gestures)
          .addPointer(event);
    }
    onDown?.call(event);
  }

  /// The press that may be its tap, while it [selects].
  PointerDownEvent? _press;

  /// Its tap as its press lifts where it went down.
  void _pressGoesOn(PointerEvent event) {
    final press = _press;
    if (press == null || event.pointer != press.pointer) return;
    switch (event) {
      case PointerMoveEvent()
          when (event.position - press.position).distance <=
              computeHitSlop(event.kind, _gestures):
        return;
      case PointerUpEvent():
        _press = null;
        onTap?.call();
      case _:
        _press = null;
    }
  }

  final _zoomLayer = LayerHandle<TransformLayer>();
  final _fadedLayer = LayerHandle<OpacityLayer>();
  final _lightLayer = LayerHandle<OpacityLayer>();
  final _signLayer = LayerHandle<OpacityLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_zoom == 1) {
      _zoomLayer.layer = null;
      _paintOwn(context, offset);
    } else {
      _zoomLayer.layer = context.pushTransform(
        needsCompositing,
        offset,
        _zoomed,
        _paintOwn,
        oldLayer: _zoomLayer.layer,
      );
    }
  }

  /// All it draws in its own pixels: the line, its + and its change's
  /// divider over it, neither of which its lens's fade takes.
  void _paintOwn(PaintingContext context, Offset offset) {
    if (_faded) {
      // A lens's other lines (`.cl.fade`), as far as their fade has come.
      _fadedLayer.layer = context.pushOpacity(
        offset,
        (wholeOpacityOf(_faded, _fading) * 255).round(),
        _paintLine,
        oldLayer: _fadedLayer.layer,
      );
    } else {
      _fadedLayer.layer = null;
      _paintLine(context, offset);
    }
    final (box: _, :plus, :over) = _parts;
    if (plus != null) {
      context.paintChild(plus, offset + (plus.parentData! as _LineSlot).offset);
    }
    if (over != null) context.paintChild(over, offset);
  }

  void _paintLine(PaintingContext context, Offset offset) {
    final light = _light.value;
    final accepted = _accepted.value;
    if (_groundAt(light, accepted) case final ground? when !_isLaid) {
      if (_stands > 0) {
        _paintStood(context.canvas, offset, ground);
      } else {
        context.canvas.drawRect(offset & _own, Paint()..color = ground);
      }
    }
    // The cursor's line, edged over and under (`.cl.cur`).
    if (_cursorEdge case final edge?) {
      final paint = Paint()..color = edge;
      context.canvas
        ..drawRect(Rect.fromLTWH(offset.dx, offset.dy, _own.width, 1), paint)
        ..drawRect(
          Rect.fromLTWH(offset.dx, offset.dy + _own.height - 1, _own.width, 1),
          paint,
        );
    }
    if (!_isLaid) {
      final ground = RowsGround();
      _layOver(ground, offset & _own, light: light);
      ground.paint(context.canvas);
    }
    _paintNumber(context, offset);
    // Its sign, fading out as it shows accepted.
    if (accepted <= 0) {
      _signLayer.layer = null;
      _paintSign(context, offset);
    } else if (accepted < 1) {
      _signLayer.layer = context.pushOpacity(
        offset,
        ((1 - accepted) * 255).round(),
        _paintSign,
        oldLayer: _signLayer.layer,
      );
    } else {
      _signLayer.layer = null;
    }
    if (light >= 1) {
      _lightLayer.layer = null;
      _paintText(context, offset);
    } else if (light > 0) {
      _lightLayer.layer = context.pushOpacity(
        offset,
        (light * 255).round(),
        _paintText,
        oldLayer: _lightLayer.layer,
      );
    } else {
      _lightLayer.layer = null;
    }

    if (_parts.box case final box?) {
      context.paintChild(box, offset + (box.parentData! as _LineSlot).offset);
    }
  }

  /// [ground] as the [_stands] rows it stands for lay it, its height
  /// apart in all, each a row tall from where it stands, over each other:
  /// at each point, as many deep as cover it, through a pixel, so coming in
  /// over a row's height from its top, and going out over a row's height
  /// past its foot, where the last of them still lie.
  void _paintStood(Canvas canvas, Offset offset, Color ground) {
    final row = _gutter.row;
    final tall = _own.height;
    final apart = tall / _stands;
    if (apart <= 0) return;
    final most = _stands.toDouble();
    double deep(double y) =>
        (y / apart + .5).clamp(0.0, most) -
        ((y - row) / apart + .5).clamp(0.0, most);
    final paint = Paint();
    void lay(double from, double to, double deep) {
      if (to <= from || deep <= 0) return;
      paint.color = ground.withValues(
        alpha: 1 - math.pow(1 - ground.a, deep).toDouble(),
      );
      canvas.drawRect(
        Rect.fromLTRB(
          offset.dx,
          offset.dy + from,
          offset.dx + _own.width,
          offset.dy + to,
        ),
        paint,
      );
    }

    // In over its first row's height, as deep through the rest, and out
    // over a row's height past its foot, a pixel at a time where it moves.
    final steady = math.min(row, tall);
    final out = math.max(row, tall);
    for (var y = 0.0; y < steady; y++) {
      lay(y, math.min(y + 1, steady), deep(y + .5));
    }
    lay(steady, out, deep((steady + out) / 2));
    for (var y = out; y < tall + row; y++) {
      lay(y, math.min(y + 1, tall + row), deep(y + .5));
    }
  }

  void _paintNumber(PaintingContext context, Offset offset) {
    final gutter = _gutter;
    _number.paint(
      context.canvas,
      offset +
          Offset(
            gutter.boxFrom +
                gutter.box +
                gutter.number -
                gutter.numberPad -
                _number.width,
            _levelOf(_number.height),
          ),
    );
  }

  /// Its sign, which showing accepted fades.
  void _paintSign(PaintingContext context, Offset offset) {
    final gutter = _gutter;
    _sign.paint(
      context.canvas,
      offset +
          Offset(
            gutter.boxFrom + gutter.box + gutter.number,
            _levelOf(_sign.height),
          ),
    );
  }

  /// Its text, which its light fades, with what it alone draws of the cursor under
  /// and over each of its rows ([_down] is drawn under them).
  void _paintText(PaintingContext context, Offset offset) {
    for (final (row, text) in _rows.indexed) {
      final at = offset + (text.parentData! as _LineSlot).offset;
      final paragraph = _marks.isEmpty ? null : _paragraphIn(text);
      if (paragraph == null) {
        context.paintChild(text, at);
        continue;
      }
      final words = at + paragraph.localToGlobal(Offset.zero, ancestor: text);
      // Cut where its text is, as it scrolls sideways.
      void drawn(void Function(Canvas canvas) draw) {
        final canvas = context.canvas;
        if (text is! RenderCodeAcross) return draw(canvas);
        canvas
          ..save()
          ..clipRect(at & text.size, doAntiAlias: false);
        draw(canvas);
        canvas.restore();
      }

      drawn(
        (canvas) => _marks.paintUnder(
          canvas,
          paragraph,
          row: row,
          at: words,
          rowHeight: _gutter.row,
        ),
      );
      context.paintChild(text, at);
      drawn(
        (canvas) => _marks.paintOver(canvas, paragraph, row: row, at: words),
      );
    }
  }

  /// The paragraph [text], a row of its text, is laid out in.
  static RenderParagraph? _paragraphIn(RenderBox text) {
    RenderObject? at = text;
    while (at != null) {
      if (at is RenderParagraph) return at;
      RenderObject? next;
      at.visitChildren((each) => next ??= each);
      at = next;
    }
    return null;
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..label = '${_numberSpan.toPlainText()} ${_signSpan.toPlainText()}'.trim()
      ..textDirection = TextDirection.ltr;
    if (_button) config.isButton = true;
    if (_onActivate != null) config.onTap = () => _onActivate?.call();
    if (_onHold != null) config.onLongPress = () => _onHold?.call();
  }

  @override
  void dispose() {
    _tap?.dispose();
    _zoomLayer.layer = null;
    _fadedLayer.layer = null;
    _lightLayer.layer = null;
    _signLayer.layer = null;
    _number.dispose();
    _sign.dispose();
    super.dispose();
  }
}

/// The code's type as its lines are measured in as they wrap ([CodeWrap]):
/// a desktop line's ([codeLineStyle]) with no colour, the phone's being
/// the same type.
const codeMeasureStyle = TextStyle(
  fontFamily: Fonts.code,
  fontSize: codeTypeSize,
  height: codeLinePixels / codeTypeSize,
);

/// A desktop line's text (`.cl .t`): the code's type at the first design's
/// 12.5, on a line's height, in code's own ink, as VS Code draws code (A129),
/// in a line's own pixels ([LinePaint.zoom]).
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
/// Its actions as page 4 draws them (A136): Open in VS Code, the file at its
/// line ([onVsCode]), before Open file; Implementations, on a class's or a
/// method's definition ([onImplementations]); and Back, once it has followed a
/// name, to what it showed before ([onBack]). A click on a name in its lines
/// follows it ([onName]): its definition, or, at its own declaration, its
/// usages. Usages and implementations list their places ([CodePeekUses]), as
/// the review's first design lists them, each a click away ([onUse]). Its lines
/// scroll through their file in the room they open in, read as they come into
/// sight ([readLines]), and a list longer than a definition's lines scrolls in
/// their room (L382).
///
/// It opens at once (A133): while its definition, [read], is on its way,
/// Definition and Close, and still bars where its lines will come, as
/// many as a definition in the review's repository shows ([peekLines]),
/// which a screen reader reads as reading [name]'s definition, or finding
/// its usages or implementations ([finding]; loading.md, *Motion*); its
/// place, its lines and what goes with them fade in as they come, over the
/// bars as they fade out, as [settle] goes. Once its reading failed, what
/// failed and why stands where its lines will come; once it read none, that
/// [name] has none ([none]; A251).
///
/// On the phone, whose code draws none, it comes up in the page's sheet
/// ([inSheet]; A658), which is its card and closes it: its head and its lines
/// alone, a long path cut at its start, so that its file and its line show.
class ReviewPeek extends StatelessWidget {
  const ReviewPeek(
    this.read, {
    super.key,
    required this.name,
    required this.onClose,
    this.settle = kAlwaysCompleteAnimation,
    this.failed,
    this.none = false,
    this.finding,
    this.onOpenFile,
    this.onGoTo,
    this.onVsCode,
    this.onImplementations,
    this.onBack,
    this.onName,
    this.onUse,
    this.rows,
    this.rowsOf,
    this.readLines,
    this.wraps = true,
    this.inSheet = false,
  });

  final CodePeekRead? read;

  /// Whether it stands in the phone's sheet.
  final bool inSheet;

  /// The rows a line it reads as it scrolls stands in, as its pane wraps
  /// its lines ([CodeLayout.peekLineRowsOf]); one each without.
  final CodeRows Function(String line)? rowsOf;

  /// Reads its definition's file's lines [from] to [to] as its lines
  /// scroll near them (L382); none for a definition with no file behind it,
  /// as the SDK's, whose lines stand still.
  final Future<CodePeekLines> Function(int from, int to)? readLines;

  /// The rows its lines stand in as its pane wraps them (L216;
  /// [CodeLayout.peekRowsOf]), each line one row without; and whether its
  /// pane's lines wrap: while they don't, its lines scroll sideways, as far
  /// as its widest, its numbers standing where they are.
  final List<CodeRows>? rows;
  final bool wraps;

  /// Its reading's failure, once it failed, which stands where its lines
  /// will come, saying why, the line reading it again (loading.md).
  final ViewFailed? failed;

  /// Whether its reading found nothing: that [name] has no definition, or
  /// none of what it was finding ([finding]), stands where its lines will
  /// come, in its failure's place, as what it read, which a lost server
  /// leaves as it is (loading.md; A251).
  final bool none;

  /// What it finds while it reads: [name]'s usages or implementations; its
  /// definition for none.
  final CodeUses? finding;

  /// The name it was asked on, as the code spells it.
  final String name;
  final Animation<double> settle;
  final VoidCallback onClose;
  final VoidCallback? onOpenFile;
  final VoidCallback? onGoTo;
  final VoidCallback? onVsCode;
  final VoidCallback? onImplementations;
  final VoidCallback? onBack;

  /// A click on a name of its line [number] follows it.
  final void Function(int number, CodeToken name)? onName;

  /// A click on a place of its list goes there.
  final ValueChanged<CodeUse>? onUse;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final read = this.read;
    final place = read?.place;
    final uses = read?.uses;
    final onGoTo = this.onGoTo;
    final onOpenFile = this.onOpenFile;
    final onVsCode = this.onVsCode;
    final onImplementations = this.onImplementations;
    final onBack = this.onBack;
    Widget faded(Widget child) => FadeTransition(opacity: settle, child: child);
    Widget action(String label, VoidCallback onPressed, {bool plain = false}) =>
        Button(
          label: label,
          look: plain ? ButtonLook.plain : ButtonLook.ghost,
          small: true,
          onPressed: onPressed,
        );
    final mono = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 11.5,
      color: palette.ink2,
    );
    // Where its lines will be while they're on their way, as many as a
    // definition in the review's repository shows (loading.md, *Motion*).
    const bars = StillBars(
      count: peekLines,
      rowHeight: codeLineHeight,
      start: _peekTextStart * codeScale,
    );
    final body = Column(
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
                  switch ((uses, read == null ? finding : null)) {
                    (final uses?, _) => usesLabel(
                      uses.kind,
                      uses.places.length,
                    ),
                    (null, final finding?) => usesLabel(finding, null),
                    _ => 'Definition',
                  },
                  style: TextStyle(
                    fontSize: FontSizes.s,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
                if (uses != null) ...[
                  faded(
                    Text(
                      'of',
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        color: palette.ink3,
                      ),
                    ),
                  ),
                  Flexible(
                    child: faded(
                      Text(
                        uses.name,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: mono,
                      ),
                    ),
                  ),
                ] else if (place != null) ...[
                  Flexible(
                    child: faded(
                      inSheet
                          ? StartCut('${place.path}:${place.line}', style: mono)
                          : Text(
                              '${place.path}:${place.line}',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: mono,
                            ),
                    ),
                  ),
                  if (placeInRepository(place) && !inSheet)
                    faded(
                      Text(
                        'this repo',
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          color: palette.ink3,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        if (!inSheet)
          SizedBox(
            height: _peekActions,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              child: Row(
                spacing: 4,
                children: [
                  if (onBack != null) action('Back', onBack),
                  if (read != null && uses == null) ...[
                    if (onVsCode != null)
                      faded(action('Open in VS Code', onVsCode, plain: true)),
                    if (onOpenFile != null)
                      faded(action('Open file', onOpenFile)),
                    if (onImplementations != null)
                      faded(action('Implementations', onImplementations)),
                  ],
                  action('Close', onClose),
                ],
              ),
            ),
          ),
        if (read == null)
          switch (failed) {
            final failed? => _PeekFace(failed),
            null when none => _PeekFace(ViewNone(peekNoneOf(name, finding))),
            null => Semantics(
              label: switch (finding) {
                null => "Reading $name's definition",
                CodeUses.usages => "Finding $name's usages",
                CodeUses.implementations => "Finding $name's implementations",
              },
              child: bars,
            ),
          }
        else
          // Its lines fade in where the bars stood, as they fade
          // out under them.
          Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                right: 0,
                child: FadeTransition(
                  opacity: ReverseAnimation(settle),
                  child: bars,
                ),
              ),
              faded(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (uses != null)
                      _PeekUses(read, uses, onUse: onUse)
                    else
                      _PeekLines(
                        read,
                        // A new definition's lines scroll anew.
                        key: ValueKey((
                          read.place.path,
                          read.place.side,
                          read.place.line,
                          read.first,
                        )),
                        rows: rows,
                        rowsOf: rowsOf,
                        readLines: readLines,
                        wraps: wraps,
                        onName: onName,
                      ),
                    const SizedBox(height: _peekLinesFoot),
                    if (uses == null && read.inDiff && onGoTo != null)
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
      ],
    );
    if (inSheet) {
      return Semantics(
        container: true,
        label: 'Definition',
        explicitChildNodes: true,
        child: body,
      );
    }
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
            child: body,
          ),
        ),
      ),
    );
  }
}

/// [ReviewPeek] in the phone's sheet (A658), its lines wrapped at the sheet's
/// width, or while [wraps] is off as wide as they are, scrolling sideways, as
/// the phone's code does; [settle] as its lines come in place of its bars.
class ReviewSheetPeek extends StatelessWidget {
  const ReviewSheetPeek({
    super.key,
    required this.read,
    required this.name,
    required this.settle,
    required this.failed,
    required this.wraps,
    required this.readLines,
    required this.onClose,
  });

  final CodePeekRead? read;
  final String name;
  final Animation<double> settle;
  final ViewFailed? failed;
  final bool wraps;
  final Future<CodePeekLines> Function(int from, int to)? readLines;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final scaler = MediaQuery.textScalerOf(context);
      final wrap = CodeWrap(
        wraps: wraps,
        width: math.max(
          0,
          room.maxWidth / codeScale - _peekTextStart - _peekTextEnd,
        ),
        advance: codeAdvanceOf(codeMeasureStyle, scaler),
        style: codeMeasureStyle,
        scaler: scaler,
        zoom: codeScale,
      );
      final read = this.read;
      return ReviewPeek(
        read,
        inSheet: true,
        name: name,
        settle: settle,
        failed: failed,
        onClose: onClose,
        rows: read == null
            ? null
            : [for (final line in read.lines) lineRowsOf(line, wrap)],
        rowsOf: (line) => lineRowsOf(line, wrap),
        readLines: readLines,
        wraps: wraps,
      );
    },
  );
}

/// What a peek's list of [kind] says of how many it holds, [count], as its
/// head reads it: `3 usages`, `1 implementation`, `No usages`; the kind
/// alone while they're on their way.
String usesLabel(CodeUses kind, int? count) {
  final (one, many) = switch (kind) {
    CodeUses.usages => ('usage', 'usages'),
    CodeUses.implementations => ('implementation', 'implementations'),
  };
  return switch (count) {
    null => '${many[0].toUpperCase()}${many.substring(1)}',
    0 => 'No $many',
    _ => countLabel(count, one, many),
  };
}

/// What a peek says in its lines' place once its read of [name] found none
/// (A251): that [name] has no definition, or no usages or implementations
/// while it was finding those ([finding]).
String peekNoneOf(String name, CodeUses? finding) => switch (finding) {
  null => '$name has no definition',
  CodeUses.usages => '$name has no usages',
  CodeUses.implementations => '$name has no implementations',
};

/// Why a peek has no lines, where they will come: Ruddr's face, still, at
/// its size, over what failed and why, the words reading it again
/// (loading.md, *A reading that fails says why*), or over what it found
/// none of, with nothing to read again (A251; L373; [ViewNone]). Its bars
/// were the popup's while it read, never its failure.
class _PeekFace extends StatelessWidget {
  const _PeekFace(this.wait);

  final ViewWait wait;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
    child: Align(
      alignment: Alignment.topCenter,
      heightFactor: 1,
      child: OnItsWayFace(wait: wait, lifted: false),
    ),
  );
}

/// A definition's lines in its peek, each in the rows [rows] has it, as its
/// pane wraps them (L216), else in one; while its pane's lines don't wrap
/// ([wraps]), their text scrolls sideways, as far as the widest, by a drag
/// across, the wheel with Shift held or a trackpad's swipe, as the code's
/// does ([CodeSideways]), their numbers standing where they are. A click on
/// a name of a line follows it ([onName]; A136).
///
/// They scroll down and up through its file in the room they open in, by
/// the wheel, a trackpad or a drag, opening at the definition's line
/// (L382): as still bars past those it holds come into sight, it reads
/// [peekWindow] lines more there ([readLines]), each line read above
/// growing the scroll upward, so that the line under the pointer stays
/// where it stands. Line 1 is its top, and a read that comes short its
/// end. With no [readLines], they stand still.
class _PeekLines extends StatefulWidget {
  const _PeekLines(
    this.read, {
    super.key,
    required this.rows,
    required this.wraps,
    this.rowsOf,
    this.readLines,
    this.onName,
  });

  final CodePeekRead read;
  final List<CodeRows>? rows;
  final CodeRows Function(String line)? rowsOf;
  final Future<CodePeekLines> Function(int from, int to)? readLines;
  final bool wraps;
  final void Function(int number, CodeToken name)? onName;

  @override
  State<_PeekLines> createState() => _PeekLinesState();
}

class _PeekLinesState extends State<_PeekLines> {
  final _across = ScrollController();
  final _down = ScrollController();

  /// The definition's first line read with it, where the scroll stands at
  /// 0: the lines above it grow the scroll upward from there.
  final _centre = UniqueKey();

  /// The lines it holds, by their numbers, from [_top] to [_bottom], and
  /// their tokens.
  final _text = <int, String>{};
  final _tokens = <int, List<CodeToken>>{};
  late int _top;
  late int _bottom;

  /// Whether it holds its file's first line, and its last.
  late bool _atTop;
  late bool _atEnd;

  /// Whether it reads above what it holds, and under it.
  bool _readingUp = false;
  bool _readingDown = false;

  /// How tall the bars past what it holds stand.
  static const _barsTall = peekLines * codeLineHeight;

  @override
  void initState() {
    super.initState();
    final read = widget.read;
    _top = read.first;
    _bottom = read.first + read.lines.length - 1;
    for (final (at, line) in read.lines.indexed) {
      _text[read.first + at] = line;
    }
    _tokens.addAll(read.tokens);
    final reads = widget.readLines != null;
    _atTop = !reads || _top <= 1;
    // A definition's read asks as far as [peekBelow] under its line.
    _atEnd = !reads || _bottom < read.place.line + peekBelow;
    _down.addListener(_near);
  }

  @override
  void dispose() {
    _down.removeListener(_near);
    _down.dispose();
    _across.dispose();
    super.dispose();
  }

  /// Reads past what it holds where its bars come into sight.
  void _near() {
    if (!_down.hasClients) return;
    final at = _down.position;
    if (!_atTop && !_readingUp && at.pixels < at.minScrollExtent + _barsTall) {
      unawaited(_read(up: true));
    }
    if (!_atEnd &&
        !_readingDown &&
        at.pixels > at.maxScrollExtent - _barsTall) {
      unawaited(_read(up: false));
    }
  }

  /// Reads [peekWindow] lines above what it holds, or under it.
  Future<void> _read({required bool up}) async {
    final readLines = widget.readLines;
    if (readLines == null) return;
    final from = up ? math.max(1, _top - peekWindow) : _bottom + 1;
    final to = up ? _top - 1 : _bottom + peekWindow;
    setState(() => up ? _readingUp = true : _readingDown = true);
    try {
      final read = await readLines(from, to);
      if (!mounted) return;
      setState(() {
        for (final (at, line) in read.lines.indexed) {
          _text[read.first + at] = line;
        }
        _tokens.addAll(read.tokens);
        if (up) {
          if (read.lines.isNotEmpty) _top = math.min(_top, read.first);
          _atTop = read.lines.isEmpty || _top <= 1;
        } else {
          if (read.lines.isNotEmpty) {
            _bottom = math.max(_bottom, read.first + read.lines.length - 1);
          }
          _atEnd = read.lines.length < to - from + 1;
        }
      });
    } catch (error, stack) {
      // Its bars stay, and it reads them again as they come into sight.
      reportError(error, stack, "while reading a peek's lines");
    } finally {
      if (mounted) {
        setState(() => up ? _readingUp = false : _readingDown = false);
        // What came may leave its bars in sight still.
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted) _near();
        });
      }
    }
  }

  /// The rows line [number] stands in: those its pane has for the lines it
  /// opened with, as its card's height counts them, else as it wraps.
  CodeRows _rowsAt(int number) {
    final read = widget.read;
    final rows = widget.rows;
    final at = number - read.first;
    if (rows != null && at >= 0 && at < rows.length) return rows[at];
    return widget.rowsOf?.call(_text[number] ?? '') ??
        const CodeRows([], width: 0);
  }

  @override
  Widget build(BuildContext context) {
    final read = widget.read;
    final sideways = !widget.wraps && widget.rows != null;
    final onName = widget.onName;
    Widget line(int number) => ReviewPeekLine(
      number: number,
      text: _text[number] ?? '',
      tokens: _tokens[number] ?? const [],
      defined: number == read.place.line,
      rows: _rowsAt(number),
      sideways: sideways ? _across : null,
      onName: onName == null ? null : (name) => onName(number, name),
    );
    // Where lines past those it holds will come.
    const bars = StillBars(
      count: peekLines,
      rowHeight: codeLineHeight,
      start: _peekTextStart * codeScale,
    );
    // As tall as the lines it opened with.
    var rows = 0;
    for (var at = 0; at < read.lines.length; at++) {
      rows += _rowsAt(read.first + at).count;
    }
    final lines = SizedBox(
      height: rows * codeLineHeight,
      child: CustomScrollView(
        controller: _down,
        center: _centre,
        slivers: [
          if (!_atTop) const SliverToBoxAdapter(child: bars),
          SliverList.builder(
            itemCount: read.first - _top,
            itemBuilder: (context, at) => line(read.first - 1 - at),
          ),
          SliverList.builder(
            key: _centre,
            itemCount: _bottom - read.first + 1,
            itemBuilder: (context, at) => line(read.first + at),
          ),
          if (!_atEnd) const SliverToBoxAdapter(child: bars),
        ],
      ),
    );
    if (!sideways) return lines;
    var widest = 0.0;
    for (var number = _top; number <= _bottom; number++) {
      widest = math.max(widest, _rowsAt(number).width);
    }
    return CodeSideways(
      controller: _across,
      width: (widest + _peekTextStart + _peekTextEnd) * codeScale,
      child: lines,
    );
  }
}

/// A peek's list of [uses] (A136; the first design's `.pk-list`): each place a
/// row, its file's name, as many of its folders as tell it from the others',
/// and its line, then its line's code; a click on one goes there ([onUse]).
/// Longer than a definition's lines ([peekLines]), it scrolls in their room
/// (L382).
class _PeekUses extends StatelessWidget {
  const _PeekUses(this.read, this.uses, {this.onUse});

  final CodePeekRead read;
  final CodePeekUses uses;
  final ValueChanged<CodeUse>? onUse;

  @override
  Widget build(BuildContext context) {
    final names = shortPathsOf([for (final use in uses.places) use.place.path]);
    final onUse = this.onUse;
    final places = uses.places;
    Widget place(int at) {
      final use = places[at];
      return ReviewPeekUse(
        label: '${names[use.place.path]}:${use.place.line}',
        text: at < read.lines.length ? read.lines[at] : '',
        tokens: read.tokens[read.first + at] ?? const [],
        changed: use.changed,
        onTap: onUse == null ? null : () => onUse(use),
      );
    }

    // Longer than a definition's lines, it scrolls in their room (L382).
    if (places.length <= peekLines) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (var at = 0; at < places.length; at++) place(at)],
      );
    }
    return SizedBox(
      height: peekLines * codeLineHeight,
      child: ListView.builder(
        padding: EdgeInsets.zero,
        itemExtent: codeLineHeight,
        itemCount: places.length,
        itemBuilder: (context, at) => place(at),
      ),
    );
  }
}

/// Each of [paths] as its file's name, with as many of its folders as tell
/// it from the others' (the first design's `shortNames`), and at least
/// [least] of its parts, its name one of them, where it has as many, as a
/// commit's files in History name their folder (page 72's `.hf`).
Map<String, String> shortPathsOf(List<String> paths, {int least = 1}) {
  final all = [
    for (final path in {...paths}) path.split('/'),
  ];
  String tail(List<String> parts, int count) =>
      parts.sublist(parts.length - count).join('/');
  return {
    for (final parts in all)
      parts.join('/'): () {
        var count = math.min(least, parts.length);
        while (count < parts.length &&
            all.any(
              (other) =>
                  !identical(other, parts) &&
                  other.length >= count &&
                  tail(other, count) == tail(parts, count),
            )) {
          count++;
        }
        return tail(parts, count);
      }(),
  };
}

/// A place in a peek's list (A136; the first design's `.pk-use`): where it is,
/// as `picker.dart:42`, `changed` when the review changes its line, then its
/// line's code, highlighted, cut at the card's end; one line tall. A click on
/// it goes there ([onTap]).
class ReviewPeekUse extends StatelessWidget {
  const ReviewPeekUse({
    super.key,
    required this.label,
    required this.text,
    required this.tokens,
    required this.changed,
    this.onTap,
  });

  final String label;
  final String text;
  final List<CodeToken> tokens;
  final bool changed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final where = TextStyle(
      fontFamily: Fonts.code,
      fontSize: 11.5,
      color: palette.ink3,
    );
    return TouchTarget.heard(
      apart: onTap != null,
      child: MouseRegion(
        cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            height: codeLineHeight,
            child: CodeRealSize(
              child: Row(
                children: [
                  const SizedBox(width: _peekNumberStart),
                  Text(label, maxLines: 1, softWrap: false, style: where),
                  if (changed) ...[
                    const SizedBox(width: _peekNumberGap),
                    Text(
                      'changed',
                      maxLines: 1,
                      softWrap: false,
                      style: where.copyWith(color: palette.accent),
                    ),
                  ],
                  const SizedBox(width: 12),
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
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: _peekTextEnd),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A line of a definition's peek (`.peek .cl`): its number, then its text,
/// highlighted as the code's, in the rows [rows] has it, each past its
/// first under the line's own indent, as the code's lines wrap (L216); the
/// definition's own on the accent's soft ground (`.cl.at`). While its
/// pane's lines don't wrap, its text follows [sideways] as it paints. Not
/// the code's [ReviewLineRow]: it has no change's box, no sign and no
/// ground of a change, and its number stands in the peek's narrower column.
/// A click on a name of it follows it ([onName]; A136), the pointer over
/// one showing it can.
class ReviewPeekLine extends StatelessWidget {
  const ReviewPeekLine({
    super.key,
    required this.number,
    required this.text,
    required this.tokens,
    required this.defined,
    this.rows = const CodeRows([], width: 0),
    this.sideways,
    this.onName,
  });

  final int number;
  final String text;
  final List<CodeToken> tokens;
  final bool defined;
  final CodeRows rows;
  final ScrollController? sideways;
  final ValueChanged<CodeToken>? onName;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final span = codeSpan(
      text.isEmpty ? ' ' : text,
      tokens,
      codeLineStyle(palette),
      palette,
    );
    final sideways = this.sideways;
    final grown = _grownIn(context);
    Widget named(Widget text, int from) => switch (onName) {
      final onName? => _NameTaps(
        from: from,
        tokens: tokens,
        onName: onName,
        child: text,
      ),
      null => text,
    };
    return Semantics(
      selected: defined,
      child: Container(
        height: rows.count * codeLineHeight * grown,
        color: defined ? palette.accentSoft : null,
        child: CodeRealSize(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(width: _peekNumberStart),
              SizedBox(
                width: _peekNumberColumn * grown,
                height: codeLinePixels * grown,
                child: Align(
                  alignment: Alignment.centerRight,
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
              ),
              const SizedBox(width: _peekNumberGap),
              Expanded(
                child: switch (sideways) {
                  final sideways? => _peekRow(
                    context,
                    CodeAcross(
                      controller: sideways,
                      factor: 1 / codeScale,
                      child: named(
                        Text.rich(span, maxLines: 1, softWrap: false),
                        0,
                      ),
                    ),
                  ),
                  null when rows.count == 1 => _peekRow(
                    context,
                    named(
                      Text.rich(
                        span,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.clip,
                      ),
                      0,
                    ),
                  ),
                  null => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var at = 0; at < rows.count; at++)
                        _peekRow(
                          context,
                          named(
                            Text.rich(
                              codeSliceOf(span, rows.rangeOf(at, text)),
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.clip,
                            ),
                            rows.rangeOf(at, text).$1,
                          ),
                          hang: at == 0 ? 0 : rows.hang,
                        ),
                    ],
                  ),
                },
              ),
              const SizedBox(width: _peekTextEnd),
            ],
          ),
        ),
      ),
    );
  }

  /// How many times as large as at 100 % its type and its lines stand, as
  /// the phone's text grows.
  static double _grownIn(BuildContext context) =>
      TextSize.times(context, codeTypeSize);

  /// A row of its [text], a line's height, its text in the middle of it,
  /// [hang] in, as the code's rows stand ([RenderCodeLine]).
  static Widget _peekRow(
    BuildContext context,
    Widget text, {
    double hang = 0,
  }) => SizedBox(
    height: codeLinePixels * _grownIn(context),
    child: Padding(
      padding: EdgeInsets.only(left: hang),
      child: Align(alignment: Alignment.centerLeft, child: text),
    ),
  );
}

/// The name of [tokens] that the point [at] of a line's text, laid out
/// [width] wide from [from] along the line, is over: by the code unit under
/// it, not the caret nearest it, as [positionOf] and [caretOf] place them;
/// none off the text, or off every name. The code's lines and a peek's
/// find a click's name alike. With [plainIn], the line's whole text, a word of
/// it no token stands on is a name too ([plainNameAt]).
CodeToken? nameUnder(
  Offset at, {
  required double width,
  required TextPosition Function(Offset at) positionOf,
  required Offset Function(TextPosition position) caretOf,
  required List<CodeToken> tokens,
  int from = 0,
  String? plainIn,
}) {
  if (at.dx < 0 || at.dx >= width) return null;
  var position = positionOf(at);
  if (caretOf(position).dx > at.dx) {
    position = TextPosition(offset: position.offset - 1);
  }
  if (position.offset < 0) return null;
  final offset = from + position.offset;
  return nameAt(tokens, offset) ??
      (plainIn == null ? null : plainNameAt(tokens, plainIn, offset));
}

/// A row of a peek's line, [child], its text from [from] along the line,
/// whose names a click follows ([onName]): the name the click lands on, by
/// the code unit under it; the pointer over a name shows it can.
class _NameTaps extends StatefulWidget {
  const _NameTaps({
    required this.from,
    required this.tokens,
    required this.onName,
    required this.child,
  });

  final int from;
  final List<CodeToken> tokens;
  final ValueChanged<CodeToken> onName;
  final Widget child;

  @override
  State<_NameTaps> createState() => _NameTapsState();
}

class _NameTapsState extends State<_NameTaps> {
  final _text = GlobalKey();
  var _onName = false;

  /// The name at [at] of its text; none off every name.
  CodeToken? _nameAt(Offset at) {
    final paragraph = _text.currentContext?.findRenderObject();
    if (paragraph is! RenderParagraph) return null;
    return nameUnder(
      at,
      width: paragraph.size.width,
      positionOf: paragraph.getPositionForOffset,
      caretOf: (position) => paragraph.getOffsetForCaret(position, Rect.zero),
      tokens: widget.tokens,
      from: widget.from,
    );
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: _onName ? SystemMouseCursors.click : MouseCursor.defer,
    onHover: (event) {
      final on = _nameAt(event.localPosition) != null;
      if (on != _onName) setState(() => _onName = on);
    },
    onExit: (_) {
      if (_onName) setState(() => _onName = false);
    },
    child: GestureDetector(
      onTapUp: (details) {
        if (_nameAt(details.localPosition) case final name?) {
          widget.onName(name);
        }
      },
      child: KeyedSubtree(key: _text, child: widget.child),
    ),
  );
}

/// What a name's language says of it, under it as the pointer rests on it
/// (A102), or over it where there's more room (L714): its Markdown drawn as a
/// message's is, its code in its file's colours ([grammar]), on a card like
/// the peek's, no wider than [_widest], and no taller than the room on its
/// side of its name, scrolling what's longer. While [text] is on its way,
/// still bars stand where its words will be, which a screen reader reads as
/// reading [name] (A133; loading.md, *Motion*), and the words fade in as they
/// come, as the bars go; once its reading failed, Ruddr's face, still, over
/// what failed and why, the words reading it again (loading.md, *A reading
/// that fails says why*).
class ReviewHover extends StatelessWidget {
  const ReviewHover(
    this.text, {
    super.key,
    required this.name,
    this.failed,
    this.grammar,
  });

  final String? text;
  final ViewFailed? failed;

  /// The grammar of the file the name is in, by its id, which a code block
  /// it says with no language named reads with, as its signature and its
  /// examples take the file's colours (A272; review.md, *Round 5*).
  final String? grammar;

  /// The name it's on, as the code spells it.
  final String name;

  static const _widest = 480.0;

  /// The room it takes its side of its name by, as it opens before its words
  /// have come: that of a signature, a few lines on it and its definition's
  /// key.
  static const needs = 240.0;

  /// Its still bars while its words are on their way: as many as what a
  /// name's language says most often takes, its signature and a line of
  /// its documentation; each on a line of its words, in as much room as
  /// half its widest.
  static const _bars = 2;
  static const _barRow = 20.0;
  static const _barsWidth = _widest / 2;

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
            // Over the code, as a popover floats (look.md, *Corners*).
            borderRadius: BorderRadius.circular(Radii.float),
            border: Border.all(color: palette.line),
            boxShadow: Shadows.float(Theme.of(context).brightness),
          ),
          // As long as the room on its side of its name lets it be, what's
          // longer scrolling inside its room, which keeps its words off the
          // box's edges however far it's scrolled; its wheel gliding, as
          // every list's does (the owner, 2026-12-16; L431).
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: GlideScrollView(
              scrollbar: true,
              child: ViewSwap(
                rise: 0,
                expand: false,
                child: switch ((text, failed)) {
                  (final text?, _) => KeyedSubtree(
                    key: const ValueKey('said'),
                    child: _said(palette, text),
                  ),
                  // Ruddr's face, still, over what failed and why
                  // (loading.md, *A reading that fails says why*).
                  (null, final failed?) => KeyedSubtree(
                    key: const ValueKey('failed'),
                    child: OnItsWayFace(wait: failed, lifted: false),
                  ),
                  // Still bars where its words will be (loading.md, *Motion*).
                  (null, null) => Semantics(
                    key: const ValueKey('reading'),
                    label: 'Reading $name',
                    child: const SizedBox(
                      width: _barsWidth,
                      child: StillBars(count: _bars, rowHeight: _barRow),
                    ),
                  ),
                },
              ),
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
      MessageText(text, codeGrammar: grammar),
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

/// An added line's ground and a removed one's, the code's own
/// ([CodeInks.added], [CodeInks.removed]; review-r6/p1 A).
Color addedGround(Palette palette) => palette.codeInks.added;
Color removedGround(Palette palette) => palette.codeInks.removed;

/// [line]'s ground on either device: an added or a removed line's, shaded
/// in [taken], the colour of the new note's kind, on the lines it takes
/// ([notedGround]), none around a change.
Color? lineGroundOf(ReviewLine line, Palette palette, {Color? taken}) =>
    switch (line.kind) {
      _ when taken != null => notedGround(line, palette, taken),
      ReviewLineKind.added => addedGround(palette),
      ReviewLineKind.removed => removedGround(palette),
      ReviewLineKind.context => null,
    };

/// Lines a code view rings at its gutter's edge, as a thread's are
/// (`.cl.ring > .no`): in their thread's kind's colour in a review, a
/// note's pink or GitHub's blue (review.md, *Round 6*'s *A note's card*),
/// or in the accent where it has none, as a page's notes in Files.
typedef CodeRing = ({CodeLines lines, ReviewBox? kind});

/// The colour a review's [kind] of words wears where gold stood (review.md,
/// *Round 6*'s *A note's card*; review-r6/p3 A): a note Ruddr's third kind
/// colour, the pink the tree's count of notes wears, and a comment for
/// GitHub GitHub's blue. Gold stays for what needs you.
Color kindColourOf(ReviewBox kind, Palette palette) => switch (kind) {
  ReviewBox.note => palette.kind3,
  ReviewBox.comment => palette.github,
};

/// The ground of [line] as a new note in [colour], its kind's, takes it:
/// shaded in that colour over its own ground, the code's, an added line's
/// or a removed one's, the whole range (page 93's `.cr.noted`).
Color notedGround(ReviewLine line, Palette palette, Color colour) =>
    notedOver(line.kind, palette, colour);

/// The same, of a line of a [kind], or a block of a page.
Color notedOver(ReviewLineKind kind, Palette palette, Color colour) =>
    Color.alphaBlend(colour.withValues(alpha: _notedShare), switch (kind) {
      ReviewLineKind.added => addedGround(palette),
      ReviewLineKind.removed => removedGround(palette),
      ReviewLineKind.context => palette.codeInks.ground,
    });

/// How much of its kind's colour a new note's lines take (page 93's
/// `.cr.noted`, 13% to 16%).
const _notedShare = .14;

/// The ground of a line you changed in a Markdown page's whole Markdown
/// (A268; design page 73's `.cr.chl`): the accent's, faint.
Color editedGround(Palette palette) => palette.accent.withValues(alpha: .07);

/// The ground of a line of a log that says why its check failed (page 149's
/// `.er`; [CodeLine.failed]).
Color failedGround(Palette palette) => palette.negative.withValues(alpha: .12);

/// The band an accepted change's added [line] takes (round 4's `.cl.acc`,
/// the owner's n53): a soft neutral ground where it changed, the ink's,
/// faint; none for another line, or one a new note [taken] takes.
Color? bandOf(ReviewLine line, Palette palette, {required bool taken}) =>
    line.kind == ReviewLineKind.added && !taken ? acceptedBand(palette) : null;

/// An accepted change's band (round 4's `.cl.acc`, n53).
Color acceptedBand(Palette palette) => palette.ink.withValues(alpha: .045);

/// How far a changed line stands marked as its text keeps [light]: none
/// while lit, and whole once at [ReviewLineRow.reviewedLight].
double markedAt(double light) =>
    ((1 - light) / (1 - ReviewLineRow.reviewedLight)).clamp(0.0, 1.0);

/// How much of its ground a changed line's diff keeps as its text keeps
/// [light]: whole while lit, and [ReviewLineRow.reviewedGround] once its
/// change is marked, its text at [ReviewLineRow.reviewedLight], moving
/// with it (round 4's `.cl.rv`).
double reviewedGroundOf(double light) {
  final marked = markedAt(light);
  return ReviewLineRow.reviewedGround * marked + (1 - marked);
}

/// A change's check as far as its lines' light has gone ([markedAt]).
class _CheckFill extends Animatable<double> {
  const _CheckFill();

  @override
  double transform(double t) => markedAt(t);
}

/// How far a change stands marked as its lines' [light] moves, from 0 to
/// 1 ([markedAt]): its check's fill, and the room its show diff takes.
Animation<double> markedOf(Animation<double> light) =>
    light.drive(const _CheckFill());

/// How [row]'s line is drawn as its change's mark stands, on either device
/// (round 4's *A check on each change*; A150): how much light its text
/// keeps, a changed line's alone fading once marked, as [lightOf] moves
/// it; how far an added line shows as accepted, on the band with no sign,
/// as [diffOf] moves it, else as its change rests; and how far its box
/// stands checked, its check filling as the light goes (motion.md, *The
/// review*: a reviewed change's check fills), on the code's one clock, so
/// that a check that comes to another line as its mark moves it there
/// fills there too.
({Animation<double> light, Animation<double> accepted, Animation<double> check})
lookOf(
  CodeLine row, {
  required bool marked,
  Animation<double>? Function(ReviewChange change)? lightOf,
  Animation<double>? Function(ReviewChange change)? diffOf,
}) => lookIn(
  row.change,
  row.line.kind,
  marked: marked,
  accepted: row.accepted,
  lightOf: lightOf,
  diffOf: diffOf,
);

/// How a line of [change], or a block of its page, is drawn ([lookOf]), of its
/// [kind] in it, [accepted] or not.
({Animation<double> light, Animation<double> accepted, Animation<double> check})
lookIn(
  ReviewChange? change,
  ReviewLineKind kind, {
  required bool marked,
  required bool accepted,
  Animation<double>? Function(ReviewChange change)? lightOf,
  Animation<double>? Function(ReviewChange change)? diffOf,
}) {
  final moving = change == null ? null : lightOf?.call(change);
  final check = switch (moving) {
    final light? => markedOf(light),
    null => marked ? kAlwaysCompleteAnimation : kAlwaysDismissedAnimation,
  };
  if (change == null || kind == ReviewLineKind.context) {
    return (light: ReviewCode.lit, accepted: ReviewCode.asDiff, check: check);
  }
  return (
    light: moving ?? (marked ? ReviewCode.dimmed : ReviewCode.lit),
    accepted: kind != ReviewLineKind.added
        ? ReviewCode.asDiff
        : diffOf?.call(change) ??
              (accepted ? ReviewCode.asAccepted : ReviewCode.asDiff),
    check: check,
  );
}

/// What the end of a line says ([CodeLine.says]): in how many places the
/// same change stands, on its change's first line (S201); and, as its
/// change's mark stands, on the line of a marked change's check, whether
/// show diff stands there, as while it's accepted, or hide diff; none
/// elsewhere.
typedef CodeLineSays = ({int? same, bool? shown});

/// What stands at a line's end, drawn from what it [says] alone, by which the
/// line is kept built too; [onDiff] shows the change's diff, or hides it.
List<Widget> endsOf(
  CodeLineSays says, {
  required void Function(bool shows) onDiff,
}) => [
  if (says.same case final count?) CodeSameChange(count: count),
  if (says.shown case final shows?)
    CodeDiffSwitch(shows: shows, onTap: () => onDiff(shows)),
];

/// The room what a line says at its end takes in [around], its line's type,
/// at [scaler] ([CodeEnds]): show diff's, and the same change's count's.
CodeEnds codeEndsIn(TextStyle around, TextScaler scaler) => CodeEnds(
  diff: CodeDiffSwitch.roomIn(around, scaler),
  same: CodeSameChange.roomIn(around, scaler),
  digit: CodeSameChange.digitIn(around, scaler),
);

/// The ground of the words an added line changes and a removed one's
/// ([changedWordsGround]); none on a line around a change.
Color? wordsGroundOf(ReviewLine line, Palette palette) => switch (line.kind) {
  ReviewLineKind.added => changedWordsGround(palette, added: true),
  ReviewLineKind.removed => changedWordsGround(palette, added: false),
  ReviewLineKind.context => null,
};

/// The words [row]'s line changes ([changedWordsOn]); none for a line no
/// change holds, one around its change, or one of an accepted change,
/// whose diff folded away (A150).
List<WordRange> wordsChangedOn(CodeLine row) => switch (row.change) {
  _ when row.accepted => const [],
  final change? => changedWordsOn(change, row.line),
  null => const [],
};

/// The green check that takes [before]'s place once [checked] (round 4: a
/// reviewed file's in the list, an accepted change's in the code, `.hk.on`),
/// one fading out as the other fades in, and back as it's taken back; or,
/// given [fill], as far as it goes, as a change's check fills with its
/// mark on the code's clock ([lookOf]).
class ReviewCheck extends StatelessWidget {
  const ReviewCheck({
    super.key,
    required this.checked,
    required this.before,
    required this.size,
    this.fill,
  });

  final bool checked;
  final Widget before;
  final Animation<double>? fill;

  /// How big its check is.
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    Widget at(double t) => Stack(
      alignment: Alignment.center,
      children: [
        if (t < 1) Opacity(opacity: 1 - t, child: before),
        if (t > 0)
          Opacity(
            opacity: t,
            child: Glyph(Glyphs.check, size: size, color: palette.positive),
          ),
      ],
    );
    return switch (fill) {
      final fill? => AnimatedBuilder(
        animation: fill,
        builder: (context, _) => at(fill.value),
      ),
      null => StateFade(on: checked, builder: (context, t, _) => at(t)),
    };
  }
}

/// A change's box (`.cbox`, round 4's `.hk`): the decision's checkbox, its
/// place taken by the green check once marked ([ReviewCheck]); a click
/// marks it or takes the mark back. On the phone, it takes a finger's touch
/// around it (A103). The change in front of you, [front], rings it in the
/// accent (round 5's `.ck.front`): its edge in the accent, and the accent's
/// halo around it, fading in and out as it comes to be in front and leaves.
/// A test's and a group's in the Tests view too (A364; page 94's `.mk2`),
/// a group [partly] reviewed showing a dash.
class ReviewMarkBox extends StatelessWidget {
  const ReviewMarkBox({
    super.key,
    required this.marked,
    required this.onMark,
    this.front = false,
    this.partly = false,
    this.fill,
  });

  final bool marked;
  final ValueChanged<bool> onMark;
  final bool front;

  /// Whether what it marks is partly reviewed, a dash in its box while it
  /// isn't [marked] (page 94's `.mk2.dash`).
  final bool partly;

  /// How far it stands checked as its change's mark moves ([lookOf]); as
  /// [marked] says, fading as it turns, for none.
  final Animation<double>? fill;

  /// How wide its side is.
  static const _side = 13.0;

  /// How far in from its sides its dash stands, and how thick it is.
  static const _dashIn = 3.0;
  static const _dashThick = 1.2;

  /// How wide the halo around it stands, in front of you, and how much of
  /// the accent it takes (`.ck.front`'s shadow).
  static const _halo = 3.0;
  static const _haloShare = .22;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TouchTarget(
      apart: true,
      child: Semantics(
        checked: marked,
        label: marked
            ? 'Reviewed'
            : partly
            ? 'Partly reviewed'
            : 'Mark reviewed',
        onTap: () => onMark(!marked),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // The box over it says its press.
            excludeFromSemantics: true,
            onTap: () => onMark(!marked),
            child: StateFade(
              on: front,
              // A ring around a box takes the box's corner and its gap
              // (look.md, *Corners*), as a border outside it draws it.
              builder: (context, t, _) => DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Radii.control(_side)),
                  border: Border.all(
                    color: palette.accent.withValues(alpha: _haloShare * t),
                    width: _halo,
                    strokeAlign: BorderSide.strokeAlignOutside,
                  ),
                ),
                child: SizedBox.square(
                  dimension: _side,
                  child: ReviewCheck(
                    checked: marked,
                    fill: fill,
                    size: 12,
                    before: SizedBox.square(
                      dimension: _side,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ChoiceMark(
                            several: true,
                            picked: false,
                            color: palette.positive,
                            edge: Color.lerp(palette.ink4, palette.accent, t),
                          ),
                          // Its dash, partly reviewed, fading as it comes
                          // and goes.
                          StateFade(
                            on: partly,
                            builder: (context, shown, _) => Center(
                              child: Container(
                                width: _side - 2 * _dashIn,
                                height: _dashThick,
                                color: palette.ink2.withValues(
                                  alpha: palette.ink2.a * shown,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The phone's code (A103; page 4's and round 2's `.pcode`): each line under
/// its 66-point gutter, its number and its sign, a change's box at the
/// gutter's start on its first line, and its text wrapped under its own
/// indent; a file's head in a lens, and the folds between changes, as the
/// desktop's. A reviewed change fades and folds into its divider, which a
/// tap opens again, and a lens fades the lines other commits wrote, as the
/// desktop's do. The lines of your threads, [notes], are ringed in the
/// gutter, and a tap on them opens their thread, [onThread]; a finger held
/// on a line, and dragged on over others, starts a note on them as it lifts,
/// [onNote] ([CodeHold]), at the head, or at the base for lines a change
/// removed, its lines shaded in its kind's colour, [takenKind], while
/// they're held and while it's written, [taken].
///
/// It is the desktop's one list, its rows [layout]'s at the phone's own
/// sizes ([CodeMetrics.phone]), wrapped by the same breaker at its width:
/// each row's estimate as tall as the layout has it, and each row laid out
/// at that height, so that none is corrected as it comes into view
/// (review-speed/p4 B).
class ReviewPhoneCode extends StatefulWidget {
  const ReviewPhoneCode({
    super.key,
    required this.layout,
    required this.ground,
    required this.scroll,
    required this.marked,
    required this.notes,
    required this.onMark,
    required this.onNote,
    required this.onThread,
    required this.onOpen,
    this.onPageLink,
    this.onNoteWords,
    this.quotes = const [],
    this.onDiff,
    this.front,
    this.bright,
    this.written = ReviewWritten.none,
    this.taken,
    this.takenKind = ReviewBox.note,
    this.onShown,
    this.lightOf,
    this.diffOf,
    this.language = CodeLanguage.none,
    this.wraps = true,
    this.across,
    this.cursor,
    this.textOf,
    this.comingOf,
    this.onFold,
    this.riseOf,
    this.asideOf,
    this.around,
    this.indent = EdgeInsets.zero,
    this.foot = roomUnder,
    this.pinned,
    this.sheetTop,
    this.replyOn,
    this.linesGutter = CodeGutter.phone,
    this.metrics,
    this.finds = false,
    this.onName,
  });

  /// Its lines' gutter at 100 %, and whether a Find around it looks in them, as
  /// the desktop's ([ReviewCode.gutter], [ReviewCode.finds]).
  final CodeGutter linesGutter;
  final bool finds;

  /// How its rows stand, given how tall a file's head does and how large its
  /// type is, where its place says so, as a log's ([CodeMetrics.phoneLog]).
  final CodeMetrics Function({required double head, required double grown})?
  metrics;

  /// A tap on a file a log's line names ([CodeKind.place]).
  final void Function(CodeLine row, CodeToken name)? onName;

  /// A tap on a link of a Markdown file's page.
  final PageLinkTap? onPageLink;

  /// [ReviewCode.onNoteWords] and [ReviewCode.quotes].
  final ValueChanged<PageQuoted>? onNoteWords;
  final List<PageQuoted> quotes;

  /// How far down its view what its place pins over its lines reaches now,
  /// as the commit's header and its open file's row in History: a finger
  /// that takes lines ([CodeHold]) takes none under it, and scrolls the code
  /// on from there. None pins none.
  final double Function()? pinned;

  /// Where the top of the sheet that comes up over it stands on the screen,
  /// as it moves ([SheetTop]), none while there's none: the code keeps the
  /// lines a new note takes in sight above it, as it comes up, as it stands
  /// on the keyboard and as it grows with your words, until your hand
  /// scrolls the code (L617).
  final ValueListenable<double?>? sheetTop;

  /// The lines of the thread the sheet holds, which it keeps so while the
  /// keyboard is up for its reply.
  final CodeLines? replyOn;

  /// The room under its last row, [codeFoot] where a pill stands over it as
  /// on the desktop.
  final double foot;

  /// How a file's rows stand while its lines are on their way, as the
  /// desktop's ([ReviewCode.comingOf]).
  final CodeComingOf? comingOf;

  /// The code's ground, under its lines, its gutter and its folds, as the
  /// desktop's ([ReviewCode.ground]).
  final Color ground;

  /// A click on a fold's button, as the desktop's ([ReviewCode.onFold]).
  final void Function(CodeFold fold, CodeFoldOpen how)? onFold;

  /// How a file's rows fade in as its lines came, as the desktop's
  /// ([ReviewCode.riseOf]).
  final Animation<double>? Function(String path)? riseOf;

  /// What a row its place draws itself shows ([CodeAside]), as the
  /// desktop's ([ReviewCode.asideOf]).
  final Widget Function(CodeAside aside)? asideOf;

  /// The slivers its rows stand among, as the desktop's
  /// ([ReviewCode.around]): its rows alone for none, with room over and
  /// under them; among them, with only what's around them.
  final List<Widget> Function(Widget rows)? around;

  /// How far in from its sides its rows stand among what's around them,
  /// as the desktop's ([ReviewCode.indent]): its lines wrap that much
  /// narrower.
  final EdgeInsets indent;

  /// Where the code was last taken to a line, as a definition's, a test's
  /// or one a chat named: its line's two edges mark it, as the desktop's
  /// cursor's line's do ([ReviewCode.cursor]), with no caret and no keys.
  final CodeCursor? cursor;

  /// A file's whole text at an end, once read, as the desktop's
  /// ([ReviewCode.textOf]): its brackets, each line's in its depth's
  /// colour (A152).
  final CodeText? Function(ReviewFile file, CodeSide side)? textOf;

  /// Its rows, where each stands and how tall, and its lines' tokens and
  /// spans, kept with them, as the desktop's are.
  final CodeLayout layout;

  /// What the code's language reads of it: its tokens and its symbols, as
  /// the desktop's code takes them.
  final CodeLanguage language;

  /// Whether its long lines wrap, under their own indent; else each is one
  /// row, and the code scrolls sideways by [across] (review-speed/p4 n3).
  final bool wraps;
  final ScrollController? across;

  /// How much of its light a change's lines keep, as its marks move, as
  /// the desktop's ([ReviewCode.lightOf]); whole for none.
  final Animation<double>? Function(ReviewChange change)? lightOf;

  /// How far a change's diff has folded away as it moves, and a tap on
  /// show diff or hide diff, as the desktop's ([ReviewCode.diffOf],
  /// [ReviewCode.onDiff]).
  final Animation<double>? Function(ReviewChange change)? diffOf;
  final void Function(ReviewChange change, bool shows)? onDiff;

  /// Each row's file's path as the row is built, shown (S161): a review
  /// asks its code then, as the server reads it only for files shown.
  final ValueChanged<String>? onShown;

  final ScrollController scroll;

  final Set<String> marked;

  /// The change in front of you, by its id, its box ringed, as the
  /// desktop's ([ReviewCode.front]; review-phone/p1 A); none while none of
  /// its is.
  final String? front;
  final Set<String>? bright;

  /// Who wrote its files' lines that came bare, as their commits came
  /// after them ([Review.written]; S517): what a lens fades their lines by
  /// ([fadedIn]).
  final ReviewWritten written;
  final List<({String note, CodeLines lines})> notes;
  final CodeLines? taken;

  /// The kind of the new note that takes [taken] ([kindColourOf]).
  final ReviewBox takenKind;
  final void Function(ReviewChange change, bool marked) onMark;

  /// Starts a note on lines; none where the code takes no note, as a
  /// review's tests.
  final ValueChanged<CodeLines>? onNote;
  final ValueChanged<String> onThread;
  final ValueChanged<CodeRow> onOpen;

  /// The gutter's width, and its sign's (`.pcode .cl`, `.g`).
  static const gutter = 66.0;
  static const signColumn = 16.0;

  /// The code's type and its line's height (`.pcode`).
  static const _size = 12.5;

  /// How tall a fold is on the phone, which draws its code at the phone's
  /// own size, not the desktop's real size (L204).
  static const foldHeight = 26.0;
  static const lineHeight = 19.0;

  /// The room over its first row, and under its last with nothing over it.
  static const top = 4.0;
  static const roomUnder = 24.0;

  /// The phone's code type, as its lines are drawn and measured in as they
  /// wrap.
  static const measureStyle = TextStyle(
    fontFamily: Fonts.code,
    fontSize: _size,
    height: lineHeight / _size,
  );

  @override
  State<ReviewPhoneCode> createState() => _ReviewPhoneCodeState();
}

class _ReviewPhoneCodeState extends State<ReviewPhoneCode>
    with SingleTickerProviderStateMixin, CodeMeasuredAhead {
  /// How its lines fade as their commits come after them (S517): made as
  /// it starts, so that it goes with it, drawn or not.
  late final WrittenCame _came;

  @override
  CodeLayout get followed => widget.layout;
  @override
  ScrollController get followedScroll => widget.scroll;

  /// A column of its type, its file's head's height and how many times its
  /// type at 100 % it stands, as measured last, at the scale and in the type
  /// they were.
  (TextScaler, TextStyle, double, double, CodeEnds, double)? _measured;

  /// Its lines' gutter, as large as its type stands.
  late CodeGutter _gutter = widget.linesGutter;
  CodeGutter _pageGutter = CodeGutter.phonePage;

  /// The words selected of its pages, where those of a note open stand, and its
  /// rows whichever holds them, as the desktop's.
  late final _selection = PageSelection((row) => widget.layout.indexOf(row));
  final _quotes = PageQuotes();
  final _rowsKey = GlobalKey();
  final _sliverKey = GlobalKey();
  final _pages = PagesAmong();

  /// Whether [event]'s press went down on a page's block, as its row told.
  bool _onWords(PointerDownEvent event) => switch (_pressed) {
    (final pointer, final row) when pointer == event.pointer => switch (widget
        .layout
        .indexOf(row)) {
      final index? => widget.layout.rows[index] is CodeBlock,
      null => false,
    },
    _ => false,
  };

  @override
  void initState() {
    super.initState();
    _came = WrittenCame(this);
    widget.layout.addListener(_laid);
    widget.scroll.addListener(viewed);
    widget.sheetTop?.addListener(_sheetMoved);
    widget.cursor?.addListener(_laid);
  }

  @override
  void didUpdateWidget(ReviewPhoneCode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.sheetTop, widget.sheetTop)) {
      oldWidget.sheetTop?.removeListener(_sheetMoved);
      widget.sheetTop?.addListener(_sheetMoved);
    }
    if (!identical(oldWidget.cursor, widget.cursor)) {
      oldWidget.cursor?.removeListener(_laid);
      widget.cursor?.addListener(_laid);
    }
    if (oldWidget.taken != widget.taken ||
        oldWidget.replyOn != widget.replyOn) {
      _scrolledOff = false;
      _keepSheetOn();
    }
    // [CodeHold] lets its lines go as well.
    if (widget.onNote == null ||
        !identical(oldWidget.layout, widget.layout) ||
        !identical(oldWidget.scroll, widget.scroll)) {
      _held = null;
    }
    _came.moved(oldWidget.written, widget.written, Motion.of(context));
    if (!identical(oldWidget.layout, widget.layout)) {
      oldWidget.layout.removeListener(_laid);
      widget.layout.addListener(_laid);
      _built.clear();
    }
    if (!identical(oldWidget.scroll, widget.scroll)) {
      oldWidget.scroll.removeListener(viewed);
      widget.scroll.addListener(viewed);
    }
  }

  @override
  void dispose() {
    _tapped?.cancel();
    widget.layout.removeListener(_laid);
    widget.scroll.removeListener(viewed);
    widget.sheetTop?.removeListener(_sheetMoved);
    widget.cursor?.removeListener(_laid);
    _covered.dispose();
    _came.dispose();
    super.dispose();
  }

  /// The lines a finger holds, to note as it lifts ([CodeHold]); none while
  /// none does.
  CodeLines? _held;

  /// The line the last pointer on one went down on, by its row's id, and where
  /// on it.
  (int, Object)? _pressed;
  Offset _pressedAt = Offset.zero;

  /// How much of its view's foot the sheet covers, which only what stands
  /// by the sheet hears: the room past its end, and a finger's hold as it
  /// moves. None of its lines builds as the sheet moves (A600).
  final _covered = ValueNotifier<double>(0);

  /// Whether your hand scrolled it since the sheet's lines are the ones
  /// they are, or since the keyboard came up: it stays where you left it.
  var _scrolledOff = false;
  var _keyboardUp = false;

  void _sheetMoved() {
    if (!mounted || !widget.scroll.hasClients) return;
    final view = widget.scroll.position.context.storageContext
        .findRenderObject();
    if (view is! RenderBox || !view.hasSize) return;
    final top = widget.sheetTop?.value;
    final tall = view.size.height;
    final covered = top == null
        ? 0.0
        : clampDouble(tall - view.globalToLocal(Offset(0, top)).dy, 0, tall);
    final keyboard = View.of(context).viewInsets.bottom > 0;
    if (keyboard && !_keyboardUp) _scrolledOff = false;
    _keyboardUp = keyboard;
    if (covered == _covered.value) return;
    _covered.value = covered;
    _keepSheetOn();
  }

  /// The lines you write on in the sheet: a new note's, or its thread's
  /// while the keyboard is up.
  CodeLines? get _writtenOn => widget.sheetTop == null
      ? null
      : widget.taken ?? (_keyboardUp ? widget.replyOn : null);

  /// Once it's laid out, the least scroll that has the last of the lines you
  /// write on over the sheet: none where they're out of its view, or
  /// while the code goes elsewhere.
  void _keepSheetOn() {
    if (_writtenOn == null) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        final lines = _writtenOn;
        if (!mounted || lines == null || _scrolledOff) return;
        if (!widget.scroll.hasClients) return;
        final position = widget.scroll.position;
        if (position.isScrollingNotifier.value) return;
        final layout = widget.layout;
        final at = layout.rows.lastIndexWhere((row) => isIn(row, lines));
        if (at < 0) return;
        final top = layout.inView(at, position.pixels);
        final room = position.viewportDimension;
        if (top < 0 || top >= room) return;
        // Its foot over the sheet's top, never its top over the view's.
        final by = math.min(
          top,
          top + layout.heightAt(at) + _covered.value - room,
        );
        if (by <= 0) return;
        position.jumpTo(
          math.min(position.pixels + by, position.maxScrollExtent),
        );
      })
      ..ensureVisualUpdate();
  }

  bool _scrolled(ScrollNotification scrolled) {
    if (scrolled.depth != 0) return false;
    if (scrolled case UserScrollNotification(
      :final direction,
    ) when direction != ScrollDirection.idle) {
      _scrolledOff = true;
    }
    if (scrolled is ScrollEndNotification) _tellWhere();
    return false;
  }

  /// Tells where the code reads from ([CodeCursor.where]), its first line in
  /// view, or its page's block, as the desktop's does: once it stands, by which
  /// its head's buttons are its file's.
  void _tellWhere() {
    final cursor = widget.cursor;
    if (cursor == null) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || !widget.scroll.hasClients) return;
        final position = widget.scroll.position;
        if (!position.hasPixels || position.isScrollingNotifier.value) return;
        final layout = widget.layout;
        final top = layout.rowInView(layout.metrics.top, position.pixels);
        cursor.where.value = top == null
            ? null
            : layout.rows.skip(top).map(codeWhereOf).nonNulls.firstOrNull;
      })
      ..ensureVisualUpdate();
  }

  /// Its rows stood anew, whoever laid them out: the place it stands in,
  /// or their own motions come to rest, when the rows at rest stand
  /// ([CodeLayout.lay]). Its list takes them as they stand, as the
  /// desktop's does, wherever it's placed. So too as its cursor moves.
  void _laid() {
    if (!mounted) return;
    setState(() {});
  }

  /// Each line's row as built last, by its id, with what it was drawn from,
  /// as the desktop keeps its own, and as many ([CodeLineCache.keep]): a
  /// build of the code, as it goes to a thread, builds no line that stands
  /// (A604).
  final _built = <Object, ({Object drawn, Widget widget})>{};

  /// What [row]'s line is drawn from, beyond its id; [column] a column of
  /// its type.
  Object _drawnFrom(CodeLine row, double column, Palette palette) {
    final change = row.change;
    return (
      row.drawn(diffs: widget.onDiff != null),
      change == null
          ? null
          : (
              widget.marked.contains(change.id),
              row.first && widget.front == change.id,
              widget.lightOf?.call(change),
              widget.diffOf?.call(change),
            ),
      _spanOf(row, palette),
      widget.layout.rowsAt(row),
      fadedIn(widget.bright, row, widget.written),
      _came.of(row.file.path),
      _threadOn(row),
      widget.cursor?.at?.row == row.id,
      _takes(row) ? widget.takenKind : null,
      widget.onNote == null,
      widget.wraps ? null : widget.across,
      column,
      _gutter,
      palette,
    );
  }

  /// What [row], a page's block, is drawn from, as [_drawnFrom] says a line's.
  Object _blockDrawnFrom(CodeBlock row, Palette palette) {
    final change = row.change;
    return (
      row.drawn(diffs: widget.onDiff != null),
      change == null
          ? null
          : (
              widget.marked.contains(change.id),
              row.marks(widget.front),
              widget.lightOf?.call(change),
              widget.diffOf?.call(change),
            ),
      blockFadedIn(widget.bright, row, widget.written),
      _came.of(row.file.path),
      _threadOn(row),
      widget.cursor?.at?.row == row.id,
      _takes(row) ? widget.takenKind : null,
      widget.onNote == null,
      widget.layout.page,
      widget.layout.across,
      _quotes.on(widget.layout.rows, widget.quotes)[row.id],
      palette,
      widget.layout.pictures?.drawnFrom(row),
    );
  }

  /// Whether a new note takes [row], a line or a page's block, or a finger holds
  /// it.
  bool _takes(CodeRow row) => isIn(row, _held ?? widget.taken);

  /// [row] in its box, as it moves; a line's as built last while what it's
  /// drawn from stands.
  Widget _builtRow(CodeRow row, double column, Palette palette) {
    final drawn = switch (row) {
      final CodeLine line => _drawnFrom(line, column, palette),
      final CodeBlock block => _blockDrawnFrom(block, palette),
      _ => null,
    };
    if (drawn == null) return _boxed(row, column, palette);
    final kept = _built[row.id];
    if (kept != null && kept.drawn == drawn) return kept.widget;
    final built = _boxed(row, column, palette);
    CodeLineCache.keep(_built, row.id, (drawn: drawn, widget: built));
    return built;
  }

  /// [row] as tall as the layout has it, as it moves too.
  Widget _boxed(CodeRow row, double column, Palette palette) => CodeRowBox(
    layout: widget.layout,
    id: row.id,
    rest: widget.layout.restOf(row),
    whole: _standsWhole(row),
    over: _foldsIntoDivider(row) ? widget.layout.metrics.fold : 0,
    // Its lines fade in where its still bars stood; its head stands.
    rise: comesWithLines(row) ? widget.riseOf?.call(row.file.path) : null,
    child: _drawnRow(row, column, palette),
  );

  /// A column of the code's type at [scaler] (`1ch`), which its lines wrap
  /// and stand past their spaces in, how tall a file's head stands in
  /// [around], the type around it, as [ReviewHeadRow] lays it out: its
  /// room over and under its words, as tall as the tallest of them; and the
  /// room show diff takes past a line's text ([CodeDiffSwitch.roomIn]), and
  /// how many times as tall as at 100 % its rows stand, as its type does.
  (double, double, CodeEnds, double) _measuresAt(
    TextScaler scaler,
    TextStyle around,
  ) {
    if (_measured case (
      final at,
      final type,
      final column,
      final head,
      final ends,
      final grown,
    ) when at == scaler && type == around) {
      return (column, head, ends, grown);
    }
    double tall(TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: '0', style: around.merge(style)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final column = codeAdvanceOf(ReviewPhoneCode.measureStyle, scaler);
    final head =
        ReviewHeadRow.room +
        math.max(
          tall(ReviewHeadRow.pathStyle),
          tall(const TextStyle(fontSize: FontSizes.s)),
        );
    final ends = codeEndsIn(around, scaler);
    final grown = TextSize.times(context, ReviewPhoneCode._size);
    _gutter = widget.linesGutter.grownBy(grown);
    _pageGutter = CodeGutter.phonePage.grownBy(grown);
    _measured = (scaler, around, column, head, ends, grown);
    return (column, head, ends, grown);
  }

  /// [row]'s text as the phone draws it, past its spaces under its own
  /// indent, its tokens in their colours: kept with the line.
  TextSpan _spanOf(CodeLine row, Palette palette) {
    final line = row.line;
    final text = line.text.trimLeft();
    final spaces = line.text.length - text.length;
    final lines = widget.layout.lines;
    final tokens = lines.tokensOf(widget.language, row);
    final words = wordsChangedOn(row);
    final side = sideOf(line);
    final brackets = switch (numberAt(line, side)) {
      final number? =>
        widget.textOf?.call(row.file, side)?.brackets.on(number) ??
            const <CodeBracket>[],
      null => const <CodeBracket>[],
    };
    return lines.spanOf(
      row,
      line.text,
      tokens,
      palette,
      look: ReviewPhoneCode,
      words: words,
      brackets: brackets,
      draw: () => codeSpan(
        text.isEmpty ? ' ' : line.text,
        tokens,
        ReviewPhoneCode.measureStyle.copyWith(color: palette.codeInks.ink),
        palette,
        from: text.isEmpty ? 0 : spaces,
        words: words,
        wordsGround: wordsGroundOf(line, palette),
        brackets: brackets,
      ),
    );
  }

  /// The thread of yours on [row], a line or a page's block, the first of them;
  /// none for none.
  String? _threadOn(CodeRow row) =>
      widget.notes.where((each) => isIn(row, each.lines)).firstOrNull?.note;

  /// [row], a page's block, as the phone draws it: as the desktop's
  /// ([ReviewBlockRow]), at the phone's width and in its gutter, held and tapped
  /// as a line of its code is.
  Widget _blockOf(CodeBlock row, Palette palette, {Widget? over}) {
    final page = widget.layout.page;
    if (page == null) return const SizedBox.shrink();
    final change = row.change;
    final marked = change != null && widget.marked.contains(change.id);
    final look = lookIn(
      change,
      row.kind,
      marked: marked,
      accepted: row.accepted,
      lightOf: widget.lightOf,
      diffOf: widget.diffOf,
    );
    final thread = _threadOn(row);
    final open = thread == null ? null : () => widget.onThread(thread);
    final lines = linesOfRows([row], 0, 0);
    return ReviewBlockRow(
      row: row,
      look: page,
      across: widget.layout.across,
      over: over,
      overTall: widget.layout.metrics.fold,
      marked: marked,
      light: look.light,
      accepted: look.accepted,
      check: look.check,
      ends: endsOf(
        row.says(diffs: widget.onDiff != null),
        onDiff: (shows) => widget.onDiff?.call(change!, shows),
      ),
      faded: blockFadedIn(widget.bright, row, widget.written),
      fading: _came.of(row.file.path),
      boxInFront: row.marks(widget.front),
      barred: thread != null,
      stoodOn: widget.cursor?.at?.row == row.id,
      ringed: null,
      taken: _takes(row) ? kindColourOf(widget.takenKind, palette) : null,
      onMark: (marked) => widget.onMark(change!, marked),
      selection: _selection,
      quotes: _quotes.on(widget.layout.rows, widget.quotes)[row.id],
      onLink: (side, address) => widget.onPageLink?.call(row, side, address),
      onTap: thread == null ? null : () => _tapNoted(thread),
      onActivate: open,
      onDown: (event) => _pressed = (event.pointer, row.id),
      onHold: widget.onNote == null || lines == null
          ? null
          : () => widget.onNote?.call(lines),
    );
  }

  /// A tap on a page's block that waits to be no double tap's first, which the
  /// next press anywhere on the code takes back, a scroll's too.
  Timer? _tapped;

  /// A tap on a block that holds [thread], which opens it once no second tap
  /// can make it a double tap, which selects a word; none for the finger that
  /// held the block, or that let go of words selected.
  void _tapNoted(String thread) {
    if (_held != null || _selection.copied != null) return;
    _tapped = Timer(kDoubleTapTimeout, () {
      if (mounted && _selection.copied == null) widget.onThread(thread);
    });
  }

  Widget _lineOf(CodeLine row, double column, Palette palette, {Widget? over}) {
    final lines = linesOfRows([row], 0, 0);
    final names =
        widget.onName != null &&
        widget.layout.lines
            .tokensOf(widget.language, row)
            .any((token) => token.kind == CodeKind.place);
    return _phoneLineOf(
      row,
      column,
      palette,
      over: over,
      // It says that a finger went down on it, before [CodeHold] over the
      // code hears of it; and a screen reader's long press, which has no
      // finger to drag, takes it alone.
      onDown: (event) {
        _pressed = (event.pointer, row.id);
        _pressedAt = event.localPosition;
      },
      onTap: names ? () => _tapNamed(row, column) : null,
      onHold: widget.onNote == null || lines == null
          ? null
          : () => widget.onNote?.call(lines),
    );
  }

  Widget _phoneLineOf(
    CodeLine row,
    double column,
    Palette palette, {
    required Widget? over,
    required PointerDownEventListener onDown,
    required VoidCallback? onHold,
    VoidCallback? onTap,
  }) {
    final change = row.change;
    final reviewed = change != null && widget.marked.contains(change.id);
    final look = lookOf(
      row,
      marked: reviewed,
      lightOf: widget.lightOf,
      diffOf: widget.diffOf,
    );
    return _found(
      widget.finds,
      row,
      ReviewPhoneLine(
        gutter: _gutter,
        row: row,
        span: _spanOf(row, palette),
        rows: widget.layout.rowsAt(row),
        marked: reviewed,
        front: change != null && widget.front == change.id,
        light: look.light,
        accepted: look.accepted,
        check: look.check,
        ends: endsOf(
          row.says(diffs: widget.onDiff != null),
          onDiff: (shows) {
            if (change != null) widget.onDiff?.call(change, shows);
          },
        ),
        faded: fadedIn(widget.bright, row, widget.written),
        fading: _came.of(row.file.path),
        thread: _threadOn(row),
        stoodOn: widget.cursor?.at?.row == row.id,
        taken: _takes(row) ? kindColourOf(widget.takenKind, palette) : null,
        indent: column,
        across: widget.wraps || row.onPage ? null : widget.across,
        onMark: (marked) {
          if (row.change case final change?) widget.onMark(change, marked);
        },
        onThread: (thread) => widget.onThread(thread),
        onDown: onDown,
        onTap: onTap,
        onHold: onHold,
        over: over,
        overTall: widget.layout.metrics.fold,
      ),
    );
  }

  /// A tap on [row]'s line, which names a file: on its words, it opens
  /// ([ReviewPhoneCode.onName]); [column] a column of its type. None for the
  /// finger that held the line.
  void _tapNamed(CodeLine row, double column) {
    if (_held != null) return;
    final rows = widget.layout.rowsAt(row);
    final text = row.line.text;
    final spaces = text.length - text.trimLeft().length;
    final within = (_pressedAt.dy / _gutter.row).floor().clamp(
      0,
      rows.count - 1,
    );
    final (start, end) = rows.rangeOf(within, text);
    final from = math.max(start, spaces).clamp(0, end);
    final along =
        _pressedAt.dx -
        _gutter.textStart -
        (within == 0 ? spaces * column : rows.hang);
    final painter = TextPainter(
      text: TextSpan(
        text: text.substring(from, end),
        style: ReviewPhoneCode.measureStyle,
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final CodeToken? name;
    try {
      name = nameUnder(
        Offset(along, painter.height / 2),
        width: painter.width,
        positionOf: painter.getPositionForOffset,
        caretOf: (position) => painter.getOffsetForCaret(position, Rect.zero),
        tokens: widget.layout.lines.tokensOf(widget.language, row),
        from: from,
      );
    } finally {
      painter.dispose();
    }
    if (name != null && name.kind == CodeKind.place) {
      widget.onName?.call(row, name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final (column, head, ends, grown) = _measuresAt(
      scaler,
      DefaultTextStyle.of(context).style,
    );
    final layout = widget.layout;
    final across = widget.across;
    final gutter = _gutter;
    Widget selected(Widget code) => _pages.among(layout.rows)
        ? PageWordsSelected(
            selection: _selection,
            onWords: _onWords,
            quoted: () => _selection.quoted,
            onNote: widget.onNoteWords,
            child: code,
          )
        : Unselected(child: code);
    return Semantics(
      container: true,
      label: "The review's code",
      child: selected(
        // Its lines wrap at its width, past the gutter, worked out as it's
        // laid out at one, before its rows are, as the desktop's.
        ColoredBox(
          key: _rowsKey,
          color: widget.ground,
          child: LayoutBuilder(
            builder: (context, room) {
              layout.wrapAt(
                CodeWrap(
                  wraps: widget.wraps,
                  width: math.max(
                    0,
                    room.maxWidth -
                        widget.indent.horizontal -
                        gutter.textStart -
                        gutter.end,
                  ),
                  advance: column,
                  style: ReviewPhoneCode.measureStyle,
                  scaler: scaler,
                ),
                metrics:
                    widget.metrics?.call(head: head, grown: grown) ??
                    CodeMetrics.phone(
                      head: head,
                      grown: grown,
                      foot: widget.foot,
                      room: widget.around == null,
                    ),
                ends: ends,
                across: room.maxWidth - widget.indent.horizontal,
                page: PageLook(
                  palette: palette,
                  scaler: scaler,
                  ends: ends,
                  gutter: _pageGutter,
                  zoom: 1,
                  pictures: widget.layout.pictures,
                ),
              );
              listBuilt(room.maxHeight);
              _tellWhere();
              final rows = layout.rows;
              // Its lines unwrapped, it scrolls sideways as far as its
              // widest; wrapped, not at all, its list standing in the same
              // place, so that its scroll stays as its wrap changes.
              final code = _phoneAcross(
                across,
                width: across == null || widget.wraps
                    ? 0
                    : layout.widest +
                          gutter.textStart +
                          gutter.end +
                          widget.indent.horizontal,
                // Each row where the layout places it (A367), among what
                // its place sets around it, as the desktop's
                // ([ReviewPhoneCode.around]).
                child: CodeHold(
                  layout: layout,
                  scroll: widget.scroll,
                  pinned: widget.pinned,
                  covered: _covered,
                  heldAt: (pointer) => switch (_pressed) {
                    (final at, final row) when at == pointer => row,
                    _ => null,
                  },
                  onHeld: (lines) => setState(() => _held = lines),
                  onNote: widget.onNote,
                  child: Listener(
                    onPointerDown: (_) => _tapped?.cancel(),
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _scrolled,
                      child: CodeRestsOn(
                        layout: layout,
                        child: CustomScrollView(
                          controller: widget.scroll,
                          semanticChildCount: rows.length,
                          slivers:
                              _around(
                                widget.around,
                                _sliverKey,
                                _rowsSliver(rows, column, palette),
                              ) ??
                              [
                                _rowsSliver(rows, column, palette),
                                CodeRoomPast(layout, covered: _covered),
                              ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
              if (widget.metrics == null) return code;
              // The head of a log's step over its lines, as the desktop's.
              return Stack(
                fit: StackFit.passthrough,
                children: [
                  code,
                  ListenableBuilder(
                    listenable: Listenable.merge([
                      widget.scroll,
                      layout.moved,
                      layout,
                    ]),
                    builder: (context, _) {
                      final kept = !widget.scroll.hasClients
                          ? null
                          : _keptAside(
                              layout,
                              widget.scroll.offset,
                              ground: widget.ground,
                              asideOf: widget.asideOf,
                            );
                      layout.keptOver = kept?.height ?? 0;
                      return kept?.drawn ?? const SizedBox.shrink();
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// [rows], the code's, as the phone draws them, [column] a column of its
  /// type, under the room over its first and over its last.
  Widget _rowsSliver(List<CodeRow> rows, double column, Palette palette) {
    final layout = widget.layout;
    final pages = _pages.among(rows);
    return SliverPadding(
      padding: EdgeInsets.only(
        top: layout.metrics.top,
        bottom: layout.metrics.foot,
      ),
      sliver: CodeRowsSliver(
        layout: layout,
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final row = rows[index];
            widget.onShown?.call(row.file.path);
            // As the desktop's list holds each, none of them holding anything
            // of its own to stay built for.
            final listed = IndexedSemantics(
              key: ValueKey<Object>(row.id),
              index: index,
              child: RepaintBoundary(
                child: pages && row is! CodeBlock
                    ? SelectionContainer.disabled(
                        child: _builtRow(row, column, palette),
                      )
                    : _builtRow(row, column, palette),
              ),
            );
            // A block stays built while it holds some of what's selected.
            return row is CodeBlock
                ? AutomaticKeepAlive(key: listed.key, child: listed)
                : listed;
          },
          childCount: rows.length,
          addAutomaticKeepAlives: false,
          addRepaintBoundaries: false,
          addSemanticIndexes: false,
          // Each row's element follows it as rows above it come and go.
          findChildIndexCallback: (key) =>
              key is ValueKey<Object> ? layout.indexOf(key.value) : null,
        ),
      ),
    );
  }

  /// [child], the code's list, scrolled sideways by [across] as far as
  /// [width] reaches; as it is with no [across].
  static Widget _phoneAcross(
    ScrollController? across, {
    required double width,
    required Widget child,
  }) => across == null
      ? child
      : CodeSideways(controller: across, width: width, child: child);

  /// [row] as the phone's code draws it, [column] a column of its type.
  Widget _drawnRow(CodeRow row, double column, Palette palette) {
    final language = widget.language;
    return switch (row) {
      // The phone's threads stand in its sheet (A103).
      CodePeek() || CodeThread() || CodePile() => const SizedBox.shrink(),
      final CodeBlock row => _blockIn(
        row,
        rest: widget.layout.restOf(row),
        block: () => _blockOf(
          row,
          palette,
          over: _dividerOver(
            row,
            (reviewed) => ReviewRemovedRow(
              reviewed,
              gutter: _gutter,
              onMark: (_) {},
              onDiff: () {},
            ),
          ),
        ),
      ),
      final CodeAside aside =>
        widget.asideOf?.call(aside) ?? const SizedBox.shrink(),
      // A change's removed lines too thin to read as they fold, past those
      // the view can show, drawn as their ground, as the desktop's (A163).
      final CodeFolding folding => ReviewFoldingGround(
        row: folding,
        stands: (widget.layout.restOf(folding) / widget.layout.metrics.line)
            .round(),
        light: lookOf(
          folding.first,
          marked: widget.marked.contains(folding.change.id),
          lightOf: widget.lightOf,
          diffOf: widget.diffOf,
        ).light,
        faded: fadedIn(widget.bright, folding.first, widget.written),
        fading: _came.of(folding.first.file.path),
        gutter: _gutter,
      ),
      final CodeHead head => ReviewHeadRow(
        head,
        symbol: language.symbolOf(head.file, head.first),
        rise: widget.riseOf?.call(head.file.path),
      ),
      final CodeFold fold => ReviewFoldRow(
        fold,
        ground: widget.ground,
        symbol: language.symbolOf(fold.file, fold.next),
        onOpen: (how) => switch (widget.onFold) {
          final onFold? => onFold(fold, how),
          null => widget.onOpen(fold),
        },
      ),
      final CodeComing coming => ReviewComingRow(
        coming,
        gutter: _gutter,
        of: widget.comingOf?.call(coming.file.path),
      ),
      final CodeFileEnd end => ReviewFileEndRow(end, gutter: _gutter),
      final CodeReviewed reviewed => ReviewRemovedRow(
        reviewed,
        gutter: _gutter,
        onMark: (marks) => widget.onMark(reviewed.change, marks),
        onDiff: () => widget.onOpen(reviewed),
      ),
      final CodeFoldedFile folded => ReviewFoldRow(
        folded,
        ground: widget.ground,
        box: _boxOf(
          folded,
          marked: widget.marked,
          front: widget.front,
          onMark: widget.onMark,
        ),
        onOpen: (_) => widget.onOpen(folded),
      ),
      // A line stands in one way, folding, opening or not, as the
      // desktop's: cut to its height, built once given room as a fold
      // opens, and its change's divider fading in over it as its change
      // folds into it; at its inset.
      final CodeLine row => _lineIn(
        row,
        rest: widget.layout.restOf(row),
        line: () => _lineOf(
          row,
          column,
          palette,
          over: _dividerOver(
            row,
            (reviewed) => ReviewRemovedRow(
              reviewed,
              gutter: _gutter,
              onMark: (_) {},
              onDiff: () {},
            ),
          ),
        ),
      ),
    };
  }
}

/// A line growing open with the lines around it from their divider
/// ([CodeOpens]), built once the list gives it room (A134): until then
/// none of it, so that, as the lines a fold holds grow open, those still
/// folded, as tall as none and all of them in the list's view, aren't
/// built, nor those the lines above push out of view as they grow; those
/// that come into view are, each once.
class CodeOpened extends StatefulWidget {
  const CodeOpened({super.key, required this.builder});

  final Widget Function() builder;

  @override
  State<CodeOpened> createState() => _CodeOpenedState();
}

class _CodeOpenedState extends State<CodeOpened> {
  Widget? _line;

  @override
  void didUpdateWidget(CodeOpened oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.builder, widget.builder)) _line = null;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) => room.maxHeight > 0 || _line != null
        ? _line ??= widget.builder()
        : const SizedBox.shrink(),
  );
}

/// A line of the phone's code (`.pcode .cl`), drawn as one piece as the
/// desktop's is ([LinePaint], at the phone's own sizes, [gutter]):
/// its gutter, the change's box on its first line, its number and its
/// sign, a bar down the gutter's end while it's one of a thread's lines
/// (`.rng`); its text past its spaces, in the rows its pane wraps it into
/// ([rows]), those after the first under its indent ([indent] a column of
/// its type); on an added or a removed line's ground.
class ReviewPhoneLine extends StatelessWidget {
  const ReviewPhoneLine({
    super.key,
    this.gutter = CodeGutter.phone,
    required this.row,
    required this.marked,
    this.front = false,
    required this.faded,
    this.fading = kAlwaysCompleteAnimation,
    required this.thread,
    this.stoodOn = false,
    required this.taken,
    required this.indent,
    required this.onMark,
    required this.onThread,
    required this.light,
    required this.span,
    this.accepted = ReviewCode.asDiff,
    this.check,
    this.ends = const [],
    this.rows = const CodeRows([], width: 0),
    this.across,
    this.onDown,
    this.onTap,
    this.onHold,
    this.over,
    this.overTall = 0,
  });

  final CodeLine row;

  /// A tap on it while it's none of a thread's, as on a file a log names; none
  /// for a line that takes none.
  final VoidCallback? onTap;

  /// Told as a finger goes down on it, and as a screen reader holds it.
  final PointerDownEventListener? onDown;
  final VoidCallback? onHold;

  /// Its change's divider over it ([ReviewLineRow.over]), [overTall].
  final Widget? over;
  final double overTall;

  /// Its gutter and how tall its rows are, as large as its type stands.
  final CodeGutter gutter;
  final bool marked;

  /// Whether its change is the one in front of you, its box ringed
  /// ([ReviewMarkBox.front]).
  final bool front;

  /// How far it shows as accepted, how far its box stands checked, and what
  /// stands at its text's end, as the desktop's ([ReviewLineRow.accepted],
  /// [ReviewLineRow.check], [ReviewLineRow.ends]).
  final Animation<double> accepted;
  final Animation<double>? check;
  final List<Widget> ends;

  /// What scrolls its text sideways while its pane's lines don't wrap
  /// (review-speed/p4 n3); none while they do.
  final ScrollController? across;

  /// How much of its light it keeps, as its change's mark moves.
  final Animation<double> light;
  final bool faded;

  /// How far its lens's fade has come ([LinePaint.fading]).
  final Animation<double> fading;
  final String? thread;

  /// Whether it's the line the code was last taken to
  /// ([ReviewPhoneCode.cursor]).
  final bool stoodOn;

  /// The colour of the kind of the new note that takes it
  /// ([ReviewLineRow.taken]); none for a line no new note takes.
  final Color? taken;
  final double indent;

  /// Its text, highlighted as the desktop's line is (A102), past its spaces
  /// under its own indent: kept with the line.
  final TextSpan span;

  /// The rows its text stands in as its pane wraps it, as the desktop's.
  final CodeRows rows;
  final ValueChanged<bool> onMark;
  final ValueChanged<String> onThread;

  /// A reviewed change's lines fade, but for its box, as it's marked and
  /// back as the mark is taken back, as the desktop's do ([light]).
  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final line = row.line;
    final text = line.text.trimLeft();
    // Where its span starts in its line, past its spaces, and how far in
    // that stands.
    final from = text.isEmpty ? 0 : line.text.length - text.length;
    final lead = from * indent;
    final thread = this.thread;
    final across = this.across;
    final over = this.over;
    final open = thread == null ? onTap : () => onThread(thread);
    return LinePaint(
      onTap: open,
      onActivate: open,
      onDown: onDown,
      onHold: onHold,
      gestures: MediaQuery.maybeGestureSettingsOf(context),
      boxed: row.first,
      over: over == null ? 0 : overTall,
      gutter: gutter,
      ground:
          lineGroundOf(line, palette, taken: taken) ??
          (row.failed ? failedGround(palette) : null),
      cursorEdge: stoodOn ? palette.codeInks.cursorEdge : null,
      fadesGround: taken == null,
      band: bandOf(line, palette, taken: taken != null),
      accepted: accepted,
      number: TextSpan(
        text: '${line.number ?? ''}',
        style: TextStyle(
          fontFamily: Fonts.code,
          fontSize: 11.5,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: stoodOn
              ? palette.ink
              : row.failed
              ? palette.negative
              : palette.ink3,
        ),
      ),
      sign: TextSpan(
        text: ReviewLineRow.signOf(line.kind),
        style: TextStyle(
          fontFamily: Fonts.code,
          fontSize: 11.5,
          color: switch (line.kind) {
            ReviewLineKind.added => palette.positive,
            ReviewLineKind.removed => palette.negative,
            ReviewLineKind.context => palette.ink3,
          },
        ),
      ),
      style: DefaultTextStyle.of(context).style,
      textScaler: MediaQuery.textScalerOf(context),
      // The bar at the gutter of the lines a new note takes, in its
      // kind's colour, as the desktop's code draws it.
      edge: switch (taken) {
        final taken? => PixelBorder.of(
          context,
          right: BorderSide(color: taken, width: 2),
        ),
        null => null,
      },
      light: light,
      // A lens's other lines (`.cl.fade`).
      faded: faded,
      fading: fading,
      bar: thread == null ? null : palette.ink3,
      texts: rows.count,
      hang: rows.hang,
      lead: across == null ? lead : 0,
      children: [
        if (across case final across?)
          // One row, as long as it is, scrolled across past the gutter.
          CodeAcross(
            controller: across,
            child: Padding(
              padding: EdgeInsets.only(left: lead),
              child: Text.rich(
                withEnds(span, ends),
                maxLines: 1,
                softWrap: false,
              ),
            ),
          )
        else if (rows.count == 1)
          Text.rich(
            withEnds(span, ends),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
          )
        else
          for (var at = 0; at < rows.count; at++)
            Text.rich(
              switch (codeSliceOf(span, switch (rows.rangeOf(at, line.text)) {
                (final start, final end) => (
                  math.max(0, start - from),
                  end - from,
                ),
              })) {
                final slice when at == rows.count - 1 => withEnds(slice, ends),
                final slice => slice,
              },
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.clip,
            ),
        if (row.first)
          ReviewMarkBox(
            marked: marked,
            front: front,
            fill: check,
            onMark: onMark,
          ),
        ?over,
      ],
    );
  }
}

/// The lines of [rows] from row [began], the one you began on, to row [to],
/// over or under it: those of its line's file, at its line's end ([sideOf]),
/// from the lowest number to the highest, as a drag over the gutter and c
/// from the code note them (A155; L683), its own always among them, a page's
/// block's by its own lines ([notedAt]); none for rows of no line.
CodeLines? linesOfRows(List<CodeRow> rows, int began, int to) {
  final top = math.min(began, to);
  final foot = math.min(math.max(began, to), rows.length - 1);
  final over = [for (var at = top; at <= foot; at++) rows[at]];
  final first = (began > to ? over.reversed : over)
      .where((row) => notedSideOf(row) != null)
      .firstOrNull;
  if (first == null) return null;
  final side = notedSideOf(first)!;
  int? low, high;
  for (final row in over) {
    if (row.file.path != first.file.path) continue;
    final own = notedAt(row, side);
    if (own == null) continue;
    low = low == null || own.first < low ? own.first : low;
    high = high == null || own.last > high ? own.last : high;
  }
  if (low == null || high == null) return null;
  return (file: pathAt(first.file, side), first: low, last: high, side: side);
}

/// The pill at the code's foot (page 4's, round 2's `.pill`): ‹ and › to
/// the change left before and after the one in front of you, where it is
/// among them, as `2 of 3`, which screen readers say again as it changes,
/// and Mark and go to the next, in ink (p4 A): its icon alone, a check in
/// the page's colour on its ink circle, with its words as its tip, where the
/// code is too narrow for them ([compact]), as docked beside its threads.
/// Each tip names its key, k, j and Space, never the pill (round 4's n17).
/// Its corners follow its button's, the button inset by the pill's room, so
/// that the two curves run side by side (round 5's `.pill`; look.md,
/// *Corners*): round ends around the circle, a control's corner and that
/// room around the button with its words.
///
/// On the phone it stands at a finger's size, its check's icon alone at any
/// width (review-phone/p1 A).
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

  /// Marks the change in front of you and goes to the next; none while it
  /// stands in a file the code doesn't show, as once its own file's last was
  /// checked by its box: the button rests, faded, and says so ([_restsAs]).
  final VoidCallback? onMarkAndGo;
  final bool compact;

  /// What its button does, and what it says while it rests.
  static const _marksAs = 'Mark and go to the next';
  static const _restsAs = 'Nothing to mark here';

  /// How wide the code is at the least under [context] for the pill's words.
  static double wordsFromIn(BuildContext context) =>
      TextSize.wordsFrom(context, 360);

  /// How far over the code's foot it stands, and the room the code keeps
  /// under its last row for it.
  static double fromFootOf(BuildContext context) => _sizesOf(context).foot;
  static double roomOf(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone
      ? 2 * _phone.foot + _phone.height
      : codeFoot;

  static _PillSizes _sizesOf(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone ? _phone : _desktop;

  static const _desktop = (
    height: 40.0,
    button: Button.height,
    step: 24.0,
    words: 6.0,
    line: 18.0,
    lineRoom: EdgeInsets.symmetric(horizontal: 4),
    foot: 14.0,
  );

  /// The phone's, in the points its screen draws 15/14 times as large (page
  /// 134's `.pil`).
  static const _phone = (
    height: 47.0,
    button: 36.0,
    step: 39.0,
    words: 2.0,
    line: 19.0,
    lineRoom: EdgeInsets.only(left: 3, right: 6),
    foot: 15.0,
  );

  /// How thick its edge is.
  static const _edge = 1.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final compact = this.compact || phone;
    final sizes = _sizesOf(context);
    final marks = onMarkAndGo != null;
    // The room around its button in it, from its edge.
    final room = (sizes.height - sizes.button) / 2;
    // Its button's corner: the ink circle's half its side, or a control's.
    final buttonCorner = compact
        ? sizes.button / 2
        : Radii.control(sizes.button);
    Widget step(int by, GlyphData glyph, String label, SingleActivator keys) =>
        SizedBox(
          width: sizes.step,
          child: Center(
            heightFactor: 1,
            child: IconButtonGhost(
              glyph: glyph,
              label: label,
              keys: keys,
              small: !phone,
              color: phone ? palette.ink : null,
              onPressed: () => onStep(by),
            ),
          ),
        );
    final pill = Semantics(
      container: true,
      label: "The code's pill",
      child: Container(
        // Taller only for words larger than it, as the phone's text grows.
        constraints: BoxConstraints(minHeight: sizes.height),
        // The room inside its edge, as wide at its ends as over and under
        // its button.
        padding: EdgeInsets.symmetric(horizontal: room - _edge),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(Radii.around(buttonCorner, room)),
          border: Border.all(color: palette.line, width: _edge),
          boxShadow: Shadows.float(Theme.of(context).brightness),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            step(-1, Glyphs.back, 'Previous change', Keys.previousChange),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: sizes.words),
              // Heard again as you go on, your focus still on the button
              // that took you.
              child: SaidAloud(
                words: '$place of $left',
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
                    fontSize: Sizes.of(context).rowText,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: palette.ink3,
                  ),
                ),
              ),
            ),
            step(1, Glyphs.forward, 'Next change', Keys.nextChange),
            Container(
              width: 1,
              height: sizes.line,
              margin: sizes.lineRoom,
              color: palette.line2,
            ),
            // Its tip names Space, which does it from the code (A112).
            Tip(
              tip: marks ? _marksAs : _restsAs,
              keys: marks ? Keys.markAndGo : null,
              child: compact
                  ? InkIconButton(
                      glyph: Glyphs.check,
                      label: marks ? _marksAs : _restsAs,
                      size: sizes.button,
                      onPressed: onMarkAndGo,
                    )
                  : Button(
                      label: _marksAs,
                      look: ButtonLook.ink,
                      onPressed: onMarkAndGo,
                    ),
            ),
          ],
        ),
      ),
    );
    // The phone's toasts stand at its top.
    return phone ? pill : ToastsKeepClear(child: pill);
  }
}

/// How large [ReviewPill] stands: its height, its button's side, how wide
/// ‹ and › each stand, the room at each side of its words, its line's height
/// and the room around it, and how far over the code's foot it stands.
typedef _PillSizes = ({
  double height,
  double button,
  double step,
  double words,
  double line,
  EdgeInsets lineRoom,
  double foot,
});

/// [ReviewPill] over the foot of the phone's code (review-phone/p1 A): it
/// steps aside while [aside], a note's sheet up, or while the keyboard is,
/// and goes once none is left, fading out as it last stood, and fades in as
/// it comes back (motion.md).
class ReviewPhonePill extends HookWidget {
  const ReviewPhonePill({
    super.key,
    required this.place,
    required this.left,
    required this.aside,
    required this.onStep,
    required this.onMarkAndGo,
  });

  final int place;
  final int left;
  final bool aside;
  final ValueChanged<int> onStep;
  final VoidCallback? onMarkAndGo;

  @override
  Widget build(BuildContext context) {
    final stood = useRef((place: place, left: left, marks: onMarkAndGo));
    if (left > 0) {
      stood.value = (place: place, left: left, marks: onMarkAndGo);
    }
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return ShownFade(
      shown: left > 0 && !aside && !keyboard,
      rest: const SizedBox.shrink(),
      child: ReviewPill(
        place: stood.value.place,
        left: stood.value.left,
        onStep: onStep,
        onMarkAndGo: stood.value.marks,
      ),
    );
  }
}
