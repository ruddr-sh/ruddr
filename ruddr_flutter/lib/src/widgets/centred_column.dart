import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'whole_pixels.dart';

/// [sliver], in one column down its scroll view, as wide as [column] at
/// the most and centred across it, with [padding] around it, its sides at
/// the least where the scroll view is narrower than the column and those
/// sides (app.css's `.thread`). The column starts on a whole pixel at
/// every width, there too, its left side out to one. With no [column],
/// what it holds takes the whole width inside [padding], as
/// [SliverPadding] has it.
///
/// It centres the column as it lays out, by the width its scroll view
/// gives it, so that a width that changes, as at each step of a side
/// panel's glide, lays it out again and builds none of what it holds
/// (A319): a piece builds again only as its own width changes.
///
/// Under a [ColumnAcross], it centres the column across that room, which
/// its scroll view leaves the end of to what stands beside it.
class SliverCentredColumn extends SingleChildRenderObjectWidget {
  const SliverCentredColumn({
    super.key,
    required this.padding,
    required this.column,
    Widget? sliver,
  }) : super(child: sliver);

  /// The room around the column: its top and bottom, and its sides at the
  /// least.
  final EdgeInsets padding;

  /// How wide the column is at the most, or null for as wide as the scroll
  /// view lets it be inside [padding].
  final double? column;

  /// Where a column [column] wide at the most starts in a view [width]
  /// wide, with [padding] around it, on a screen that draws [ratio] pixels
  /// a point: centred across [across], the view's own width for null, and
  /// moved from there only as far as leaves it its width and [padding] in
  /// the view; at [padding]'s left where there's no room for them.
  static double startIn(
    double width, {
    required EdgeInsets padding,
    required double column,
    required double ratio,
    double? across,
  }) {
    var start = onWholePixels(((across ?? width) - column) / 2, ratio);
    if (across != null) {
      final last = width - padding.right - column;
      start = math.min(start, (last * ratio).floorToDouble() / ratio);
    }
    return math.max((padding.left * ratio).ceilToDouble() / ratio, start);
  }

  @override
  RenderSliverEdgeInsetsPadding createRenderObject(BuildContext context) =>
      _RenderSliverCentredColumn(
        padding: padding,
        column: column,
        across: ColumnAcross.of(context),
        ratio: MediaQuery.devicePixelRatioOf(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSliverEdgeInsetsPadding renderObject,
  ) {
    (renderObject as _RenderSliverCentredColumn)
      ..padding = padding
      ..column = column
      ..across = ColumnAcross.of(context)
      ..ratio = MediaQuery.devicePixelRatioOf(context);
  }
}

/// The room, [width] wide, that a [SliverCentredColumn] in [child] is
/// centred across, where its scroll view stands at the start of that room
/// and a margin takes the rest: as the margin takes more or less, the
/// column moves only as far as it needs (L612).
class ColumnAcross extends InheritedWidget {
  const ColumnAcross({super.key, required this.width, required super.child});

  final double width;

  /// The room's width around [context], or null with none.
  static double? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ColumnAcross>()?.width;

  @override
  bool updateShouldNotify(ColumnAcross oldWidget) => oldWidget.width != width;
}

/// [RenderSliverPadding]'s layout, its sides taken from the width it's
/// laid out in.
class _RenderSliverCentredColumn extends RenderSliverEdgeInsetsPadding {
  _RenderSliverCentredColumn({
    required this._padding,
    required this._column,
    required this._across,
    required this._ratio,
  });

  EdgeInsets _padding;
  set padding(EdgeInsets value) {
    if (value == _padding) return;
    _padding = value;
    markNeedsLayout();
  }

  double? _column;
  set column(double? value) {
    if (value == _column) return;
    _column = value;
    markNeedsLayout();
  }

  double? _across;

  /// How wide the room is that the column is centred across, or null for
  /// the scroll view's own width.
  set across(double? value) {
    if (value == _across) return;
    _across = value;
    markNeedsLayout();
  }

  double _ratio;

  /// The screen's pixels a point, whose whole pixels the column starts on.
  set ratio(double value) {
    if (value == _ratio) return;
    _ratio = value;
    markNeedsLayout();
  }

  /// The room around the column as it was last laid out.
  EdgeInsets? _around;

  @override
  EdgeInsets? get resolvedPadding => _around;

  @override
  void performLayout() {
    assert(
      constraints.axis == Axis.vertical,
      'A column stands across a scroll view that scrolls up and down.',
    );
    _around = _aroundIn(constraints.crossAxisExtent);
    super.performLayout();
  }

  /// [_padding], with its sides widened to centre the column in [width]
  /// on whole pixels, as far as there's room for it; where there's none,
  /// its left side out to the next whole pixel, so that the column starts
  /// on one at every width, as a panel docked beside a narrow chat leaves
  /// it (A319).
  EdgeInsets _aroundIn(double width) {
    final column = _column;
    if (column == null) return _padding;
    final left = SliverCentredColumn.startIn(
      width,
      padding: _padding,
      column: column,
      ratio: _ratio,
      across: _across,
    );
    final right = math.max(_padding.right, width - column - left);
    return _padding.copyWith(left: left, right: right);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<EdgeInsets>('padding', _padding))
      ..add(DoubleProperty('column', _column))
      ..add(DoubleProperty('across', _across))
      ..add(DiagnosticsProperty<EdgeInsets>('around', _around));
  }
}
