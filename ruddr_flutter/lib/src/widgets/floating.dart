import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'whole_pixels.dart';

/// What floats from the anchor that holds it, in the window's overlay, while
/// [controller] shows it: the one placer for what floats from an anchor
/// (A67b's re-check), as the card beside a row of Needs you. Laid out from
/// where the anchor is in every frame, it follows the anchor as it moves;
/// [place] stands it at the anchor, and it is kept [margin] inside the
/// window on both axes, no larger than the window leaves it, so what doesn't
/// fit scrolls. [growth] grows it from the point of it nearest the anchor's
/// corner it stands at, and folds it back there, as it fades (motion.md,
/// sheets, menus and popovers), or it [rises].
///
/// Popover's menus under their controls stand on it ([FloatBelow]), and
/// those over their controls ([FloatOver]), and so does the note dialog
/// ([FloatOverEnd]). What floats from a [part] of its anchor stands at that
/// part, as the list a box opens at the line its mark is on, while it's
/// open: from the frame it starts folding, it keeps where it last stood and
/// where it last grew from until it's gone, whatever its anchor does
/// meanwhile (A281).
class Floating extends StatelessWidget {
  const Floating({
    super.key,
    required this.controller,
    required this.place,
    required this.growth,
    required this.floating,
    required this.child,
    this.margin = 8,
    this.rises = false,
    this.part,
    this.heard,
  });

  final OverlayPortalController controller;

  /// Where it stands at its anchor, read as it shows, in the context of what
  /// floats: what a place reads there, as the keyboard's top, comes again
  /// only while it shows, so that a closed one, as each message's menu,
  /// builds again for none of the keyboard's steps (A178).
  final FloatPlace Function(BuildContext context) place;

  final Animation<double> growth;

  /// What floats.
  final WidgetBuilder floating;

  /// The anchor.
  final Widget child;

  /// The room it leaves to the window's edges.
  final double margin;

  /// Whether, standing over its anchor, it rises from behind the anchor's
  /// top edge at its full size as [growth] grows, rather than growing from
  /// the anchor's corner, and sinks back behind it as it folds: nothing of
  /// it shows under that edge, on its way or at rest, so it comes out of
  /// what the anchor stands in, as Providers and This PC come out of the
  /// status bar (panels/p1 A; motion.md). Nothing of it scales or fades.
  final bool rises;

  /// The part of its anchor it stands at, in the anchor's own coordinates,
  /// read as the anchor lays out, as the line of a box an @ is on (A281);
  /// the whole anchor where it gives none.
  final Rect? Function(RenderBox anchor)? part;

  /// Whether what floats now is something a screen reader comes to, as a
  /// menu, the list a box opens or why a name was refused. It comes to it from
  /// the node its anchor is in, by a mark Flutter leaves on it; and a node
  /// keeps one mark alone. In a node that holds another portal's too, as the
  /// one a chat's composer is in on the desktop, it would never come to it: so
  /// while this is so, the anchor has a node of its own (A745). None for what
  /// its anchor says itself, as a tip, which never parts it from the words
  /// around it.
  final bool? heard;

  @override
  Widget build(BuildContext context) => switch (heard) {
    final heard? => Semantics(container: heard, child: _portal(context)),
    null => _portal(context),
  };

  Widget _portal(
    BuildContext context,
  ) => OverlayPortal.overlayChildLayoutBuilder(
    controller: controller,
    overlayChildBuilder: (floated, info) {
      // The anchor's box, the portal's, which lays its child out where it
      // stands itself.
      final box = part == null ? null : context.findRenderObject();
      final anchor = MatrixUtils.transformRect(
        info.childPaintTransform,
        (box is RenderBox ? part!(box) : null) ?? Offset.zero & info.childSize,
      );
      final placement = place(floated);
      final content = floating(floated);
      return rises
          ? _Float(
              anchor: anchor,
              place: placement,
              margin: margin,
              growth: growth,
              rises: true,
              child: content,
            )
          : FloatingAt(
              anchor: anchor,
              place: placement,
              margin: margin,
              growth: growth,
              holds: part != null && growth.status == AnimationStatus.reverse,
              // A mark's place falls between the window's points. Aligning
              // the list there to whole pixels keeps its type sharp (A326).
              screenRatio: part == null ? null : screenRatioOf(floated),
              child: content,
            );
    },
    child: child,
  );
}

