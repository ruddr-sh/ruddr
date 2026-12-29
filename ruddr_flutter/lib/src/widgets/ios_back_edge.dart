import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'zoom.dart';

/// The strip at the iPhone's leading edge, where a swipe into the screen
/// goes back. A tap or a scroll there still reaches [child].
class IosBackEdge extends StatefulWidget {
  const IosBackEdge({
    super.key,
    required this.canStart,
    this.onStart,
    required this.onUpdate,
    required this.onEnd,
    this.onCancel,
    required this.child,
  });

  final bool Function() canStart;
  final GestureDragStartCallback? onStart;
  final GestureDragUpdateCallback onUpdate;
  final GestureDragEndCallback onEnd;
  final GestureDragCancelCallback? onCancel;
  final Widget child;

  @override
  State<IosBackEdge> createState() => _IosBackEdgeState();
}

class _IosBackEdgeState extends State<IosBackEdge> {
  static const _strip = 20.0;
  late final _drag = _IntoScreenDrag(debugOwner: this);

  void _down(PointerDownEvent event) {
    if (!widget.canStart()) return;
    _drag
      ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
      ..addPointer(event);
  }

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return widget.child;
    _drag
      ..onStart = widget.onStart
      ..onUpdate = widget.onUpdate
      ..onEnd = widget.onEnd
      ..onCancel = widget.onCancel;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: math.max(
            MediaQuery.paddingOf(context).left,
            _strip / Zoom.factorOf(context),
          ),
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: _down,
          ),
        ),
      ],
    );
  }
}

/// A drag toward the screen's end alone, once it has gone the touch's slop:
/// one that starts the other way, as a sideways scroll's, or a tap, never is.
class _IntoScreenDrag extends HorizontalDragGestureRecognizer {
  _IntoScreenDrag({super.debugOwner}) {
    onlyAcceptDragOnThreshold = true;
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      globalDistanceMoved > 0 &&
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      );
}
