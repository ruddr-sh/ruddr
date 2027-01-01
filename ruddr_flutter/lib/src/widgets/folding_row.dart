import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show precisionErrorTolerance, setEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// What a [FoldingRow] folded into its more, as it last laid out, for the
/// more's menu to hold when it opens, as a narrow head's ⋯ reads what its
/// sites folded into it.
class RowFolds {
  /// The places of what folded ([Folds.at]).
  Set<int> folded = const {};

  /// Whether each stood whole, its words with it, as it last laid out,
  /// for what stands beside the row to give way before it does.
  bool whole = true;

  /// How wide the row stands with each whole, and with each at its least,
  /// its words folded to its icon, nothing in its more, as it last laid
  /// out: what stands beside it gives way to the one or to the other
  /// (L452).
  double most = 0;
  double least = 0;
}

/// A row of tools [spacing] apart, as the room it's given has them
/// (live.md, the narrow panel; page-bar/p1 A): each whole, its words with
/// it, where they all fit; else each at its least, its words folded to
/// leave its icon, as [WholeOrNone] and [WholeOrElse] fold them; else those
/// that fold ([Folds.at]) go into its more ([Folds.more]), the first to
/// fold first, until the rest fit beside the more, which stands only then,
/// or while [moreStands], as when the more holds what its head folded into
/// it too. Past that, it's cut at its end. What folded isn't drawn,
/// touched or read, and [folds] says which; as that changes, it tells
/// [onFolds], after the frame, as for its more to mark what it holds.
class FoldingRow extends MultiChildRenderObjectWidget {
  const FoldingRow({
    super.key,
    required this.folds,
    this.spacing = gap,
    this.moreStands = false,
    this.onFolds,
    required super.children,
  });

  final RowFolds folds;
  final double spacing;

  /// The room between them, unless given.
  static const gap = 8.0;
  final ValueChanged<Set<int>>? onFolds;

  /// Whether its more stands whatever folds into it from the row.
  final bool moreStands;

  @override
  MultiChildRenderObjectElement createElement() => _FoldingRowElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFoldingRow(folds, spacing, moreStands)..onFolds = onFolds;

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderFoldingRow)
        ..folds = folds
        ..spacing = spacing
        ..moreStands = moreStands
        ..onFolds = onFolds;
}

/// A [FoldingRow]'s element: what folded, and its more while nothing
/// does, stand offstage, as an overlay's hidden entries do, so what looks
/// for what stands finds only what does.
class _FoldingRowElement extends MultiChildRenderObjectElement {
  _FoldingRowElement(FoldingRow super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    for (final child in children) {
      final box = child.renderObject;
      if (box is! RenderBox || box.parentData is! _RowPlace) {
        visitor(child);
      } else if ((box.parentData! as _RowPlace).shown) {
        visitor(child);
      }
    }
  }
}

/// A child of a [FoldingRow]: one that folds into its more, the [at]th to
/// fold, 1 first; or its more; and whether it stands [joined] to the one
/// before it, the room between them its own, as one that opens in place
/// carries it.
class Folds extends ParentDataWidget<_RowPlace> {
  const Folds({super.key, this.at, this.joined = false, required super.child})
    : more = false;

  const Folds.more({super.key, required super.child})
    : at = null,
      joined = false,
      more = true;

  final int? at;
  final bool joined;
  final bool more;

  @override
  void applyParentData(RenderObject renderObject) {
    final place = renderObject.parentData! as _RowPlace;
    if (place.at == at && place.joined == joined && place.more == more) {
      return;
    }
    place
      ..at = at
      ..joined = joined
      ..more = more;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => FoldingRow;
}

/// Where a [FoldingRow]'s child stands: its [Folds], and whether it shows.
class _RowPlace extends ContainerBoxParentData<RenderBox> {
  int? at;
  bool joined = false;
  bool more = false;
  bool shown = true;
}

class _RenderFoldingRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RowPlace>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RowPlace> {
  _RenderFoldingRow(this._folds, this._spacing, this._moreStands);

  ValueChanged<Set<int>>? onFolds;

  /// What folded as it last told [onFolds].
  Set<int> _told = const {};

  RowFolds _folds;
  set folds(RowFolds folds) {
    if (identical(folds, _folds)) return;
    _folds = folds;
    markNeedsLayout();
  }

  double _spacing;
  set spacing(double spacing) {
    if (spacing == _spacing) return;
    _spacing = spacing;
    markNeedsLayout();
  }

  bool _moreStands;
  set moreStands(bool stands) {
    if (stands == _moreStands) return;
    _moreStands = stands;
    markNeedsLayout();
  }

