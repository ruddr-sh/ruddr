import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueNotifier, precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import 'quiet_scrollbar.dart';
import 'side_roll.dart' show CutFades;
import 'wheel_glide.dart';

/// What can be wider than the room it has: code, a suggested change, a table
/// or a diagram, in a message, a note, a thread or a decision, on the desktop
/// and the phone (scroll.md, *What's wider than its room*; design page 152).
///
/// It lays [child] out in its room, where it wraps, and past it only where
/// [child] can't be so narrow, as a tree drawn with letters or a table of long
/// words: as narrow as it can be then, which is what its least intrinsic width
/// tells. That scrolls sideways, fades where it's cut, and has its bar in a
/// lane of its own under it, always there, so that nothing moves as the bar
/// comes and none lies on words. The wheel over it scrolls the page, and with
/// Shift, or turned sideways, the block.
///
/// Every one of them stands in it, so that a new place can't bring the bar
/// back on the words: nothing else in the app scrolls sideways with a bar but
/// the terminal and the code, whose bars stand at their pane's foot.
class WideBlock extends HookWidget {
  const WideBlock({
    super.key,
    this.padding = EdgeInsets.zero,
    this.after = 0,
    double? afterWide,
    this.fills = false,
    this.lines = true,
    this.wider,
    required this.child,
  }) : afterWide = afterWide ?? after;

  /// The room around what it holds, which its fades and its bar stand in.
  /// Under one that scrolls, its bar's lane takes the place of the room there.
  final EdgeInsets padding;

  /// The room it keeps after [child] for what stands over its end, as a code
  /// block's Copy; and where it's wider than the block whole, [afterWide], as
  /// for Wrap beside it.
  final double after;
  final double afterWide;

  /// Whether it's as wide as its room however little it holds, as in your
  /// bubble, rather than as what it holds.
  final bool fills;

  /// Whether what it holds is copied a line break between its lines, as a
  /// table's rows are ([GlideScrollView.lines]).
  final bool lines;

  /// Told whether [child], whole, is wider than its room, wrapped or not, after
  /// the frame that laid it out.
  final ValueNotifier<bool>? wider;

  final Widget child;

  /// How tall its bar's lane is (page 152's `.wln`), and how far in its fades
  /// reach (`.wct`).
  static const lane = 12.0, fade = 44.0;

