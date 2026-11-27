import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/motion.dart';
import 'selection_lines.dart';

/// A scroll controller whose mouse wheel glides: each notch scrolls its step
/// with a short ease, as a browser's does, where Flutter moves all of it in
/// one frame (chat.md, *Fixes you asked for*, 2). A notch that comes while
/// the last one glides adds its step to where that one ends. A trackpad's
/// scroll comes as a drag, and follows the fingers as it did. [opensAtEnd],
/// its view opens at its end, in its first frame, as a thread's that rests on
/// its foot does.
class WheelGlideController extends ScrollController {
  WheelGlideController({this.opensAtEnd = false});

  final bool opensAtEnd;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return _WheelGlidePosition(
      physics: physics,
      context: context,
      initialPixels: initialScrollOffset,
      keepScrollOffset: keepScrollOffset,
      oldPosition: oldPosition,
      debugLabel: debugLabel,
      opensAtEnd: opensAtEnd,
    );
  }
}

/// A [WheelGlideController] of the hook's widget's own, disposed with it,
/// opening at its end when [opensAtEnd].
WheelGlideController useWheelGlideController({bool opensAtEnd = false}) {
  final scroll = useMemoized(
    () => WheelGlideController(opensAtEnd: opensAtEnd),
  );
  useEffect(() => scroll.dispose, [scroll]);
  return scroll;
}

/// A [SingleChildScrollView] whose wheel glides, as the chat's thread does
/// (L132): on [controller], which should be a [WheelGlideController], or
/// with none on one of its own. Every list, panel and sheet the wheel
/// scrolls scrolls in one. In a selection, what it holds is copied as the
/// thread's is, a line break between its lines ([SelectionLines]; L144).
///
/// A long list scrolls in its sliver form, [GlideScrollView.slivers], which
/// builds only what shows, as a [GlideList] in it does (L236).
class GlideScrollView extends HookWidget {
  const GlideScrollView({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.padding,
    this.controller,
    this.physics,
    this.opensAtEnd = false,
    this.scrollbar = true,
    this.child,
  }) : slivers = null;

  /// The same scroll down [slivers], one after another, inside [padding]:
  /// a [CustomScrollView], whose [GlideList] builds the rows on screen and a
  /// little past it, and nothing else. In a selection, each of the list's
  /// rows is copied as the thread's pieces are ([GlideList]).
  const GlideScrollView.slivers({
    super.key,
    this.padding,
    this.controller,
    this.physics,
    this.opensAtEnd = false,
    this.scrollbar = true,
    required List<Widget> this.slivers,
  }) : scrollDirection = Axis.vertical,
       child = null;

  /// Whether it shows the app's scrollbar as it scrolls; a list with no
  /// need of one, as Machine's under its totals, shows none (L211).
  final bool scrollbar;

  final Axis scrollDirection;
  final EdgeInsetsGeometry? padding;
  final ScrollController? controller;
  final ScrollPhysics? physics;

  /// Whether its own scroll, with no [controller], opens at its end.
  final bool opensAtEnd;

  final Widget? child;

  /// What its sliver form scrolls down.
  final List<Widget>? slivers;

  @override
  Widget build(BuildContext context) {
    final own = useWheelGlideController(opensAtEnd: opensAtEnd);
    final child = this.child;
    final view = switch ((slivers, padding)) {
      (final slivers?, final padding?) => CustomScrollView(
        controller: controller ?? own,
        physics: physics,
        slivers: [
          SliverPadding(
            padding: padding,
            sliver: SliverMainAxisGroup(slivers: slivers),
          ),
        ],
      ),
      (final slivers?, null) => CustomScrollView(
        controller: controller ?? own,
        physics: physics,
        slivers: slivers,
      ),
      (null, _) => SingleChildScrollView(
        scrollDirection: scrollDirection,
        padding: padding,
        controller: controller ?? own,
        physics: physics,
        child: child != null && SelectionContainer.maybeOf(context) != null
            ? SelectionLines(child: child)
            : child,
      ),
    };
    if (scrollbar) return view;
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: view,
    );
  }
}