/// An overlay entry owned by a control. Its content takes the control's
/// themes, and shows what the control's build gives it in that same frame,
/// wherever the control builds, as in a [LayoutBuilder]. While the control is
/// out of the tree, from where nothing over it can be looked up, until it
/// comes back in the same frame or goes for good, it keeps what it last
/// built.
class FloatingEntry {
  OverlayEntry? _entry;
  WidgetBuilder? _panel;
  CapturedThemes? _themes;
  Widget _built = const SizedBox.shrink();

  /// What builds its content, in the overlay's layout.
  final _content = GlobalKey();

  bool get isShowing => _panel != null;

  void show(
    BuildContext origin,
    WidgetBuilder panel, {
    VoidCallback? onInsert,
  }) {
    final wasShowing = isShowing;
    _panel = panel;
    if (wasShowing) {
      rebuild();
      return;
    }
    _afterBuild(() {
      if (!_stands(origin) || !isShowing || _entry != null) return;
      final overlay = Overlay.of(origin);
      final entry = _entry = OverlayEntry(
        // A field in the panel may take focus as it builds. Build in the
        // layout pass, once the overlay and its controls are laid out.
        builder: (_) => _AfterOrigin(
          origin: _boxOf(origin),
          child: LayoutBuilder(
            key: _content,
            builder: (_, _) {
              if (_stands(origin)) {
                _themes = InheritedTheme.capture(
                  from: origin,
                  to: overlay.context,
                );
              }
              final panel = Builder(
                builder: (context) {
                  if (_panel case final build? when _stands(origin)) {
                    _built = Focus(
                      parentNode: Focus.maybeOf(
                        origin,
                        scopeOk: true,
                        createDependency: false,
                      ),
                      canRequestFocus: false,
                      skipTraversal: true,
                      includeSemantics: false,
                      child: build(context),
                    );
                  }
                  return _built;
                },
              );
              return _themes?.wrap(panel) ?? panel;
            },
          ),
        ),
      );
      overlay.insert(entry);
      onInsert?.call();
    });
  }

  /// Builds its content again: in this frame when the control calls it as it
  /// builds, since the content builds after it.
  void rebuild() {
    final entry = _entry;
    if (entry == null) return;
    final content = _content.currentContext as Element?;
    final after = content?.findAncestorRenderObjectOfType<_RenderAfterOrigin>();
    if (_building && content != null && (after?._toLayOut ?? false)) {
      content.markNeedsBuild();
    } else {
      _afterBuild(() => _entry?.markNeedsBuild());
    }
  }

  void hide() {
    final entry = _entry;
    _entry = null;
    _panel = null;
    _themes = null;
    _built = const SizedBox.shrink();
    entry
      ?..remove()
      ..dispose();
  }

  /// Whether [origin] stands in the tree, where what's over it can be looked
  /// up: an element taken out of it is mounted still until the frame ends,
  /// what it draws already out.
  static bool _stands(BuildContext origin) =>
      origin.mounted && (_boxOf(origin)?.attached ?? true);

  static RenderObject? _boxOf(BuildContext origin) =>
      (origin as Element).renderObject;

  /// Whether the frame builds and lays out now.
  static bool get _building =>
      SchedulerBinding.instance.schedulerPhase ==
      SchedulerPhase.persistentCallbacks;

  static void _afterBuild(VoidCallback action) {
    if (_building) {
      SchedulerBinding.instance.addPostFrameCallback((_) => action());
    } else {
      action();
    }
  }
}

/// [child], a [FloatingEntry]'s content, laid out after its [origin], a
/// control, and all over it, as an [OverlayPortal]'s is, though it paints in
/// an entry of its own: so it stands where the control does now, and takes
/// what the control gives it as it builds, in the same frame.
class _AfterOrigin extends StatelessWidget {
  const _AfterOrigin({required this.origin, required this.child});

  final RenderObject? origin;
  final Widget child;

  @override
  Widget build(BuildContext context) => _OverlayRoom(
    child: _LaidOutAfter(origin: origin, child: child),
  );
}

