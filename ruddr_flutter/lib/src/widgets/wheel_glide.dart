import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import 'scrolled_selection.dart';
import 'selection_lines.dart';
import 'shown_fade.dart';
import 'whole_pixels.dart';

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
///
/// A list of rows shows no scrollbar; where you read at length, as in a
/// thread, a page, code, the terminal, a decision or Changes, it asks for
/// the app's ([scrollbar]; polish.md, *8*). Where a bar with no line of
/// its own stands against one of its ends ([bars]), it draws a line there
/// while its rows go on under that bar (polish.md, *13*).
class GlideScrollView extends HookWidget {
  const GlideScrollView({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.padding,
    this.controller,
    this.physics,
    this.opensAtEnd = false,
    this.scrollbar = false,
    this.bars = BarsAt.none,
    this.lines = true,
    this.child,
  }) : slivers = null,
       shrinkWrap = false;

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
    this.scrollbar = false,
    this.bars = BarsAt.none,
    this.shrinkWrap = false,
    required List<Widget> this.slivers,
  }) : scrollDirection = Axis.vertical,
       lines = true,
       child = null;

  /// Whether it shows the app's scrollbar as it scrolls, as where you read
  /// at length; a list of rows shows none (polish.md, *8*).
  final bool scrollbar;

  /// The ends a bar with no line of its own stands against, where it draws
  /// its line while its rows go on under that bar.
  final BarsAt bars;

  /// Whether its sliver form takes the height of what it holds, as in a
  /// sheet that grows with its list.
  final bool shrinkWrap;

  /// Whether, in a selection, what it holds is copied as the thread's is, a
  /// line break between its lines and after the last one a drag reaches the
  /// end of ([SelectionLines]); else as its one text is, as a code block's
  /// lines are copied, with nothing after them (A265).
  final bool lines;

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
    final bars = scrollDirection == Axis.vertical ? this.bars : BarsAt.none;
    final under = useState(BarsAt.none);
    final wanted = useRef(BarsAt.none);
    final child = this.child;
    // In a selection, a drag's edges stay on the words it was put on, where
    // the window draws them, however far it's scrolled under the window's
    // zoom: its own selection, not the scroll view's, which put them a
    // tenth of the scroll off the pointer (ScrolledSelection; A226, A265).
    final selecting = SelectionContainer.maybeOf(context) != null;
    Widget selected(Widget content) =>
        selecting ? ScrolledContent(child: content) : content;
    Widget view = switch ((slivers, padding)) {
      (final slivers?, final padding?) => CustomScrollView(
        controller: controller ?? own,
        physics: physics,
        shrinkWrap: shrinkWrap,
        slivers: [
          selected(
            SliverPadding(
              padding: padding,
              sliver: SliverMainAxisGroup(slivers: slivers),
            ),
          ),
        ],
      ),
      (final slivers?, null) => CustomScrollView(
        controller: controller ?? own,
        physics: physics,
        shrinkWrap: shrinkWrap,
        slivers: [for (final sliver in slivers) selected(sliver)],
      ),
      // What it scrolls on a layer of its own, so that a step of the scroll
      // moves the layer and paints none of it again (A178).
      (null, _) => SingleChildScrollView(
        scrollDirection: scrollDirection,
        padding: padding,
        controller: controller ?? own,
        physics: physics,
        child: switch (child) {
          null => null,
          final child => RepaintBoundary(
            child: selecting
                ? ScrolledContent(
                    child: lines ? SelectionLines(child: child) : child,
                  )
                : child,
          ),
        },
      ),
    };
    if (selecting) view = ScrolledSelection(child: view);
    if (!scrollbar) {
      view = ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: view,
      );
    }
    // Its scroll, its scrollbar and its edge's stretch painted on a layer of
    // their own too, so that a step of the scroll paints nothing beside
    // the view, such as a head over it (A178).
    view = RepaintBoundary(child: view);
    // The same tree whatever its bars, so that what it scrolls keeps its
    // state and its place as they change, as the rail's one list does
    // between Chats and Projects (motion.md, *Rail views*).
    bool read(ScrollMetrics metrics, int depth) {
      if (bars == BarsAt.none) return false;
      if (depth != 0 || metrics.axis != Axis.vertical) return false;
      final now = BarsAt.of(
        head: bars.atHead && metrics.extentBefore > .5,
        foot: bars.atFoot && metrics.extentAfter > .5,
      );
      wanted.value = now;
      // A scroll laid out tells as it lays out: its line follows after
      // that frame.
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) under.value = wanted.value;
        });
      } else {
        under.value = now;
      }
      return false;
    }

    return Stack(
      fit: StackFit.passthrough,
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (notification) =>
              read(notification.metrics, notification.depth),
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) =>
                read(notification.metrics, notification.depth),
            child: view,
          ),
        ),
        if (bars.atHead)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: BarLine(shown: under.value.atHead),
          ),
        if (bars.atFoot)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: BarLine(shown: under.value.atFoot),
          ),
      ],
    );
  }
}

