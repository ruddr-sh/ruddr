import 'dart:math' as math;
import 'dart:typed_data' show Uint8List;

import 'package:flutter/gestures.dart'
    show GestureRecognizer, TapGestureRecognizer;
import 'package:flutter/material.dart' show ThemeData;
import 'package:flutter/rendering.dart' show SelectionRegistrar;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:ruddr_client/markdown_file.dart';
import 'package:ruddr_client/message_words.dart' show LineMarks, LineRun;

import '../model/code_grammar.dart'
    show CodeGrammar, TypedColours, grammarOfFence;
import '../model/highlight.dart' show CodeToken;
import '../model/page_change.dart';
import '../model/page_heard.dart';
import '../model/page_quote.dart' show DrawnBlock;
import '../model/quoted_words.dart' show Stretch;
import '../model/review.dart' show CodeSide, ReviewLineKind;
import '../theme/highlight.dart' show codeSpan;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import '../widgets/coming_picture.dart';
import '../widgets/marked_words.dart' show WordsMarked;
import '../widgets/selection_lines.dart' show SelectionLines;
import '../widgets/whole_pixels.dart';
import '../widgets/zoom.dart';
import 'alert_head.dart';
import 'code_layout.dart' show CodeEnds;
import 'code_wrap.dart' show codeAdvanceOf, codeSliceOf;
import 'decision_view.dart' show ChoiceMark;
import 'diagram.dart';
import 'message_text.dart' show LineMarksDrawn, ListMark;
import 'page_letters.dart';
import 'page_links.dart' show opensOnPage;
import 'page_pictures.dart';
import 'page_row.dart';
import 'page_selection.dart';
import 'review_code.dart';

// A Markdown file's page as a review's code draws it (review.md, *A Markdown
// file reads as its page*; design page 143's `.bk`), a block a row of the
// code's own ([CodeBlock]): its words as a message draws its own
// ([LineMarksDrawn]), at the page's sizes (`markdownPageStyle`). How tall each
// stands is told from its words, before it's built, as a line's is.
//
// Where you read a page, and type in it, the same two draw it ([PageLook],
// [PageBody]; A757): they ask of a row what any of the three has
// ([PageRowDrawn]).

/// How a block's words are set (`markdownPageStyle`): their type, the room over
/// and under them, and the ink they stand in, the page's own for none.
@immutable
class _Set {
  const _Set(
    this.size,
    this.height, {
    this.over = 5,
    this.under = 5,
    this.weight = FontWeight.w400,
    this.spacing = 0,
    this.code = false,
  });

  final double size;
  final double height;
  final double over;
  final double under;
  final FontWeight weight;
  final double spacing;
  final bool code;

  static const _words = _Set(14.5, 1.6);
  static const _code = _Set(13, 1.5, code: true);
  static const _row = _Set(12.5, 1.6);
  static const _headRow = _Set(12.5, 1.6, weight: FontWeight.w600);
  static const _headings = [
    _Set(24, 1.25, over: 17, under: 9, weight: FontWeight.w600, spacing: -.24),
    _Set(18, 1.3, over: 17, weight: FontWeight.w600, spacing: -.18),
    _Set(15.5, 1.4, over: 15, weight: FontWeight.w600, spacing: -.155),
    _Set(14.5, 1.5, over: 13, weight: FontWeight.w600, spacing: -.145),
  ];

  static _Set of(MarkdownBlock block) => switch (block) {
    MarkdownHeading(:final level) => _headings[math.min(level, 4) - 1],
    MarkdownRow(:final isHead) => isHead ? _headRow : _row,
    // What a page can't draw stands as its text.
    MarkdownCodeLine() || MarkdownWritten() => _code,
    _ => _words,
  };

  /// A line of it as tall as it's set, whatever stands in it, as code among its
  /// words.
  double get line => size * height;

  TextStyle style(Color ink) => TextStyle(
    fontFamily: code ? Fonts.code : Fonts.ui,
    fontFamilyFallback: Fonts.fallback,
    fontSize: size,
    height: height,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: weight,
    letterSpacing: spacing,
    color: ink,
  );

  StrutStyle get strut => strutAround(pictures: false);

  /// What each line of its words stands as tall as: whatever is in it, or, with
  /// [pictures] among them, at least, as each stands over its line.
  StrutStyle strutAround({required bool pictures}) => StrutStyle(
    fontFamily: code ? Fonts.code : Fonts.ui,
    fontSize: size,
    height: height,
    leadingDistribution: TextLeadingDistribution.even,
    leading: 0,
    forceStrutHeight: !pictures,
  );
}

/// A picture among a block's words, its foot on their line (A764): it stands for
/// the first of the letters that [name] it, and what's after it for the rest of
/// them, each as wide as nothing ([_spansOf]), so that a letter of the block's text
/// is the same letter of what's drawn.
class _AmongPicture extends WidgetSpan {
  const _AmongPicture(this.own, {required this.name, required super.child})
    : super(
        alignment: PlaceholderAlignment.aboveBaseline,
        baseline: TextBaseline.alphabetic,
      );

  /// How large it stands where it has the room.
  final Size own;
  final String name;

  /// How large it stands in a line [across] wide.
  Size sizeIn(double across) =>
      own.width <= across ? own : own * (across / own.width);

  static List<_AmongPicture> of(InlineSpan text) => switch (text) {
    TextSpan(:final children?) => [
      for (final child in children)
        if (child is _AmongPicture) child,
    ],
    _ => const [],
  };

  /// The letters of [text] that each of its pictures stands for.
  static List<Stretch> lettersOf(TextSpan text) {
    final stretches = <Stretch>[];
    var at = 0;
    for (final child in text.children ?? const <InlineSpan>[]) {
      if (child case _AmongPicture(:final name)) {
        stretches.add((from: at, to: at + name.length));
        at++;
      } else if (child case TextSpan(:final text)) {
        at += text?.length ?? 0;
      }
    }
    return stretches;
  }
}

/// Where a block stands in its row, in the page's own pixels: how [tall] the
/// row is, its words from [top] down, their first line [line] tall, and each of
/// its texts from its [lefts] in, as wide as its [widths], a table's row's one
/// for each cell.
@immutable
class PageStood {
  const PageStood({
    required this.tall,
    required this.top,
    required this.line,
    required this.lefts,
    required this.widths,
    required this.card,
    this.under = 0,
    this.named = 0,
    double? first,
    this.frames = const [],
    this.endsAt,
    this.diagram,
    this.why,
  }) : first = first ?? top;

  final double tall;
  final double top;
  final double line;

  /// The room under all it draws.
  final double under;

  /// Where the first line it draws stands, whose level its gutter takes: its
  /// words', or an alert's name's, over them; and the room that name takes.
  final double first;
  final double named;
  final List<double> lefts;
  final List<double> widths;

  /// The ground of the code block or the table it's in, across; none for any
  /// other.
  final ({double left, double width})? card;

  /// The pictures it draws in place of its words, where each stands in its row,
  /// or its name; and where the line of what its end says does, under them.
  final List<({PageFrame frame, Rect at})> frames;
  final double? endsAt;

  /// Where the drawing of the Mermaid block that it begins stands in its row, in
  /// place of all the block's lines; and why one isn't drawn, and how tall its last
  /// line's row says so, under the block (A764).
  final Rect? diagram;
  final ({String words, double tall})? why;
}

/// One of the two ways an edited block shows, or a block's only one: its diff,
/// what went beside what came, or as it reads now; and what its end says, show
/// diff or hide diff where it's shown, and in how many places its change stands.
typedef PageForm = ({bool diff, bool shown, int? same});

/// [row] as it's drawn at rest: with what went among its words while its diff
/// shows, else as it reads now.
DrawnBlock drawnBlockOf(PageRowDrawn row) =>
    (part: row.part, pieces: _piecesOf(row.part, diff: row.folded < 1));

/// The pieces of each of [part]'s texts, as its [diff] or as it reads now.
List<List<PagePiece>> _piecesOf(PagePart part, {required bool diff}) =>
    diff && part.stands == PageStands.edited
    ? part.pieces
    : [for (final words in part.block.words) words.read(PageWord.stays)];

/// How a page's blocks are set on the screen: their colours, the scale of their
/// text, and the room show diff and a same change's count take at an end. It
/// says how tall each block stands across a pane, each worked out once for a
/// width.
@immutable
class PageLook {
  PageLook({
    required this.palette,
    required this.scaler,
    this.ends = CodeEnds.none,
    this.gutter = CodeGutter.page,
    this.zoom = codeScale,
    this.pictures,
  });

  final Palette palette;
  final TextScaler scaler;
  final CodeEnds ends;
  final CodeGutter gutter;

  /// How many of the pane's points one of its pixels is.
  final double zoom;

  /// Where its blocks' pictures come from; none draws their names.
  final PagePictures? pictures;

  /// How far the old picture and the new one stand apart, and how much of what
  /// says which is which shows round each.
  static const picturesApart = 6.0;
  static const pictureRing = 4.0;

  /// How wide a page's words stand at most (`.bk > .in`).
  static const widest = 748.0;

