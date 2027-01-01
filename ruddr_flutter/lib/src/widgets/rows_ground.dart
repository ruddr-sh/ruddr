import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

/// What the rows of a list stand on, painted once for all of them, under them
/// (A802): the ground of those that follow each other on one colour is one
/// rectangle, a code block or a table one box, and a bar, a ring, a guide or
/// what's selected one shape, however many rows it runs over (A803).
///
/// Each row is a layer of its own, and the engine moves a layer to a whole pixel
/// of the screen. So where a row ends between two pixels, its own ground and the
/// next one's each cover a part of the pixel between them, and what's behind them
/// shows through as a line. Here two rows meet at one number, in one picture, and
/// an edge is a pixel's own.
class RowsGround {
  final _grounds = <_Ground>[];
  final _cards = <_Card>[];
  final _selected = <Color, Path>{};
  final _strips = <_Strip>[];

  /// The last strip laid at each place across, by the thousandth of a point.
  final _lastAt = <int, _Strip>{};

  bool get isEmpty =>
      _grounds.isEmpty &&
      _cards.isEmpty &&
      _selected.isEmpty &&
      _strips.isEmpty;

  /// How far apart two rows are that meet, at most: what a sum of their places
  /// rounds to.
  static const _rounds = 1e-3;

  /// [at] from where the one [over] it ends, where they meet.
  static Rect _under(Rect? over, Rect at) =>
      over != null && (over.bottom - at.top).abs() < _rounds
      ? Rect.fromLTRB(at.left, over.bottom, at.right, at.bottom)
      : at;

  /// Lays a row's ground in [color] at [at], cut to its [corners], under the ones
  /// laid before it.
  void lay(Rect at, Color color, {BorderRadius corners = BorderRadius.zero}) {
    final over = _grounds.lastOrNull;
    final ground = _Ground(_under(over?.at, at), color, corners);
    if (over != null && over.goesOnIn(ground)) {
      _grounds.last = _Ground(
        over.at.expandToInclude(ground.at),
        color,
        BorderRadius.only(
          topLeft: over.corners.topLeft,
          topRight: over.corners.topRight,
          bottomLeft: corners.bottomLeft,
          bottomRight: corners.bottomRight,
        ),
      );
    } else {
      _grounds.add(ground);
    }
  }

  /// Lays [piece], a row's part of a code block or a table, where its row stands
  /// at [row], from its words' edge, [zoom] times its size, with [opacity] of its
  /// light.
  void layCard(
    CardPiece piece,
    Rect row, {
    double zoom = 1,
    double opacity = 1,
  }) {
    final over = _cards.lastOrNull;
    final at = _under(
      over?.at,
      Rect.fromLTRB(
        row.left + piece.left * zoom,
        row.top + (piece.first ? piece.top * zoom : 0),
        row.left + (piece.left + piece.width) * zoom,
        row.bottom - (piece.last ? piece.foot * zoom : 0),
      ),
    );
    final _Card card;
    if (over != null && over.goesOnIn(piece, at, zoom, opacity)) {
      card = over
        ..at = over.at.expandToInclude(at)
        ..last = piece.last;
    } else {
      _cards.add(card = _Card(piece, at, zoom, opacity));
    }
    if (piece.own case final own?) {
      final ground = Rect.fromLTRB(
        at.left,
        piece.ownFrom <= 0 ? at.top : row.top + piece.ownFrom * zoom,
        at.right,
        piece.ownTo * zoom >= row.height - _rounds
            ? at.bottom
            : row.top + piece.ownTo * zoom,
      );
      card.own.lay(ground, fadedTo(own, opacity));
    }
  }

  /// Lays [at], what's selected of a row, in [color], over the grounds and the
  /// boxes: one shape with what's selected of the rows about it.
  void laySelected(Rect at, Color color) =>
      (_selected[color] ??= Path()).addRect(at);

  /// Lays a strip down a row at [at], in [color], over all of those: a bar, a ring
  /// or a guide, one with the strip over it that it goes on from. With [sharp],
  /// its edges are a pixel's own.
  void layStrip(Rect at, Color color, {bool sharp = false}) {
    final place = (at.left * 1000).round();
    final over = _lastAt[place];
    if (over != null &&
        over.color == color &&
        over.sharp == sharp &&
        (over.at.right - at.right).abs() < _rounds &&
        (over.at.bottom - at.top).abs() < _rounds) {
      over.at = Rect.fromLTRB(
        over.at.left,
        over.at.top,
        over.at.right,
        at.bottom,
      );
      return;
    }
    _strips.add(_lastAt[place] = _Strip(at, color, sharp: sharp));
  }

  /// Lays [pieces], what a row stands on, where its row stands at [row], from its
  /// words' edge, [zoom] times its size, with [opacity] of its light.
  void layPieces(
    RowPieces pieces,
    Rect row, {
    double zoom = 1,
    double opacity = 1,
  }) {
    if (pieces.card case final card?) {
      layCard(card, row, zoom: zoom, opacity: opacity);
    }
    for (final bar in pieces.bars) {
      layStrip(
        Rect.fromLTRB(
          row.left + bar.left * zoom,
          row.top + bar.top * zoom,
          row.left + (bar.left + bar.width) * zoom,
          row.bottom - bar.foot * zoom,
        ),
        fadedTo(bar.color, opacity),
      );
    }
  }

