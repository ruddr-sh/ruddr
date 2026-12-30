import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/widgets.dart';

/// Where a child stands in the view of the lists that scroll it, as
/// [InView] reads it once laid out: [child], where it is, and [view], where
/// that view is, both in the window's points; [view] is null where no list
/// scrolls it, or none is laid out yet.
@immutable
class ViewShare {
  const ViewShare({required this.child, required this.view});

  final Rect child;
  final Rect? view;

  /// Whether some of it shows in the view; all of it, where no list
  /// scrolls it.
  bool get some {
    final view = this.view;
    if (view == null) return true;
    return !view.isEmpty && child.overlaps(view);
  }

  /// Whether at least half of it shows in the view, or half of the view
  /// where it's taller; all of it, where no list scrolls it.
  bool get half {
    final view = this.view;
    if (view == null) return true;
    if (view.isEmpty || !child.overlaps(view)) return false;
    final shown = child.intersect(view).height;
    final whole = child.height < view.height ? child.height : view.height;
    return shown >= whole / 2;
  }

  /// Whether its foot shows in the view, as that of what you read to its end;
  /// so it does where no list scrolls it.
  bool get foot {
    final view = this.view;
    if (view == null) return true;
    return !view.isEmpty &&
        child.bottom > view.top &&
        child.bottom <= view.bottom + precisionErrorTolerance;
  }

  @override
  bool operator ==(Object other) =>
      other is ViewShare && other.child == child && other.view == view;

  @override
  int get hashCode => Object.hash(child, view);
}

/// [child], read where it stands in the view of the list that scrolls it
/// (S224; A235), and told to [onRead] while it [reads]: once each frame
/// that built, scrolled or otherwise moved it is laid out, never before, as
/// a scroll moves it before that frame lays it out, and never as the list
/// builds it past what shows. A list can move it with no word to anyone, by
/// correcting its place as it lays out, as one that follows its foot does,
/// or by its own room growing, so while it reads it looks where it stands
/// after each frame that's drawn, asks for none, and tells what changed
/// (L572): [reads] is for as long as something in it is left to see. With
/// [everyView], its view is where every list that scrolls it up and down
/// shows at once, as a page's in another that scrolls it; else the view of the
/// list nearest it. The outermost of them shows only what's under what stays
/// over its top, [covered] down it, as a thread's card's head over the review's
/// code (A708).
class InView extends StatefulWidget {
  const InView({
    super.key,
    this.reads = true,
    this.everyView = false,
    this.covered,
    required this.onRead,
    required this.child,
  });

  final bool reads;
  final bool everyView;
  final double Function()? covered;
  final ValueChanged<ViewShare> onRead;
  final Widget child;

  @override
  State<InView> createState() => _InViewState();
}

class _InViewState extends State<InView> {
  /// The lists that scroll it, the nearest first, and where each stands.
  List<ScrollableState> _scrolls = const [];
  List<ScrollPosition> _positions = const [];

  /// Whether it looks where it stands once the next frame is laid out.
  var _looking = false;

  /// Whether the next look is told, moved or not, as that frame built or
  /// scrolled it.
  var _asked = false;

  /// Where it stood as it was last told.
  ViewShare? _told;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scrolls = _scrollsOf(context);
    final positions = [for (final scroll in _scrolls) scroll.position];
    if (_same(positions, _positions)) return;
    for (final position in _positions) {
      position.removeListener(_readOnceLaidOut);
    }
    _positions = positions;
    for (final position in positions) {
      position.addListener(_readOnceLaidOut);
    }
  }

  @override
  void dispose() {
    for (final position in _positions) {
      position.removeListener(_readOnceLaidOut);
    }
    super.dispose();
  }

  /// The lists that scroll it: the one nearest it, or with [everyView],
  /// each up and down from it outward.
  List<ScrollableState> _scrollsOf(BuildContext context) {
    if (!widget.everyView) return [?Scrollable.maybeOf(context)];
    final scrolls = <ScrollableState>[];
    var scroll = Scrollable.maybeOf(context, axis: Axis.vertical);
    while (scroll != null) {
      scrolls.add(scroll);
      scroll = Scrollable.maybeOf(scroll.context, axis: Axis.vertical);
    }
    return scrolls;
  }

  static bool _same(List<ScrollPosition> one, List<ScrollPosition> other) {
    if (one.length != other.length) return false;
    for (var at = 0; at < one.length; at++) {
      if (!identical(one[at], other[at])) return false;
    }
    return true;
  }

  /// Reads once the frame on its way has laid it out where it now stands:
  /// a scroll moves it before that frame lays it out.
  void _readOnceLaidOut() {
    if (_asked || !widget.reads) return;
    _asked = true;
    _look();
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Looks where it stands after each frame from the next on, while it
  /// reads. It asks for no frame: what moves it draws one.
  void _look() {
    if (_looking) return;
    _looking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _looking = false;
      final asked = _asked;
      _asked = false;
      if (!mounted || !widget.reads) return;
      _read(asked: asked);
      _look();
    });
  }

  /// Tells where it stands, once laid out, if it's [asked] or moved since
  /// it last told.
  void _read({required bool asked}) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    Rect? view;
    for (final scroll in _scrolls) {
      final list = scroll.context.findRenderObject();
      if (list is! RenderBox || !list.attached || !list.hasSize) continue;
      final over = scroll == _scrolls.last ? widget.covered?.call() ?? 0 : 0.0;
      final shown = _rectOf(list, from: math.min(over, list.size.height));
      view = view == null ? shown : view.intersect(shown);
    }
    final stands = ViewShare(child: _rectOf(box), view: view);
    if (!asked && stands == _told) return;
    _told = stands;
    widget.onRead(stands);
  }

  static Rect _rectOf(RenderBox box, {double from = 0}) =>
      MatrixUtils.transformRect(
        box.getTransformTo(null),
        Rect.fromLTRB(0, from, box.size.width, box.size.height),
      );

  @override
  Widget build(BuildContext context) {
    _readOnceLaidOut();
    return widget.child;
  }
}