  /// How far a list's item and a quote hold their words in, and how wide a
  /// quote's bar is.
  static const itemIn = 20.0;
  static const quoteIn = 10.0;
  static const quoteBar = 2.0;

  /// A code block's room beside its lines and over its first, and how wide it
  /// stands at least; a table's, and that after each cell.
  static const codeBeside = 12.0;
  static const codeOver = 7.0;
  static const codeLeast = 330.0;
  static const tableBeside = 10.0;
  static const tableOver = 4.0;
  static const cellOver = 4.0;
  static const cellUnder = 5.0;
  static const cellAfter = 14.0;

  /// The room under an alert's name, over its words (A714).
  static const alertUnder = 4.0;

  /// The room the name of [block]'s alert takes over its words, where one begins
  /// with it, at [scaler].
  static double _namedOver(PageBlock block, TextScaler scaler) =>
      block.alert == null
      ? 0
      : AlertHead.heightOf(_Set._words.style(const Color(0xff000000)), scaler) +
            alertUnder;

  /// Where a [block] with this room [over] its words begins to be drawn: its
  /// code block's or its table's ground, else its words.
  static double _beginsAt(MarkdownBlock block, double over) => switch (block) {
    MarkdownCodeLine() => over - codeOver,
    MarkdownRow() => over - cellOver - tableOver,
    _ => over,
  };

  /// How far apart two items of one list stand, half over and half under.
  static const itemsApart = 2.0;
  static const ruleTall = 21.0;

  final _stood =
      Expando<Map<(double, PageForm, double?, Object?, bool), PageStood>>(
        'where a block stands',
      );
  final _columns = Expando<(double, Object?, List<double>)>(
    "a table's columns",
  );
  final _wide = Expando<(Object?, List<double>)>(
    "how wide a table's cells stand",
  );
  final _longest = Expando<int>("a code block's longest line");

  /// In how many widths and forms a block's places are kept: past them, as its
  /// pane is dragged through many, the older go.
  static const _kept = 12;
  final _tokens = Expando<Map<MarkdownCodeLine, List<CodeToken>>>(
    "a code's colours",
  );

  /// The words of the Mermaid block that [row] is a line of; null for any other
  /// row, for one of a block that a change touches, whose lines are what you read
  /// there, and for one that stands as its lines ([PageRowDrawn.asLines]).
  String? _diagramOf(PageRowDrawn row) {
    final block = row.part.block.block;
    if (row.asLines ||
        block is! MarkdownCodeLine ||
        block.code.language != 'mermaid') {
      return null;
    }
    return (_diagrams[row.cardParts] ??= (
      source: row.cardParts.every((part) => part.stands == PageStands.same)
          ? [
              for (final part in row.cardParts) part.block.words.first.text,
            ].join('\n')
          : null,
    )).source;
  }

  static final _diagrams = Expando<({String? source})>('a Mermaid block');

  DiagramRead _readDiagram(String source) => DiagramRead.of(
    source,
    ThemeData.estimateBrightnessForColor(palette.page),
    onPage: true,
  );

  /// Whether [row] is a line of a Mermaid block that's drawn, the first of which
  /// draws it, and no other anything.
  bool drawsDiagram(PageRowDrawn row) => switch (_diagramOf(row)) {
    final source? => _readDiagram(source).scene != null,
    null => false,
  };

  /// The room for a block's words in a pane [across] wide, in the page's own
  /// pixels.
  double roomIn(double across) => math.max(
    0,
    math.min(widest, across / zoom - gutter.textStart - gutter.end),
  );

  /// How [row] shows at rest, or, while its change folds away or opens back,
  /// how it shows once [diff] or as it reads now.
  PageForm formOf(PageRowDrawn row, {required bool diff, bool says = true}) {
    final edits = row.stands == PageStands.edited;
    return (
      diff: diff || !edits,
      shown: says && (diff ? row.saysHide : row.saysShow) && row.saysDiff,
      same: row.same,
    );
  }

  /// Where [row]'s words stand in a pane [across] wide, as it shows in [form].
  PageStood stoodOf(PageRowDrawn row, double across, PageForm form) {
    final room = roomIn(across);
    final stood = _stood[row.part.measured] ??= {};
    final at = (
      room,
      form,
      _groundOf(row),
      pictures?.drawnFrom(row),
      row.asLines,
    );
    if (stood[at] case final kept?) return kept;
    if (stood.length >= _kept) stood.clear();
    return stood[at] = _measure(row, room, form);
  }

  /// How far down [row], in a pane [across] wide, what's [tall] in its gutter
  /// stands, level with its first line, in its own pixels.
  double levelOf(PageRowDrawn row, double across, double tall) {
    final PageStood(:first, :line) = stoodOf(
      row,
      across,
      formOf(row, diff: true),
    );
    return first + (line - tall) / 2;
  }

  /// How tall [row] stands in a pane [across] wide, in the pane's points: at
  /// rest; or, while its change's mark or its diff moves, as far as they have.
  double heightOf(PageRowDrawn row, double across) {
    double tall({required bool diff, required bool says}) =>
        stoodOf(row, across, formOf(row, diff: diff, says: says)).tall;
    final folded = row.folded;
    final marked = row.markedBy;
    double shown({required bool diff}) => tall(diff: diff, says: false);
    final double height;
    if (row.stands == PageStands.gone || row.stands == PageStands.same) {
      height = tall(diff: true, says: false);
    } else {
      final before = folded < 1 ? shown(diff: true) : 0.0;
      final after = folded > 0 ? shown(diff: false) : 0.0;
      height = before + (after - before) * folded;
    }
    if (!row.first || (folded <= 0 && marked <= 0)) return height * zoom;
    // What show diff takes, or hide diff, as far as its room stands.
    final shows = row.saysShow && folded > 0
        ? (tall(diff: false, says: true) - shown(diff: false)) * folded
        : 0.0;
    final hides = row.saysHide && folded < 1
        ? (tall(diff: true, says: true) - shown(diff: true)) *
              marked *
              (1 - folded)
        : 0.0;
    return (height + shows + hides) * zoom;
  }

  /// About how tall [row] stands, as far as the length of its words tells; or
  /// as tall as its pictures, once they came.
  double estimateOf(PageRowDrawn row, double across) {
    if (pictures?.framesOf(row, diff: row.folded < 1) != null ||
        _diagramOf(row) != null) {
      return heightOf(row, across);
    }
    final block = row.part.block;
    final set = _Set.of(block.block);
    final (:over, :under) = _roomOf(row.part, set);
    final room = math.max(1.0, roomIn(across) - _inOf(block.block));
    final count = block.words.fold(
      0,
      (most, words) => math.max(most, words.text.length),
    );
    // A letter is about half as wide as its type is tall.
    final letters = math.max(1.0, room / (scaler.scale(set.size) * .5));
    final lines = math.max(1, (count / letters).ceil());
    final named = _namedOver(row.part.block, scaler);
    return (over + named + under + lines * scaler.scale(set.line)) * zoom;
  }

  /// How far in [block]'s words stand, past what holds it.
  static double _inOf(MarkdownBlock block) => block.within.fold(
    0,
    (sum, holder) => sum + (holder is MarkdownItem ? itemIn : quoteIn),
  );

  /// The room over [part]'s words and under them: less between two pieces of
  /// one list, or of one code block or table.
  static ({double over, double under}) _roomOf(PagePart part, _Set set) {
    final block = part.block.block;
    return switch (block) {
      MarkdownCodeLine() => (
        over: part.joins ? 0 : set.over + codeOver,
        under: part.joined ? 0 : set.under + codeOver,
      ),
      MarkdownRow() => (
        over: (part.joins ? 0 : set.over + tableOver) + cellOver,
        under: (part.joined ? 0 : set.under + tableOver) + cellUnder,
      ),
      MarkdownWritten() => (
        over: part.joins ? 0 : set.over,
        under: part.joined ? 0 : set.under,
      ),
      _ when block.within.firstOrNull is MarkdownItem => (
        over: part.joins ? itemsApart : set.over,
        under: part.joined ? itemsApart : set.under,
      ),
      _ => (over: set.over, under: set.under),
    };
  }

