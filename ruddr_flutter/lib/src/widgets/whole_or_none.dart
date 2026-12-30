import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart';

/// [child], whole or not at all: as wide as it is where it has the room,
/// else none of it, not drawn, touched or read, as a door's name folds to
/// leave its icon alone (navigation.md, *One door per kind*), and a
/// decision's pill to leave its dot (L95). Its least width is none. As it
/// comes to show or not, it tells [onShows], after the frame.
class WholeOrNone extends SingleChildRenderObjectWidget {
  const WholeOrNone({super.key, this.onShows, required Widget super.child});

  final ValueChanged<bool>? onShows;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderWholeOrNone(onShows);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderWholeOrNone renderObject,
  ) => renderObject.onShows = onShows;
}

/// How [WholeOrNone] lays its child out, whole or not at all.
class RenderWholeOrNone extends RenderProxyBox {
  RenderWholeOrNone(this.onShows);

  ValueChanged<bool>? onShows;

  /// Whether its child shows, whole.
  var _shows = true;

  // Folded, it takes nothing.
  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final whole = child!.getDryLayout(
      BoxConstraints(maxHeight: constraints.maxHeight),
    );
    return constraints.constrain(
      whole.width <= constraints.maxWidth + precisionErrorTolerance
          ? whole
          : Size(0, whole.height),
    );
  }

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(
      BoxConstraints(maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );
    final shows =
        child.size.width <= constraints.maxWidth + precisionErrorTolerance;
    if (shows != _shows) {
      _shows = shows;
      markNeedsSemanticsUpdate();
      if (onShows case final told?) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (attached && _shows == shows) told(shows);
        });
      }
    }
    size = constraints.constrain(
      shows ? child.size : Size(0, child.size.height),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_shows) super.paint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _shows && super.hitTestChildren(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_shows) super.visitChildrenForSemantics(visitor);
  }
}

/// [whole], as wide as it is, where it has the room, else [instead]: one
/// of the two, the other not drawn, touched, read or found, as a door in
/// the phone's doors row turns from its name and count to its icon with
/// the count at its corner (phone.md, *A chat's head, in two rows*), where
/// [WholeOrNone] leaves nothing. Its least width is [instead]'s, and its
/// most [whole]'s. Given a width between the two, as on its way from one
/// to the other, it is that wide, and the two cross-fade there, [whole]
/// showing as much as the width has come to it, cut at its edges; the one
/// that shows more is touched, read and found, and its baseline is its.
/// Not [between], given a width between the two it is [instead] alone, as
/// wide as that one is, as the Collaborators list turns to its glyph at
/// once in a PRs head short of room (A385).
///
/// Given [shows], [whole] shows as much as that says instead, from none,
/// 0, to all, 1, as a tab's words fade from one ink to the other as it's
/// chosen (A244, A267): each laid out once in the room it's given, as its
/// words are, and the fade only paints them, unless the two differ in
/// size, as much between them as it shows, which is then its least width
/// and its most.
///
/// As it comes to show the one more than the other, it tells [onWhole],
/// after the frame, whether that's [whole].
class WholeOrElse extends MultiChildRenderObjectWidget {
  WholeOrElse({
    super.key,
    required Widget whole,
    required Widget instead,
    this.shows,
    this.between = true,
    this.onWhole,
  }) : assert(shows == null || (shows >= 0 && shows <= 1)),
       super(children: [whole, instead]);

  /// How much of [whole] shows, from 0 to 1; null for as much as the width
  /// has come to it.
  final double? shows;

  /// Whether, given a width between the two, it is that wide, the two
  /// cross-fading there, rather than [instead] alone.
  final bool between;

  final ValueChanged<bool>? onWhole;

  @override
  MultiChildRenderObjectElement createElement() => _WholeOrElseElement(this);

  @override
  RenderWholeOrElse createRenderObject(BuildContext context) =>
      RenderWholeOrElse(shows: shows, between: between)..onWhole = onWhole;

