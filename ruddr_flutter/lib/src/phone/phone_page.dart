import 'dart:async';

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
    this.hidden = false,
    this.slides = true,
    this.comes = 0,
    this.onHidden,
    this.kept = false,
    this.onBack,
    required this.child,
  });

  /// How long it takes to slide in or out: Motion's long one, which reduced
  /// motion makes instant.
  final Duration duration;

  /// Whether what's under it rests once it has slid in, unseen and still, as
  /// Home does under a chat. Otherwise what's under it goes on out of sight,
  /// laid out and moving as it would in sight, as a chat does under its
  /// agent's screen, so that what came to it meanwhile is there in full as
  /// Back takes the screen off.
  final bool opaque;

  /// Whether it is kept out of sight (A131): it goes as Back would take it
  /// off, sliding out, or at once as another screen takes its place
  /// ([slides]), and stays where it stands, hidden: still, unseen, taking
  /// no key or tap. As it shows again it slides in from there, as it did
  /// the first time, or shows at once under another sliding in.
  final bool hidden;

  /// Whether it slides as it is hidden or shows again; else at once.
  final bool slides;

  /// Which time it was opened again from further down the stack, each a
  /// higher one: it slides in anew, over what showed, as it stood (A521).
  final int comes;

  /// Told once it has slid out of sight.
  final VoidCallback? onHidden;

  /// Whether Back keeps it, hidden, in place of taking it off ([hidden]).
  final bool kept;

  /// What takes it off as Back leaves it: told what Back took off, as the
  /// navigator's `onDidRemovePage` is. Null on Home, which Back never leaves.
  final void Function(Page<Object?> page)? onBack;

  final Widget child;

  /// It, hidden ([hidden]): sliding out, then told [onHidden], when it
  /// [slides]; else at once.
  PhonePage hide({required bool slides, VoidCallback? onHidden}) => PhonePage(
    key: key!,
    duration: duration,
    opaque: opaque,
    hidden: true,
    slides: slides,
    comes: comes,
    onHidden: onHidden,
    kept: kept,
    onBack: onBack,
    child: child,
  );

  @override
  Route<void> createRoute(BuildContext context) => PhoneRoute(this);
}

/// A [PhonePage]'s place in the phone's stack, which its ← and the system's
/// Back go back from. Both act on the screen that shows, whatever still
/// slides out over it: one Back took off that's kept stays on top of the
/// navigator's stack until it has slid out (A131), so neither asks the
/// navigator what's on top (A563).
class PhoneRoute extends PageRoute<void> {
  PhoneRoute(PhonePage page) : super(settings: page);

  /// The phone's screen [context] is in.
  static PhoneRoute of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_InScreen>()!.route;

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

  /// Whether it is kept out of sight as its page has it ([PhonePage.hidden]).
  var _hidden = false;

  /// The last time it was opened again, as its page had it
  /// ([PhonePage.comes]).
  late var _comes = _page.comes;

  @override
  void changedInternalState() {
    super.changedInternalState();
    // Its page comes again as the motion turns on or off, which then
    // reaches its going.
    controller
      ?..duration = _page.duration
      ..reverseDuration = _page.duration;
    _hide(_page.hidden);
    if (_page.comes > _comes) {
      _comes = _page.comes;
      unawaited(controller?.forward(from: 0));
    }
  }

  /// Hides it, or shows it again, as its page has it (A131).
  void _hide(bool hidden) {
    final controller = this.controller;
    if (hidden == _hidden || controller == null) return;
    _hidden = hidden;
    if (hidden) {
      // What's under it shows as it goes, and once it has gone.
      overlayEntries.first.opaque = false;
      if (_page.slides && !controller.isDismissed) {
        final onHidden = _page.onHidden;
        controller.reverse().whenCompleteOrCancel(() {
          if (_hidden && controller.isDismissed) onHidden?.call();
        });
      } else {
        controller.value = 0;
      }
    } else if (_page.slides) {
      unawaited(controller.forward());
    } else {
      controller.value = 1;
    }
  }

  /// What stands right under it in the stack.
  Route<Object?>? _under;

  @override
  void didChangePrevious(Route<Object?>? previousRoute) {
    _under = previousRoute;
    super.didChangePrevious(previousRoute);
  }

  /// What stands right over it in the stack.
  Route<Object?>? _over;

  @override
  void didChangeNext(Route<Object?>? nextRoute) {
    _over = nextRoute;
    super.didChangeNext(nextRoute);
  }

  @override
  void didPopNext(Route<Object?> nextRoute) {
    _over = null;
    super.didPopNext(nextRoute);
  }

  /// Whether another screen has slid in over it, all of it. Read from that
  /// screen itself: `secondaryAnimation` keeps the last one's, which stood
  /// all the way in, while the one over that still slides out, as two quick
  /// Backs leave them (A563).
  bool get _covered => switch (_over) {
    final PhoneRoute over => over.animation!.isCompleted,
    _ => false,
  };

  /// Whether Back left it since the last frame, before the stack is built
  /// without it.
  var _left = false;

  /// What shows where it stands: itself, or once Back left it, what's under
  /// it, however many screens leave at once, a sheet or a question open over
  /// one of them too.
  Route<Object?>? get shows => !_hidden && !_left
      ? this
      : switch (_under) {
          final PhoneRoute under => under.shows,
          final under => under,
        };

  /// Goes back in it as the system's Back does: closes what's open in it, or
  /// leaves it. False on Home, where there's neither.
  bool back() {
    switch (popDisposition) {
      case RoutePopDisposition.bubble:
        return false;
      case RoutePopDisposition.doNotPop:
        onPopInvokedWithResult(false, null);
      case RoutePopDisposition.pop:
        leave();
    }
    return true;
  }

  /// Leaves it, whatever is open in it, for what's under it.
  void leave() {
    if (isCurrent && !_page.kept) return navigator!.pop();
    _left = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _left = false)
      ..scheduleFrame();
    _page.onBack?.call(_page);
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _InScreen(route: this, child: _page.child);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => Offstage(
    // Once a screen has slid in over it, it is out of sight, as it goes on
    // there while that screen leaves it running ([PhonePage.opaque]).
    offstage: _covered,
    child: ListenableBuilder(
      listenable: animation,
      // Kept, once it has gone it is still and unseen, and as it goes it
      // takes no key or tap (A131).
      builder: (context, child) {
        final out = _hidden && animation.isDismissed;
        return Offstage(
          offstage: out,
          child: TickerMode(
            enabled: !out,
            child: ExcludeFocus(
              excluding: _hidden,
              child: IgnorePointer(ignoring: _hidden, child: child),
            ),
          ),
        );
      },
      child: SlideTransition(
        position: _fromTheRight.animate(_sliding ??= Motion.curved(animation)),
        child: child,
      ),
    ),
  );

  @override
  void dispose() {
    _sliding?.dispose();
    super.dispose();
  }
}

/// Says which screen of the phone's what's in it is in ([PhoneRoute.of]).
class _InScreen extends InheritedWidget {
  const _InScreen({required this.route, required super.child});

  final PhoneRoute route;

  @override
  bool updateShouldNotify(_InScreen oldWidget) => false;
}