/// Spans the window as the overlay lays it out, and leaves [_LaidOutAfter]
/// for after its origin.
class _OverlayRoom extends SingleChildRenderObjectWidget {
  const _OverlayRoom({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderOverlayRoom();
}

class _RenderOverlayRoom extends RenderProxyBox {
  @override
  void performLayout() {
    size = constraints.biggest;
    final late = child! as _RenderAfterOrigin;
    invokeLayoutCallback((_) => late.layoutFromOverlay(constraints));
  }
}

class _LaidOutAfter extends SingleChildRenderObjectWidget {
  const _LaidOutAfter({required this.origin, required super.child});

  final RenderObject? origin;

  @override
  _RenderAfterOrigin createRenderObject(BuildContext context) =>
      _RenderAfterOrigin(origin);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderAfterOrigin renderObject,
  ) => renderObject.origin = origin;
}

class _RenderAfterOrigin extends RenderProxyBox {
  _RenderAfterOrigin(this._origin);

  RenderObject? _origin;
  set origin(RenderObject? value) {
    if (identical(value, _origin)) return;
    _origin = value;
    markNeedsLayout();
  }

  /// Whether this frame has yet to lay it out: until then, what it holds
  /// can be marked to build, by a control that builds in its own layout too.
  bool _toLayOut = true;

  bool _layingFromOverlay = false;

  @override
  void markNeedsLayout() {
    _toLayOut = true;
    super.markNeedsLayout();
  }

  /// Takes the overlay's [room], and is laid out itself after its origin.
  void layoutFromOverlay(BoxConstraints room) {
    final anew = _toLayOut || !hasSize || room != constraints;
    _layingFromOverlay = true;
    layout(room);
    _layingFromOverlay = false;
    // Flutter visits dirty layout boundaries by depth. Keep it after the
    // control even though it paints in a separate overlay entry.
    if (_origin case final origin? when origin.owner == owner) {
      origin.redepthChild(this);
    }
    if (anew) markNeedsLayout();
  }

  // Laid out in every frame that comes, once the control is.
  int? _next;

  void _again(Duration _) {
    _next = null;
    markNeedsLayout();
  }

  @override
  void detach() {
    if (_next case final next?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(next);
      _next = null;
    }
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    if (_layingFromOverlay) return;
    _toLayOut = false;
    child?.layout(BoxConstraints.tight(size));
    _next ??= SchedulerBinding.instance.scheduleFrameCallback(
      _again,
      scheduleNewFrame: false,
    );
  }
}

/// The semantics of an interactive overlay, at its overlay entry so that
/// the block applies across the whole window, including for a nested menu. A
/// screen reader hears the title of what it holds as it opens ([RouteTitle]),
/// and "Menu" for a panel with none.
class FloatingRouteSemantics extends StatelessWidget {
  const FloatingRouteSemantics({
    super.key,
    this.active = true,
    this.dialog = false,
    required this.child,
  });

  final bool active;
  final bool dialog;
  final Widget child;

  @override
  Widget build(BuildContext context) => BlockSemantics(
    blocking: active,
    child: _RouteScope(active: active, dialog: dialog, child: child),
  );
}

class _RouteScope extends SingleChildRenderObjectWidget {
  const _RouteScope({
    required this.active,
    required this.dialog,
    required super.child,
  });

  final bool active;
  final bool dialog;

  @override
  RenderRouteScope createRenderObject(BuildContext context) => RenderRouteScope(
    active: active,
    dialog: dialog,
    textDirection: Directionality.of(context),
  );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderRouteScope renderObject,
  ) => renderObject
    ..active = active
    ..dialog = dialog
    ..textDirection = Directionality.of(context);
}

/// Says that what it holds is a route of its own, and names it where no
/// [RouteTitle] in it does.
class RenderRouteScope extends RenderProxyBox {
  RenderRouteScope({
    required this._active,
    required this._dialog,
    required this._textDirection,
  });

  bool _active;
  set active(bool value) {
    if (value == _active) return;
    _active = value;
    markNeedsSemanticsUpdate();
  }

  bool _dialog;
  set dialog(bool value) {
    if (value == _dialog) return;
    _dialog = value;
    markNeedsSemanticsUpdate();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsSemanticsUpdate();
  }

  /// The titles that stand in it.
  final _titles = <Object>{};

