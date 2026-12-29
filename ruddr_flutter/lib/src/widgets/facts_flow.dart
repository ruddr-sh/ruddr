import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Facts said one after another, as a pull request's under its title and a
/// commit's in History: a lead, then its pieces in order, each whole, on the
/// lead's line while they fit beside it, the lead ending in … first, down to
/// [leastLead]; the rest on lines under it, each as full as it holds, centred
/// on its line. A separator, as a · or the room between two badges, goes with
/// the piece after it, and stands at no line's start under the first, nor at
/// any line's end (L685). Nothing of Flutter's lays out so: a [Row] cuts what
/// doesn't fit, and a [Wrap] would send a piece down before its lead gave
/// way, and leave its separators where a line ends.
class FactsFlow extends MultiChildRenderObjectWidget {
  const FactsFlow({
    super.key,
    this.leastLead = double.infinity,
    required this.separators,
    required super.children,
  });

  /// The narrowest its lead goes; whole, unless it's said.
  final double leastLead;

  /// Which of its children after the lead are separators.
  final List<bool> separators;

  @override
  RenderFactsFlow createRenderObject(BuildContext context) =>
      RenderFactsFlow(leastLead, separators);

  @override
  void updateRenderObject(BuildContext context, RenderFactsFlow renderObject) {
    renderObject
      ..leastLead = leastLead
      ..separators = separators;
  }
}

class _FactData extends ContainerBoxParentData<RenderBox> {
  /// Whether it shows: a separator that would start a line doesn't.
  bool shown = true;
}

/// Where [RenderFactsFlow] lays a child: its line, and how far along it.
typedef _Placed = ({RenderBox child, Size size, int line, double x});

class RenderFactsFlow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FactData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FactData> {
  RenderFactsFlow(this._leastLead, this._separators);

  double _leastLead;
  set leastLead(double value) {
    if (value == _leastLead) return;
    _leastLead = value;
    markNeedsLayout();
  }

  List<bool> _separators;
  set separators(List<bool> value) {
    if (listEquals(value, _separators)) return;
    _separators = value;
    markNeedsLayout();
  }

  /// The room between its lines, as between a row's title and its byline.
  static const _lineGap = 2.0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FactData) child.parentData = _FactData();
  }

  /// The children it draws, in their order: all but the separators that would
  /// start a line.
  List<RenderBox> get shown => [
    for (final child in getChildrenAsList())
      if ((child.parentData! as _FactData).shown) child,
  ];

  /// Its children laid out [constraints] allow, and where each goes, the
  /// separators that would start a line left out; laid out for real
  /// unless [dry].
  (List<_Placed>, Size) _flow(BoxConstraints constraints, {required bool dry}) {
    final width = constraints.maxWidth;
    final children = getChildrenAsList();
    if (children.isEmpty) return (const [], constraints.smallest);
    Size lay(RenderBox child, double maxWidth) {
      final loose = BoxConstraints(maxWidth: maxWidth);
      if (dry) return child.getDryLayout(loose);
      child.layout(loose, parentUsesSize: true);
      return child.size;
    }

    final lead = children.first;
    final rest = children.sublist(1);
    final sizes = [for (final child in rest) lay(child, width)];
    // Each piece with its separator before it, by their places in [rest].
    final units = <({int? separator, int piece})>[];
    int? separator;
    for (var at = 0; at < rest.length; at++) {
      if (at < _separators.length && _separators[at]) {
        separator = at;
      } else {
        units.add((separator: separator, piece: at));
        separator = null;
      }
    }
    double whole(({int? separator, int piece}) unit) =>
        (unit.separator == null ? 0 : sizes[unit.separator!].width) +
        sizes[unit.piece].width;
    // As many as fit beside the lead at its narrowest stay on its line.
    final natural = lead.getMaxIntrinsicWidth(double.infinity);
    final least = math.min(natural, _leastLead);
    var beside = 0;
    var used = 0.0;
    while (beside < units.length &&
        least + used + whole(units[beside]) <= width) {
      used += whole(units[beside]);
      beside++;
    }
    final placed = <_Placed>[];
    final leadSize = lay(lead, math.max(0, math.min(natural, width - used)));
    placed.add((child: lead, size: leadSize, line: 0, x: 0));
    var line = 0;
    var x = leadSize.width;
    for (final (at, unit) in units.indexed) {
      final down = at >= beside;
      if (down && (line == 0 || x + whole(unit) > width && x > 0)) {
        line++;
        x = 0;
      }
      if (unit.separator case final separator? when x > 0) {
        placed.add((
          child: rest[separator],
          size: sizes[separator],
          line: line,
          x: x,
        ));
        x += sizes[separator].width;
      }
      placed.add((
        child: rest[unit.piece],
        size: sizes[unit.piece],
        line: line,
        x: x,
      ));
      x += sizes[unit.piece].width;
    }
    final heights = List.filled(line + 1, 0.0);
    final widths = List.filled(line + 1, 0.0);
    for (final each in placed) {
      heights[each.line] = math.max(heights[each.line], each.size.height);
      widths[each.line] = math.max(widths[each.line], each.x + each.size.width);
    }
    final height =
        heights.fold(0.0, (all, each) => all + each) + _lineGap * line;
    return (
      placed,
      constraints.constrain(Size(widths.reduce(math.max), height)),
    );
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _flow(constraints, dry: true).$2;

  @override
  void performLayout() {
    final (placed, size) = _flow(constraints, dry: false);
    this.size = size;
    final tops = <int, double>{};
    final heights = <int, double>{};
    for (final each in placed) {
      heights[each.line] = math.max(heights[each.line] ?? 0, each.size.height);
    }
    var top = 0.0;
    for (var line = 0; line < heights.length; line++) {
      tops[line] = top;
      top += heights[line]! + _lineGap;
    }
    var child = firstChild;
    while (child != null) {
      (child.parentData! as _FactData).shown = false;
      child = childAfter(child);
    }
    for (final each in placed) {
      (each.child.parentData! as _FactData)
        ..shown = true
        ..offset = Offset(
          each.x,
          tops[each.line]! + (heights[each.line]! - each.size.height) / 2,
        );
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    var least = math.min(firstChild!.getMaxIntrinsicWidth(height), _leastLead);
    var child = childAfter(firstChild!);
    while (child != null) {
      least = math.max(least, child.getMaxIntrinsicWidth(height));
      child = childAfter(child);
    }
    return least;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    var all = 0.0;
    var child = firstChild;
    while (child != null) {
      all += child.getMaxIntrinsicWidth(height);
      child = childAfter(child);
    }
    return all;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in shown) {
      context.paintChild(
        child,
        offset + (child.parentData! as _FactData).offset,
      );
    }
  }

  /// A separator it doesn't draw isn't read out either.
  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) =>
      shown.forEach(visitor);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in shown.reversed) {
      if (result.addWithPaintOffset(
        offset: (child.parentData! as _FactData).offset,
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      )) {
        return true;
      }
    }
    return false;
  }
}
