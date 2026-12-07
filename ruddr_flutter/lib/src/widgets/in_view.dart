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
}

/// [child], read where it stands in the view of the list that scrolls it
/// (S224; A235), and told to [onRead] while it [reads]: once each frame
/// that built or scrolled it is laid out, never before, as a scroll moves
/// it before that frame lays it out, and never as the list builds it past
/// what shows. With [everyView], its view is where every list that scrolls
/// it up and down shows at once, as a thread's card's own scroll inside
/// the review's code's; else the view of the list nearest it.
class InView extends StatefulWidget {
  const InView({
    super.key,
    this.reads = true,
    this.everyView = false,
    required this.onRead,
    required this.child,
  });

  final bool reads;
  final bool everyView;
  final ValueChanged<ViewShare> onRead;
  final Widget child;

  @override
  State<InView> createState() => _InViewState();
}

class _InViewState extends State<InView> {
  /// The lists that scroll it, the nearest first, and where each stands.
  List<ScrollableState> _scrolls = const [];
  List<ScrollPosition> _positions = const [];

  /// Whether it reads once the frame on its way is laid out.
  var _reading = false;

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
    if (_reading || !widget.reads) return;
    _reading = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _reading = false;
        _read();
      })
      ..ensureVisualUpdate();
  }

  /// Tells where it stands, once laid out, while it reads.
  void _read() {
    if (!mounted || !widget.reads) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    Rect? view;
    for (final scroll in _scrolls) {
      final list = scroll.context.findRenderObject();
      if (list is! RenderBox || !list.attached || !list.hasSize) continue;
      final shown = _rectOf(list);
      view = view == null ? shown : view.intersect(shown);
    }
    widget.onRead(ViewShare(child: _rectOf(box), view: view));
  }

  static Rect _rectOf(RenderBox box) => MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );

  @override
  Widget build(BuildContext context) {
    _readOnceLaidOut();
    return widget.child;
  }
}