  @override
  void updateRenderObject(
    BuildContext context,
    RenderWholeOrElse renderObject,
  ) => renderObject
    ..shows = shows
    ..between = between
    ..onWhole = onWhole;
}

/// Finders find the one that shows more alone, as it alone is touched and
/// read.
class _WholeOrElseElement extends MultiChildRenderObjectElement {
  _WholeOrElseElement(WholeOrElse super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    final whole = (renderObject as RenderWholeOrElse)._wholeShown;
    visitor(whole ? children.first : children.last);
  }
}

class _Either extends ContainerBoxParentData<RenderBox> {}

/// How [WholeOrElse] lays its two children out, showing one, or both on its
/// way from one to the other.
class RenderWholeOrElse extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Either>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Either> {
  RenderWholeOrElse({double? shows, this._between = true})
    : _shows = shows,
      _whole = shows ?? 1;

  ValueChanged<bool>? onWhole;

  /// How much of the whole one shows as [WholeOrElse.shows] gives it; null
  /// while the width says.
  double? _shows;
  set shows(double? value) {
    if (value == _shows) return;
    final given = _shows != null;
    _shows = value;
    // The same size whatever shows: the fade only paints them.
    if (value != null && given && _sameSize) {
      _take(value);
    } else {
      markNeedsLayout();
    }
  }

  /// Whether, given a width between the two, it is that wide, the two
  /// cross-fading there ([WholeOrElse.between]).
  bool _between;
  set between(bool value) {
    if (value == _between) return;
    _between = value;
    markNeedsLayout();
  }

  /// How much of the whole one shows: all of it where it has the room,
  /// none with only the other's, and as much as the width has come to it
  /// between; or as much as [_shows] says.
  double _whole;

  /// Whether the two cross-fade, on its way from one to the other.
  bool get _crossing => _whole > 0 && _whole < 1;

  /// Whether the whole one shows more than the other.
  bool get _wholeShown => _whole >= .5;

  RenderBox get _shown => _wholeShown ? firstChild! : lastChild!;

  /// Whether one of the two is larger than it, so cut at its edges as the
  /// two cross-fade.
  var _cuts = false;

  bool get _sameSize =>
      hasSize &&
      firstChild!.hasSize &&
      lastChild!.hasSize &&
      firstChild!.size == lastChild!.size;

  final _cut = LayerHandle<ClipRectLayer>();
  final _wholeFade = LayerHandle<OpacityLayer>();
  final _insteadFade = LayerHandle<OpacityLayer>();

