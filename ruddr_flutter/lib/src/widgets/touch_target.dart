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
/// a touch goes only where it falls, but for a control that reaches
/// [TouchTarget.near] past its circle, as Send does.
///
/// A touch near a control goes to it, before what lies under the finger,
/// which has it too, so that a drag from there still scrolls:
/// - A touch on a control stays with it, unless it falls in the touch of a
///   control inside it, which is drawn smaller.
/// - Of controls side by side whose touch holds it, the nearest has it, and
///   of two as near, the smaller.
/// - A control has none of it if a touch at its centre wouldn't reach it, as
///   when something is drawn over it or it is cut off.
/// - A touch on what stands over the controls, as the menu of the words you
///   hold, stays there ([TouchTarget.over]).
/// - A control's touch ends at the edges of the scrolling region it is in,
///   which cut off what it draws.
/// - What takes a touch near what it draws, as the phone's scroll thumb does
///   near the edge, lets one beside what it draws go by, to what lies under
///   it, when it falls in the touch of a control drawn over it
///   ([RenderTouchTargets.coveredOver]); one on what it draws stays its own.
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

/// A control that takes at least [least] by [least] of touch on the phone,
/// centred on what it draws, which it doesn't change. Screen readers find
/// it as large there.
class TouchTarget extends SingleChildRenderObjectWidget {
  const TouchTarget({
    super.key,
    this.active = true,
    this.least = minTouch,
    this.reach = EdgeInsets.zero,
    this.near,
    bool? apart,
    required Widget super.child,
  }) : apart = apart ?? active,
       over = false;

  /// A control that takes only what it draws, so that a touch on it stays
  /// its own, though it falls in the touch of a control beside it: the
  /// field beside Send, say, or a button, which is [apart].
  const TouchTarget.only({
    super.key,
    this.apart = false,
    required Widget super.child,
  }) : active = true,
       least = 0,
       reach = EdgeInsets.zero,
       near = null,
       over = false;

  /// What stands over the screen's controls and isn't one, as the menu of
  /// the words you hold: a touch on what it draws stays there, though it falls
  /// in the touch of a control beside it or under it, and it takes none
  /// beyond that, however large the box it's laid out in.
  const TouchTarget.over({super.key, required Widget super.child})
    : active = true,
      least = 0,
      reach = EdgeInsets.zero,
      near = null,
      apart = false,
      over = true;

  /// A button built by hand, for what the kit's `Control` can't be: it takes no
  /// touch of its own, and screen readers find it by itself and hear when the
  /// keyboard is on it, as they do the kit's (A696). With [apart] off, it's no
  /// button now.
  const TouchTarget.heard({
    super.key,
    this.apart = true,
    required Widget super.child,
  }) : active = false,
       least = 0,
       reach = EdgeInsets.zero,
       near = null,
       over = false;

  /// Whether it is a control now. One that does nothing at all, such as a
  /// run whose lines pass by, takes no touch beyond what it draws, so the
  /// controls near it keep theirs. One that is only off, as a faded button
  /// is, still takes its touch.
  final bool active;

  /// How much touch it takes on the phone at least, across and down:
  /// [minTouch], or more for one that's hard to hit, as Send.
  final double least;

  /// How far its touch on the phone reaches past what it draws first, out
  /// to the edges of what it sits in, as the composer's Send does to the
  /// composer's: from there it grows to [least] away from those edges.
  final EdgeInsets reach;

  /// How far past its circle a click on the desktop takes it, or null for
  /// none: there, a click elsewhere goes only where it falls.
  final double? near;

  /// Whether it's a node of its own for screen readers on the desktop too,
  /// as on the phone, [active] or not: what it says is never joined to what
  /// stands beside it, as the × of a search beside its field, and it's the same
  /// node as the keyboard comes on it. One that's [active] is, unless told not:
  /// a list's row, which takes what's said of it from outside, as its menu, and
  /// what stands round a control that is one already.
  final bool apart;

  /// Whether it stands over the controls ([TouchTarget.over]).
  final bool over;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderTouchTarget(
    phone: FormFactor.of(context) == FormFactor.phone,
    active: active,
    least: least,
    reach: reach,
    near: near,
    apart: apart,
    over: over,
  );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderTouchTarget renderObject,
  ) => renderObject
    ..phone = FormFactor.of(context) == FormFactor.phone
    ..active = active
    ..least = least
    ..reach = reach
    ..near = near
    ..apart = apart
    ..over = over;
}

/// The render object of [TouchTargets].
class RenderTouchTargets extends RenderProxyBox {
  RenderTouchTargets({required this.enabled});

  bool enabled;

  final _targets = <RenderTouchTarget>{};