  void _titled(Object title, {required bool stands}) {
    final had = _titles.isNotEmpty;
    stands ? _titles.add(title) : _titles.remove(title);
    if (had != _titles.isNotEmpty && attached) markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (!_active) return;
    config
      ..isSemanticBoundary = true
      ..explicitChildNodes = true
      ..scopesRoute = true;
    if (_dialog) config.role = SemanticsRole.dialog;
    if (!_dialog && _titles.isEmpty) {
      config
        ..namesRoute = true
        ..label = 'Menu'
        ..textDirection = _textDirection;
    }
  }
}

/// The title of a sheet, a dialog or a panel, which a screen reader hears as
/// it opens and finds as its heading; or, around the whole of a panel that
/// draws none, the name it [says], as Go to's.
class RouteTitle extends StatelessWidget {
  const RouteTitle({super.key, this.says, required this.child});

  final String? says;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: says != null,
    namesRoute: true,
    label: says,
    headingLevel: says == null ? 1 : null,
    child: _TellsRoute(child: child),
  );
}

/// Tells the [RenderRouteScope] around it, if any, that its title stands.
class _TellsRoute extends SingleChildRenderObjectWidget {
  const _TellsRoute({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTellsRoute();
}

class _RenderTellsRoute extends RenderProxyBox {
  RenderRouteScope? _scope;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    RenderObject? above = parent;
    while (above != null && above is! RenderRouteScope) {
      above = above.parent;
    }
    _scope = above as RenderRouteScope?;
    _scope?._titled(this, stands: true);
  }

  @override
  void detach() {
    _scope?._titled(this, stands: false);
    _scope = null;
    super.detach();
  }
}

/// [child], floating at [anchor] as [Floating] stands what floats at its
/// anchor's widget, growing from its corner and fading in as [growth]
/// grows: for what floats from a place with no widget of its own, as a
/// selection's menu at the pointer (`SelectionMenu`), [anchor] in the space
/// of what holds it, which it spans, keeping [margin] to its edges.
class FloatingAt extends StatelessWidget {
  const FloatingAt({
    super.key,
    required this.anchor,
    required this.place,
    required this.growth,
    required this.child,
    this.margin = 8,
    this.holds = false,
    this.screenRatio,
  }) : target = null,
       rises = false;

  /// Places what a [FloatingEntry] shows at its control, [target]. The entry
  /// is its own semantics scope, so a menu can silence the view containing
  /// the control. What stands in its control's own view does so too, as a
  /// [StandingCard]. It follows the control, and stays where that last stood
  /// once it has gone.
  const FloatingAt.control({
    super.key,
    required this.target,
    required this.place,
    required this.growth,
    required this.child,
    this.margin = 8,
    this.rises = false,
  }) : anchor = Rect.zero,
       holds = false,
       screenRatio = null;

  final Rect anchor;
  final RenderBox? target;
  final FloatPlace place;
  final Animation<double> growth;
  final Widget child;
  final double margin;

  /// The screen's pixels a point of the window, where it stands on the
  /// screen's whole pixels; none where it stands where its place falls.
  final double? screenRatio;

  /// Whether it keeps where it last stood and where it last grew from,
  /// [anchor] read no more: as what floats from a part of its anchor
  /// ([Floating.part]) folds (A281).
  final bool holds;
  final bool rises;

  @override
  Widget build(BuildContext context) => _Float(
    anchor: anchor,
    target: target,
    place: place,
    margin: margin,
    growth: growth,
    rises: rises,
    holds: holds,
    screenRatio: screenRatio,
    child: rises ? child : FadeTransition(opacity: growth, child: child),
  );
}

/// Where [Floating] stands what floats at its anchor, before it keeps it
/// inside the window.
abstract class FloatPlace {
  const FloatPlace();

  /// The most room what floats has, its anchor at [anchor] in a [window]
  /// that large, [margin] kept to its edges.
  Size room(Rect anchor, Size window, double margin);

  /// Where what floats, [size] large, stands at its anchor at [anchor], in a
  /// [window] that large, [margin] kept to its edges.
  Offset at(Rect anchor, Size size, Size window, double margin);

  /// The anchor's corner what floats stands at, which it grows from.
  Offset home(Rect anchor);
}

/// Stands what floats [gap] past its anchor's right edge, level with its
/// top, no wider than the room there.
class FloatBeside extends FloatPlace {
  const FloatBeside({required this.gap});

  final double gap;

  @override
  Size room(Rect anchor, Size window, double margin) => Size(
    math.max(0, window.width - margin - (anchor.right + gap)),
    double.infinity,
  );