  /// How big what's [whole] across, as a diagram, stands in one [across] wide,
  /// with its [padding]: as wide as it is whole, and as tall as the block is,
  /// for one that measures it before it's laid out.
  static Size sizeOf(Size whole, double across, {required EdgeInsets padding}) {
    final width = whole.width + padding.horizontal;
    return Size(
      width,
      padding.top + whole.height + (width > across ? lane : padding.bottom),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scroll = useWheelGlideController();
    final room = useMemoized(_Room.new);
    return QuietScrollbar(
      controller: scroll,
      axis: Axis.horizontal,
      lane: lane,
      child: _Laned(
        room: room,
        padding: padding,
        fills: fills,
        child: CutFades(
          reach: fade,
          child: GlideScrollView(
            scrollDirection: Axis.horizontal,
            controller: scroll,
            lines: lines,
            child: _InRoom(
              room: room,
              after: after,
              afterWide: afterWide,
              wider: wider,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// The room a [WideBlock] has inside it, which a scroll sideways doesn't tell
/// what it holds: [_RenderLaned] lays it out, and hands it to [inside].
class _Room {
  double width = double.infinity;
  _RenderInRoom? inside;
}

/// How what a [WideBlock] holds stands in its room: laid out [width] wide at
/// the most, with [after] kept past it; and whether, whole, it's [wider] than
/// that room, and whether it stands [past] it all the same, and scrolls.
typedef _Stands = ({double width, double after, bool wider, bool past});

class _Laned extends SingleChildRenderObjectWidget {
  const _Laned({
    required this.room,
    required this.padding,
    required this.fills,
    required super.child,
  });

  final _Room room;
  final EdgeInsets padding;
  final bool fills;

  @override
  _RenderLaned createRenderObject(BuildContext context) =>
      _RenderLaned(room, padding, fills);

  @override
  void updateRenderObject(BuildContext context, _RenderLaned renderObject) =>
      renderObject
        ..padding = padding
        ..fills = fills;
}

/// Lays the scroll out in its padding, and its bar's lane under it once what
/// it holds goes past its room.
class _RenderLaned extends RenderShiftedBox {
  _RenderLaned(this._room, this._padding, this._fills) : super(null);

  final _Room _room;

  EdgeInsets _padding;
  set padding(EdgeInsets value) {
    if (value == _padding) return;
    _padding = value;
    markNeedsLayout();
  }

  bool _fills;
  set fills(bool value) {
    if (value == _fills) return;
    _fills = value;
    markNeedsLayout();
  }

  _RenderInRoom get _inside => _room.inside!;

  double _foot({required bool past}) => past ? WideBlock.lane : _padding.bottom;

  Size _around(Size inside, BoxConstraints constraints, {required bool past}) =>
      constraints.constrain(
        Size(
          _fills && constraints.hasBoundedWidth
              ? constraints.maxWidth
              : inside.width + _padding.horizontal,
          _padding.top + inside.height + _foot(past: past),
        ),
      );

  @override
  double computeMinIntrinsicWidth(double height) =>
      _inside.getMinIntrinsicWidth(double.infinity) + _padding.horizontal;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _inside.getMaxIntrinsicWidth(double.infinity) + _padding.horizontal;

  double _heightAt(double width) {
    final room = math.max(0.0, width - _padding.horizontal);
    return _padding.top +
        _inside.heightIn(room) +
        _foot(past: _inside.standsIn(room).past);
  }

  @override
  double computeMinIntrinsicHeight(double width) => _heightAt(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightAt(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final room = _inner(constraints);
    final inside = _inside.dryIn(room);
    return _around(
      Size(math.min(inside.width, room.maxWidth), inside.height),
      constraints,
      past: _inside.standsIn(room.maxWidth).past,
    );
  }

  BoxConstraints _inner(BoxConstraints constraints) =>
      constraints.loosen().deflate(
        EdgeInsets.fromLTRB(
          _padding.left,
          _padding.top,
          _padding.right,
          // What it scrolls is never cut for its lane, which a height too
          // short for all of it would.
          0,
        ),
      );

  @override
  void performLayout() {
    final child = this.child!;
    final room = _inner(constraints);
    if (room.maxWidth != _room.width) {
      _room.width = room.maxWidth;
      // The scroll gives what it holds no width to stand in, so that it's laid
      // out again as this one's changes.
      invokeLayoutCallback<BoxConstraints>((_) => _inside.markNeedsLayout());
    }
    child.layout(room, parentUsesSize: true);
    (child.parentData! as BoxParentData).offset = _padding.topLeft;
    size = _around(child.size, constraints, past: _inside.stands.past);
  }
}

class _InRoom extends SingleChildRenderObjectWidget {
  const _InRoom({
    required this.room,
    required this.after,
    required this.afterWide,
    required this.wider,
    required super.child,
  });

  final _Room room;
  final double after;
  final double afterWide;
  final ValueNotifier<bool>? wider;

  @override
  _RenderInRoom createRenderObject(BuildContext context) =>
      _RenderInRoom(room, after, afterWide, wider);

  @override
  void updateRenderObject(BuildContext context, _RenderInRoom renderObject) =>
      renderObject
        ..after = after
        ..afterWide = afterWide
        ..wider = wider;
}

/// What a [WideBlock] scrolls, laid out in the block's room, not in the scroll's,
/// which has no end.
class _RenderInRoom extends RenderProxyBox {
  _RenderInRoom(this._room, this._after, this._afterWide, this.wider) {
    _room.inside = this;
  }

  final _Room _room;
  ValueNotifier<bool>? wider;

  double _after;
  set after(double value) {
    if (value == _after) return;
    _after = value;
    markNeedsLayout();
  }

  double _afterWide;
  set afterWide(double value) {
    if (value == _afterWide) return;
    _afterWide = value;
    markNeedsLayout();
  }

  /// How what it holds stands, as it's laid out now.
  _Stands get stands => standsIn(_room.width);

  /// How what it holds stands in a room [width] wide.
  _Stands standsIn(double width) {
    final child = this.child!;
    final whole = child.getMaxIntrinsicWidth(double.infinity);
    if (!width.isFinite) {
      return (width: whole, after: _after, wider: false, past: false);
    }
    if (whole + _after <= width + precisionErrorTolerance) {
      return (
        width: math.max(whole, width - _after),
        after: _after,
        wider: false,
        past: false,
      );
    }
    final least = child.getMinIntrinsicWidth(double.infinity);
    return (
      width: math.max(least, math.max(0, width - _afterWide)),
      after: _afterWide,
      wider: true,
      past: least + _afterWide > width + precisionErrorTolerance,
    );
  }

  double heightIn(double width) =>
      child!.getMaxIntrinsicHeight(standsIn(width).width);

  Size dryIn(BoxConstraints room) {
    final stands = standsIn(room.maxWidth);
    final inside = child!.getDryLayout(
      BoxConstraints(maxWidth: stands.width, maxHeight: room.maxHeight),
    );
    return Size(inside.width + stands.after, inside.height);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      super.computeMinIntrinsicWidth(height) + _after;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      super.computeMaxIntrinsicWidth(height) + _after;

  @override
  double computeMinIntrinsicHeight(double width) => heightIn(width);

  @override
  double computeMaxIntrinsicHeight(double width) => heightIn(width);

  @override
  void performLayout() {
    final child = this.child!;
    final stands = this.stands;
    child.layout(
      BoxConstraints(maxWidth: stands.width, maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );
    size = Size(child.size.width + stands.after, child.size.height);
    if (wider case final told? when told.value != stands.wider) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (attached && wider == told) told.value = this.stands.wider;
      });
    }
  }
}