/// Takes [position] to [to] as a landing far off does (motion.md, *The
/// review*: landing far down the page jumps, then glides over the last
/// 120 px): from further than [Motion.landingGlide], a jump to that far
/// short of it on the side it's coming from, then a glide the rest of the
/// way over [glide], on the one curve; with no [glide], as under reduced
/// motion, a jump, done as it returns. Its future ends as it lands.
Future<void> jumpThenGlide(ScrollPosition position, double to, Duration glide) {
  if (glide == Duration.zero) {
    position.jumpTo(to);
    return SynchronousFuture(null);
  }
  final from = position.pixels;
  if ((to - from).abs() > Motion.landingGlide) {
    position.jumpTo(
      to > from ? to - Motion.landingGlide : to + Motion.landingGlide,
    );
  }
  return position.animateTo(to, duration: glide, curve: Motion.curve);
}

/// Where a scroll whose wheel glides is: a notch's step glides there with a
/// short ease, or with the system's animations off lands at once, as
/// Flutter's own does. A notch as it glides moves the glide's end on by its
/// step, at the speed it has (L207).
mixin WheelGlidePosition on ScrollPositionWithSingleContext {
  @override
  void pointerScroll(double delta) {
    final glide = Motion.of(context.storageContext).short;
    if (delta == 0 || glide == Duration.zero) return super.pointerScroll(delta);
    final gliding = switch (activity) {
      final _Glide gliding => gliding,
      _ => null,
    };
    final from = gliding?.to ?? pixels;
    final to = clampDouble(from + delta, minScrollExtent, maxScrollExtent);
    if (to == from) return;
    updateUserScrollDirection(
      delta < 0 ? ScrollDirection.forward : ScrollDirection.reverse,
    );
    if (gliding != null) return gliding.moveTo(to);
    beginActivity(
      _Glide(this, from: pixels, to: to, duration: glide, vsync: context.vsync),
    );
  }
}

class _WheelGlidePosition extends ScrollPositionWithSingleContext
    with WheelGlidePosition {
  _WheelGlidePosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
    required this.opensAtEnd,
  });

  final bool opensAtEnd;

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final first = !hasContentDimensions;
    final applied = super.applyContentDimensions(
      minScrollExtent,
      maxScrollExtent,
    );
    // Its first layout, at its end: laid out again there, in the same frame.
    if (opensAtEnd && first && applied && pixels != maxScrollExtent) {
      correctPixels(maxScrollExtent);
      return false;
    }
    return applied;
  }
}

/// A spin's one glide, to [to] (L207), shaped on the spin's rate, as a
/// browser's smooth scroll is:
/// - its first notch glides on the one curve over [duration], as a single
///   notch does;
/// - each notch after it, as it glides, moves [to] on by its step, and the
///   glide goes on at the spin's rate, its step over the time since the
///   notch before, or at the speed it has when that is faster;
/// - from each notch its way is a cubic, from where it is at that speed to
///   [to] at rest, over half as long again as that speed would take, and
///   never longer than [duration], so after the last notch it rests within
///   [duration];
/// - a notch the other way turns it: it glides from where it is on the one
///   curve again, as a first notch.
///
/// In a steady spin its speed holds within about a tenth of the spin's
/// rate. A new glide at each notch would start from rest, the curve's slope
/// at its start being 0, and a spin would stall at every notch; and one
/// ease over [duration] from each notch speeds up and eases off at each.
/// Unlike `animateTo`'s, it lets the pointer through, so a click as it
/// glides acts at once (motion.md, *Building it*).
class _Glide extends ScrollActivity {
  _Glide(
    super.delegate, {
    required double from,
    required this._to,
    required this.duration,
    required TickerProvider vsync,
  }) : _from = from,
       _at = from,
       _span = duration.inMicroseconds.toDouble() {
    _ticker = vsync.createTicker(_tick)..start();
  }

  final Duration duration;
  late final Ticker _ticker;

  /// Where the latest notch's way started, and where it is.
  double _from;
  double _at;
  double _to;

  /// How long the latest notch's way takes, in microseconds.
  double _span;

