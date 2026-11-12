import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// A screen in the phone's stack. One pushed from Home slides in from the
/// right over [duration], and back out as it goes (motion.md's Phone row);
/// Home itself, the first, takes none.
class PhonePage extends Page<void> {
  const PhonePage({
    required super.key,
    this.duration = Duration.zero,
    this.opaque = true,
    this.risesFrom,
    required this.child,
  });

  /// Where it rises from instead, as a fraction of the screen down from its
  /// top, as the Changes screen rises from What's new's sheet (design page
  /// 13's phone): it goes back down to the foot as it leaves.
  final double? risesFrom;

  /// How long it takes to slide in or out: Motion's long one, which reduced
  /// motion makes instant.
  final Duration duration;

  /// Whether what's under it rests once it has slid in, unseen and still, as
  /// Home does under a chat. Otherwise what's under it goes on out of sight,
  /// laid out and moving as it would in sight, as a chat does under its
  /// agent's screen, so that what came to it meanwhile is there in full as
  /// Back takes the screen off.
  final bool opaque;

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _PhoneRoute(this);
}

class _PhoneRoute extends PageRoute<void> {
  _PhoneRoute(PhonePage page) : super(settings: page);

  PhonePage get _page => settings as PhonePage;

  /// Where it is as it slides, on the one curve both ways.
  CurvedAnimation? _sliding;

  static final _fromTheRight = Tween(
    begin: const Offset(1, 0),
    end: Offset.zero,
  );

  @override
  Duration get transitionDuration => _page.duration;

  @override
  Duration get reverseTransitionDuration => _page.duration;

  @override
  bool get opaque => _page.opaque;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  void didAdd() {
    super.didAdd();
    // Added with the rest of the stack, as when a window narrows to the
    // phone's width or a phone turns upright with a chat or its agent's
    // screen open, it hides what's under it from the next frame only, once
    // that is laid out as if it had shown first: a scroll view there would
    // have no extent yet to read. Until then its own ground covers what's
    // under it, and its barrier keeps that from a screen reader and the touch.
    final hiding = overlayEntries.first..opaque = false;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (isActive && animation!.isCompleted) hiding.opaque = opaque;
    });
  }

  @override
  void changedInternalState() {
    super.changedInternalState();
    // Its page comes again as the motion turns on or off, which then
    // reaches its going.
    controller
      ?..duration = _page.duration
      ..reverseDuration = _page.duration;
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _page.child;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => Offstage(
    // Once a screen has slid in over it, it is out of sight, as it goes on
    // there while that screen leaves it running ([PhonePage.opaque]).
    offstage: secondaryAnimation.isCompleted,
    child: switch (_page.risesFrom) {
      final from? => _Rising(
        from: from,
        animation: _sliding ??= Motion.curved(animation),
        child: child,
      ),
      null => SlideTransition(
        position: _fromTheRight.animate(_sliding ??= Motion.curved(animation)),
        child: child,
      ),
    },
  );

  @override
  void dispose() {
    _sliding?.dispose();
    super.dispose();
  }
}

/// A screen rising from [from], down from the screen's top as a fraction of
/// its height, as [animation] goes on, and going back down to the foot as it
/// runs back.
class _Rising extends AnimatedWidget {
  const _Rising({
    required this.from,
    required Animation<double> animation,
    required this.child,
  }) : super(listenable: animation);

  final double from;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = listenable as Animation<double>;
    final start = animation.status == AnimationStatus.reverse ? 1.0 : from;
    return FractionalTranslation(
      translation: Offset(0, start * (1 - animation.value)),
      child: child,
    );
  }
}