  /// [color] with [opacity] of its own.
  static Color fadedTo(Color color, double opacity) =>
      opacity >= 1 ? color : color.withValues(alpha: color.a * opacity);

  void paint(Canvas canvas) {
    for (final ground in _grounds) {
      ground.paint(canvas);
    }
    for (final card in _cards) {
      card.paint(canvas);
    }
    for (final MapEntry(key: color, value: shape) in _selected.entries) {
      canvas.drawPath(shape, Paint()..color = color);
    }
    // A bar stands over a ring where they meet, whichever began first.
    for (final sharp in const [true, false]) {
      for (final strip in _strips) {
        if (strip.sharp != sharp) continue;
        canvas.drawRect(
          strip.at,
          Paint()
            ..color = strip.color
            ..isAntiAlias = !sharp,
        );
      }
    }
  }
}

/// A bar, a ring's side or a guide as it's laid, down the rows it runs over.
class _Strip {
  _Strip(this.at, this.color, {required this.sharp});

  Rect at;
  final Color color;
  final bool sharp;
}

/// What a row of a page stands on, that goes on into the ones about it: its part of
/// the box of a code block or a table, its [card]; and of the bar of each quote
/// it's in, its [bars].
@immutable
class RowPieces {
  const RowPieces({this.card, this.bars = const []});

  final CardPiece? card;
  final List<BarPiece> bars;

  @override
  bool operator ==(Object other) =>
      other is RowPieces && other.card == card && listEquals(other.bars, bars);

  @override
  int get hashCode => Object.hash(card, Object.hashAll(bars));
}

/// A part of a quote's bar, in its row's own pixels: [left] in from its words'
/// edge, [width] wide, from [top] down its row to [foot] over its end.
typedef BarPiece = ({
  double left,
  double width,
  double top,
  double foot,
  Color color,
});

/// A list that paints what its rows stand on, once under them all: each
/// [RowGrounds] in it tells it as what it lays changes.
abstract interface class LaysGrounds implements RenderObject {
  void groundMoved();
}

/// A row of a list that [LaysGrounds]: while it [holdsStill], what stands on it is
/// its list's to paint; as it moves, its own.
abstract interface class HoldsGround implements RenderBox {
  /// What's laid under what it holds.
  Set<RenderRowGrounds> get grounds;
  bool get holdsStill;
}

/// What a row of a page stands on, [pieces], down the whole of it: painted by the
/// list it's in, once for all its rows ([LaysGrounds]); by itself out of one, and
/// as its row moves.
class RowGrounds extends LeafRenderObjectWidget {
  const RowGrounds(this.pieces, {super.key});

  final RowPieces pieces;

  @override
  RenderRowGrounds createRenderObject(BuildContext context) =>
      RenderRowGrounds(pieces);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderRowGrounds renderObject,
  ) => renderObject.pieces = pieces;
}

class RenderRowGrounds extends RenderBox {
  RenderRowGrounds(this._pieces);

  RowPieces _pieces;
  set pieces(RowPieces value) {
    if (value == _pieces) return;
    _pieces = value;
    moved();
  }

  HoldsGround? _row;
  LaysGrounds? _list;

  /// It's its list's to paint now, or no longer, or changed.
  void moved() {
    markNeedsPaint();
    _list?.groundMoved();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    HoldsGround? row;
    for (RenderObject? up = parent; up != null; up = up.parent) {
      if (up is HoldsGround) row = up;
      if (up is! LaysGrounds) continue;
      if (row == null) return;
      _row = row..grounds.add(this);
      _list = up..groundMoved();
      return;
    }
  }

  @override
  void detach() {
    _row?.grounds.remove(this);
    if (_list case final list? when list.attached) list.groundMoved();
    _row = null;
    _list = null;
    super.detach();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() => size = constraints.biggest;

  /// Lays it on [ground], its row at [row].
  void lay(RowsGround ground, Offset row) {
    var at = row;
    for (RenderObject up = this; up != _row; up = up.parent!) {
      if (up.parentData case BoxParentData(:final offset)) at += offset;
    }
    ground.layPieces(_pieces, at & size);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_row?.holdsStill ?? false) return;
    (RowsGround()..layPieces(_pieces, offset & size)).paint(context.canvas);
  }
}

/// A part of a code block's box, or a table's, down one of its rows, in the row's
/// own pixels: [left] in from its words' edge, [width] wide; its corners round
/// where it's its [first] or its [last], from [top] down its row and to [foot]
/// over its end; [ring], the line round it; and [own], the ground of a line of it
/// that went or came, from [ownFrom] to [ownTo].
@immutable
class CardPiece {
  const CardPiece({
    required this.left,
    required this.width,
    required this.first,
    required this.last,
    required this.top,
    required this.foot,
    required this.ground,
    required this.ring,
    required this.own,
    required this.ownFrom,
    required this.ownTo,
  });

