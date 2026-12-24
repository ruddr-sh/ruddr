import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A view's head, its three [children] in a row: its heading, what stands
/// [gap] beside it, as its switch, and what stands at its end, as Files'
/// actions in Code's (L208). Short of room they give way in turn (look.md,
/// *Tabs*; L482): first what comes after the heading's name, from its
/// [heading] whole down to its [name]'s; then what stands beside it, from
/// its [beside]'s whole down to its least, as a picker's tabs narrow their
/// sides; then what stands at its end, from its most down to its least,
/// as its own intrinsic widths say; then the name, which ends in …, down
/// to its least, and where what stands at its end still can't stand, the
/// name goes, and what stands at its end takes the head. What stands at
/// its end and takes less than the room it's given, as the Collaborators
/// list turning to its glyph at once (A385), gives the rest back to the
/// other two, which give way as before beside it as wide as it stands.
///
/// Where even that doesn't hold them, what stands beside the heading
/// doesn't fit: the head neither lays it out at its width, draws it nor
/// lets it be touched, and gives its room to the other two, which give way
/// as before, the end [gap] after the heading. It tells [onBesideFits]
/// whenever that changes, after the frame, for what stands beside it to
/// stand elsewhere, as Code's switch on a row of its own under the head
/// (L482), the head given none in its place meanwhile. A head that knows
/// how wide its parts stand asks first ([fits]), and so stands right from
/// its first frame, as a card's does (L551).
///
/// A [heading] with no end takes what the other two leave, so that what
/// stands beside it stands next to what's at its end, as a card's Note and
/// Comment before its Resolve.
class GivingHead extends MultiChildRenderObjectWidget {
  const GivingHead({
    super.key,
    required this.name,
    required this.heading,
    required this.beside,
    this.onBesideFits,
    this.spacing = gap,
    required super.children,
  });

  /// How wide its heading's name stands whole, and at its least, its …;
  /// and the heading whole, with what comes after the name.
  final ({double whole, double least}) name;
  final double heading;

  /// How wide what stands beside the heading stands whole, and at its
  /// least.
  final ({double whole, double least}) beside;

  /// What learns, after the frame, whether what stands beside the heading
  /// fits, each time that changes from what it last said, it fitting
  /// before it first says.
  final ValueChanged<bool>? onBesideFits;

  /// The room between the heading and what stands beside it, or what
  /// stands at its end where nothing does: [gap] in a view's head.
  final double spacing;
  static const gap = 18.0;

  /// Whether what stands beside a heading fits in [room] between it and
  /// what stands at its end, each at its least: [name], [beside] and
  /// [end].
  static bool fits(
    double room, {
    required double name,
    required double beside,
    required double end,
    double spacing = gap,
  }) =>
      !room.isFinite ||
      name + spacing + beside + end <= room + precisionErrorTolerance;

  @override
  RenderGivingHead createRenderObject(BuildContext context) => RenderGivingHead(
    name: name,
    heading: heading,
    beside: beside,
    spacing: spacing,
  )..onBesideFits = onBesideFits;

  @override
  void updateRenderObject(
    BuildContext context,
    RenderGivingHead renderObject,
  ) => renderObject
    ..name = name
    ..heading = heading
    ..beside = beside
    ..spacing = spacing
    ..onBesideFits = onBesideFits;
}

class _GivingHeadPart extends ContainerBoxParentData<RenderBox> {}