  PageStood _measure(PageRowDrawn row, double room, PageForm form) {
    final part = row.part;
    final block = part.block.block;
    final set = _Set.of(block);
    final line = scaler.scale(set.line);
    final named = _namedOver(part.block, scaler);
    if (block is MarkdownBreak) {
      return PageStood(
        tall: named + ruleTall,
        top: named + (ruleTall - line) / 2,
        named: named,
        first: named > 0 ? 0 : null,
        line: line,
        lefts: const [],
        widths: const [],
        card: null,
      );
    }
    final inset = _inOf(block);
    final whole = math.max(0.0, room - inset);
    final (:over, :under) = _roomOf(part, set);
    if (pictures?.framesOf(row, diff: form.diff) case final frames?) {
      return _framed(
        frames,
        set,
        inset: inset,
        width: whole,
        over: over,
        named: named,
        under: under,
        ends: _endRoom(form) > 0,
      );
    }
    final diagram = switch (_diagramOf(row)) {
      final source? => _readDiagram(source),
      null => null,
    };
    if (diagram?.size case final size?) {
      return _drawnAs(
        size,
        part,
        inset: inset,
        width: whole,
        over: part.joins ? 0 : set.over + named,
        named: named,
        under: part.joined ? 0 : set.under,
        line: line,
      );
    }
    final why = switch (diagram?.why) {
      final words? when !part.joined => (
        words: words,
        tall: DiagramWhy.over + scaler.scale(_Set._row.line),
      ),
      _ => null,
    };
    final List<double> lefts;
    final List<double> widths;
    ({double left, double width})? card;
    var isOneLine = false;
    switch (block) {
      case MarkdownCodeLine():
        final width = math.min(whole, _groundOf(row)!);
        card = (left: inset, width: width);
        lefts = [inset + codeBeside];
        // One that can't wrap has the page's room, however wide its block stands:
        // as the ground widens or settles, no such line is set again.
        final letters = _lettersIn(row.part);
        isOneLine =
            _groundFor(letters.length) <= whole &&
            _isEven(letters) &&
            _endRoom(form) == 0;
        widths = [math.max(0, (isOneLine ? whole : width) - 2 * codeBeside)];
      case MarkdownRow():
        final columns = _columnsOf(row, whole);
        lefts = [];
        widths = [];
        var left = inset + tableBeside;
        for (final (at, column) in columns.indexed) {
          final wide = at < columns.length - 1 ? column - cellAfter : column;
          lefts.add(left);
          widths.add(math.max(0, wide));
          left += column;
        }
        card = (left: inset, width: left + tableBeside - inset);
      default:
        lefts = [inset];
        widths = [whole];
    }
    var words = isOneLine ? _codeLine : line;
    // However it's coloured: how tall a line stands has no block read for it.
    final texts = isOneLine
        ? const <TextSpan>[]
        : _textsOf(row, form, isColoured: false);
    for (final (at, text) in texts.indexed) {
      if (at >= widths.length) break;
      final end = at == texts.length - 1 ? _endRoom(form) : 0.0;
      words = math.max(words, _tall(text, set, widths[at], end));
    }
    final said = why?.tall ?? 0;
    return PageStood(
      tall: over + named + words + under + said,
      under: under + said,
      top: over + named,
      named: named,
      first: named > 0 ? math.max(0, _beginsAt(block, over)) : null,
      line: line,
      lefts: lefts,
      widths: widths,
      card: card,
      why: why,
    );
  }

  /// Where a line of a Mermaid block stands that's drawn [size] large: the first
  /// with the drawing in its row, each other with none, all of them one thing.
  PageStood _drawnAs(
    Size size,
    PagePart part, {
    required double inset,
    required double width,
    required double over,
    required double named,
    required double under,
    required double line,
  }) {
    final at = part.joins
        ? null
        : Rect.fromLTWH(
            inset,
            over,
            math.min(size.width.ceilToDouble(), width),
            size.height.ceilToDouble(),
          );
    return PageStood(
      tall: over + (at?.height ?? 0) + under,
      under: under,
      top: over,
      named: named,
      line: line,
      lefts: const [],
      widths: const [],
      card: null,
      diagram: at,
    );
  }

  /// Where the pictures of [frames] stand, one under another: each at its own
  /// size, as wide as the page at most; one on its way a line tall, and one that
  /// can't be drawn as tall as its name.
  PageStood _framed(
    List<PageFrame> frames,
    _Set set, {
    required double inset,
    required double width,
    required double over,
    required double named,
    required double under,
    required bool ends,
  }) {
    final line = scaler.scale(set.line);
    final placed = <({PageFrame frame, Rect at})>[];
    var top = over + named;
    for (final frame in frames) {
      if (placed.isNotEmpty) top += picturesApart;
      final own = frame.size ?? frame.room;
      final ring = own != null && frame.changed ? pictureRing : 0.0;
      final room = math.max(0.0, width - 2 * ring);
      final size = switch (own) {
        final size? => size * math.min(1, room / size.width),
        null when frame.waits => Size(room, line),
        null => Size(
          room,
          math.max(line, _tall(_nameOf(frame, set), set, room, 0)),
        ),
      };
      final at = Rect.fromLTWH(
        inset,
        top,
        size.width + 2 * ring,
        size.height + 2 * ring,
      );
      placed.add((frame: frame, at: at));
      top = at.bottom;
    }
    return PageStood(
      tall: top + (ends ? line : 0) + under,
      under: under,
      top: over + named,
      named: named,
      first: named > 0 ? over : null,
      line: line,
      lefts: const [],
      widths: const [],
      card: null,
      frames: placed,
      endsAt: ends ? top : null,
    );
  }

  /// The name of the picture [frame] can't draw, which opens it as a link does, and
  /// which a screen reader hears as [said], if that's given.
  TextSpan _nameOf(
    PageFrame frame,
    _Set set, {
    bool faint = false,
    GestureRecognizer? Function(CodeSide side, String address)? linkTo,
    String? said,
  }) {
    final MarkdownPicture(:address, :words, :link) = frame.picture;
    final marks = LineMarks(link: link, picture: address);
    return TextSpan(
      style: set.style(faint ? palette.ink3 : palette.ink2),
      children: [
        TextSpan(
          text: words,
          semanticsLabel: said,
          style: _drawn(
            (
              word: !frame.changed
                  ? PageWord.stays
                  : frame.side == CodeSide.base
                  ? PageWord.went
                  : PageWord.came,
              run: LineRun(words, marks),
              at: null,
            ),
            set,
            faint: faint,
          ),
          recognizer: linkTo?.call(frame.side, link ?? address),
        ),
      ],
    );
  }

  /// The room what [form]'s end says takes past its words.
  double _endRoom(PageForm form) =>
      (form.shown ? ends.diff : 0) +
      switch (form.same) {
        final count? => ends.sameOf(count),
        null => 0,
      };

  /// Where each letter of [row]'s words stands in a pane [across] wide, in the
  /// page's own pixels, as [PageBody] draws them in [form], whether it's built or
  /// not; none for what its end says after them. A line across has words with
  /// nothing in them, where a caret on it stands.
  PageLetters lettersOf(PageRowDrawn row, double across, PageForm form) {
    final stood = stoodOf(row, across, form);
    final PageStood(:top, :lefts, :widths) = stood;
    final block = row.part.block.block;
    final set = _Set.of(block);
    if (block is MarkdownBreak) {
      final inset = _inOf(block);
      return PageLetters([
        LettersLaid(
          _painter(const TextSpan(), set)..layout(),
          Offset(inset, top),
          math.max(0, roomIn(across) - inset),
        ),
      ]);
    }
    if (lefts.isEmpty) return _lettersInOne(row, stood);
    return PageLetters([
      for (final (at, text) in _textsOf(row, form).indexed)
        if (at < lefts.length)
          _lettersLaid(text, set, Offset(lefts[at], top), widths[at]),
    ]);
  }

  /// The letters of [text], and each picture among them.
  LettersLaid _lettersLaid(TextSpan text, _Set set, Offset at, double width) {
    final painter = _laid(text, set, least: width, most: width);
    final boxes = painter.inlinePlaceholderBoxes ?? const <TextBox>[];
    final pictures = _AmongPicture.of(text);
    if (pictures.isEmpty) return LettersLaid(painter, at, width);
    final things = [
      for (final (index, letters) in _AmongPicture.lettersOf(text).indexed)
        if (index < boxes.length)
          (
            letters: TextRange(start: letters.from, end: letters.to),
            box: boxes[index].toRect().shift(at),
          ),
    ];
    var says = painter.plainText;
    for (final (index, (:letters, box: _)) in things.indexed) {
      says = says.replaceRange(
        letters.start,
        letters.end,
        pictures[index].name,
      );
    }
    return LettersLaid(painter, at, width, things: things, text: says);
  }

  /// The letters of a row that draws one thing in place of all its words, a picture
  /// or a Mermaid block's drawing; none of one that draws nothing.
  PageLetters _lettersInOne(PageRowDrawn row, PageStood stood) {
    final box =
        stood.diagram ??
        switch (stood.frames.lastOrNull) {
          (:final frame, :final at) when frame.size != null || frame.waits =>
            at,
          _ => null,
        };
    final words = row.part.block.words.firstOrNull?.text;
    if (box == null || words == null) return const PageLetters([]);
    final name = words.isEmpty ? '\uFFFC' : words;
    return PageLetters([
      LettersLaid(
        TextPainter(
            text: TextSpan(
              children: [
                _AmongPicture(
                  box.size,
                  name: name,
                  child: const SizedBox.shrink(),
                ),
                _namedOn(name),
              ],
            ),
            textDirection: TextDirection.ltr,
          )
          ..setPlaceholderDimensions([
            PlaceholderDimensions(
              size: box.size,
              alignment: PlaceholderAlignment.bottom,
            ),
          ])
          ..layout(),
        box.topLeft,
        box.width,
        things: [(letters: TextRange(start: 0, end: name.length), box: box)],
        text: name,
      ),
    ]);
  }

