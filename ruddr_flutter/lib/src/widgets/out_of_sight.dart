import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [child] kept built while [hidden]: still and out of sight, taking no tap,
/// painting nothing and moving nothing, its consumers' providers waiting
/// until it shows again ([TickerMode]), and laid out as it last showed, so
/// that it costs nothing while hidden, whatever moves around it (A181).
/// Shown or hidden, the same widgets stand around it, so that it is never
/// built anew as it hides or shows: a chat's view kept out of sight (A131),
/// and what a fold or a list keeps of what it folded away. What it holds,
/// hidden or [leaving], stands as it stood ([holdsOf]).
class OutOfSight extends StatelessWidget {
  const OutOfSight({
    super.key,
    required this.hidden,
    this.leaving = false,
    this.stands = false,
    this.excludesFocus = true,
    required this.child,
  });

  final bool hidden;

  /// Whether it is on its way out of sight, fading as the view that takes
  /// its place comes: it stands as it was laid out, cut where the room it
  /// has now ends, rather than laid out again for room it goes from, as a
  /// docked panel coming with that view takes.
  final bool leaving;

  /// Whether what takes its place, while it's [leaving], isn't there yet: it's
  /// drawn whole, past the room it has now too, since nothing else is there.
  final bool stands;

  /// Whether it takes no key or focus while hidden, as a chat's view with
  /// its composer must ([ExcludeFocus]). Focus tells such a change after
  /// the frame it hides in, which asks one more: what holds nothing that
  /// takes keys, as the rail's rows and views, goes without, so that it
  /// rests as its fold ends.
  final bool excludesFocus;

  final Widget child;

  /// Whether what stands over [context] is held as it stood, out of sight,
  /// kept or on its way out, under an [OutOfSight] or two: what of it would
  /// follow the window around it, as the room a header row leaves the
  /// window's buttons, stays as it was (A280).
  static bool holdsOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Holding>()?.holds ?? false;

  @override
  Widget build(BuildContext context) {
    final holds = hidden || leaving;
    return Offstage(
      offstage: hidden,
      child: _Held(
        holds: holds,
        cuts: !stands,
        child: _Holding(
          holds: holds || holdsOf(context),
          child: TickerMode(
            enabled: !hidden,
            child: excludesFocus
                ? ExcludeFocus(excluding: hidden, child: child)
                : child,
          ),
        ),
      ),
    );
  }
}

/// Whether what an [OutOfSight] holds stands held as it stood.
class _Holding extends InheritedWidget {
  const _Holding({required this.holds, required super.child});

  final bool holds;

  @override
  bool updateShouldNotify(_Holding oldWidget) => holds != oldWidget.holds;
}

/// [child] laid out in the room it had as it last showed while it [holds],
/// whatever room it has now, and cut to that: what it holds lays out
/// nothing again, nor builds what its layout builds.
class _Held extends SingleChildRenderObjectWidget {
  const _Held({required this.holds, required this.cuts, super.child});

  final bool holds;

  /// Whether it's cut to the room it has now.
  final bool cuts;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHeld(holds, cuts);

  @override
  void updateRenderObject(BuildContext context, _RenderHeld renderObject) =>
      renderObject
        ..holds = holds
        ..cuts = cuts;
}

class _RenderHeld extends RenderProxyBox {
  _RenderHeld(this._holds, this._cuts);

  bool _cuts;

  set cuts(bool cuts) {
    if (cuts == _cuts) return;
    _cuts = cuts;
    markNeedsPaint();
  }

  bool _holds;

  set holds(bool holds) {
    if (holds == _holds) return;
    _holds = holds;
    markNeedsLayout();
  }

  /// The room it was laid out in as it last showed.
  BoxConstraints? _shown;

  final _cut = LayerHandle<ClipRectLayer>();

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    if (!_holds || _shown == null) _shown = constraints;
    child.layout(_shown!, parentUsesSize: true);
    size = constraints.constrain(child.size);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (_cuts &&
        (child.size.width > size.width || child.size.height > size.height)) {
      _cut.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        super.paint,
        oldLayer: _cut.layer,
      );
    } else {
      _cut.layer = null;
      super.paint(context, offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      size.contains(position) &&
      super.hitTestChildren(result, position: position);

  @override
  void dispose() {
    _cut.layer = null;
    super.dispose();
  }
}