  /// The controls whose touch holds the touch it hit-tests, each reached
  /// by a touch at its centre, while it hit-tests what lies under the
  /// finger.
  List<RenderTouchTarget> _holding = const [];

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    try {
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
    } finally {
      _holding = const [];
    }
  }

  /// Whether the touch going through [piece] falls in the touch of a
  /// control drawn over it, before which [piece] gives way: asked by what
  /// takes a touch near what it draws beside the controls, as the phone's
  /// scroll thumb does, which then lets one beside what it draws go by to
  /// what lies under it. There the touch goes by the rules above, to that
  /// control, or to one under the finger, which keeps it, and a drag from
  /// there still scrolls.
  static bool coveredOver(RenderObject piece) {
    for (var at = piece.parent; at != null; at = at.parent) {
      if (at is RenderTouchTargets) {
        return at._holding.any((control) => _drawnOver(control, piece));
      }
    }
    return false;
  }

  /// The control a touch at [position] goes to, when it isn't the one the
  /// touch falls on. Only what [position] falls in the touch of is looked
  /// at further, so a pointer that moves over the desktop, near no Send,
  /// costs one look at each control.
  RenderTouchTarget? _nearest(Offset position) {
    final around = <(double, double, RenderTouchTarget)>[];
    final transforms = <RenderTouchTarget, Matrix4>{};
    for (final target in _targets) {
      if (!target.active || target.over || !target.hasSize) continue;
      // On the desktop, a click goes only where it falls, but near Send.
      if (!enabled && target.near == null) continue;
      final transform = target.getTransformTo(this);
      if (!_touchOf(target, transform).contains(position)) continue;
      if (!enabled && !_onCircleOf(target, transform, position)) continue;
      final drawn = MatrixUtils.transformRect(
        transform,
        Offset.zero & target.size,
      );
      transforms[target] = transform;
      around.add((
        _distance(drawn, position),
        drawn.width * drawn.height,
        target,
      ));
    }
    if (around.isEmpty) return null;
    around.removeWhere(
      (candidate) => !_reaches(candidate.$3, transforms[candidate.$3]!),
    );
    // What takes a touch near what it draws gives way to those of them
    // drawn over it, from here on ([coveredOver]), so that the control the
    // touch falls on shows under it.
    _holding = [for (final (_, _, target) in around) target];
    final under = BoxHitTestResult();
    super.hitTest(under, position: position);
    final on = under.path
        .map((hit) => hit.target)
        .whereType<RenderTouchTarget>()
        .where((target) => target.active)
        .firstOrNull;
    around.removeWhere((candidate) => on != null && !_within(candidate.$3, on));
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
    var touch = MatrixUtils.transformRect(
      transform,
      enabled ? target.touch : target.clickBounds,
    );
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

  /// Whether a click at [position] falls within [RenderTouchTarget.near]
  /// of [target]'s circle, which [transform] takes to this scope.
  static bool _onCircleOf(
    RenderTouchTarget target,
    Matrix4 transform,
    Offset position,
  ) {
    final inverse = Matrix4.tryInvert(transform);
    if (inverse == null) return false;
    final local = MatrixUtils.transformPoint(inverse, position);
    return (local - target.size.center(Offset.zero)).distance <=
        target.size.shortestSide / 2 + target.near!;
  }

  /// Whether [over] is drawn over [under]: their nearest common ancestor
  /// lays the pieces it holds them in over one another, as a stack does,
  /// and [over]'s comes after [under]'s, so that it is painted after it and
  /// hit before it. Pieces laid side by side, as a row's, a column's or a
  /// scroll's are, are drawn over none.
  static bool _drawnOver(RenderObject over, RenderObject under) {
    final path = <RenderObject, RenderObject>{};
    for (var child = under; child.parent != null; child = child.parent!) {
      path[child.parent!] = child;
    }
    for (var child = over; child.parent != null; child = child.parent!) {
      final other = path[child.parent!];
      if (other == null) continue;
      // Their nearest common ancestor: one holds the other, or each has
      // its piece.
      return !identical(other, child) &&
          child.parentData is StackParentData &&
          _after(child, other);
    }
    return false;
  }

  /// Whether [later] comes after [earlier] among their parent's children.
  static bool _after(RenderObject later, RenderObject earlier) {
    for (var at = _nextOf(earlier); at != null; at = _nextOf(at)) {
      if (identical(at, later)) return true;
    }
    return false;
  }

  static RenderObject? _nextOf(RenderObject child) =>
      switch (child.parentData) {
        final ContainerParentDataMixin<RenderObject> data => data.nextSibling,
        _ => null,
      };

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

/// What says more of a control from outside it, as the tip that stands round
/// it does. Round one control alone, with nothing beside it, its words are
/// that control's: heard with it, where it's a node of its own for screen
/// readers. Round more than that, as a row of several, they stay with what it
/// stands round.
mixin SaysMoreOfControl on RenderObject {
  RenderTouchTarget? _control;

  /// What it says, and which way it's read; null for nothing.
  ({String words, TextDirection? direction})? get more;

  /// Whether its control says it.
  bool get saidByControl => _control?._apartNow ?? false;

  /// After what it says changed.
  void saysAnew() {
    markNeedsSemanticsUpdate();
    _control?.markNeedsSemanticsUpdate();
  }
}

/// What says to screen readers that the keyboard is on it (`KeyStops`).
abstract interface class SaysKeyed implements RenderBox {
  set keyed(bool value);
}

/// The render object of a [TouchTarget].
class RenderTouchTarget extends RenderProxyBox implements SaysKeyed {
  RenderTouchTarget({
    required this._phone,
    required this._active,
    this._least = minTouch,
    this._reach = EdgeInsets.zero,
    this.near,
    this._apart = false,
    this.over = false,
  });

  /// [TouchTarget.least].
  double get least => _least;
  double _least;
  set least(double value) {
    if (_least == value) return;
    _least = value;
    _saysAnew();
  }

  /// [TouchTarget.reach].
  EdgeInsets get reach => _reach;
  EdgeInsets _reach;
  set reach(EdgeInsets value) {
    if (_reach == value) return;
    _reach = value;
    markNeedsSemanticsUpdate();
  }

  /// [TouchTarget.near].
  double? near;

  /// [TouchTarget.over].
  bool over;

  /// [TouchTarget.apart].
  bool _apart;
  set apart(bool value) {
    if (_apart == value) return;
    _apart = value;
    _saysAnew();
  }

  bool _phone;
  set phone(bool value) {
    if (_phone == value) return;
    _phone = value;
    _saysAnew();
  }

  bool _active;
  bool get active => _active;
  set active(bool value) {
    if (_active == value) return;
    _active = value;
    _saysAnew();
  }

  /// After what makes it a node of its own changed.
  void _saysAnew() {
    markNeedsSemanticsUpdate();
    _more?.markNeedsSemanticsUpdate();
  }

  bool _keyed = false;
  @override
  set keyed(bool value) {
    if (_keyed == value) return;
    _keyed = value;
    markNeedsSemanticsUpdate();
  }

  RenderTouchTargets? _scope;

  /// What says more of it from outside, standing round it alone.
  SaysMoreOfControl? _more;

  /// What it takes of touch on the phone: what it draws and its [reach],
  /// grown to [least] across and down, away from the sides it reaches, or
  /// evenly on both.
  Rect get touch {
    final reached = Rect.fromLTRB(
      -reach.left,
      -reach.top,
      size.width + reach.right,
      size.height + reach.bottom,
    );
    final (left, right) = _grown(
      least - reached.width,
      before: reach.left,
      after: reach.right,
    );
    final (top, bottom) = _grown(
      least - reached.height,
      before: reach.top,
      after: reach.bottom,
    );
    return Rect.fromLTRB(
      reached.left - left,
      reached.top - top,
      reached.right + right,
      reached.bottom + bottom,
    );
  }

  /// How [missing] splits before and after it: all of it away from the one
  /// side it reaches by [before] or [after], else half each.
  static (double, double) _grown(
    double missing, {
    required double before,
    required double after,
  }) {
    final grows = math.max(0.0, missing);
    return switch ((before > 0, after > 0)) {
      (false, true) => (grows, 0.0),
      (true, false) => (0.0, grows),
      _ => (grows / 2, grows / 2),
    };
  }

  /// What a click on the desktop can fall in to take it: what it draws,
  /// [near] past it, of which only its circle counts.
  Rect get clickBounds => (Offset.zero & size).inflate(near ?? 0);

  /// Whether it is larger to touch than it draws, which only the phone's
  /// touch and its readers see.
  bool get _large => _phone && _active && least > 0;

  /// Whether it's a node of its own for screen readers.
  bool get _apartNow => _large || _apart;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var above = parent;
    var alone = true;
    while (above != null && above is! RenderTouchTargets) {
      if (alone && above is SaysMoreOfControl) {
        // Known here first: told anew, this describes itself at once.
        _more = above;
        above
          .._control = this
          ..saysAnew();
      }
      alone =
          alone &&
          _more == null &&
          above is RenderObjectWithChildMixin &&
          above is! RenderTouchTarget;
      above = above.parent;
    }
    _scope = above as RenderTouchTargets?;
    _scope?._targets.add(this);
  }

  @override
  void detach() {
    _scope?._targets.remove(this);
    _scope = null;
    if (_more case final more? when identical(more._control, this)) {
      more._control = null;
      more.markNeedsSemanticsUpdate();
    }
    _more = null;
    super.detach();
  }

  @override
  Rect get semanticBounds => _large ? touch : super.semanticBounds;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (_keyed) config.isFocused = true;
    // A node of its own, as large as its touch, which takes what the
    // control says of itself, and what's said of it round it.
    if (!_apartNow) return;
    config.isSemanticBoundary = true;
    if (_more?.more case (:final words, :final direction)?) {
      config
        ..tooltip = words
        ..textDirection = direction;
    }
  }
}