/// How [GivingHead] lays its parts out.
class RenderGivingHead extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _GivingHeadPart>,
        RenderBoxContainerDefaultsMixin<RenderBox, _GivingHeadPart> {
  RenderGivingHead({
    required this._name,
    required this._heading,
    required this._beside,
    required this._spacing,
  });

  ValueChanged<bool>? onBesideFits;

  ({double whole, double least}) _name;
  set name(({double whole, double least}) value) {
    if (value == _name) return;
    _name = value;
    markNeedsLayout();
  }

  double _heading;
  set heading(double value) {
    if (value == _heading) return;
    _heading = value;
    markNeedsLayout();
  }

  ({double whole, double least}) _beside;
  set beside(({double whole, double least}) value) {
    if (value == _beside) return;
    _beside = value;
    markNeedsLayout();
  }

  double _spacing;
  set spacing(double value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  /// Whether what stands beside the heading fitted as it last laid out,
  /// and as it last told [onBesideFits].
  var _besideFits = true;
  var _told = true;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _GivingHeadPart) {
      child.parentData = _GivingHeadPart();
    }
  }

  /// How wide each part stands in [room]: its heading, what stands beside
  /// it and what stands at its end, [end] its most and least, each giving
  /// way in its turn; none beside the heading where it doesn't [fits].
  ({double heading, double beside, double end}) _widthsIn(
    double room,
    ({double most, double least}) end, {
    required bool fits,
  }) {
    final gap = _spacing;
    final (:whole, :least) = fits ? _beside : (whole: 0.0, least: 0.0);
    final name = math.min(_name.whole, _heading);
    bool holds(double width) => width <= room + precisionErrorTolerance;
    if (!room.isFinite || holds(_heading + gap + whole + end.most)) {
      return (heading: _heading, beside: whole, end: end.most);
    }
    // What comes after the name gives way first,
    if (holds(name + gap + whole + end.most)) {
      return (
        heading: room - gap - whole - end.most,
        beside: whole,
        end: end.most,
      );
    }
    // then the tabs' sides,
    if (holds(name + gap + least + end.most)) {
      return (
        heading: name,
        beside: room - name - gap - end.most,
        end: end.most,
      );
    }
    // then what stands at the end,
    if (holds(name + gap + least + end.least)) {
      return (heading: name, beside: least, end: room - name - gap - least);
    }
    // then the name; and where what stands at the end can't stand whole
    // even then, it takes the head, as far as it can give way beneath its
    // least, as the worktree's words go, its chevron and the buttons kept.
    final last = math.min(end.least, room - least - (fits ? gap : 0));
    return (
      heading: math.max(0, room - gap - least - last),
      beside: least,
      end: math.max(0, last),
    );
  }

  /// Whether what stands beside the heading fits in [room] beside the
  /// other two, each at its least, [end] at [endLeast].
  bool _fitsIn(double room, double endLeast) => GivingHead.fits(
    room,
    name: _name.least,
    beside: _beside.least,
    end: endLeast,
    spacing: _spacing,
  );

  @override
  void performLayout() {
    final heading = firstChild!;
    final beside = childAfter(heading)!;
    final end = childAfter(beside)!;
    final height = constraints.maxHeight;
    final room = constraints.maxWidth;
    final most = end.getMaxIntrinsicWidth(height);
    final least = math.min(most, end.getMinIntrinsicWidth(height));
    final fits = _besideFits = _fitsIn(room, least);
    BoxConstraints within(double width) =>
        BoxConstraints(maxWidth: math.max(0, width), maxHeight: height);
    var widths = _widthsIn(room, (most: most, least: least), fits: fits);
    end.layout(within(widths.end), parentUsesSize: true);
    final stands = end.size.width;
    if (stands < widths.end - precisionErrorTolerance) {
      widths = _widthsIn(room, (most: stands, least: stands), fits: fits);
    }
    heading.layout(within(widths.heading), parentUsesSize: true);
    beside.layout(within(widths.beside), parentUsesSize: true);
    final shown = [heading, if (fits) beside, end];
    size = constraints.constrain(
      Size(
        room.isFinite
            ? room
            : heading.size.width +
                  _spacing +
                  beside.size.width +
                  end.size.width,
        shown.fold(0.0, (tallest, part) => math.max(tallest, part.size.height)),
      ),
    );
    void place(RenderBox child, double x) =>
        (child.parentData! as _GivingHeadPart).offset = Offset(
          x,
          (size.height - child.size.height) / 2,
        );
    place(heading, 0);
    place(beside, heading.size.width + _spacing);
    place(end, size.width - end.size.width);
    if (fits != _told) {
      _told = fits;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (attached && _told == fits) onBesideFits?.call(fits);
      });
    }
  }

  /// The parts it shows, in their order.
  Iterable<RenderBox> get _shown sync* {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (_besideFits || child != childAfter(firstChild!)) yield child;
    }
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    double? highest;
    for (final child in _shown) {
      final distance = child.getDistanceToActualBaseline(baseline);
      if (distance == null) continue;
      final at = distance + (child.parentData! as _GivingHeadPart).offset.dy;
      highest = highest == null ? at : math.min(highest, at);
    }
    return highest;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in _shown.toList().reversed) {
      final offset = (child.parentData! as _GivingHeadPart).offset;
      final hit = result.addWithPaintOffset(
        offset: offset,
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in _shown) {
      context.paintChild(
        child,
        (child.parentData! as _GivingHeadPart).offset + offset,
      );
    }
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) =>
      _shown.forEach(visitor);
}
