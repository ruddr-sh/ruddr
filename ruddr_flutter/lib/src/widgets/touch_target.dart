import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/form_factor.dart';

/// What a control takes of touch on the phone at least, across and down,
/// whatever it draws: Android's minimum.
const minTouch = 48.0;

/// Where each [TouchTarget] under it takes at least [minTouch] by [minTouch]
/// of touch on the phone, around what it draws, so that nothing it draws
/// moves. The app's root holds it, [enabled] on the phone; on the desktop,
/// a touch goes only where it falls.
///
/// A touch near a control goes to it, before what lies under the finger,
/// which has it too, so that a drag from there still scrolls:
/// - A touch on a control stays with it, unless it falls in the touch of a
///   control inside it, which is drawn smaller.
/// - Of controls side by side whose touch holds it, the nearest has it, and
///   of two as near, the smaller.
/// - A control has none of it if a touch at its centre wouldn't reach it, as
///   when something is drawn over it or it is cut off.
/// - A control's touch ends at the edges of the scrolling region it is in,
///   which cut off what it draws.
class TouchTargets extends SingleChildRenderObjectWidget {
  const TouchTargets({super.key, required this.enabled, super.child});

  final bool enabled;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderTouchTargets(enabled: enabled);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderTouchTargets renderObject,
  ) => renderObject.enabled = enabled;
}

/// A control that takes at least [minTouch] by [minTouch] of touch on the
/// phone, centred on what it draws, which it doesn't change. Screen readers
/// find it as large there.
class TouchTarget extends SingleChildRenderObjectWidget {
  const TouchTarget({
    super.key,
    this.active = true,
    required Widget super.child,
  });

  /// Whether it is a control now. One that does nothing at all, such as a
  /// run whose lines pass by, takes no touch beyond what it draws, so the
  /// controls near it keep theirs. One that is only off, as a faded button
  /// is, still takes its touch.
  final bool active;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderTouchTarget(
    phone: FormFactor.of(context) == FormFactor.phone,
    active: active,
  );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderTouchTarget renderObject,
  ) => renderObject
    ..phone = FormFactor.of(context) == FormFactor.phone
    ..active = active;
}

/// The render object of [TouchTargets].
class RenderTouchTargets extends RenderProxyBox {
  RenderTouchTargets({required this.enabled});

  bool enabled;

  final _targets = <RenderTouchTarget>{};

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!enabled) return super.hitTest(result, position: position);
    final near = _nearest(position);
    if (near != null) {
      final centre = near.size.center(Offset.zero);
      result.addWithRawTransform(
        transform: MatrixUtils.forceToPoint(centre),
        position: centre,
        hitTest: (result, centre) => near.hitTest(result, position: centre),
      );
    }
    return super.hitTest(result, position: position) || near != null;
  }

  /// The control a touch at [position] goes to, when it isn't the one the
  /// touch falls on.
  RenderTouchTarget? _nearest(Offset position) {
    final under = BoxHitTestResult();
    super.hitTest(under, position: position);
    final on = under.path
        .map((hit) => hit.target)
        .whereType<RenderTouchTarget>()
        .where((target) => target.active)
        .firstOrNull;
    final around = <(double, double, RenderTouchTarget)>[];
    for (final target in _targets) {
      if (!target.active || !target.hasSize) continue;
      if (on != null && !_within(target, on)) continue;
      final transform = target.getTransformTo(this);
      if (!_touchOf(target, transform).contains(position)) continue;
      final drawn = MatrixUtils.transformRect(
        transform,
        Offset.zero & target.size,
      );
      if (!_reaches(target, transform)) continue;
      around.add((
        _distance(drawn, position),
        drawn.width * drawn.height,
        target,
      ));
    }
    // A control gives way to one inside it.
    around.removeWhere(
      (outer) => around.any(
        (inner) =>
            !identical(inner.$3, outer.$3) && _within(inner.$3, outer.$3),
      ),
    );
    if (around.isEmpty) return null;
    around.sort(
      (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
    );
    final nearest = around.first.$3;
    return identical(nearest, on) ? null : nearest;
  }

  /// [target]'s touch where this scope has it, which [transform] takes it
  /// to, cut off at the edges of each scrolling region it is in: none of it
  /// is left once the region scrolls it away. The clips of what folds and
  /// rounds in a region leave it whole, so that a control at a piece's edge
  /// still takes the room around it.
  Rect _touchOf(RenderTouchTarget target, Matrix4 transform) {
    var touch = MatrixUtils.transformRect(transform, target.touch);
    for (RenderObject child = target; !identical(child, this);) {
      final parent = child.parent!;
      if (parent is RenderAbstractViewport) {
        if (parent.describeApproximatePaintClip(child) case final clip?) {
          touch = touch.intersect(
            MatrixUtils.transformRect(parent.getTransformTo(this), clip),
          );
        }
      }
      child = parent;
    }
    return touch;
  }

  /// Whether a touch at [target]'s centre reaches it.
  bool _reaches(RenderTouchTarget target, Matrix4 transform) {
    final reach = BoxHitTestResult();
    super.hitTest(
      reach,
      position: MatrixUtils.transformPoint(
        transform,
        target.size.center(Offset.zero),
      ),
    );
    return reach.path.any((hit) => identical(hit.target, target));
  }

  /// Whether [target] is [of], or inside it.
  static bool _within(RenderObject target, RenderObject of) {
    for (RenderObject? at = target; at != null; at = at.parent) {
      if (identical(at, of)) return true;
    }
    return false;
  }

  static double _distance(Rect rect, Offset point) {
    final dx = math.max(
      0.0,
      math.max(rect.left - point.dx, point.dx - rect.right),
    );
    final dy = math.max(
      0.0,
      math.max(rect.top - point.dy, point.dy - rect.bottom),
    );
    return math.sqrt(dx * dx + dy * dy);
  }
}

/// The render object of a [TouchTarget].
class RenderTouchTarget extends RenderProxyBox {
  RenderTouchTarget({required this._phone, required this._active});

  bool _phone;
  set phone(bool value) {
    if (_phone == value) return;
    _phone = value;
    markNeedsSemanticsUpdate();
  }

  bool _active;
  bool get active => _active;
  set active(bool value) {
    if (_active == value) return;
    _active = value;
    markNeedsSemanticsUpdate();
  }

  RenderTouchTargets? _scope;

  /// What it takes of touch: what it draws, grown to [minTouch] across and
  /// down around its centre.
  Rect get touch {
    final across = math.max(0.0, minTouch - size.width) / 2;
    final down = math.max(0.0, minTouch - size.height) / 2;
    return Rect.fromLTRB(
      -across,
      -down,
      size.width + across,
      size.height + down,
    );
  }

  bool get _large => _phone && _active;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var above = parent;
    while (above != null && above is! RenderTouchTargets) {
      above = above.parent;
    }
    _scope = above as RenderTouchTargets?;
    _scope?._targets.add(this);
  }

  @override
  void detach() {
    _scope?._targets.remove(this);
    _scope = null;
    super.detach();
  }

  @override
  Rect get semanticBounds => _large ? touch : super.semanticBounds;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    // A node of its own, as large as its touch, which takes what the
    // control says of itself.
    if (_large) config.isSemanticBoundary = true;
  }
}