  /// What stands for the letters that [name] a picture, after the one that it
  /// stands for itself: as many, each as wide as nothing, after any of which a line
  /// may end, as after a picture.
  static TextSpan _namedOn(String name) => TextSpan(
    text: '\u200B' * (name.length - 1),
    semanticsLabel: '',
    style: const TextStyle(letterSpacing: 0),
  );

  /// Where the box of the task that [row] begins stands in it, as [PageBody]
  /// draws it in [form]; null for one that begins none.
  Rect? boxOf(PageRowDrawn row, double across, PageForm form) {
    final PageBlock(:block, :begins) = row.part.block;
    if (begins == 0) return null;
    if (block.within.lastOrNull case MarkdownItem(checked: _?)) {
      final PageStood(:top, :line) = stoodOf(row, across, form);
      return Rect.fromLTWH(
        _inOf(block) - _taskAfter - _task,
        top + (line - _task) / 2,
        _task,
        _task,
      );
    }
    return null;
  }

  /// How large a task's box stands, and how far before its words.
  static const _task = 13.0;
  static const _taskAfter = 6.0;

  TextPainter _painter(InlineSpan span, _Set set) => TextPainter(
    text: span,
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    strutStyle: set.strut,
  );

  /// [text] laid out from [least] to [most] wide, each picture among its words as
  /// large as it stands there, with [end] wide of room after it for what's said
  /// there.
  TextPainter _laid(
    TextSpan text,
    _Set set, {
    double least = 0,
    double most = double.infinity,
    double end = 0,
  }) {
    final among = _AmongPicture.of(text);
    final painter = TextPainter(
      text: end <= 0
          ? text
          : TextSpan(
              children: [
                text,
                const WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: SizedBox.shrink(),
                ),
              ],
            ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      strutStyle: set.strutAround(pictures: among.isNotEmpty),
    );
    if (among.isNotEmpty || end > 0) {
      painter.setPlaceholderDimensions([
        for (final picture in among)
          PlaceholderDimensions(
            size: picture.sizeIn(most),
            alignment: picture.alignment,
            baseline: picture.baseline,
          ),
        if (end > 0)
          PlaceholderDimensions(
            size: Size(math.min(end, most), 1),
            alignment: PlaceholderAlignment.middle,
          ),
      ]);
    }
    return painter..layout(minWidth: least, maxWidth: most);
  }