  @override
  Offset at(Rect anchor, Size size, Size window, double margin) =>
      Offset(anchor.right + gap, anchor.top);

  @override
  Offset home(Rect anchor) => anchor.topRight;

  @override
  bool operator ==(Object other) => other is FloatBeside && other.gap == gap;

  @override
  int get hashCode => gap.hashCode;
}

/// Where the room for what floats in [context]'s window ends: the
/// keyboard's top, or the system's bar at the screen's foot
/// ([FloatBelow.foot]).
double floatingFootOf(BuildContext context) =>
    MediaQuery.sizeOf(context).height -
    MediaQuery.viewInsetsOf(context).bottom -
    MediaQuery.paddingOf(context).bottom;

/// The side of its anchor what floats took as it opened, which it keeps while
/// it stands ([FloatBelow.side]): one for each time it opens.
class FloatSide {
  bool? _over;
}

/// Stands what floats [gap] under its anchor, its left edge [outdent] left
/// of the anchor's, or with [toEnd] its right edge [outdent] right of the
/// anchor's, no taller than the room down to [gap] over [foot] (the
/// keyboard's top, or the system's bar at the screen's foot) or the window's
/// margin, whichever is higher. What doesn't fit scrolls (MenuPanel), or
/// with [orAbove] stands over the anchor.
class FloatBelow extends FloatPlace {
  const FloatBelow({
    required this.gap,
    this.outdent = 0,
    this.foot = double.infinity,
    this.toEnd = false,
    this.orAbove = false,
    this.needs,
    this.side,
  }) : assert(
         side == null || needs != null,
         'It takes the side it keeps by the room it needs.',
       );

  /// What floats at the pointer, as a row's menu on its right-click
  /// (RightClickMenu) or the menu of the words you selected
  /// (`SelectionMenu`): its corner at the pointer, under it, or over it,
  /// its foot there, growing from that corner, where it doesn't fit under
  /// it whole; where neither side holds it whole, on the taller, where it
  /// scrolls (L512).
  const FloatBelow.atPointer({this.foot = double.infinity})
    : gap = 0,
      outdent = 0,
      toEnd = false,
      orAbove = true,
      needs = null,
      side = null;

  final double gap;
  final double outdent;
  final double foot;

  /// Whether it stands on the anchor's right edge rather than its left, as
  /// under a control near the window's end: it grows from the anchor's
  /// bottom right corner then.
  final bool toEnd;

  /// Whether, needing more room than there is under the anchor, it stands
  /// [gap] over it instead, where there is more, as a unit's card over its
  /// bar near the window's foot (L166). It grows from the corner of its
  /// foot nearest the anchor's then.
  final bool orAbove;

  /// The room it takes its side by with [orAbove], whatever it needs as it
  /// stands, so that it keeps its side as it grows; null for what it needs.
  final double? needs;

  /// The side it took by [needs] as it opened, kept while it stands, however
  /// its anchor moves meanwhile, as a name of code does while its card folds
  /// away over the code scrolling (L714); null for one that takes its side
  /// anew wherever its anchor is.
  final FloatSide? side;

  /// Whether what floats, [height] tall, stands over the anchor.
  bool _over(double height, Rect anchor, Size window, double margin) {
    if (side?._over case final over?) return over;
    final below = _below(anchor, window, margin);
    final over = orAbove && height > below && _above(anchor, margin) > below;
    side?._over = over;
    return over;
  }

  /// The room under the anchor.
  double _below(Rect anchor, Size window, double margin) => math.max(
    0,
    math.min(foot - gap, window.height - margin) - (anchor.bottom + gap),
  );

  /// The room over the anchor.
  double _above(Rect anchor, double margin) =>
      math.max(0, anchor.top - gap - margin);

  @override
  Size room(Rect anchor, Size window, double margin) =>
      Size(double.infinity, switch (needs) {
        final needs? when _over(needs, anchor, window, margin) => _above(
          anchor,
          margin,
        ),
        null when orAbove => math.max(
          _below(anchor, window, margin),
          _above(anchor, margin),
        ),
        _ => _below(anchor, window, margin),
      });

