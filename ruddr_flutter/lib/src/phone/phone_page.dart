import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// A screen in the phone's stack. One pushed from Home slides in from the
/// right over [duration], and back out as it goes (motion.md's Phone row);
/// Home itself, the first, takes none.
class PhonePage extends Page<void> {
  const PhonePage({
    required super.key,
    this.duration = Duration.zero,
    required this.child,
  });

  /// How long it takes to slide in or out: Motion's long one, which reduced
  /// motion makes instant.
  final Duration duration;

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
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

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
  ) => SlideTransition(
    position: _fromTheRight.animate(_sliding ??= Motion.curved(animation)),
    child: child,
  );

  @override
  void dispose() {
    _sliding?.dispose();
    super.dispose();
  }
}