  double _tall(TextSpan text, _Set set, double width, double end) {
    final painter = _laid(text, set, most: width, end: end);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  /// Whether what [row]'s code block or table it's a piece of holds stands
  /// changed in one way, as one new whole: its ground is the row's then, and
  /// each piece's own among others.
  bool changesWhole(PageRowDrawn row) =>
      row.cardParts.every((part) => part.stands == row.part.stands);

  /// How tall one line of code stands, whatever its letters.
  late final double _codeLine = _tall(
    const TextSpan(text: ' '),
    _Set._code,
    double.infinity,
    0,
  );

  /// How wide the ground of the code block [row] is a line of stands, with the room
  /// for it, past which its lines wrap: as wide as its longest line. One you type in
  /// holds still, until a line passes it: it has all the room there is from then on,
  /// so that it moves once, not at each letter. Null for a row of no code.
  double? _groundOf(PageRowDrawn row) {
    if (row.part.block.block is! MarkdownCodeLine) return null;
    if (row.held case (:final was, :final most)) {
      final ground = _groundFor(was);
      return _groundFor(most) > ground ? double.infinity : ground;
    }
    return _groundFor(
      _longest[row.cardParts] ??= row.cardParts.fold<int>(
        0,
        (most, part) => math.max(most, _lettersIn(part).length),
      ),
    );
  }

  /// How wide a code block whose longest line has so many [letters] stands: a
  /// little over, so that a rounding doesn't wrap that line.
  double _groundFor(int letters) =>
      math.max(codeLeast, letters * _codeAdvance + 2 * codeBeside + 1);

  late final double _codeAdvance = codeAdvanceOf(
    _Set._code.style(palette.ink),
    scaler,
  );

  /// The letters of [part], a line of code, as its diff draws them where it's
  /// changed.
  static String _lettersIn(PagePart part) => part.stands == PageStands.edited
      ? part.pieces.first.map((piece) => piece.run.words).join()
      : part.block.words.first.text;

  /// Whether each letter of [code] is as wide as any other, as [_groundFor] takes
  /// them to be.
  static bool _isEven(String code) {
    for (var at = 0; at < code.length; at++) {
      final unit = code.codeUnitAt(at);
      if (unit < 0x20 || unit > 0x7e) return false;
    }
    return true;
  }

  /// How wide each column of the table [row] is of stands, the room after it
  /// with it: as wide as its widest cell, or, past [room], the wide ones
  /// sharing what the others leave, their cells wrapping.
  List<double> _columnsOf(PageRowDrawn row, double room) {
    final parts = row.cardParts;
    // A picture in any of its cells widens its column as it comes.
    final from = pictures?.drawnFrom(row);
    if (_columns[parts] case (
      final at,
      final drawn,
      final columns,
    ) when at == room && drawn == from) {
      return columns;
    }
    final wide = switch (_wide[parts]) {
      (final drawn, final wide) when drawn == from => wide,
      _ => _wideOf(row),
    };
    _wide[parts] = (from, wide);
    final columns = _shared(wide, math.max(0, room - 2 * tableBeside));
    _columns[parts] = (room, from, columns);
    return columns;
  }

  /// How wide each column of the table [row] is of would stand with the room for
  /// it: its widest cell, the room after it with it.
  List<double> _wideOf(PageRowDrawn row) {
    final wide = <double>[];
    for (final part in row.cardParts) {
      final set = _Set.of(part.block.block);
      final diff = part.stands == PageStands.edited;
      final spans = _spansOf(part, set, diff: diff, among: row);
      for (final (at, span) in spans.indexed) {
        final painter = _laid(span, set);
        final width = painter.width.ceilToDouble();
        painter.dispose();
        if (at == wide.length) wide.add(0);
        wide[at] = math.max(wide[at], width);
      }
    }
    for (var at = 0; at < wide.length - 1; at++) {
      wide[at] += cellAfter;
    }
    return wide;
  }

  static List<double> _shared(List<double> wide, double room) {
    final sum = wide.fold(0.0, (sum, each) => sum + each);
    if (sum <= room || wide.isEmpty) return wide;
    // The narrow ones keep their own; what's left is the others', alike.
    var left = room;
    var others = wide.length;
    var share = left / others;
    final kept = <int>{};
    for (var more = true; more && others > 0;) {
      more = false;
      for (final (at, each) in wide.indexed) {
        if (kept.contains(at) || each > share) continue;
        kept.add(at);
        left -= each;
        others--;
        more = true;
      }
      if (others > 0) share = left / others;
    }
    return [
      for (final (at, each) in wide.indexed) kept.contains(at) ? each : share,
    ];
  }

  /// [row]'s texts as it shows in [form], a table's row's one for each cell.
  List<TextSpan> _textsOf(
    PageRowDrawn row,
    PageForm form, {
    bool isColoured = true,
    GestureRecognizer? Function(CodeSide side, String address)? linkTo,
    Widget Function(PageFrame picture)? draws,
    bool says = false,
  }) => _spansOf(
    row.part,
    _Set.of(row.part.block.block),
    diff: form.diff,
    faint: row.stands == PageStands.gone,
    row: row,
    isColoured: isColoured,
    among: row,
    linkTo: linkTo,
    draws: draws,
    says: says,
  );

  List<TextSpan> _spansOf(
    PagePart part,
    _Set set, {
    required bool diff,
    bool faint = false,
    PageRowDrawn? row,
    bool isColoured = true,
    PageRowDrawn? among,
    GestureRecognizer? Function(CodeSide side, String address)? linkTo,
    Widget Function(PageFrame picture)? draws,
    bool says = false,
  }) {
    final block = part.block;
    // The words that went lead where the link led at the base.
    GestureRecognizer? linkOf(PagePiece piece) =>
        switch (piece.run.marks.link ?? piece.run.marks.picture) {
          final address? => linkTo?.call(switch (piece.word) {
            PageWord.went || PageWord.addressWent => CodeSide.base,
            _ => row?.side ?? CodeSide.head,
          }, address),
          null => null,
        };
    final ink = faint
        ? palette.ink3
        : block.block is MarkdownHeading || block.block is MarkdownCodeLine
        ? palette.ink
        : palette.ink2;
    final style = set.style(ink);
    return [
      for (final pieces in _piecesOf(part, diff: diff))
        if (set.code && row != null)
          _codeOf(row, pieces, style, isColoured: isColoured)
        else if (among == null
                ? const <int, PageFrame?>{}
                : _picturesOf(among, part, pieces)
            case final shown)
          TextSpan(
            style: style,
            children: [
              for (final (at, piece) in pieces.indexed)
                if (shown.containsKey(at))
                  ..._pictured(shown[at], piece.run.words, set, draws)
                else
                  TextSpan(
                    text: piece.run.words,
                    // A picture that isn't drawn, whose name may be its address.
                    semanticsLabel:
                        says &&
                            piece.run.marks.picture != null &&
                            _isWhole(part, piece.run)
                        ? pictureHeard(piece.run.marks.alt)
                        : null,
                    style: _drawn(piece, set, faint: faint),
                    recognizer: linkOf(piece),
                  ),
            ],
          ),
    ];
  }

  /// The pictures that [pieces] of [part]'s words are drawn as, by their places
  /// there; null at one for a name that nothing stands for, as where its picture
  /// changed: the old one and the new stand after it, in place of their addresses.
  /// [row] is in the same file.
  Map<int, PageFrame?> _picturesOf(
    PageRowDrawn row,
    PagePart part,
    List<PagePiece> pieces,
  ) {
    final shown = <int, PageFrame?>{};
    if (pictures == null) return shown;
    // Those whose own words changed stand after them, and the words say what did.
    final renamed = [
      for (final PagePiece(:run, at: from) in pieces)
        if (from == null && run.marks.picture != null) run,
    ];
    for (final (at, piece) in pieces.indexed) {
      if (piece.at == null && piece.run.marks.picture != null) {
        final name = _renamedAs(part, piece);
        final picture = _renamedOf(row, piece, name);
        // One that can't be drawn says its address where that changed too, and its
        // name isn't that already.
        if (picture != null ||
            piece.word == PageWord.stays ||
            piece.run.words.endsWith(name)) {
          shown[at] = picture;
        }
        continue;
      }
      if (renamed.any(
        (each) =>
            identical(each.marks, piece.run.marks) ||
            piece.word == PageWord.went &&
                each.marks.picture == piece.run.marks.picture,
      )) {
        continue;
      }
      if (_pictureOf(row, part, piece) case final picture?) {
        shown[at] = picture;
        if (piece.word != PageWord.stays) continue;
        final (:went, :came) = _addressesAfter(pieces, at);
        if (came == null || pieces[came].run.words != picture.picture.address) {
          continue;
        }
        PageFrame? of(int at, CodeSide side) => pictures!.amongOf(
          row,
          side,
          MarkdownPicture(
            address: pieces[at].run.words,
            words: picture.picture.words,
            link: picture.picture.link,
            alt: picture.picture.alt,
          ),
          changed: true,
        );
        shown[at] = null;
        shown[came] = of(came, CodeSide.head);
        if (went == null) continue;
        if (of(went, CodeSide.base) case final old?) shown[went] = old;
      }
    }
    return shown;
  }

  /// What names the picture that [piece] of [part]'s words is, one whose own words
  /// changed, at the end it's from.
  static String _renamedAs(PagePart part, PagePiece piece) {
    final block = piece.word == PageWord.addressWent ? part.was : part.now;
    return [
      for (final words in block?.words ?? const <PageWords>[])
        for (final run in words.runs)
          if (identical(run.marks, piece.run.marks)) run.words,
    ].join();
  }

  /// That picture, [name]d so; null for one that can't be drawn.
  PageFrame? _renamedOf(PageRowDrawn row, PagePiece piece, String name) {
    final PagePiece(:word, run: LineRun(:marks)) = piece;
    return pictures!.amongOf(
      row,
      word == PageWord.addressWent ? CodeSide.base : CodeSide.head,
      MarkdownPicture(
        address: marks.picture!,
        words: name,
        link: marks.link,
        alt: marks.alt,
      ),
      changed: word != PageWord.stays,
    );
  }

  /// Where the address that went and the one that came stand after the words of
  /// [pieces] at [at], each past a room; null for one that isn't there.
  static ({int? went, int? came}) _addressesAfter(
    List<PagePiece> pieces,
    int at,
  ) {
    int? went, came;
    for (var next = at + 2; next < pieces.length; next += 2) {
      switch (pieces[next].word) {
        case PageWord.addressWent when went == null && came == null:
          went = next;
        case PageWord.addressCame when came == null:
          came = next;
        default:
          return (went: went, came: came);
      }
    }
    return (went: went, came: came);
  }

  /// The picture that [piece] of [part]'s words names, where it stands in their
  /// line; null for words, for one whose name stands, and for a part of a name, as
  /// where a change took a word of it out. [row] is in the same file.
  PageFrame? _pictureOf(PageRowDrawn row, PagePart part, PagePiece piece) {
    final PagePiece(:word, :run) = piece;
    final address = run.marks.picture;
    if (address == null || pictures == null || run.words.isEmpty) return null;
    if (!_isWhole(part, run)) return null;
    return pictures!.amongOf(
      row,
      switch (word) {
        PageWord.went || PageWord.addressWent => CodeSide.base,
        _ => part.now == null ? CodeSide.base : CodeSide.head,
      },
      MarkdownPicture(
        address: address,
        words: run.words,
        link: run.marks.link,
        alt: run.marks.alt,
      ),
      changed: word != PageWord.stays,
    );
  }

  /// Whether [run] is one of [part]'s words' own, and no part of one.
  static bool _isWhole(PagePart part, LineRun run) =>
      [part.now, part.was].nonNulls.any(
        (block) => block.words.any(
          (words) => words.runs.any((each) => identical(each, run)),
        ),
      );

  /// [picture] among the words of [set], for the letters that [name] it, drawn by
  /// [draws], where anything is; nothing for none.
  List<InlineSpan> _pictured(
    PageFrame? picture,
    String name,
    _Set set,
    Widget Function(PageFrame picture)? draws,
  ) {
    // On its way, it has the room it had last, or, as a browser's, none.
    final size = picture?.size ?? picture?.room ?? Size.zero;
    final ring = picture != null && picture.changed ? pictureRing : 0.0;
    final own = size.isEmpty
        ? Size.zero
        : Size(size.width + 2 * ring, size.height + 2 * ring);
    // Flutter grows what stands among words with them; a picture keeps its size.
    final times = AmongWords.times(TextStyle(fontSize: set.size), scaler);
    return [
      _AmongPicture(
        own,
        name: name,
        child: draws == null || picture == null || own.isEmpty
            ? const SizedBox.shrink()
            : ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: own.width / times,
                  maxHeight: own.height / times,
                ),
                child: AspectRatio(
                  aspectRatio: own.aspectRatio,
                  child: draws(picture),
                ),
              ),
      ),
      _namedOn(name),
    ];
  }

  /// How [piece] of a block's words is drawn: its marks as a message draws
  /// them, a link that opens anything underlined; what went struck and faint, and what came in ink,
  /// each on its colour; a link's address in the code's type.
  TextStyle? _drawn(PagePiece piece, _Set set, {required bool faint}) {
    final marks = piece.run.marks;
    final address =
        piece.word == PageWord.addressWent ||
        piece.word == PageWord.addressCame;
    final base = marks.style(palette, set.size) ?? const TextStyle();
    final link = opensOnPage(marks.link ?? marks.picture) && !address;
    var style = base.copyWith(
      height: set.height,
      color: faint
          ? palette.ink3
          : marks.bold && !marks.code
          ? palette.ink
          : base.color,
      decoration: TextDecoration.combine([
        ?base.decoration,
        if (link) TextDecoration.underline,
      ]),
      decorationColor: link ? palette.accent : null,
    );
    if (address) {
      style = style.merge(_codeType(set));
    }
    return switch (piece.word) {
      PageWord.stays => style,
      PageWord.went || PageWord.addressWent => style.copyWith(
        color: palette.ink3,
        backgroundColor: wentGround(palette),
        decoration: TextDecoration.lineThrough,
        decorationColor: palette.ink3,
      ),
      PageWord.came || PageWord.addressCame => style.copyWith(
        color: address || marks.code ? palette.code : palette.ink,
        backgroundColor: cameGround(palette),
      ),
    };
  }

  static TextStyle _codeType(_Set set) => TextStyle(
    fontFamily: Fonts.code,
    fontFamilyFallback: Fonts.fallback,
    fontSize: set.size * _codeShare,
    fontWeight: FontWeight.w400,
    fontStyle: FontStyle.normal,
  );

  /// How large code stands among the page's words (`.md code`).
  static const _codeShare = 13 / 14.5;

  /// The words that went and those that came, as the code grounds them
  /// ([wordsGroundOf]).
  static Color wentGround(Palette palette) =>
      palette.negative.withValues(alpha: .20);
  static Color cameGround(Palette palette) =>
      palette.positive.withValues(alpha: .32);

  /// A code block's line in the colours of the language its fence names, as a
  /// message draws one, its [pieces] in order; or in ink alone, not [isColoured].
  TextSpan _codeOf(
    PageRowDrawn row,
    List<PagePiece> pieces,
    TextStyle style, {
    required bool isColoured,
  }) {
    final part = row.part;
    TextSpan whole(PageBlock? block, {required bool now}) {
      final text = block?.words.first.text ?? '';
      return codeSpan(
        text,
        isColoured ? _tokensOf(row, now: now) : const [],
        const TextStyle(),
        palette,
      );
    }

    if (row.stands == PageStands.gone) {
      return TextSpan(text: part.block.words.first.text, style: style);
    }
    final now = whole(part.now, now: true);
    if (row.stands != PageStands.edited) {
      return TextSpan(style: style, children: [now]);
    }
    return TextSpan(
      style: style,
      children: [
        for (final (:word, :run, :at) in pieces)
          switch ((word, at)) {
            (PageWord.went, _) => TextSpan(
              text: run.words,
              style: TextStyle(
                color: palette.ink3,
                backgroundColor: wentGround(palette),
                decoration: TextDecoration.lineThrough,
                decorationColor: palette.ink3,
              ),
            ),
            (_, final at?) => TextSpan(
              style: word == PageWord.came
                  ? TextStyle(backgroundColor: cameGround(palette))
                  : null,
              children: [codeSliceOf(now, (at, at + run.words.length))],
            ),
            _ => TextSpan(text: run.words),
          },
      ],
    );
  }

  /// Whether [row], which takes [was]'s place as you type, is drawn as that one is,
  /// so that it need not be drawn again: a line of code by its colours too, and a
  /// table's row by its columns.
  bool isDrawnAs(PageRowDrawn row, PageRowDrawn was) {
    if (!row.part.isStill(was.part)) return false;
    return switch (row.part.block.block) {
      MarkdownCodeLine() =>
        _groundOf(row) == _groundOf(was) &&
            _diagramOf(row) == _diagramOf(was) &&
            _isColouredAs(row, was),
      MarkdownRow() => identical(row.cardParts, was.cardParts),
      _ => true,
    };
  }

  /// Whether the line of code [row] has the colours [was] has. A block that hasn't
  /// come on the screen yet isn't read for it: it's coloured as it does.
  bool _isColouredAs(PageRowDrawn row, PageRowDrawn was) {
    if (identical(row.part, was.part) &&
        identical(row.cardParts, was.cardParts)) {
      return true;
    }
    if (was.colours case TypedColours(isRead: false)) return false;
    final tokens = _tokensOf(row, now: true);
    final others = _tokensOf(was, now: true);
    if (identical(tokens, others)) return true;
    if (tokens.length != others.length) return false;
    for (final (at, token) in tokens.indexed) {
      final other = others[at];
      if (token.start != other.start ||
          token.length != other.length ||
          token.kind != other.kind) {
        return false;
      }
    }
    return true;
  }

  /// The colours of [row]'s line of its code block as it reads [now], the block
  /// read whole; none for one too long to read in a frame, or of no language.
  List<CodeToken> _tokensOf(PageRowDrawn row, {required bool now}) {
    final block = row.part.now?.block;
    if (!now || block is! MarkdownCodeLine) return const [];
    final code = block.code;
    final read = _tokens[code] ??= () {
      final lines = [
        for (final part in row.cardParts)
          if (part.now?.block case final MarkdownCodeLine line
              when identical(line.code, code))
            line,
      ];
      final language = switch (code.language) {
        final fence? => grammarOfFence(fence),
        null => null,
      };
      final text = [for (final line in lines) line.text].join('\n');
      final tokens = switch (row.colours) {
        final colours? => colours.read(text, language),
        null => CodeGrammar.shared.readNow(text, language),
      };
      return Map<MarkdownCodeLine, List<CodeToken>>.identity()..addAll({
        for (final (at, line) in lines.indexed) line: ?tokens?[at + 1],
      });
    }();
    return read[block] ?? const [];
  }

  @override
  bool operator ==(Object other) =>
      other is PageLook &&
      identical(other.palette, palette) &&
      other.scaler == scaler &&
      other.ends == ends &&
      identical(other.gutter, gutter) &&
      other.zoom == zoom &&
      identical(other.pictures, pictures);

  @override
  int get hashCode =>
      Object.hash(palette, scaler, ends, gutter, zoom, pictures);
}

