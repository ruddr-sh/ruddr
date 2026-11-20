import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'popover.dart';
import 'wheel_glide.dart';

/// A thread's scroll, which follows its foot as the chat's thread does (L69;
/// motion.md, *The thread*): at its foot, what comes in at its end, your
/// reply as you send it and the agent's as it lands, keeps the view on the
/// foot as it opens in, the view gliding up off it; scrolled up, the view
/// stays where you are. What settles in as it opens, before anything came
/// in, leaves it at its top, where it opened. In a phone's sheet that
/// pulls up, it hands the sheet its pulls as the sheet's list does
/// ([SheetPulls]; A96).
class FollowsFoot extends StatefulWidget {
  const FollowsFoot({
    super.key,
    required this.entries,
    this.padding,
    this.opensAtFoot = false,
    required this.child,
  });

  /// How many entries its thread holds. Once that changes, it follows its
  /// foot from a view the thread doesn't fill yet too, as what came in
  /// fills it.
  final int entries;

  /// Whether it opens at its foot, its newest line's end in sight, rather
  /// than at its top. In a phone's sheet that pulls up, it opens at its top.
  final bool opensAtFoot;

  final EdgeInsetsGeometry? padding;
  final Widget child;

  @override
  State<FollowsFoot> createState() => _FollowsFootState();
}

class _FollowsFootState extends State<FollowsFoot> {
  /// Whether something came in since it opened.
  var _cameIn = false;

  late final _physics = _FootPhysics(() => _cameIn);

  /// The sheet it's in, and the scroll that hands it its pulls.
  SheetMoves? _sheet;
  SheetScroll? _scroll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sheet = SheetPulls.of(context);
    if (sheet == _sheet) return;
    _sheet = sheet;
    final gone = _scroll;
    _scroll = sheet == null ? null : SheetScroll(sheet);
    // Once the scroll has let it go.
    if (gone != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => gone.dispose());
    }
  }

  @override
  void didUpdateWidget(FollowsFoot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.entries != oldWidget.entries) _cameIn = true;
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlideScrollView(
    controller: _scroll,
    physics: _physics,
    padding: widget.padding,
    opensAtEnd: widget.opensAtFoot,
    child: widget.child,
  );
}

/// The platform's scrolling, which, at the foot as what's in the view or the
/// view itself changes size, keeps the foot.
class _FootPhysics extends ScrollPhysics {
  const _FootPhysics(this.cameIn, {super.parent});

  /// Whether something came in since the scroll opened.
  final bool Function() cameIn;

  /// How near the end a view is at the foot, as the chat's thread tells it.
  static const _near = .5;

  @override
  _FootPhysics applyTo(ScrollPhysics? ancestor) =>
      _FootPhysics(cameIn, parent: buildParent(ancestor));

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    // Where the view is now, against where its end was: the old metrics
    // keep where it was laid out last, before a scroll moved it.
    final atFoot = newPosition.pixels >= oldPosition.maxScrollExtent - _near;
    // A view it fills is at its foot only once you scroll there; one it
    // doesn't fill yet shows its foot already, and follows it once
    // something came in.
    final scrolls = oldPosition.maxScrollExtent > oldPosition.minScrollExtent;
    if (atFoot && (scrolls || cameIn())) {
      return math.max(newPosition.minScrollExtent, newPosition.maxScrollExtent);
    }
    return super.adjustPositionForNewDimensions(
      oldPosition: oldPosition,
      newPosition: newPosition,
      isScrolling: isScrolling,
      velocity: velocity,
    );
  }
}
