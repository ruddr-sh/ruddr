import 'dart:ui' show FlutterView;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:positioned_sliver_list/positioned_sliver_list.dart';

import '../theme/form_factor.dart';

/// A line of a thread's, by the words it starts with, so that it's found
/// again once the thread is as wide as the phone turned leaves it, and in a
/// reply that gained words meanwhile, which come at its end: the [among]th of
/// its piece's texts that start with [words], up to the line's end, the line
/// that holds the character at [at], [down] from the view's top; and its
/// piece, by its [key], whose foot stood [foot] up from the view's.
typedef TurnedLine = ({
  String key,
  String words,
  int among,
  int at,
  double down,
  double foot,
});

/// Keeps the line you read where it stands as the phone is turned, and as
/// it's turned back (L657): the first line whole in sight, under the
/// thread's fade. Whatever changes the window's width in the phone's layout
/// does the same, as a split view or a narrow window you resize: what you
/// read stays. At the chat's foot, the foot stays, as ever.
///
/// The thread's list keeps the piece at its view's foot where it stands,
/// which near the chat's start leaves nothing to scroll once the lines are
/// longer: the view stood at the top, turned back too. So, as the window
/// tells its new size, before anything is laid out at it, this reads the
/// line where it stands, and has the thread build ([onTurned]), which brings
/// its list to the line in that frame ([lands]), as it does to every place
/// it keeps, one of them a frame. It keeps to that line, not to the one it
/// became part of, until you scroll it away: a line that starts at another
/// word as the text is wider would move your place at each turn.
class KeepsLine with WidgetsBindingObserver {
  KeepsLine({
    required this.context,
    required this.window,
    required this.list,
    required this.view,
    required this.under,
    required this.atFoot,
    required this.keyAt,
    required this.onTurned,
  }) : _stood = _sizeOf(window);

  final BuildContext context;
  final FlutterView window;
  final ListController list;

  /// The thread's view, as it was last laid out; null before it is.
  final RenderAbstractViewport? Function() view;

  /// How far down its top fades.
  final double under;

  final bool Function() atFoot;

  /// The key of the piece the list laid out at a place; null for none.
  final String? Function(int place) keyAt;

  /// Has the thread build in the frame to come, which takes the line.
  final VoidCallback onTurned;

  /// The window's size and the room its bars take at its sides, which turning
  /// changes and the keyboard doesn't, as they last stood.
  (Size, double, double) _stood;
  static (Size, double, double) _sizeOf(FlutterView window) =>
      (window.physicalSize, window.viewPadding.left, window.viewPadding.right);

  /// The line to land in the frame to come: the phone tells its size and its
  /// bars one after another, before it.
  TurnedLine? _due;

  /// The line it kept last, and where it then stood, as near as the thread
  /// had room for.
  (TurnedLine, double)? _kept;

  @override
  void didChangeMetrics() {
    if (!context.mounted) return;
    final size = _sizeOf(window);
    if (size == _stood) return;
    _stood = size;
    if (FormFactor.of(context) != FormFactor.phone || !list.isAttached) return;
    _due ??= _lineKept() ?? (atFoot() ? null : _firstLine());
    if (_due != null) onTurned();
  }

  /// The line to land in the frame being built, once; null for none.
  TurnedLine? take() {
    final due = _due;
    _due = null;
    return due;
  }

  /// Brings the list to [line] in the frame being built, its piece at
  /// [place] now. Where the piece no longer has the line's words, its foot
  /// stays where it stood, as the list keeps the piece at its view's foot.
  void lands(TurnedLine line, int place) {
    _kept = null;
    list
        .jumpToIndex(
          place,
          alignment: 1,
          offset: -line.down,
          targetRectResolver: (_, piece) => Rect.fromLTWH(
            0,
            _topIn(piece, line) ??
                line.down +
                    line.foot +
                    piece.size.height -
                    (list.scrollPosition?.viewportDimension ?? 0),
            0,
            0,
          ),
        )
        .ignore();
    WidgetsBinding.instance.addPostFrameCallback((_) => _landed(line));
  }

  /// [line] is laid out where it stood. The list lands it past the thread's
  /// end where there's less than a view on that side of it, as over the
  /// chat's first line, longer now: the thread goes back to its end.
  void _landed(TurnedLine line) {
    final stands = _standsNow(line);
    var past = 0.0;
    if (list.scrollPosition case final scroll?
        when scroll.hasContentDimensions) {
      past =
          scroll.pixels -
          scroll.pixels.clamp(scroll.minScrollExtent, scroll.maxScrollExtent);
      if (past != 0) scroll.jumpTo(scroll.pixels - past);
    }
    _kept = stands == null ? null : (line, stands - past);
  }

