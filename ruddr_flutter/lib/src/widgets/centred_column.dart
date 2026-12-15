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

  @override
  RenderSliverEdgeInsetsPadding createRenderObject(BuildContext context) =>
      _RenderSliverCentredColumn(
        padding: padding,
        column: column,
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
      ..ratio = MediaQuery.devicePixelRatioOf(context);
  }
}

/// [RenderSliverPadding]'s layout, its sides taken from the width it's
/// laid out in.
class _RenderSliverCentredColumn extends RenderSliverEdgeInsetsPadding {
  _RenderSliverCentredColumn({
    required this._padding,
    required this._column,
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
    final left = math.max(
      (_padding.left * _ratio).ceilToDouble() / _ratio,
      onWholePixels((width - column) / 2, _ratio),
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
      ..add(DiagnosticsProperty<EdgeInsets>('around', _around));
  }
}
