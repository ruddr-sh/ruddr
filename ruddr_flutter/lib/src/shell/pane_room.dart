import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../widgets/out_of_sight.dart';

/// The room a pane has now, what the side panel holds or the chat beside it,
/// laid out once, against its start, as wide as it ends at while the edges
/// round it are still on their way there (motion.md, *Side panel*; A794).
class PaneRoom extends ChangeNotifier {
  PaneRoom({required this._past, required this.widens}) {
    _past.addListener(notifyListeners);
  }

  /// How far the panel's end stands past the window's, as it slides.
  final ValueListenable<double> _past;

  /// What takes the pane to another width.
  final Listenable widens;

  double _laid = 0;
  double _now = 0;

  /// How wide it's laid out, and how wide the room for it is now.
  double get laid => _laid;
  double get now => _now;

  /// It's laid out [laid] wide, in the room [now] leaves it.
  void stands({required double laid, required double now}) {
    if (laid == _laid && now == _now) return;
    _laid = laid;
    _now = now;
    notifyListeners();
  }

  /// How far from where it's laid out what stands at its end does, so that it
  /// stands at the panel's, or at the window's where the panel reaches past it.
  double get shift => _now - _past.value - _laid;

  /// That of the pane [context] stands in, if it does in one.
  static PaneRoom? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PaneRoomScope>()?.room;

  @override
  void dispose() {
    _past.removeListener(notifyListeners);
    super.dispose();
  }
}

/// Gives what a pane holds its [room].
class PaneRoomScope extends InheritedWidget {
  const PaneRoomScope({super.key, required this.room, required super.child});

  final PaneRoom room;

  @override
  bool updateShouldNotify(PaneRoomScope oldWidget) => room != oldWidget.room;
}

/// [child], laid out at the end of what the side panel holds, as a page's
/// margin is, at the panel's own end as the panel moves: against the window's
/// edge, it stays where it is, and what's beside it goes under it or out from it
/// ([PaneRoom.shift]). In no side panel, [child] alone.
class AtPanesEnd extends StatelessWidget {
  const AtPanesEnd({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      _Shifted(room: PaneRoom.of(context), by: _toTheEnd, child: child);

  static double _toTheEnd(PaneRoom room) => room.shift;
}

/// [child], whose column stands in the middle of its pane, starting [startIn] a
/// pane so wide, in the middle of the room the pane has now as that moves: a
/// chat's words glide to the middle they end in, laid out once. Cut where the
/// pane starts.
class InPanesMiddle extends StatelessWidget {
  const InPanesMiddle({super.key, required this.startIn, required this.child});

  final double Function(double width) startIn;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    clipper: const _FromTheStart(),
    child: _Shifted(
      room: PaneRoom.of(context),
      by: (room) => startIn(room.now) - startIn(room.laid),
      child: child,
    ),
  );
}

/// All there is from a pane's start on: what stands beside it covers the rest.
class _FromTheStart extends CustomClipper<Rect> {
  const _FromTheStart();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    0,
    Rect.largest.top,
    Rect.largest.right,
    Rect.largest.bottom,
  );

  @override
  bool shouldReclip(_FromTheStart oldClipper) => false;
}

/// [child], [by] so far across from where it's laid out as its pane's [room]
/// changes, in a layer of its own: it neither lays out nor paints again.
class _Shifted extends SingleChildRenderObjectWidget {
  const _Shifted({required this.room, required this.by, required super.child});

  final PaneRoom? room;
  final double Function(PaneRoom room) by;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderShifted(room, by);

  @override
  void updateRenderObject(BuildContext context, _RenderShifted renderObject) =>
      renderObject
        ..room = room
        ..by = by;
}

class _RenderShifted extends RenderProxyBox {
  _RenderShifted(this._room, this._by);

  PaneRoom? _room;

  set room(PaneRoom? room) {
    if (room == _room) return;
    if (attached) _room?.removeListener(_moved);
    _room = room;
    if (attached) _room?.addListener(_moved);
    _moved();
  }

  double Function(PaneRoom room) _by;

  set by(double Function(PaneRoom room) by) {
    _by = by;
    _moved();
  }

  /// How far it stands from where it's laid out, as it was drawn last.
  double _shift = 0;

  void _moved() {
    final shift = switch (_room) {
      final room? => _by(room),
      null => 0.0,
    };
    if (shift == _shift) return;
    _shift = shift;
    markNeedsCompositedLayerUpdate();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _room?.addListener(_moved);
    _moved();
  }

  @override
  void detach() {
    _room?.removeListener(_moved);
    super.detach();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  OffsetLayer updateCompositedLayer({required TransformLayer? oldLayer}) =>
      (oldLayer ?? TransformLayer())
        ..transform = Matrix4.translationValues(_shift, 0, 0);

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      transform.translateByDouble(_shift, 0, 0, 1);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: Offset(_shift, 0),
        position: position,
        hitTest: (result, position) =>
            super.hitTest(result, position: position),
      );
}

/// [child], a bar across what the side panel holds, as wide as the panel is on
/// its way too, so that what ends it stays at the panel's end: it alone lays
/// out and paints as the panel moves. Held as it stood, out of sight, it does
/// neither (A280). In no side panel, [child] alone.
class AcrossPane extends SingleChildRenderObjectWidget {
  const AcrossPane({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderAcrossPane(PaneRoom.of(context), OutOfSight.holdsOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderAcrossPane)
        ..room = PaneRoom.of(context)
        ..holds = OutOfSight.holdsOf(context);
}

class _RenderAcrossPane extends RenderProxyBox {
  _RenderAcrossPane(this._room, this._holds);

  PaneRoom? _room;

  set room(PaneRoom? room) {
    if (room == _room) return;
    if (attached) _room?.widens.removeListener(_widens);
    _room = room;
    if (attached) _room?.widens.addListener(_widens);
    _widens();
  }

  /// Whether it's held as it stood.
  bool _holds;

  set holds(bool holds) {
    if (holds == _holds) return;
    _holds = holds;
    _widens();
  }

  void _widens() {
    if (!_holds) markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _room?.widens.addListener(_widens);
  }

  @override
  void detach() {
    _room?.widens.removeListener(_widens);
    super.detach();
  }

  @override
  bool get isRepaintBoundary => true;

  // After the panel's own, which stands over it, whose width it reads.
  @override
  void performLayout() {
    final child = this.child;
    final width = _room?.now ?? constraints.maxWidth;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(
      BoxConstraints(
        minWidth: width,
        maxWidth: width,
        minHeight: constraints.minHeight,
        maxHeight: constraints.maxHeight,
      ),
      parentUsesSize: true,
    );
    size = constraints.constrain(Size(constraints.maxWidth, child.size.height));
  }
}
