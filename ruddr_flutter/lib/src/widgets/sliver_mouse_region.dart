import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'
    show
        MouseTrackerAnnotation,
        PointerEnterEventListener,
        PointerExitEventListener;
import 'package:flutter/widgets.dart';

/// A [MouseRegion] around a sliver: it hears the pointer come to the room
/// [sliver] draws in and leave it, the gaps between its rows its own, as a
/// list that scrolls in slivers has no box to hear it by.
class SliverMouseRegion extends SingleChildRenderObjectWidget {
  const SliverMouseRegion({
    super.key,
    this.onEnter,
    required this.onExit,
    required Widget sliver,
  }) : super(child: sliver);

  final PointerEnterEventListener? onEnter;
  final PointerExitEventListener onExit;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSliverMouseRegion(onEnter, onExit);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderSliverMouseRegion)
        ..onEnter = onEnter
        ..onExit = onExit;
}

class _RenderSliverMouseRegion extends RenderProxySliver
    implements MouseTrackerAnnotation {
  _RenderSliverMouseRegion(this.onEnter, this.onExit);

  @override
  PointerEnterEventListener? onEnter;

  @override
  PointerExitEventListener onExit;

  @override
  MouseCursor get cursor => MouseCursor.defer;

  @override
  bool get validForMouseTracker => attached;

  @override
  bool hitTestSelf({
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) => true;
}