/// A block of a page as the code draws a line ([ReviewLineRow]), one piece with
/// its ground, its gutter and its text ([LinePaint]): its change's box on the
/// first block it changes, its sign, and, from the first block that the change in
/// front of you changes to the last, a bar. Its words stand once, what went
/// beside what came, and cross to how they read now as its change is marked; one
/// gone folds away.
class ReviewBlockRow extends HookWidget {
  const ReviewBlockRow({
    super.key,
    required this.row,
    required this.look,
    required this.across,
    required this.marked,
    required this.light,
    required this.accepted,
    required this.check,
    required this.faded,
    this.fading = kAlwaysCompleteAnimation,
    this.boxInFront = false,
    required this.barred,
    required this.ringed,
    required this.taken,
    required this.ends,
    required this.onMark,
    required this.onTap,
    required this.onActivate,
    this.under,
    this.notes = false,
    this.over,
    this.overTall = codeFoldHeight,
    this.stoodOn = false,
    this.onDown,
    this.onHold,
    this.onLink,
    this.selection,
    this.quotes,
  });

  final CodeBlock row;
  final PageLook look;

  /// How wide its pane stands, in the pane's points.
  final double across;
  final bool marked;
  final Animation<double> light;
  final Animation<double> accepted;
  final Animation<double> check;
  final bool faded;
  final Animation<double> fading;

  /// Whether its box marks the change in front of you, and is ringed for it.
  final bool boxInFront;
  final Color? ringed;
  final Color? taken;
  final List<Widget> ends;
  final ValueChanged<bool> onMark;
  final VoidCallback? onTap;
  final VoidCallback? onActivate;
  final ValueNotifier<Object?>? under;
  final bool notes;

  /// Its change's divider over it, as it folds into it, [overTall] in the
  /// pane's points.
  final Widget? over;
  final double overTall;

  /// Whether a bar runs down its gutter: the change in front of you's on the
  /// desktop ([CodeRow.barred]), and a thread's on the phone, as its lines have
  /// it.
  final bool barred;

  /// Whether the phone's code was last taken to it ([ReviewPhoneLine.stoodOn]).
  final bool stoodOn;

  /// Told as a finger goes down on it, and as a screen reader holds it.
  final PointerDownEventListener? onDown;
  final VoidCallback? onHold;

  /// A click on a link of its words, by its address, at the side they're from.
  final void Function(CodeSide side, String address)? onLink;

  /// What its words are selected in; null where they aren't.
  final PageSelection? selection;

  /// Where words of it that a note open is on stand, in each of its texts; null
  /// for none.
  final List<List<Stretch>>? quotes;

  @override
  Widget build(BuildContext context) {
    final palette = look.palette;
    final under = this.under;
    final hovered = useListenableSelector(under, () => under?.value == row.id);
    final plussed = notes && hovered;
    final sign = row.changes.isEmpty ? null : row.part.sign;
    final edge = taken ?? ringed;
    final over = this.over;
    // As its diff, where any of it still shows, else as it reads now.
    final form = look.formOf(row, diff: row.folded < 1);
    final now = look.formOf(row, diff: false);
    final stood = look.stoodOf(row, across, form);
    final crosses = row.stands == PageStands.edited && row.folding != null;
    final tall = crosses
        ? math.max(stood.tall, look.stoodOf(row, across, now).tall)
        : stood.tall;
    // What's a widget in it knows the screen at the page's real size.
    Widget atRealSize(Widget part) => InZoom(factor: look.zoom, child: part);
    final moving = row.folding;
    final both = crosses && moving != null;
    PageBody body(PageForm form) => PageBody(
      row: row,
      look: look,
      across: across,
      form: form,
      ends: [for (final end in ends) atRealSize(end)],
      onLink: onLink,
      // Its words are selected at rest, in one form.
      selection: both ? null : selection,
      quotes: both ? null : quotes,
    );
    return LinePaint(
      zoom: look.zoom,
      gutter: look.gutter,
      block: (tall: tall, first: stood.first, line: stood.line),
      onTap: onTap,
      onActivate: onActivate,
      onDown: onDown,
      onHold: onHold,
      selects: selection != null,
      cursorEdge: stoodOn ? palette.codeInks.cursorEdge : null,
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
      letsThrough: under != null,
      boxed: row.first,
      plussed: plussed,
      over: over == null ? 0 : overTall / look.zoom,
      gestures: MediaQuery.maybeGestureSettingsOf(context),
      ground: _groundOf(palette) ?? (hovered ? palette.codeInks.hovered : null),
      fadesGround: taken == null,
      band: row.kind == ReviewLineKind.added && taken == null
          ? acceptedBand(palette)
          : null,
      accepted: accepted,
      number: const TextSpan(),
      sign: TextSpan(
        text: sign?.sign ?? '',
        style: TextStyle(
          fontFamily: Fonts.code,
          fontSize: 13,
          color: switch (sign) {
            PageSign.came => palette.positive,
            PageSign.gone => palette.negative,
            PageSign.edited || null => palette.ink3,
          },
        ),
      ),
      style: DefaultTextStyle.of(context).style,
      textScaler: look.scaler,
      edge: switch (edge) {
        final edge? => PixelBorder.of(
          context,
          zoom: look.zoom,
          right: BorderSide(color: edge, width: 2),
        ),
        null => null,
      },
      bar: barred ? palette.ink3 : null,
      light: light,
      faded: faded,
      fading: fading,
      children: [
        atRealSize(
          both
              ? ClipRect(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      FadeTransition(
                        opacity: ReverseAnimation(moving),
                        child: body(look.formOf(row, diff: true)),
                      ),
                      FadeTransition(opacity: moving, child: body(now)),
                    ],
                  ),
                )
              : body(form),
        ),
        if (row.first)
          atRealSize(
            ReviewMarkBox(
              marked: marked,
              front: boxInFront,
              fill: check,
              onMark: onMark,
            ),
          ),
        if (plussed) atRealSize(const NotePlus()),
        ?over,
      ],
    );
  }

  /// The ground across its row: a new note's, or its own where it's gone or new
  /// whole; none for one edited, whose words carry their own, nor for a piece
  /// of a code block or a table that changed in part, which grounds it itself.
  Color? _groundOf(Palette palette) {
    if (taken case final taken?) {
      return notedOver(
        row.stands == PageStands.edited ? ReviewLineKind.context : row.kind,
        palette,
        taken,
      );
    }
    if (row.part.card != null && !look.changesWhole(row)) return null;
    return switch (row.stands) {
      PageStands.gone => removedGround(palette),
      PageStands.came => addedGround(palette),
      PageStands.same || PageStands.edited => null,
    };
  }
}