  @override
  Offset at(Rect anchor, Size size, Size window, double margin) {
    final over = _over(needs ?? size.height, anchor, window, margin);
    return Offset(
      toEnd ? anchor.right + outdent - size.width : anchor.left - outdent,
      over ? anchor.top - gap - size.height : anchor.bottom + gap,
    );
  }

  @override
  Offset home(Rect anchor) => toEnd ? anchor.bottomRight : anchor.bottomLeft;

  @override
  bool operator ==(Object other) =>
      other is FloatBelow &&
      other.gap == gap &&
      other.outdent == outdent &&
      other.foot == foot &&
      other.toEnd == toEnd &&
      other.orAbove == orAbove &&
      other.needs == needs &&
      other.side == side;

  @override
  int get hashCode =>
      Object.hash(gap, outdent, foot, toEnd, orAbove, needs, side);
}

/// Stands what floats [gap] over its anchor, its right edge on the anchor's,
/// or [outdent] past it, or its [left] edge on the anchor's, no taller than
/// the room up to [gap] under [top], the system's bar at the screen's top:
/// what doesn't fit scrolls (PopPanel). Popover's menus over their controls
/// stand on it, as Providers over the status bar's figures: it grows from
/// the anchor's top corner on its side, and folds back there.
class FloatOver extends FloatPlace {
  const FloatOver({
    required this.gap,
    this.left = false,
    this.outdent = 0,
    this.top = 0,
  });

  final double gap;
  final bool left;
  final double outdent;
  final double top;

  @override
  Size room(Rect anchor, Size window, double margin) =>
      Size(double.infinity, math.max(0, anchor.top - gap - top - gap));

  @override
  Offset at(Rect anchor, Size size, Size window, double margin) => Offset(
    left ? anchor.left : anchor.right + outdent - size.width,
    anchor.top - gap - size.height,
  );

  @override
  Offset home(Rect anchor) =>
      left ? anchor.topLeft : anchor.topRight + Offset(outdent, 0);

  @override
  bool operator ==(Object other) =>
      other is FloatOver &&
      other.gap == gap &&
      other.left == left &&
      other.outdent == outdent &&
      other.top == top;

  @override
  int get hashCode => Object.hash(gap, left, outdent, top);
}

/// Stands what floats [gap] over its anchor, against the window's end, which
/// leaves it its margin, no taller than the room up to the window's margin,
/// as the note dialog stands over the status bar's end (design page 20, v2):
/// it grows from the anchor's top middle, where that is under it, and folds
/// back there.
class FloatOverEnd extends FloatPlace {
  const FloatOverEnd({required this.gap});

  final double gap;

  @override
  Size room(Rect anchor, Size window, double margin) =>
      Size(double.infinity, math.max(0, anchor.top - gap - margin));

  @override
  Offset at(Rect anchor, Size size, Size window, double margin) =>
      Offset(window.width - size.width, anchor.top - gap - size.height);

  @override
  Offset home(Rect anchor) => anchor.topCenter;

  @override
  bool operator ==(Object other) => other is FloatOverEnd && other.gap == gap;

  @override
  int get hashCode => gap.hashCode;
}

/// Stands what floats [gap] over its anchor, its left edge on the anchor's,
/// or with [toEnd] its right edge on the anchor's, as a row's tap tip over
/// its end (design page 66's `.ps .tp`), or with [span] as wide as the
/// anchor, no taller than the room up to the window's margin, or to [top]
/// (the system's bar at the screen's top), whichever is lower: the list @
/// opens over its box (design page 16's `.ml`, A85). It grows from the
/// anchor's top corner it stands on, and folds back there. What doesn't fit
/// scrolls, or with [orBelow] stands under the anchor.
class FloatAbove extends FloatPlace {
  const FloatAbove({
    required this.gap,
    this.span = false,
    this.toEnd = false,
    this.top = 0,
    this.orBelow = false,
  });

  final double gap;
  final bool span;
  final bool toEnd;
  final double top;

  /// Whether, needing more room than there is over the anchor, it stands
  /// [gap] under it instead, where there is more, as the list a box opens
  /// at a line near the window's top (L166; A281). It grows from the corner
  /// of its top nearest the anchor's then.
  final bool orBelow;

  /// The room over the anchor.
  double _above(Rect anchor, double margin) =>
      math.max(0, anchor.top - gap - math.max(margin, top));

  /// The room under the anchor.
  double _below(Rect anchor, Size window, double margin) =>
      math.max(0, window.height - margin - (anchor.bottom + gap));