  /// The speed the latest notch's way starts at, in pixels over its whole
  /// [_span]; none for a first notch's, on the one curve.
  double? _lead;

  /// The spin's rate, in pixels a microsecond, from its latest two notches
  /// a frame or more apart; none before its second.
  double? _rate;

  /// When the latest notch's way started, which is when that notch came,
  /// and the latest frame, on the ticker's clock.
  Duration _started = Duration.zero;
  Duration _now = Duration.zero;

  /// Where the glide ends.
  double get to => _to;

  /// How far through its way the latest notch is, from 0 to 1.
  double get _progress =>
      clampDouble((_now - _started).inMicroseconds / _span, 0, 1);

  /// Moves the glide's end to [to], a notch's step on.
  void moveTo(double to) {
    final step = to - _to;
    final heading = (_to - _from).sign;
    final since = (_now - _started).inMicroseconds;
    final speed = velocity / 1e6;
    final turned = step.sign != heading;
    if (since > 0) _rate = step / since;
    final rate = _rate;
    _from = _at;
    _to = to;
    _started = _now;
    if (turned) {
      _rate = null;
      _lead = null;
      _span = duration.inMicroseconds.toDouble();
      return;
    }
    // A second notch in its first's frame: the first's curve, to the end.
    if (rate == null) return;
    final distance = to - _at;
    final at = math.max(
      speed.sign == step.sign ? speed.abs() : 0.0,
      rate.abs(),
    );
    if (distance.sign != step.sign || at == 0) {
      _lead = 0;
      _span = duration.inMicroseconds.toDouble();
      return;
    }
    _span = math.min(
      duration.inMicroseconds.toDouble(),
      1.5 * distance.abs() / at,
    );
    _lead = step.sign * at * _span;
  }

  /// Where the latest notch's way is at [progress] through it: a cubic from
  /// [_from], at [_lead], to [_to], at rest.
  double _where(double progress) {
    final lead = _lead;
    if (lead == null) {
      return _from + (_to - _from) * Motion.curve.transform(progress);
    }
    final u = progress, u2 = u * u, u3 = u2 * u;
    return (2 * u3 - 3 * u2 + 1) * _from +
        (u3 - 2 * u2 + u) * lead +
        (3 * u2 - 2 * u3) * _to;
  }

  void _tick(Duration elapsed) {
    _now = elapsed;
    final progress = _progress;
    _at = _where(progress);
    if (delegate.setPixels(_at).abs() >= precisionErrorTolerance) {
      return delegate.goIdle();
    }
    if (progress == 1) delegate.goBallistic(0);
  }

  @override
  void dispatchOverscrollNotification(
    ScrollMetrics metrics,
    BuildContext context,
    double overscroll,
  ) {
    OverscrollNotification(
      metrics: metrics,
      context: context,
      overscroll: overscroll,
      velocity: velocity,
    ).dispatch(context);
  }

  @override
  bool get shouldIgnorePointer => false;

  @override
  bool get isScrolling => true;

  /// Its speed now, in pixels a second.
  @override
  double get velocity {
    const step = 1e-3;
    final progress = _progress;
    final before = math.max(progress - step, 0.0);
    final after = math.min(progress + step, 1.0);
    if (after == before) return 0;
    final slope = (_where(after) - _where(before)) / (after - before);
    return slope * 1e6 / _span;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// Keeps [child] in sight in the scrolls it is in once [kept] turns on, as
/// the keys move a list's row there (@'s list, New project's folders that
/// complete a path): after that frame, the least scroll that shows it
/// whole, at either end.
class KeptInSight extends StatefulWidget {
  const KeptInSight({super.key, required this.kept, required this.child});

  final bool kept;
  final Widget child;

  @override
  State<KeptInSight> createState() => _KeptInSightState();
}

class _KeptInSightState extends State<KeptInSight> {
  @override
  void didUpdateWidget(KeptInSight oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.kept && !oldWidget.kept) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final policy in [
          ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        ]) {
          Scrollable.ensureVisible(context, alignmentPolicy: policy);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