/// A block's words where they stand in its row ([PageStood]), with what holds
/// them: a list's mark or a task's box before an item's first, a quote's bar,
/// and the ground of a code block or a table, each piece of one its own part of
/// it.
class PageBody extends HookWidget {
  const PageBody({
    super.key,
    required this.row,
    required this.look,
    required this.across,
    required this.form,
    this.ends = const [],
    this.onLink,
    this.selection,
    this.quotes,
    this.under,
    this.heard,
    this.isHeard = true,
  });

  final PageRowDrawn row;
  final PageLook look;
  final double across;
  final PageForm form;
  final List<Widget> ends;

  /// What's drawn under its words, over the ground they stand on, as what's
  /// selected of them where you type.
  final Widget? under;

  /// [ReviewBlockRow.onLink].
  final void Function(CodeSide side, String address)? onLink;

  /// [ReviewBlockRow.selection] and [ReviewBlockRow.quotes].
  final PageSelection? selection;
  final List<List<Stretch>>? quotes;

  /// What it is, as a screen reader says it before its words: one thing by itself,
  /// or each of a table's cells one. None where what holds it says it, as a review's
  /// row; and whether it's heard at all, as it isn't where you type in it, whose
  /// field says it (docs.md, *You type into the page*; A761).
  final PageHeard? heard;
  final bool isHeard;

  @override
  Widget build(BuildContext context) {
    // What a click on each of its links goes to, kept while it's drawn.
    final links = useMemoized(
      () => <(CodeSide, String), TapGestureRecognizer>{},
    );
    useEffect(
      () => () {
        for (final link in links.values) {
          link.dispose();
        }
      },
      [links],
    );
    GestureRecognizer? linkTo(CodeSide side, String address) =>
        onLink == null || !opensOnPage(address)
        ? null
        : (links[(side, address)] ??= TapGestureRecognizer()
            ..onTap = () => onLink?.call(side, address));
    final palette = look.palette;
    final selection = this.selection;
    final selected = useMemoized(() => PageBlockHeld(row, drawnBlockOf(row)), [
      selection,
    ]);
    selected
      ..row = row
      ..drawn = (part: row.part, pieces: _piecesOf(row.part, diff: form.diff));
    useEffect(() {
      selection?.holds(selected);
      return () => selection?.letsGo(selected);
    }, [selection, selected]);
    // Words a note takes while it stands fade in; those of one open already as
    // it's drawn stand marked at once.
    final quotes = this.quotes;
    final began = useRef(quotes != null);
    final quoted = useRef(false);
    if (quotes != null) quoted.value = true;

    // A Mermaid drawing says that it's one, once for all its lines.
    final heard = look.drawsDiagram(row) ? const PageHeard([]) : this.heard;

    /// The text at [at], as words you read: selected, and marked while a note
    /// open is on some of them.
    Widget words(int at, InlineSpan text, SelectionRegistrar? registrar) {
      final drawn = RichText(
        text: text,
        textScaler: look.scaler,
        strutStyle: _Set.of(
          row.part.block.block,
        ).strutAround(pictures: selected.pictures[at].isNotEmpty),
        selectionRegistrar: registrar,
        selectionColor: registrar == null ? null : palette.accentSoft,
      );
      if (registrar == null) return drawn;
      return MouseRegion(
        cursor: SystemMouseCursors.text,
        child: !quoted.value
            ? drawn
            : WordsMarked(
                at: switch (quotes?.elementAtOrNull(at)) {
                  final stretches? when stretches.isNotEmpty => stretches,
                  _ => null,
                },
                comes: !began.value,
                child: drawn,
              ),
      );
    }

    final part = row.part;
    final block = part.block.block;
    final set = _Set.of(block);
    final stood = look.stoodOf(row, across, form);
    // Its pictures are asked for as it's drawn, and theirs stay its own for as
    // long as it is.
    final pictures = look.pictures;
    useEffect(() => pictures?.wants(row), [pictures, pictures?.asksFor(row)]);
    final kept = useRef(const <String, Uint8List>{});
    final had = kept.value;
    final bytes = kept.value = <String, Uint8List>{};
    Uint8List? bytesOf(PageFrame frame) {
      final blob = frame.blob;
      if (blob == null || frame.size == null) return null;
      final its = bytes[blob] ?? had[blob] ?? pictures?.bytesOf(blob);
      if (its != null) bytes[blob] = its;
      return its;
    }

    final texts = stood.lefts.isEmpty
        ? const <TextSpan>[]
        : look._textsOf(
            row,
            form,
            linkTo: linkTo,
            draws: (picture) => _picture(context, picture, bytesOf(picture)),
            says: heard != null,
          );
    selected.pictures = [
      for (final text in texts) _AmongPicture.lettersOf(text),
    ];
    final under = stood.tall - stood.top;
    // Where what it's a piece of starts down its row, and ends: its own foot
    // and head at an end of it, else out to the next piece.
    final (:over, under: past) = PageLook._roomOf(part, set);
    final head = PageLook._beginsAt(block, over);
    final foot = switch (block) {
      MarkdownCodeLine() => past - PageLook.codeOver + (stood.why?.tall ?? 0),
      MarkdownRow() => past - PageLook.cellUnder - PageLook.tableOver,
      _ => past,
    };
    final marks = <Widget>[];
    var inset = 0.0;
    for (final (at, holder) in block.within.indexed) {
      final begins = at >= block.within.length - part.block.begins;
      switch (holder) {
        case MarkdownQuote(:final alert):
          marks.add(
            Positioned(
              left: inset,
              top: part.joins ? 0 : math.max(0, head),
              bottom: part.joined ? 0 : math.max(0, foot),
              width: PageLook.quoteBar,
              child: ColoredBox(
                color: alertTone(alert, palette) ?? palette.line2,
              ),
            ),
          );
          inset += PageLook.quoteIn;
          if (part.block.alert case final kind?) {
            marks.add(
              Positioned(
                left: inset,
                right: 0,
                top: stood.first,
                child: DefaultTextStyle(
                  style: _Set._words.style(palette.ink2),
                  child: AlertHead(kind),
                ),
              ),
            );
          }
        case MarkdownItem(:final number, :final checked):
          if (begins) {
            marks.add(
              Positioned(
                // Room before it for a number of several figures.
                left: inset - PageLook.itemIn,
                top: stood.top,
                width: 2 * PageLook.itemIn,
                child: _mark(palette, stood, number: number, checked: checked),
              ),
            );
          }
          inset += PageLook.itemIn;
      }
    }
    Widget drawn(SelectionRegistrar? registrar) => Stack(
      clipBehavior: Clip.none,
      children: [
        if (stood.card case (:final left, :final width))
          Positioned(
            left: left,
            width: width,
            top: 0,
            bottom: 0,
            child: CustomPaint(
              painter: _CardPiece(
                palette: palette,
                first: !part.joins,
                last: !part.joined,
                top: math.max(0, head) + stood.named,
                foot: math.max(0, foot),
                ringed: block is MarkdownCodeLine,
                own: _pieceGround(palette),
                ownFrom: stood.top - (block is MarkdownRow ? over - head : 0),
                ownTo: block is MarkdownRow
                    ? stood.tall - math.max(0, foot)
                    : stood.top + under - past - (stood.why?.tall ?? 0),
                line: block is MarkdownRow && part.joined ? palette.line : null,
              ),
            ),
          ),
        // What a list's mark, a task's box and an alert's name say is said of what
        // they're of.
        if (this.heard == null)
          ...marks
        else
          Positioned.fill(
            child: ExcludeSemantics(
              child: Stack(clipBehavior: Clip.none, children: marks),
            ),
          ),
        if (stood.diagram case final at?)
          Positioned.fromRect(
            rect: at,
            child: Semantics(
              container: heard != null,
              image: heard == null ? null : true,
              label: heard == null ? null : 'Diagram',
              excludeSemantics: heard != null,
              child: DiagramDrawn(source: look._diagramOf(row)!, onPage: true),
            ),
          ),
        if (stood.why case (:final words, :final tall))
          Positioned(
            left: inset,
            right: 0,
            top: stood.tall - math.max(0, foot) + DiagramWhy.over,
            height: tall - DiagramWhy.over,
            child: Align(
              alignment: Alignment.centerLeft,
              child: DiagramWhy(words),
            ),
          ),
        if (block is MarkdownBreak)
          Positioned(
            left: inset,
            right: ends.isEmpty ? 0 : look._endRoom(form),
            top: stood.tall - PageLook.ruleTall / 2,
            height: 1,
            child: ColoredBox(color: palette.line),
          ),
        // A rule has no words for show diff to stand after.
        if (block is MarkdownBreak && ends.isNotEmpty)
          Positioned(
            right: 0,
            top: stood.top,
            height: stood.line,
            child: Row(children: ends),
          ),
        for (final (:frame, :at) in stood.frames)
          Positioned.fromRect(
            rect: at,
            child: _framed(context, frame, bytesOf(frame), linkTo),
          ),
        if (stood.endsAt case final top? when ends.isNotEmpty)
          Positioned(
            left: inset,
            top: top,
            height: stood.line,
            child: Row(children: ends),
          ),
        if (this.under case final under?) Positioned.fill(child: under),
        for (final (at, text) in texts.indexed)
          if (at < stood.lefts.length)
            Positioned(
              left: stood.lefts[at],
              top: stood.top,
              width: stood.widths[at],
              child: switch (heard) {
                final heard? when block is MarkdownRow => Semantics(
                  container: true,
                  label: heard.kinds.elementAtOrNull(at),
                  child: words(at, text, registrar),
                ),
                _ => words(
                  at,
                  at == texts.length - 1 ? withEnds(text, ends) : text,
                  registrar,
                ),
              },
            ),
      ],
    );
    Widget said(Widget drawn) => switch (heard) {
      _ when !isHeard => ExcludeSemantics(child: drawn),
      final heard? when block is! MarkdownRow => Semantics(
        container: true,
        header: heard.level != null,
        headingLevel: heard.level,
        label: switch (heard.kinds.firstOrNull) {
          final kind? when kind.isNotEmpty => kind,
          _ => null,
        },
        child: drawn,
      ),
      _ => drawn,
    };
    if (selection == null) return said(drawn(null));
    return said(
      SelectionLines(
        held: selected.held,
        row: true,
        keeps: true,
        child: Builder(
          // Its words alone: its number, its name and its buttons are none.
          builder: (context) => SelectionContainer.disabled(
            child: drawn(SelectionContainer.maybeOf(context)),
          ),
        ),
      ),
    );
  }