/// The ends of a scroll that a bar with no line of its own stands against:
/// its head, as a heading or an app bar over a list, its foot, as a
/// sheet's buttons under it, both, or neither (polish.md, *13*).
enum BarsAt {
  none,
  head,
  foot,
  both;

  /// The ends [head] and [foot] say.
  static BarsAt of({required bool head, required bool foot}) =>
      switch ((head, foot)) {
        (true, true) => both,
        (true, false) => BarsAt.head,
        (false, true) => BarsAt.foot,
        (false, false) => none,
      };

  bool get atHead => this == head || this == both;
  bool get atFoot => this == foot || this == both;
}

/// The line a [GlideScrollView] draws against a bar, the app's hairline:
/// faded in while [shown], as rows go on under the bar, and out once none
/// do (polish.md, *13*).
class BarLine extends StatelessWidget {
  const BarLine({super.key, required this.shown});

  final bool shown;

  @override
  Widget build(BuildContext context) => ShownFade(
    shown: shown,
    child: IgnorePointer(child: PixelLine(color: Palette.of(context).line2)),
  );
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

  /// Where it stands corrected to [value] as what it shows moved under it,
  /// as rows above the view grow as their lines come (A273): a glide on its
  /// way moves its whole way with it, so that it goes on from where the
  /// content now stands, by the steps it had left.
  @override
  void correctPixels(double value) {
    // Where it starts, as it's made, it has no place yet to move from.
    final by = hasPixels ? value - pixels : 0.0;
    super.correctPixels(value);
    if (activity case final _Glide gliding) gliding.shift(by);
  }

  /// The same for a correction its list makes as it lays out what's above
  /// the view at heights other than those it took them at.
  @override
  void correctBy(double correction) {
    super.correctBy(correction);
    if (activity case final _Glide gliding) gliding.shift(correction);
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

  /// Moves its whole way [by], where it started, where it is and where it
  /// ends, as what it scrolls moved under it.
  void shift(double by) {
    _from += by;
    _at += by;
    _to += by;
  }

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
/// whole, at either end, its start when it's taller than the scroll. One
/// that grows as it turns on, as Archived's rows open under its foot in a
/// project's Overview, is followed each frame while its size changes, so
/// that what opens comes into sight as it opens (L362).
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
    if (widget.kept && !oldWidget.kept) _keepAfterFrame(stood: null);
  }

  /// After the next frame, while it's still kept and its size isn't the
  /// one it [stood] at the frame before, the least scroll that shows it;
  /// then again after the frame after.
  void _keepAfterFrame({required Size? stood}) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || !widget.kept) return;
        final size = context.size;
        if (size == stood) return;
        for (final policy in [
          ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        ]) {
          Scrollable.ensureVisible(context, alignmentPolicy: policy);
        }
        _keepAfterFrame(stood: size);
      })
      ..ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