  final double left;
  final double width;
  final bool first;
  final bool last;
  final double top;
  final double foot;
  final Color ground;
  final Color? ring;
  final Color? own;
  final double ownFrom;
  final double ownTo;

  @override
  bool operator ==(Object other) =>
      other is CardPiece &&
      other.left == left &&
      other.width == width &&
      other.first == first &&
      other.last == last &&
      other.top == top &&
      other.foot == foot &&
      other.ground == ground &&
      other.ring == ring &&
      other.own == own &&
      other.ownFrom == ownFrom &&
      other.ownTo == ownTo;

  @override
  int get hashCode => Object.hash(
    left,
    width,
    first,
    last,
    top,
    foot,
    ground,
    ring,
    own,
    ownFrom,
    ownTo,
  );
}

/// A ground as it's laid, as tall as the rows that stand on it.
class _Ground {
  const _Ground(this.at, this.color, this.corners);

  final Rect at;
  final Color color;
  final BorderRadius corners;

  bool get _isOpenOver =>
      corners.topLeft == Radius.zero && corners.topRight == Radius.zero;
  bool get _isOpenUnder =>
      corners.bottomLeft == Radius.zero && corners.bottomRight == Radius.zero;

  /// Whether [next] is this one going on, under it.
  bool goesOnIn(_Ground next) =>
      next.color == color &&
      next.at.top == at.bottom &&
      next.at.left == at.left &&
      next.at.right == at.right &&
      _isOpenUnder &&
      next._isOpenOver;

  void paint(Canvas canvas) {
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;
    if (_isOpenOver && _isOpenUnder) {
      canvas.drawRect(at, paint);
      return;
    }
    // Its corners alone are smooth: an edge where another one meets it is a
    // pixel's own, so the cut goes on past it.
    canvas
      ..save()
      ..clipRRect(
        corners.toRRect(
          Rect.fromLTRB(
            at.left,
            at.top - (_isOpenOver ? 1 : 0),
            at.right,
            at.bottom + (_isOpenUnder ? 1 : 0),
          ),
        ),
      )
      ..drawRect(at, paint)
      ..restore();
  }
}

/// A code block's box, or a table's, as far as the rows laid of it go.
class _Card {
  _Card(this.piece, this.at, this.zoom, this.opacity) : last = piece.last;

  /// Its first piece laid.
  final CardPiece piece;
  final double zoom;
  final double opacity;

  Rect at;
  bool last;

  /// The grounds of its lines that went or came.
  final own = RowsGround();

  /// Whether [next], at [at], is this one going on, under it.
  bool goesOnIn(CardPiece next, Rect at, double zoom, double opacity) =>
      !last &&
      !next.first &&
      next.ground == piece.ground &&
      next.ring == piece.ring &&
      zoom == this.zoom &&
      opacity == this.opacity &&
      at.top == this.at.bottom &&
      at.left == this.at.left &&
      at.right == this.at.right;

  void paint(Canvas canvas) {
    final radius = Radii.card * zoom;
    final first = piece.first;
    RRect cut(Rect rect, double radius) => RRect.fromRectAndCorners(
      rect,
      topLeft: Radius.circular(first ? radius : 0),
      topRight: Radius.circular(first ? radius : 0),
      bottomLeft: Radius.circular(last ? radius : 0),
      bottomRight: Radius.circular(last ? radius : 0),
    );
    // Where it goes on out of what's laid, it's cut at a pixel's own edge.
    final isWhole = first && last;
    final drawn = isWhole
        ? at
        : Rect.fromLTRB(
            at.left,
            at.top - (first ? 0 : 1),
            at.right,
            at.bottom + (last ? 0 : 1),
          );
    if (!isWhole) {
      canvas
        ..save()
        ..clipRect(
          Rect.fromLTRB(
            at.left - 1,
            at.top - (first ? 1 : 0),
            at.right + 1,
            at.bottom + (last ? 1 : 0),
          ),
          doAntiAlias: false,
        );
    }
    final whole = cut(drawn, radius);
    canvas.drawRRect(
      whole,
      Paint()..color = RowsGround.fadedTo(piece.ground, opacity),
    );
    if (!own.isEmpty) {
      canvas
        ..save()
        ..clipRRect(whole);
      own.paint(canvas);
      canvas.restore();
    }
    if (piece.ring case final ring?) {
      final inside = Rect.fromLTRB(
        drawn.left + zoom,
        drawn.top + (first ? zoom : 0),
        drawn.right - zoom,
        drawn.bottom - (last ? zoom : 0),
      );
      canvas.drawDRRect(
        whole,
        cut(inside, radius - zoom),
        Paint()..color = RowsGround.fadedTo(ring, opacity),
      );
    }
    if (!isWhole) canvas.restore();
  }
}