  /// What [frame]'s picture says of itself: the words its file gives it, as it's
  /// heard in a page you read or type in, else what stands for it.
  String _saidOf(PageFrame frame) =>
      heard == null ? frame.picture.words : pictureHeard(frame.picture.alt);

  /// A picture in its place, in the ground of what went or came where its block
  /// stays; or its name. One that is a link opens what it leads to.
  Widget _framed(
    BuildContext context,
    PageFrame frame,
    Uint8List? bytes,
    GestureRecognizer? Function(CodeSide side, String address) linkTo,
  ) {
    if (frame.size == null && !frame.waits) {
      final set = _Set.of(row.part.block.block);
      return RichText(
        text: look._nameOf(
          frame,
          set,
          faint: row.stands == PageStands.gone,
          linkTo: linkTo,
          said: heard == null ? null : _saidOf(frame),
        ),
        textScaler: look.scaler,
        strutStyle: set.strut,
      );
    }
    return _picture(context, frame, bytes);
  }

  /// [frame]'s picture, drawn from [bytes], in the ground of what went or came
  /// where its words stay. One that is a link opens what it leads to.
  Widget _picture(BuildContext context, PageFrame frame, Uint8List? bytes) {
    final PageFrame(:blob, :size) = frame;
    final picture = ComingPicture(
      of: blob,
      bytes: bytes,
      isSvg: frame.isSvg,
      onFailed: blob == null ? null : () => look.pictures?.cannotDraw(blob),
      // As wide as a page shows any, so that a drag of its pane's edge decodes
      // none again.
      decodeWidth: (PageLook.widest * MediaQuery.devicePixelRatioOf(context))
          .ceil(),
      // Its frame has its shape, but for a photo its file turns.
      fit: BoxFit.contain,
      label: _saidOf(frame),
    );
    final link = frame.picture.link;
    final opens = size != null && onLink != null && opensOnPage(link);
    // One thing to a screen reader: the picture, and that it's a link.
    Widget linked(Widget opening) => heard == null
        ? opening
        : MergeSemantics(child: Semantics(link: true, child: opening));
    return ColoredBox(
      color: !frame.changed || size == null
          ? const Color(0x00000000)
          : frame.side == CodeSide.base
          ? PageLook.wentGround(look.palette)
          : PageLook.cameGround(look.palette),
      child: Padding(
        padding: EdgeInsets.all(
          frame.changed && size != null ? PageLook.pictureRing : 0,
        ),
        child: opens
            ? linked(
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => onLink?.call(frame.side, link!),
                    child: picture,
                  ),
                ),
              )
            : picture,
      ),
    );
  }

  /// The ground of a piece of a code block or a table that changed in part,
  /// over its own (design page 143's `.pre .ad`, `.pre .rm`).
  Color? _pieceGround(Palette palette) {
    if (row.part.card == null || look.changesWhole(row)) return null;
    return switch (row.stands) {
      PageStands.came => palette.positive.withValues(alpha: .16),
      PageStands.gone => palette.negative.withValues(alpha: .13),
      PageStands.same || PageStands.edited => null,
    };
  }

  Widget _mark(
    Palette palette,
    PageStood stood, {
    required int? number,
    required bool? checked,
  }) {
    if (checked != null) {
      return SizedBox(
        height: stood.line,
        child: Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(right: PageLook._taskAfter),
            child: SizedBox.square(
              dimension: PageLook._task,
              child: ChoiceMark(several: true, picked: checked),
            ),
          ),
        ),
      );
    }
    return DefaultTextStyle(
      style: _Set._words.style(palette.ink3),
      child: Align(
        alignment: Alignment.topRight,
        heightFactor: 1,
        child: ListMark(number: number),
      ),
    );
  }
}

/// A piece of a code block's ground, or a table's, down one of its rows: its
/// corners round at the block's own head and foot, from [top] and to [foot]
/// over its row's end; [own], the ground of a line that went or came, from
/// [ownFrom] to [ownTo]; and the [line] under a table's row.
class _CardPiece extends CustomPainter {
  const _CardPiece({
    required this.palette,
    required this.first,
    required this.last,
    required this.top,
    required this.foot,
    required this.ringed,
    required this.own,
    required this.ownFrom,
    required this.ownTo,
    required this.line,
  });

  final Palette palette;
  final bool first;
  final bool last;
  final double top;
  final double foot;
  final bool ringed;
  final Color? own;
  final double ownFrom;
  final double ownTo;
  final Color? line;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(
      0,
      first ? top : 0,
      size.width,
      size.height - (last ? foot : 0),
    );
    RRect cut(Rect rect, double radius) => RRect.fromRectAndCorners(
      rect,
      topLeft: Radius.circular(first ? radius : 0),
      topRight: Radius.circular(first ? radius : 0),
      bottomLeft: Radius.circular(last ? radius : 0),
      bottomRight: Radius.circular(last ? radius : 0),
    );
    final whole = cut(rect, Radii.card);
    canvas.drawRRect(whole, Paint()..color = palette.surface);
    if (own case final own?) {
      canvas
        ..save()
        ..clipRRect(whole)
        ..drawRect(
          Rect.fromLTRB(0, ownFrom, size.width, ownTo),
          Paint()..color = own,
        )
        ..restore();
    }
    if (ringed) {
      final inside = Rect.fromLTRB(
        rect.left + 1,
        rect.top + (first ? 1 : 0),
        rect.right - 1,
        rect.bottom - (last ? 1 : 0),
      );
      canvas.drawDRRect(
        whole,
        cut(inside, Radii.card - 1),
        Paint()..color = palette.line,
      );
    }
    if (line case final line?) {
      canvas.drawRect(
        Rect.fromLTRB(
          PageLook.tableBeside,
          size.height - 1,
          size.width - PageLook.tableBeside,
          size.height,
        ),
        Paint()..color = line,
      );
    }
  }

  @override
  bool shouldRepaint(_CardPiece old) =>
      !identical(old.palette, palette) ||
      old.first != first ||
      old.last != last ||
      old.top != top ||
      old.foot != foot ||
      old.ringed != ringed ||
      old.own != own ||
      old.ownFrom != ownFrom ||
      old.ownTo != ownTo ||
      old.line != line;
}