  /// The line it kept, where it still stands as it left it.
  TurnedLine? _lineKept() => switch (_kept) {
    (final line, final stands)
        when ((_standsNow(line) ?? double.infinity) - stands).abs() < 1 =>
      line,
    _ => null,
  };

  /// How far down the view [line] stands, where it's laid out.
  double? _standsNow(TurnedLine line) {
    final view = _view;
    if (view == null) return null;
    for (final (place, piece) in _pieces(view)) {
      if (keyAt(place) != line.key) continue;
      final top = _topIn(piece, line);
      if (top == null) return null;
      return MatrixUtils.transformPoint(
        piece.getTransformTo(view),
        Offset(0, top),
      ).dy;
    }
    return null;
  }

  RenderBox? get _view => switch (view()) {
    final RenderBox view when view.attached && view.hasSize => view,
    _ => null,
  };

  /// The first line whole in sight.
  TurnedLine? _firstLine() {
    final view = _view;
    if (view == null) return null;
    TurnedLine? first;
    for (final (place, piece) in _pieces(view)) {
      final key = keyAt(place);
      if (key == null) continue;
      final texts = _textsIn(piece);
      for (final (index, text) in texts.indexed) {
        final top = MatrixUtils.transformPoint(
          text.getTransformTo(view),
          Offset.zero,
        ).dy;
        final at = _firstUnder(text, under - top);
        if (at == null) continue;
        final down = top + _topOf(text, at);
        if (down + _tallOf(text, at) > view.size.height) continue;
        if (first != null && down >= first.down) continue;
        final words = text.text.toPlainText().substring(0, _endOf(text, at));
        first = (
          key: key,
          words: words,
          among: texts.take(index).where((each) => _starts(each, words)).length,
          at: at,
          down: down,
          foot:
              view.size.height -
              MatrixUtils.transformPoint(
                piece.getTransformTo(view),
                Offset(0, piece.size.height),
              ).dy,
        );
      }
    }
    return first;
  }

  /// The pieces the list in [view] has laid out, each at its place.
  static Iterable<(int, RenderBox)> _pieces(RenderBox view) sync* {
    RenderSliverMultiBoxAdaptor? pieces;
    void visit(RenderObject object) {
      if (object is RenderSliverMultiBoxAdaptor) {
        pieces = object;
      } else if (pieces == null && object is RenderSliver) {
        object.visitChildren(visit);
      }
    }

    view.visitChildren(visit);
    for (
      var piece = pieces?.firstChild;
      piece != null;
      piece = pieces!.childAfter(piece)
    ) {
      if (piece.hasSize) yield (pieces!.indexOf(piece), piece);
    }
  }

  /// The texts that show in [piece], in its order: none folded away.
  static List<RenderParagraph> _textsIn(RenderBox piece) {
    final texts = <RenderParagraph>[];
    void visit(RenderObject object) {
      if (object case RenderBox(
        :final hasSize,
        :final size,
      ) when !hasSize || size.isEmpty) {
        return;
      }
      if (object is RenderParagraph) texts.add(object);
      object.visitChildrenForSemantics(visit);
    }

    visit(piece);
    return texts;
  }

  /// How far down [piece] the line of its that holds [line]'s first
  /// character stands; null where none of its texts starts with its words
  /// any more.
  static double? _topIn(RenderBox piece, TurnedLine line) {
    final found = _textsIn(
      piece,
    ).where((text) => _starts(text, line.words)).skip(line.among).firstOrNull;
    if (found == null) return null;
    return MatrixUtils.transformPoint(
      found.getTransformTo(piece),
      Offset(0, _topOf(found, line.at)),
    ).dy;
  }

  static bool _starts(RenderParagraph text, String words) =>
      text.text.toPlainText().startsWith(words);

  /// Where [text]'s line that holds the character at [at] ends.
  static int _endOf(RenderParagraph text, int at) => text
      .getPositionForOffset(
        Offset(text.size.width, _topOf(text, at) + _tallOf(text, at) / 2),
      )
      .offset;

  /// The first character of [text]'s first line that starts at [from] or
  /// under it; null for none.
  static int? _firstUnder(RenderParagraph text, double from) {
    var y = from < 0 ? 0.0 : from;
    while (y < text.size.height) {
      final at = text.getPositionForOffset(Offset(0, y + .5)).offset;
      final top = _topOf(text, at);
      if (top >= from - .5) return at;
      final next = top + _tallOf(text, at);
      if (next <= y) return null;
      y = next;
    }
    return null;
  }

  static double _topOf(RenderParagraph text, int at) =>
      text.getOffsetForCaret(TextPosition(offset: at), Rect.zero).dy;

  static double _tallOf(RenderParagraph text, int at) =>
      text.getFullHeightForCaret(TextPosition(offset: at));
}