  /// Whether its children stand past its end.
  var _cut = false;
  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RowPlace) child.parentData = _RowPlace();
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  Iterable<RenderBox> get _children sync* {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      yield child;
    }
  }

  static _RowPlace _placeOf(RenderBox child) => child.parentData! as _RowPlace;

  /// How wide the children [shows] keeps stand in a row, each [widthOf],
  /// [_spacing] apart: one with no width, as Send notes while none wait,
  /// stands nowhere, and takes no room before it.
  double _rowOf(
    double Function(RenderBox child) widthOf,
    bool Function(_RowPlace place) shows,
  ) {
    var x = 0.0;
    var first = true;
    for (final child in _children) {
      final place = _placeOf(child);
      if (!shows(place)) continue;
      final width = widthOf(child);
      if (width <= 0) continue;
      if (!first && !place.joined) x += _spacing;
      x += width;
      first = false;
    }
    return x;
  }

  /// Whether [place] shows with [folded] in the more.
  bool _showsWith(_RowPlace place, Set<int> folded) => place.more
      ? _moreStands || folded.isNotEmpty
      : !folded.contains(place.at);

  @override
  double computeMinIntrinsicWidth(double height) => _rowOf(
    (child) => _placeOf(child).more
        ? child.getMaxIntrinsicWidth(height)
        : child.getMinIntrinsicWidth(height),
    (place) => place.more || place.at == null,
  );

  @override
  double computeMaxIntrinsicWidth(double height) => _rowOf(
    (child) => child.getMaxIntrinsicWidth(height),
    (place) => _moreStands || !place.more,
  );

  @override
  double computeMinIntrinsicHeight(double width) => _children.fold(
    0.0,
    (most, child) => math.max(most, child.getMinIntrinsicHeight(width)),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => _children.fold(
    0.0,
    (most, child) => math.max(most, child.getMaxIntrinsicHeight(width)),
  );

  /// What folds into the more in [constraints]' room, and whether each
  /// that stands is whole: the first to fold first, while the rest at their
  /// least don't fit beside the more.
  ({Set<int> folded, bool whole}) _foldsIn(BoxConstraints constraints) {
    final height = constraints.maxHeight;
    final room = constraints.maxWidth + precisionErrorTolerance;
    double most(RenderBox child) => child.getMaxIntrinsicWidth(height);
    double least(RenderBox child) => child.getMinIntrinsicWidth(height);
    if (_rowOf(most, (place) => _showsWith(place, const {})) <= room) {
      return (folded: const {}, whole: true);
    }
    final folding = [
      for (final child in _children)
        if (_placeOf(child).at != null && least(child) > 0) child,
    ]..sort((a, b) => _placeOf(a).at!.compareTo(_placeOf(b).at!));
    var folded = <int>{};
    for (final child in folding) {
      final kept = folded;
      if (_rowOf(least, (place) => _showsWith(place, kept)) <= room) break;
      folded = {...folded, _placeOf(child).at!};
    }
    return (folded: folded, whole: false);
  }

  /// What [child] is given in [constraints]' room: its most while all stand
  /// [whole] or it's the more, else its least.
  BoxConstraints _givenTo(
    RenderBox child,
    BoxConstraints constraints, {
    required bool whole,
  }) {
    final height = constraints.maxHeight;
    return BoxConstraints(
      maxWidth: _placeOf(child).more || whole
          ? child.getMaxIntrinsicWidth(height)
          : child.getMinIntrinsicWidth(height),
      maxHeight: height,
    );
  }

  /// How wide and tall the children that stand are, each [sizeOf] in what
  /// it's given, [spacing] apart.
  Size _rowSize(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints given) sizeOf,
  ) {
    final (:folded, :whole) = _foldsIn(constraints);
    var x = 0.0;
    var tallest = 0.0;
    var first = true;
    for (final child in _children) {
      final place = _placeOf(child);
      final size = sizeOf(child, _givenTo(child, constraints, whole: whole));
      if (!_showsWith(place, folded) || size.width <= 0) continue;
      if (!first && !place.joined) x += _spacing;
      x += size.width;
      tallest = math.max(tallest, size.height);
      first = false;
    }
    return Size(x, tallest);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _rowSize(constraints, (child, given) => child.getDryLayout(given)),
  );

  @override
  void performLayout() {
    final (:folded, :whole) = _foldsIn(constraints);
    final height = constraints.maxHeight;
    bool nothingFolded(_RowPlace place) => _showsWith(place, const {});
    _folds
      ..folded = folded
      ..whole = whole
      ..most = _rowOf(
        (child) => child.getMaxIntrinsicWidth(height),
        nothingFolded,
      )
      ..least = _rowOf(
        (child) => child.getMinIntrinsicWidth(height),
        nothingFolded,
      );
    if (!setEquals(folded, _told)) {
      _told = folded;
      if (onFolds case final told?) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (attached && identical(_told, folded)) told(folded);
        });
      }
    }
    final row = _rowSize(constraints, (child, given) {
      child.layout(given, parentUsesSize: true);
      return child.size;
    });
    size = constraints.constrain(row);
    var x = 0.0;
    var first = true;
    for (final child in _children) {
      final place = _placeOf(child)
        ..shown = _showsWith(_placeOf(child), folded);
      if (!place.shown) continue;
      if (child.size.width <= 0) {
        place.offset = Offset(x, (size.height - child.size.height) / 2);
        continue;
      }
      if (!first && !place.joined) x += _spacing;
      place.offset = Offset(x, (size.height - child.size.height) / 2);
      x += child.size.width;
      first = false;
    }
    _cut = row.width > size.width + precisionErrorTolerance;
  }

  void _paintShown(PaintingContext context, Offset offset) {
    for (final child in _children) {
      final place = _placeOf(child);
      if (place.shown) context.paintChild(child, place.offset + offset);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_cut) {
      _clip.layer = null;
      _paintShown(context, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      _paintShown,
      oldLayer: _clip.layer,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (var child = lastChild; child != null; child = childBefore(child)) {
      final place = _placeOf(child);
      if (!place.shown) continue;
      final hit = result.addWithPaintOffset(
        offset: place.offset,
        position: position,
        hitTest: (result, transformed) =>
            child!.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final child in _children) {
      if (_placeOf(child).shown) visitor(child);
    }
  }
}