  @override
  Size room(Rect anchor, Size window, double margin) => Size(
    span ? anchor.width : double.infinity,
    orBelow
        ? math.max(_above(anchor, margin), _below(anchor, window, margin))
        : _above(anchor, margin),
  );

  @override
  Offset at(Rect anchor, Size size, Size window, double margin) {
    final above = _above(anchor, margin);
    final under =
        orBelow &&
        size.height > above &&
        _below(anchor, window, margin) > above;
    return Offset(
      toEnd ? anchor.right - size.width : anchor.left,
      under ? anchor.bottom + gap : anchor.top - gap - size.height,
    );
  }

  @override
  Offset home(Rect anchor) => toEnd ? anchor.topRight : anchor.topLeft;

  @override
  bool operator ==(Object other) =>
      other is FloatAbove &&
      other.gap == gap &&
      other.span == span &&
      other.toEnd == toEnd &&
      other.top == top &&
      other.orBelow == orBelow;

  @override
  int get hashCode => Object.hash(gap, span, toEnd, top, orBelow);
}

class _Float extends SingleChildRenderObjectWidget {
  const _Float({
    required this.anchor,
    this.target,
    required this.place,
    required this.margin,
    required this.growth,
    required this.rises,
    this.holds = false,
    this.screenRatio,
    super.child,
  });

  final Rect anchor;
  final RenderBox? target;
  final FloatPlace place;
  final double margin;
  final Animation<double> growth;
  final bool rises;
  final bool holds;
  final double? screenRatio;