  /// Shows [share] of the whole one, the rest of the other.
  void _take(double share) {
    if (share == _whole) return;
    if ((share >= .5) case final whole when whole != _wholeShown) {
      markNeedsSemanticsUpdate();
      if (onWhole != null) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (attached && _wholeShown == whole) onWhole?.call(whole);
        });
      }
    }
    final crossing = _crossing;
    _whole = share;
    if (_crossing != crossing) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _crossing;

  @override
  void dispose() {
    _cut.layer = null;
    _wholeFade.layer = null;
    _insteadFade.layer = null;
    super.dispose();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Either) child.parentData = _Either();
  }

  /// How much of the whole one shows, [most] wide, the other [least],
  /// given [room]: none between the two unless it goes [_between].
  double _wholeIn(double room, double most, double least) {
    if (room >= most - precisionErrorTolerance) return 1;
    if (room <= least + precisionErrorTolerance || !_between) return 0;
    return (room - least) / (most - least);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _widthShowing(_shows ?? 0, height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _widthShowing(_shows ?? 1, height);

  /// How wide it is, showing [share] of the whole one.
  double _widthShowing(double share, double height) => lerpDouble(
    lastChild!.getMaxIntrinsicWidth(height),
    firstChild!.getMaxIntrinsicWidth(height),
    share,
  )!;

  @override
  double computeMinIntrinsicHeight(double width) => math.max(
    firstChild!.getMinIntrinsicHeight(width),
    lastChild!.getMinIntrinsicHeight(width),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => math.max(
    firstChild!.getMaxIntrinsicHeight(width),
    lastChild!.getMaxIntrinsicHeight(width),
  );

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final shown = _shown;
    return switch (shown.getDistanceToActualBaseline(baseline)) {
      final at? => at + (shown.parentData! as _Either).offset.dy,
      null => null,
    };
  }

  /// Its size, given [whole]'s and [instead]'s, and how much of the whole
  /// one shows, [share].
  static Size _sizeOf(Size whole, Size instead, double share) =>
      switch (share) {
        1.0 => whole,
        0.0 => instead,
        _ => Size.lerp(instead, whole, share)!,
      };

  /// The room the whole one is laid out in: all the width it takes, unless
  /// [_shows] says how much of it shows.
  BoxConstraints _roomOf(BoxConstraints constraints) => _shows == null
      ? BoxConstraints(maxHeight: constraints.maxHeight)
      : constraints.loosen();

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final whole = firstChild!.getDryLayout(_roomOf(constraints));
    final instead = lastChild!.getDryLayout(constraints.loosen());
    return constraints.constrain(
      _sizeOf(
        whole,
        instead,
        _shows ?? _wholeIn(constraints.maxWidth, whole.width, instead.width),
      ),
    );
  }

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final whole = firstChild!.getDryLayout(_roomOf(constraints));
    final instead = lastChild!.getDryLayout(constraints.loosen());
    final share =
        _shows ?? _wholeIn(constraints.maxWidth, whole.width, instead.width);
    final (shown, size, room) = share >= .5
        ? (firstChild!, whole, _roomOf(constraints))
        : (lastChild!, instead, constraints.loosen());
    final height = constraints.constrain(_sizeOf(whole, instead, share)).height;
    return switch (shown.getDryBaseline(room, baseline)) {
      final at? => at + (height - size.height) / 2,
      null => null,
    };
  }

  @override
  void performLayout() {
    final whole = firstChild!;
    final instead = lastChild!;
    whole.layout(_roomOf(constraints), parentUsesSize: true);
    instead.layout(constraints.loosen(), parentUsesSize: true);
    final share =
        _shows ??
        _wholeIn(constraints.maxWidth, whole.size.width, instead.size.width);
    _take(share);
    size = constraints.constrain(_sizeOf(whole.size, instead.size, share));
    _cuts = false;
    for (final child in [whole, instead]) {
      (child.parentData! as _Either).offset = Offset(
        0,
        (size.height - child.size.height) / 2,
      );
      _cuts |=
          child.size.width > size.width + precisionErrorTolerance ||
          child.size.height > size.height + precisionErrorTolerance;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_crossing) {
      _cut.layer = null;
      _wholeFade.layer = null;
      _insteadFade.layer = null;
      final shown = _shown;
      context.paintChild(shown, offset + (shown.parentData! as _Either).offset);
      return;
    }
    // On its way, the two cross-fade, cut at its edges where one is larger
    // than it.
    void fade(
      PaintingContext context,
      Offset offset,
      RenderBox child,
      LayerHandle<OpacityLayer> handle,
      double opacity,
    ) => handle.layer = context.pushOpacity(
      offset,
      (opacity * 255).round(),
      (context, offset) => context.paintChild(
        child,
        offset + (child.parentData! as _Either).offset,
      ),
      oldLayer: handle.layer,
    );
    void both(PaintingContext context, Offset offset) {
      fade(context, offset, lastChild!, _insteadFade, 1 - _whole);
      fade(context, offset, firstChild!, _wholeFade, _whole);
    }

    if (!_cuts) {
      _cut.layer = null;
      both(context, offset);
      return;
    }
    _cut.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      both,
      oldLayer: _cut.layer,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final shown = _shown;
    return result.addWithPaintOffset(
      offset: (shown.parentData! as _Either).offset,
      position: position,
      hitTest: (result, transformed) =>
          shown.hitTest(result, position: transformed),
    );
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) =>
      visitor(_shown);
}