  @override
  _RenderFloat createRenderObject(BuildContext context) => _RenderFloat(
    anchor: anchor,
    target: target,
    place: place,
    margin: margin,
    growth: growth,
    rises: rises,
    holds: holds,
    screenRatio: screenRatio,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderFloat renderObject) {
    // One at its control reads where that is as it's laid out, and stands
    // where it last stood once the control has gone.
    if (target == null) renderObject.anchor = anchor;
    renderObject
      ..target = target
      ..place = place
      ..margin = margin
      ..growth = growth
      ..rises = rises
      ..holds = holds
      ..screenRatio = screenRatio;
  }
}

/// Spans the overlay; lays what floats out and stands it as [_Float] says,
/// and paints it scaled by its growth around where it grows from, or lower
/// by what is left of its rise ([Floating.rises]). While it [holds], it
/// keeps where it last stood and where it last grew from.
class _RenderFloat extends RenderShiftedBox
    with RenderObjectWithLayoutCallbackMixin {
  _RenderFloat({
    required this._anchor,
    required this._target,
    required this._place,
    required this._margin,
    required this._growth,
    required this._rises,
    required this._holds,
    required this._screenRatio,
  }) : super(null);

  Rect _anchor;
  set anchor(Rect value) {
    if (value == _anchor) return;
    _anchor = value;
    markNeedsLayout();
  }

  RenderBox? _target;
  set target(RenderBox? value) {
    if (identical(value, _target)) return;
    _target = value;
    markNeedsLayout();
  }

  FloatPlace _place;
  set place(FloatPlace value) {
    if (value == _place) return;
    _place = value;
    markNeedsLayout();
  }

  double _margin;
  set margin(double value) {
    if (value == _margin) return;
    _margin = value;
    markNeedsLayout();
  }

  Animation<double> _growth;
  set growth(Animation<double> value) {
    if (value == _growth) return;
    if (attached) {
      _growth.removeListener(_grew);
      value.addListener(_grew);
    }
    _growth = value;
    _grew();
  }

  bool _rises;
  set rises(bool value) {
    if (value == _rises) return;
    _rises = value;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  bool _holds;
  set holds(bool value) {
    if (value == _holds) return;
    _holds = value;
    markNeedsLayout();
  }

  double? _screenRatio;

  /// The screen's pixels a point of the window, where what floats stands on
  /// the screen's whole pixels; none where it stands where its place falls.
  set screenRatio(double? value) {
    if (value == _screenRatio) return;
    _screenRatio = value;
    markNeedsLayout();
  }

  void _grew() => markNeedsPaint();

  /// Where it grows from, in this box.
  Offset _from = Offset.zero;

  /// What it was last laid out in, once it was.
  BoxConstraints? _laidIn;

  // Follow the anchor in every frame that comes, as ShownTip does at paint
  // time. Layout also lets the menu scroll when the space beside it changes.
  int? _next;

  void _again(Duration _) {
    _next = null;
    if (_target != null) markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _growth.addListener(_grew);
  }

  @override
  void detach() {
    _growth.removeListener(_grew);
    if (_next case final next?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(next);
      _next = null;
    }
    super.detach();
  }

  final _movement = LayerHandle<TransformLayer>();

  @override
  void dispose() {
    _movement.layer = null;
    super.dispose();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void layoutCallback() {
    if (_target case final target? when target.attached && target.hasSize) {
      // The control is laid out, and all over it ([_AfterOrigin]). Read its
      // size and transform in a layout callback, as an OverlayPortal does.
      final transform = target.getTransformTo(this);
      if (transform.determinant() != 0) {
        _anchor = MatrixUtils.transformRect(
          transform,
          Offset.zero & target.size,
        );
      }
    }
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) return;
    if (_target != null) {
      runLayoutCallback();
      _next ??= SchedulerBinding.instance.scheduleFrameCallback(
        _again,
        scheduleNewFrame: false,
      );
    }
    // Held, it stands where it last stood, as large as it was let be, and
    // folds back to where it last grew from (A281).
    if (_laidIn case final laidIn? when _holds) {
      child.layout(laidIn, parentUsesSize: true);
      return;
    }
    final room = _place.room(_anchor, size, _margin);
    final laidIn = _laidIn = BoxConstraints.loose(
      Size(
        math.min(room.width, math.max(0, size.width - 2 * _margin)),
        math.min(room.height, math.max(0, size.height - 2 * _margin)),
      ),
    );
    child.layout(laidIn, parentUsesSize: true);
    final grown = child.size;
    final at = _place.at(_anchor, grown, size, _margin);
    final inside = Offset(
      _inside(at.dx, grown.width, size.width),
      _inside(at.dy, grown.height, size.height),
    );
    final stands = switch (_screenRatio) {
      final ratio? => onScreenPixels(this, inside, ratio),
      null => inside,
    };
    (child.parentData! as BoxParentData).offset = stands;
    final home = _place.home(_anchor);
    _from = Offset(
      home.dx.clamp(stands.dx, stands.dx + grown.width),
      home.dy.clamp(stands.dy, stands.dy + grown.height),
    );
  }

  /// [at], moved as far as [extent] needs to keep [_margin] inside
  /// [window].
  double _inside(double at, double extent, double window) =>
      at.clamp(_margin, math.max(_margin, window - _margin - extent));

  /// From the child's own to this box's: where it stands, scaled by its
  /// growth around where it grows from; or rising, lower by what is left of
  /// its way up, from its top on the anchor's top edge.
  Matrix4 get _childTransform {
    final scale = _growth.value;
    final stands = (child!.parentData! as BoxParentData).offset;
    if (_rises) {
      return Matrix4.translationValues(
        stands.dx,
        stands.dy + (1 - scale) * (_anchor.top - stands.dy),
        0,
      );
    }
    return Matrix4.diagonal3Values(scale, scale, 1)..setTranslationRaw(
      (1 - scale) * _from.dx + scale * stands.dx,
      (1 - scale) * _from.dy + scale * stands.dy,
      0,
    );
  }

  Rect get _above =>
      Rect.fromLTRB(0, 0, size.width, _anchor.top.clamp(0, size.height));

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _rises ? _above : null;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || _growth.value <= 0) {
      layer = null;
      _movement.layer = null;
      return;
    }
    if (_rises) {
      layer = context.pushClipRect(
        needsCompositing,
        offset,
        _above,
        _paintContents,
        oldLayer: layer is ClipRectLayer ? layer! as ClipRectLayer : null,
      );
    } else {
      layer = null;
      _paintContents(context, offset);
    }
  }

  void _paintContents(PaintingContext context, Offset offset) {
    _movement.layer = context.pushTransform(
      needsCompositing,
      offset,
      _childTransform,
      (context, offset) => context.paintChild(child!, offset),
      oldLayer: _movement.layer,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_childTransform);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null || _growth.value <= 0) return false;
    if (_rises && !_above.contains(position)) return false;
    return result.addWithPaintTransform(
      transform: _childTransform,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }
}
