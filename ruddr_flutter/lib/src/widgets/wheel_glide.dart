import 'dart:async' show Completer;
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import 'follows_foot.dart' show atFoot;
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
/// its foot does. Given a [spot], it opens where that kept it, and keeps
/// where it stands there ([ScrollSpot]).
class WheelGlideController extends ScrollController {
  WheelGlideController({this.opensAtEnd = false, this._spot});

  final bool opensAtEnd;

  /// Where it keeps where it stands; none for null.
  ScrollSpot? get spot => _spot;
  ScrollSpot? _spot;

  /// Keeps where it stands in [to] from now on, and goes to where [to]
  /// has it, as a list does that Find stops finding in, or that shows
  /// another chat's; with none, it keeps nothing and stays where it is, as
  /// while Find finds. Its position switches, never a new one: a
  /// scrollable keeps its position when its controller changes, so a
  /// spot bound to a new controller would never reach it (A344).
  set spot(ScrollSpot? to) {
    if (identical(to, _spot)) return;
    _spot = to;
    for (final position in positions) {
      if (position is _WheelGlidePosition) position.keepIn(to);
    }
  }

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
      spot: _spot,
    );
  }
}

/// Where a list stood as you last left it (A344): a scroll given it, as a
/// [GlideScrollView]'s own, opens there once what it scrolls is long enough
/// to stand there, unless you scroll it first, and keeps where it stands
/// there as it scrolls. So a list built again, as its chat shows again or
/// as you come back to it from what it opened, stands where you left it.
class ScrollSpot {
  /// How far down it stood.
  double offset = 0;

  /// Whether a scroll given it as it's made opens anywhere but at its top.
  bool get opens => offset > 0;

  /// How far down it has a scroll open, read at each layout until the scroll
  /// stands there; null while that can't be told.
  double? get opensAt => offset;

  /// Whether the scroll keeps standing where it opens as what it scrolls
  /// changes, or waits for where that is, until you or the app scroll it.
  bool get holds => false;

  /// The scroll stands [at] down as it opens, as near as it can to where
  /// this has it.
  void opened(double at) {}

  /// Keeps where the scroll stands, [at] down, once it has opened.
  void keep(double at) => offset = at;
}

/// A [WheelGlideController] of the hook's widget's own, disposed with it,
/// opening at its end when [opensAtEnd], or where [spot] kept it, and
/// switching to another [spot] as it's given one.
WheelGlideController useWheelGlideController({
  bool opensAtEnd = false,
  ScrollSpot? spot,
}) {
  final scroll = useMemoized(
    () => WheelGlideController(opensAtEnd: opensAtEnd, spot: spot),
  );
  scroll.spot = spot;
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
    this.spot,
    this.past = 0,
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
    this.spot,
    required List<Widget> this.slivers,
  }) : scrollDirection = Axis.vertical,
       lines = true,
       past = 0,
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

  /// Where its own scroll, with no [controller], opens and is kept as it
  /// scrolls, as a chat's list keeps where you left it ([ScrollSpot]); none
  /// for null.
  final ScrollSpot? spot;

  /// How far past its sides, scrolling down, what it scrolls still draws
  /// whole, as a row's ground reaches past its words and a working face's
  /// ring past the face, where its rows stand on its own edges. Its rows and
  /// its [bars]' lines stand as they do without it, and past it, as over its
  /// head and under its foot, it's cut.
  final double past;

  final Widget? child;

  /// What its sliver form scrolls down.
  final List<Widget>? slivers;

  @override
  Widget build(BuildContext context) {
    final own = useWheelGlideController(
      opensAtEnd: opensAtEnd,
      spot: controller == null ? spot : null,
    );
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
        // With [past], cut around it instead, that far past its sides.
        clipBehavior: past > 0 ? Clip.none : Clip.hardEdge,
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
    if (past > 0) view = ClipRect(clipper: _PastSides(past), child: view);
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

/// A scroll's own room, and [past] more at each side ([GlideScrollView.past]).
class _PastSides extends CustomClipper<Rect> {
  const _PastSides(this.past);

  final double past;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-past, 0, size.width + past, size.height);

  @override
  Rect getApproximateClipRect(Size size) => getClip(size);

  @override
  bool shouldReclip(_PastSides oldClipper) => oldClipper.past != past;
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
  /// the view at heights other than those it took them at. Where it stands
  /// from here tells nothing of whether it stood at its foot before
  /// ([stoodAtFoot]).
  @override
  void correctBy(double correction) {
    if (hasContentDimensions) _stoodAtFoot ??= atFoot(this);
    super.correctBy(correction);
    if (activity case final _Glide gliding) gliding.shift(correction);
  }

  /// Whether it stood at its foot as what it shows was laid out in this
  /// layout, before that moved it ([keepsRead], [correctBy]); null where
  /// nothing did.
  bool? get stoodAtFoot => _stoodAtFoot;
  bool? _stoodAtFoot;

  /// Whether a press of yours opens or folds something in what it shows, while
  /// that moves: a foot is followed for what comes, never for what you open
  /// (L772).
  bool get opensYours => _openingYours.isNotEmpty;
  final _openingYours = <Object>{};

  /// What [by] opens or folds in it moves from here, until it has [opened].
  void opens(Object by) => _openingYours.add(by);
  void opened(Object by) => _openingYours.remove(by);

  /// What it shows, as it's laid out, moves it [by] as much as what you read
  /// moved, having stood [atFoot] or not before: where it stands from here
  /// tells nothing of that.
  void keepsRead({required double by, required bool atFoot}) {
    if (by != 0) correctBy(by);
    _stoodAtFoot = atFoot;
  }

  /// What you write stands still in what it shows, which moves it by as much as
  /// that moved ([correctBy]), past its end too: where what came over it doesn't
  /// fill the view, or fills less of it than that took. The room that leaves
  /// under its end stays, less of it as it scrolls back or more comes there.
  void keepsWritten() => _past ??= hasContentDimensions
      ? math.max(0, pixels - maxScrollExtent)
      : 0;

  /// How far past its end an overscroll had it before that, which takes no
  /// room; null where nothing you write moved it in this layout.
  double? _past;

  /// The room under its end ([keepsWritten]).
  var _room = 0.0;

  /// Takes it to its foot over [glide], on the one curve, each frame standing
  /// as much less short of it: wherever the foot goes meanwhile, as what came
  /// in opens there and a box gives back the room it took, it ends there when
  /// it would have. From further off than [Motion.landingGlide], past what's
  /// [given] back as it goes, it jumps that near first, as a landing far off
  /// does ([jumpThenGlide]). With a [foot], as a card's in a list, it goes to
  /// where that says it stands with that foot in its place, asked at each frame,
  /// as far as it scrolls. Its future ends as it lands, or as a scroll of yours
  /// takes it.
  Future<void> glideToFoot(
    Duration glide, {
    double given = 0,
    double Function()? foot,
  }) {
    final to = math.min(foot?.call() ?? maxScrollExtent, maxScrollExtent);
    final short = to - pixels;
    if (short <= precisionErrorTolerance) return SynchronousFuture(null);
    if (glide == Duration.zero) {
      jumpTo(to);
      return SynchronousFuture(null);
    }
    final gliding = _FootGlide(
      this,
      foot: foot,
      short: math.min(short, given + Motion.landingGlide),
      duration: glide,
      vsync: context.vsync,
    );
    beginActivity(gliding);
    gliding.show();
    return gliding.done;
  }

  /// Whether it's on its way to its foot ([glideToFoot]).
  bool get headsToFoot => activity is _FootGlide;

  /// Whether what moves it now is the app, on its way to its foot or keeping
  /// in sight what you picked ([KeptInSight]), rather than a scroll of yours.
  bool get movesItself => _movesItself || headsToFoot;
  var _movesItself = false;

  /// Whether a glide of the app's own moves it now, wherever to, even one that
  /// took over a scroll of yours before it rested, which Flutter tells nobody
  /// ([ScrollPosition.userScrollDirection] stays as you left it): neither your
  /// finger's, nor the fling or the wheel's glide that you set off.
  bool get glidesItself => switch (activity) {
    DragScrollActivity() || BallisticScrollActivity() || _Glide() => false,
    final activity? => activity.isScrolling,
    null => false,
  };

  /// Moves it by [move], none of it a scroll of yours ([movesItself]).
  void itself(VoidCallback move) {
    _movesItself = true;
    move();
    _movesItself = false;
  }

  @override
  bool correctForNewDimensions(
    ScrollMetrics oldPosition,
    ScrollMetrics newPosition,
  ) {
    if (activity case final _FootGlide gliding) {
      final to = gliding.placeIn(newPosition);
      if (to == pixels) return true;
      correctPixels(to);
      return false;
    }
    return super.correctForNewDimensions(oldPosition, newPosition);
  }

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final past = _past;
    final needs = hasPixels
        ? math.max(0.0, pixels - maxScrollExtent - (past ?? 0))
        : 0.0;
    _room = past == null ? math.min(_room, needs) : needs;
    _past = null;
    final applied = super.applyContentDimensions(
      minScrollExtent,
      maxScrollExtent + _room,
    );
    _stoodAtFoot = null;
    return applied;
  }
}

/// A glide to its scroll's foot, or to another [foot] in it
/// ([WheelGlidePosition.glideToFoot]), from [short] of it. It lets the pointer
/// through, as a wheel's does.
class _FootGlide extends ScrollActivity {
  _FootGlide(
    WheelGlidePosition super.delegate, {
    this.foot,
    required this.short,
    required Duration duration,
    required TickerProvider vsync,
  }) : _position = delegate {
    _way = AnimationController(duration: duration, vsync: vsync)
      ..addListener(show)
      ..forward().whenComplete(_landed);
  }

  final WheelGlidePosition _position;
  final double Function()? foot;
  final double short;
  late final AnimationController _way;

  /// Where [foot] said it stands, as this frame started: asked before anything
  /// in it is laid out.
  double? _foot;
  final _done = Completer<void>();

  /// Ends as it lands, or as another activity takes its place.
  Future<void> get done => _done.future;

  /// Where the view stands now in [metrics], as much short of its foot as is
  /// left of the way.
  double placeIn(ScrollMetrics metrics) => clampDouble(
    (_foot ?? metrics.maxScrollExtent) -
        short * (1 - Motion.curve.transform(_way.value)),
    metrics.minScrollExtent,
    metrics.maxScrollExtent,
  );

  /// Stands where it is by now.
  void show() {
    _foot = foot?.call();
    delegate.setPixels(placeIn(_position));
  }

  void _landed() {
    if (!_done.isCompleted) delegate.goBallistic(0);
  }

  @override
  bool get shouldIgnorePointer => false;

  @override
  bool get isScrolling => true;

  @override
  double get velocity => 0;

  @override
  void dispose() {
    _done.complete();
    _way.dispose();
    super.dispose();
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
    this.spot,
  }) : _opening = spot?.opens ?? false;

  final bool opensAtEnd;

  /// Where it is kept as it stands ([ScrollSpot]).
  ScrollSpot? spot;

  /// Whether it's on its way to where [spot] has it open, until what it
  /// scrolls is long enough to stand there, or you or the app scroll it
  /// first; meanwhile it stands as near there as it can.
  bool _opening;

  /// Keeps where it stands in [to] from now on, and goes to where [to] has
  /// it as the next layout lets it ([WheelGlideController.spot]).
  void keepIn(ScrollSpot? to) {
    spot = to;
    _opening = to != null;
  }

  /// Where it stands, in its [spot], once it stands where it was left.
  void _keep() {
    if (!_opening && hasPixels) spot?.keep(pixels);
  }

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final first = !hasContentDimensions;
    final applied = super.applyContentDimensions(
      minScrollExtent,
      maxScrollExtent,
    );
    // Its first layout, at its end, but where its spot has it open elsewhere:
    // laid out again there, in the same frame.
    if (opensAtEnd &&
        first &&
        applied &&
        !_opening &&
        pixels != maxScrollExtent) {
      correctPixels(maxScrollExtent);
      return false;
    }
    // Where it was left, or as near there as what it scrolls lets it until
    // it can stand there: laid out again there, in the same frame.
    if (spot case final spot? when _opening && applied) {
      final at = spot.opensAt;
      final to = at == null
          ? pixels
          : clampDouble(at, minScrollExtent, maxScrollExtent);
      if ((pixels - to).abs() > precisionErrorTolerance) {
        correctPixels(to);
        return false;
      }
      spot.opened(pixels);
      if (!spot.holds && (at == null || maxScrollExtent >= at)) {
        _opening = false;
      }
    }
    // Where the layout leaves it, as a window grown taller at its foot
    // pulls it up, telling no one (A344).
    _keep();
    return applied;
  }

  @override
  void notifyListeners() {
    _keep();
    super.notifyListeners();
  }

  @override
  void pointerScroll(double delta) {
    _opening = false;
    super.pointerScroll(delta);
  }

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    _opening = false;
    return super.drag(details, dragCancelCallback);
  }

  @override
  void jumpTo(double value) {
    _opening = false;
    super.jumpTo(value);
  }

  @override
  Future<void> animateTo(
    double to, {
    required Duration duration,
    required Curve curve,
  }) {
    _opening = false;
    return super.animateTo(to, duration: duration, curve: curve);
  }

  @override
  Future<void> glideToFoot(
    Duration glide, {
    double given = 0,
    double Function()? foot,
  }) {
    _opening = false;
    return super.glideToFoot(glide, given: given, foot: foot);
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

/// What a notch of the wheel, or a drag, can scroll, as a [ScrollMark] round
/// it says: a scroll view ([ScrollTaker.view]), or what scrolls by a way of
/// its own, as the page beside a margin does.
abstract class ScrollTaker {
  const ScrollTaker();

  /// [scroll], as it takes the wheel and a drag itself.
  const factory ScrollTaker.view(ScrollableState scroll) = _ScrollView;

  /// Whether a notch the way [notch] goes is one of its at all, wherever it
  /// stands now.
  bool hears(PointerScrollEvent notch);

  /// Whether [notch] moves it from where it stands.
  bool turns(PointerScrollEvent notch);

  /// Turns it by [notch], [at] where in its mark; at its end, nothing moves.
  void turn(PointerScrollEvent notch, Offset at);

  /// Whether a drag along [axis] by a pointer of [kind] is one of its at all,
  /// wherever it stands now.
  bool drags(Axis axis, PointerDeviceKind kind) => false;

  /// Whether a drag that moved [by] down or to the right, or up or to the left
  /// where that's less than 0, moves it from where it stands.
  bool follows(double by) => false;

  /// The drag that starts as [details] says, for what gave it to follow to its
  /// end; [onCancel] once it ends, as a scroll view's does.
  Drag drag(DragStartDetails details, VoidCallback onCancel) =>
      throw UnsupportedError('Nothing drags $this');

  /// How a drag of its let go flies on; Flutter's own for null.
  ScrollPhysics? get physics => null;

  /// Where it stands in the app, for what's round it to know it by; null for
  /// what doesn't say.
  BuildContext? get context => null;
}

/// A scroll whose drag moves more than what it scrolls, as a sheet's moves its
/// sheet ([ScrollTaker.follows]).
abstract interface class FollowsPulls {
  /// Whether a drag that moved [by] on the screen moves it, or what it moves,
  /// from where it stands.
  bool followsPull(double by);
}

/// A scroll view of Flutter's, which takes what Flutter gives it.
class _ScrollView extends ScrollTaker {
  const _ScrollView(this.scroll);

  final ScrollableState scroll;

  ScrollPosition get _position => scroll.position;

  ScrollBehavior get _behavior =>
      scroll.widget.scrollBehavior ?? ScrollConfiguration.of(scroll.context);

  bool get _moves =>
      scroll.mounted &&
      _position.hasContentDimensions &&
      _position.physics.shouldAcceptUserOffset(_position);

  /// How far [notch] scrolls it, as [Scrollable] reads one.
  double _by(PointerScrollEvent notch) {
    final across =
        (_position.axis == Axis.horizontal) !=
        (notch.kind == PointerDeviceKind.mouse &&
            HardwareKeyboard.instance.logicalKeysPressed.any(
              _behavior.pointerAxisModifiers.contains,
            ));
    final by = across ? notch.scrollDelta.dx : notch.scrollDelta.dy;
    return axisDirectionIsReversed(_position.axisDirection) ? -by : by;
  }

  @override
  bool hears(PointerScrollEvent notch) => _moves && _by(notch) != 0;

  @override
  bool turns(PointerScrollEvent notch) =>
      _moves &&
      clampDouble(
            _position.pixels + _by(notch),
            _position.minScrollExtent,
            _position.maxScrollExtent,
          ) !=
          _position.pixels;

  @override
  void turn(PointerScrollEvent notch, Offset at) {
    if (_moves) _position.pointerScroll(_by(notch));
  }

  @override
  bool drags(Axis axis, PointerDeviceKind kind) =>
      _moves && _position.axis == axis && _behavior.dragDevices.contains(kind);

  @override
  bool follows(double by) {
    if (_position case final FollowsPulls pulled) return pulled.followsPull(by);
    final back = axisDirectionIsReversed(_position.axisDirection)
        ? by < 0
        : by > 0;
    return back
        ? _position.pixels > _position.minScrollExtent
        : _position.pixels < _position.maxScrollExtent;
  }

  @override
  Drag drag(DragStartDetails details, VoidCallback onCancel) =>
      _position.drag(details, onCancel);

  @override
  ScrollPhysics get physics => _position.physics;

  @override
  BuildContext? get context => scroll.mounted ? scroll.context : null;

  @override
  bool operator ==(Object other) =>
      other is _ScrollView && other.scroll == scroll;

  @override
  int get hashCode => scroll.hashCode;
}

/// What only the wheel turns, by a way of its own ([onTurn]), as a program in
/// the terminal or the day in a state: known by [id], so that what's built
/// again is still what a spin began on. It takes every notch it [hears], each
/// that [turns] says moves it.
class WheelTaker extends ScrollTaker {
  const WheelTaker(this.id, {required this.onTurn, this._hears, this._turns});

  final Object id;
  final void Function(PointerScrollEvent notch, Offset at) onTurn;
  final bool Function(PointerScrollEvent notch)? _hears;
  final bool Function(PointerScrollEvent notch)? _turns;

  @override
  bool hears(PointerScrollEvent notch) => _hears?.call(notch) ?? true;

  @override
  bool turns(PointerScrollEvent notch) =>
      hears(notch) && (_turns?.call(notch) ?? true);

  @override
  void turn(PointerScrollEvent notch, Offset at) => onTurn(notch, at);

  @override
  bool operator ==(Object other) => other is WheelTaker && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Marks [child] as where [taker] takes the wheel and drags, for what holds
/// each scroll to what it began on ([ScrollsHeld]). Every scroll view has one
/// round it ([ScrollMark.round]); null marks nothing now.
class ScrollMark extends SingleChildRenderObjectWidget {
  const ScrollMark({
    super.key,
    required this.taker,
    this.onScrolled,
    this.behavior = HitTestBehavior.deferToChild,
    required Widget super.child,
  }) : _own = false;

  const ScrollMark._own({required this.taker, required Widget super.child})
    : _own = true,
      onScrolled = null,
      behavior = HitTestBehavior.deferToChild;

  /// The scroll view whose [context] this is, as its [ScrollBehavior] is given
  /// it, with its mark round [child], all it draws.
  static Widget round(BuildContext context, Widget child) => switch (context) {
    StatefulElement(:final ScrollableState state) => ScrollMark._own(
      taker: () => ScrollTaker.view(state),
      child: child,
    ),
    _ => child,
  };

  /// What takes a scroll here, as it stands when it's asked.
  final ScrollTaker? Function() taker;

  /// Told as a notch of the wheel or a drag that began over it goes to `by`,
  /// this mark's or another's.
  final void Function(ScrollTaker by)? onScrolled;

  final HitTestBehavior behavior;

  /// Whether it's a scroll view's own, whose drags Flutter gives it itself.
  final bool _own;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderScrollMark(this);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderScrollMark).widget = this;
}

class _RenderScrollMark extends RenderProxyBoxWithHitTestBehavior {
  _RenderScrollMark(this._widget) : super(behavior: _widget.behavior);

  ScrollMark get widget => _widget;
  ScrollMark _widget;
  set widget(ScrollMark to) {
    _widget = to;
    behavior = to.behavior;
  }

  ScrollTaker? get taker => _widget.taker();

  /// With nothing over it that holds scrolls, as a piece drawn by itself, the
  /// deepest that a notch moves takes it, as Flutter's own do.
  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is! PointerScrollEvent || _widget._own) return;
    final taker = this.taker;
    if (taker == null || !taker.turns(event)) return;
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (_) => taker.turn(event, globalToLocal(event.position)),
    );
  }
}

/// Holds each scroll in the app, [child], to what it began on (A694): what
/// stands in another never gives it a scroll halfway, nor takes one from it.
///
/// - A scroll is the innermost one's, of those under it, that could move that
///   way as it began. At its end nothing more moves, and what comes under the
///   pointer meanwhile takes none of it. One that began on a scroll at its end
///   is the one's round it, whichever way it turns after.
/// - The wheel's spin lasts while each notch comes within [_spin] of the one
///   before, until the pointer moves to something else that scrolls. A
///   trackpad's scroll, and a finger's, last from their touch to the end of
///   their glide.
///
/// It hears each before anything under it does. A drag on the innermost
/// scroll view that can move is left to Flutter, which gives it to that; any
/// other, it follows itself to its end, so that it goes on though what it
/// began over scrolls out of the view.
class ScrollsHeld extends SingleChildRenderObjectWidget {
  const ScrollsHeld({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderScrollsHeld()..drawnIn(context);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderScrollsHeld).drawnIn(context);
}

/// How long after a notch of the wheel the next is still of the same spin, as
/// browsers hold a wheel to one element.
const _spin = Duration(milliseconds: 500);

/// A wheel's spin: what took it, by its [mark], its latest [notch] and when it
/// was [heard], and where the pointer has moved to since.
typedef _Spin = ({
  _RenderScrollMark mark,
  ScrollTaker taker,
  ({bool across, bool shift, bool control}) way,
  PointerScrollEvent notch,
  Offset at,
  DateTime heard,
});

class _RenderScrollsHeld extends RenderProxyBox {
  _Spin? _spun;

  final _drags = [_HeldDrag(Axis.vertical), _HeldDrag(Axis.horizontal)];

  /// Reads how [context]'s device tells a drag.
  void drawnIn(BuildContext context) {
    final behavior = ScrollConfiguration.of(context);
    for (final _HeldDrag(:recognizer) in _drags) {
      recognizer
        ..supportedDevices = behavior.dragDevices
        ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
        ..velocityTrackerBuilder = behavior.velocityTrackerBuilder(context)
        ..multitouchDragStrategy = behavior.getMultitouchDragStrategy(context);
    }
  }

  @override
  void dispose() {
    for (final drag in _drags) {
      drag.recognizer.dispose();
    }
    super.dispose();
  }

  /// Before all that's under it, so that it hears each event first.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    result.add(BoxHitTestEntry(this, position));
    hitTestChildren(result, position: position);
    return true;
  }

  /// The marks at [global], the innermost first, as they stand now.
  List<_RenderScrollMark> _marksAt(Offset global) {
    final under = BoxHitTestResult();
    hitTestChildren(under, position: globalToLocal(global));
    return [
      for (final HitTestEntry(:target) in under.path)
        if (target is _RenderScrollMark) target,
    ];
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    switch (event) {
      case PointerScrollEvent():
        final marks = _marksAt(event.position);
        final mark = _turnedBy(event, marks);
        final taker = mark?.taker;
        // One that no mark takes, as a turn sideways over a field's one line,
        // is Flutter's to give.
        if (mark == null || taker == null) return;
        GestureBinding.instance.pointerSignalResolver.register(event, (_) {
          taker.turn(event, mark.globalToLocal(event.position));
          _tell(marks, taker);
        });
      case PointerHoverEvent() ||
          PointerMoveEvent(kind: PointerDeviceKind.mouse):
        _moved(event.position);
      case PointerDownEvent() || PointerPanZoomStartEvent():
        final marks = _marksAt(event.position);
        for (final drag in _drags) {
          drag.hear(event, marks);
        }
    }
  }

  /// The mark of what takes [notch], over [marks]: what its spin began on, or
  /// where it begins one, the innermost it moves; null for none.
  _RenderScrollMark? _turnedBy(
    PointerScrollEvent notch,
    List<_RenderScrollMark> marks,
  ) {
    final now = clock.now();
    final keys = HardwareKeyboard.instance;
    final way = (
      across: notch.scrollDelta.dx.abs() > notch.scrollDelta.dy.abs(),
      shift: keys.isShiftPressed,
      control: keys.isControlPressed || keys.isMetaPressed,
    );
    final spun = _spun;
    final goesOn =
        spun != null &&
        spun.way == way &&
        now.difference(spun.heard) <= _spin &&
        _staysOn(spun, notch.position, marks);
    final mark = goesOn
        ? spun.mark
        : marks.where((mark) => mark.taker?.turns(notch) ?? false).firstOrNull;
    _spun = switch (mark?.taker) {
      final taker? => (
        mark: mark!,
        taker: taker,
        way: way,
        notch: notch,
        at: notch.position,
        heard: now,
      ),
      null => null,
    };
    return mark;
  }

  /// The pointer moved to [at] with no notch: onto something else, it ends the
  /// spin, though it comes back before the next.
  void _moved(Offset at) {
    final spun = _spun;
    if (spun == null) return;
    _spun =
        clock.now().difference(spun.heard) <= _spin &&
            _staysOn(spun, at, _marksAt(at))
        ? (
            mark: spun.mark,
            taker: spun.taker,
            way: spun.way,
            notch: spun.notch,
            at: at,
            heard: spun.heard,
          )
        : null;
  }

  /// Whether what [spun] began on still stands, and the pointer, now [at] over
  /// [marks], is over the same scroll as where [spun] had it: what a scroll
  /// brings under a pointer that rests ends no spin, so it's where the pointer
  /// was, as what's there stands now, that tells whether it moved to something
  /// else.
  bool _staysOn(_Spin spun, Offset at, List<_RenderScrollMark> marks) {
    if (!spun.mark.attached || spun.mark.taker != spun.taker) return false;
    if (at == spun.at) return true;
    ScrollTaker? innermost(List<_RenderScrollMark> marks) => marks
        .map((mark) => mark.taker)
        .where((taker) => taker?.hears(spun.notch) ?? false)
        .firstOrNull;
    return marks.any((mark) => mark.taker == spun.taker) &&
        innermost(marks) == innermost(_marksAt(spun.at));
  }
}

/// Tells [marks] that a scroll over them goes to [taker].
void _tell(List<_RenderScrollMark> marks, ScrollTaker taker) {
  for (final mark in marks) {
    if (mark.attached) mark.widget.onScrolled?.call(taker);
  }
}

/// A drag along [axis] that Flutter would give to a scroll at its end, or to
/// none, held by what's round it from its first move to the end of its glide.
class _HeldDrag {
  _HeldDrag(this.axis) {
    recognizer
      ..onlyAcceptDragOnThreshold = true
      ..onStart = _starts
      ..onUpdate = ((details) => _drag?.update(_updatedIn(details)))
      ..onEnd = ((details) => _drag?.end(_endedIn(details)))
      ..onCancel = (() => _drag?.cancel());
  }

  final Axis axis;

  late final DragGestureRecognizer recognizer = switch (axis) {
    Axis.vertical => _HeldDown(this),
    Axis.horizontal => _HeldAcross(this),
  };

  /// The marks under a pointer that just came down, and those the drag began
  /// over, the innermost first; null while there's none.
  List<_RenderScrollMark> _under = const [];
  List<_RenderScrollMark>? _marks;
  late PointerDeviceKind _kind;

  /// What it moves, by its mark, once it has moved far enough to be a drag;
  /// null where that's Flutter's to give, or nothing's.
  ({_RenderScrollMark mark, ScrollTaker taker})? _held;
  var _read = false;

  /// How many points of its own what it moves goes for each of the window's,
  /// which a zoom between them sets: so that what's dragged stays under the
  /// pointer.
  double _scale = 1;

  Drag? _drag;

  /// Hears [event], a pointer coming down over [marks], where the drag it may
  /// begin could be its own: with more than one scroll along its [axis] under
  /// it, or one that only a mark drags. Another finger of a drag it hears is
  /// always its.
  void hear(PointerEvent event, List<_RenderScrollMark> marks) {
    if (_marks == null) {
      _under = marks;
      final takers = _takersIn(_under, event.kind).toSet();
      if (takers.isEmpty) return;
      if (takers.length == 1 && _isFlutters(takers.first, _under)) return;
    }
    switch (event) {
      case PointerDownEvent():
        recognizer.addPointer(event);
      case PointerPanZoomStartEvent():
        recognizer.addPointerPanZoom(event);
    }
  }

  /// A pointer of [kind] is one of its.
  void _begins(PointerDeviceKind kind) {
    if (_marks != null) return;
    _marks = _under;
    _kind = kind;
    _held = null;
    _read = false;
    // A trackpad's fingers are followed from where they came down; a finger's
    // drag starts where it became one, as Flutter's own do.
    recognizer.dragStartBehavior = kind == PointerDeviceKind.trackpad
        ? DragStartBehavior.down
        : DragStartBehavior.start;
  }

  void _starts(DragStartDetails details) {
    final held = _held;
    final marks = _marks;
    if (held == null || marks == null) return;
    _drag = held.taker.drag(
      DragStartDetails(
        sourceTimeStamp: details.sourceTimeStamp,
        globalPosition: details.globalPosition,
        localPosition: _in(details.globalPosition),
        kind: details.kind,
      ),
      () => _drag = null,
    );
    _tell(marks, held.taker);
  }

  /// [global] in the space of what it moves.
  Offset _in(Offset global) => switch (_held) {
    (:final mark, taker: _) when mark.attached => mark.globalToLocal(global),
    _ => global,
  };

  /// [details] in the space of what it moves.
  DragUpdateDetails _updatedIn(DragUpdateDetails details) => DragUpdateDetails(
    sourceTimeStamp: details.sourceTimeStamp,
    delta: details.delta * _scale,
    primaryDelta: details.primaryDelta! * _scale,
    globalPosition: details.globalPosition,
    localPosition: _in(details.globalPosition),
    kind: details.kind,
  );

  /// [details] in the space of what it moves, with the speed it flies on at.
  DragEndDetails _endedIn(DragEndDetails details) => DragEndDetails(
    velocity: Velocity(
      pixelsPerSecond: details.velocity.pixelsPerSecond * _scale,
    ),
    primaryVelocity: (details.primaryVelocity ?? 0) * _scale,
    globalPosition: details.globalPosition,
    localPosition: _in(details.globalPosition),
  );

  /// Its last pointer went.
  void _ended() {
    _marks = null;
    _held = null;
  }

  /// Those [marks] have that a drag of its by a pointer of [kind] can be of,
  /// the innermost first.
  Iterable<ScrollTaker> _takersIn(
    List<_RenderScrollMark> marks,
    PointerDeviceKind kind,
  ) => marks
      .map((mark) => mark.attached ? mark.taker : null)
      .nonNulls
      .where((taker) => taker.drags(axis, kind));

  /// Whether [taker] is a scroll view that [marks] stand in, whose own drags
  /// Flutter gives it.
  static bool _isFlutters(ScrollTaker taker, List<_RenderScrollMark> marks) =>
      marks.any((mark) => mark.widget._own && mark.taker == taker);

  /// What a drag that moved [by] is of: the innermost that moves that way;
  /// null for none, and where that's the innermost of all, which Flutter
  /// gives it.
  ({_RenderScrollMark mark, ScrollTaker taker})? _holds(double by) {
    final marks = _marks!;
    final takers = _takersIn(marks, _kind).toList();
    final taker = takers.where((taker) => taker.follows(by)).firstOrNull;
    if (taker == null) return null;
    if (taker == takers.first && _isFlutters(taker, marks)) return null;
    return (
      mark: marks.firstWhere((mark) => mark.attached && mark.taker == taker),
      taker: taker,
    );
  }

  /// Whether it's its own, having moved [by], as far as a drag takes.
  bool _isIts(double by) {
    if (!_read) {
      _read = true;
      final held = _held = _holds(by);
      if (held == null) return false;
      const far = 100.0;
      final (:mark, :taker) = held;
      final own =
          mark.globalToLocal(const Offset(far, far)) -
          mark.globalToLocal(Offset.zero);
      _scale = (axis == Axis.vertical ? own.dy : own.dx) / far;
      // Its limits are its own points', the drag's the window's.
      double? inWindow(double? own) => own == null ? null : own / _scale;
      recognizer
        ..minFlingDistance = inWindow(taker.physics?.minFlingDistance)
        ..minFlingVelocity = inWindow(taker.physics?.minFlingVelocity)
        ..maxFlingVelocity = inWindow(taker.physics?.maxFlingVelocity);
    }
    return _held != null;
  }
}

class _HeldDown extends VerticalDragGestureRecognizer {
  _HeldDown(this.drag) : super(debugOwner: drag);

  final _HeldDrag drag;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    drag._begins(event.kind);
    super.addAllowedPointer(event);
  }

  @override
  void addAllowedPointerPanZoom(PointerPanZoomStartEvent event) {
    drag._begins(event.kind);
    super.addAllowedPointerPanZoom(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      ) &&
      drag._isIts(globalDistanceMoved);

  @override
  void didStopTrackingLastPointer(int pointer) {
    super.didStopTrackingLastPointer(pointer);
    drag._ended();
  }
}

class _HeldAcross extends HorizontalDragGestureRecognizer {
  _HeldAcross(this.drag) : super(debugOwner: drag);

  final _HeldDrag drag;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    drag._begins(event.kind);
    super.addAllowedPointer(event);
  }

  @override
  void addAllowedPointerPanZoom(PointerPanZoomStartEvent event) {
    drag._begins(event.kind);
    super.addAllowedPointerPanZoom(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      ) &&
      drag._isIts(globalDistanceMoved);

  @override
  void didStopTrackingLastPointer(int pointer) {
    super.didStopTrackingLastPointer(pointer);
    drag._ended();
  }
}

/// Keeps [child] in sight in the scrolls it is in once [kept] turns on, as
/// the keys move a list's row there (@'s list, New project's folders that
/// complete a path): after that frame, the least scroll that shows it
/// whole, at either end, its start when it's taller than the scroll. One
/// that grows as it turns on, as Archived's rows open under its foot in a
/// project's Overview, is followed each frame while its size changes, so
/// that what opens comes into sight as it opens (L362); and so is one whose
/// view gives way as it turns on, as a decision's option to the foot that
/// grows as you pick it (L607).
///
/// With [covered], what stands over the scroll's view at its ends, as the
/// pill over a review's code, it's kept over that by its foot, as a box you
/// write in is (L617): as it opens, as it grows while its foot is in sight,
/// as its field brings its caret into sight, the box's foot with it, and, told
/// how tall its [view] stands, as that gets shorter, as a window's does. Where
/// it stood out of sight as it turned on, it glides in.
///
/// What of it is kept over that ends at its foot, or, where it holds more
/// under what you write in, as a thread's card a draft you edit in its place,
/// as far down it as [foot] says. The line your [caret] is on stands over that
/// foot, however tall what you write in is: where the view has no room for
/// both, that line is what's kept (A708).
///
/// With [under], what its scroll fades or leaves empty under its last row,
/// it's kept over that as well.
class KeptInSight extends StatefulWidget {
  const KeptInSight({
    super.key,
    required this.kept,
    this.under = 0,
    this.covered,
    this.view,
    this.foot,
    this.caret,
    this.still = false,
    required this.child,
  });

  final bool kept;
  final double under;
  final EdgeInsets Function()? covered;
  final double? view;

  /// Whether its field's ask to show its caret, which each makes once it has
  /// the keys, moves nothing, over what's [covered]: they came back to it by
  /// themselves (A716). It isn't [kept] meanwhile.
  final bool still;

  /// How far down it what's kept ends; null for its own foot.
  final double? Function()? foot;

  /// The line your caret is on, in the field that has it; null for none.
  final ({RenderBox field, Rect line})? Function()? caret;
  final Widget child;

  /// Scrolls what [context] is in as little as brings it into sight, at once,
  /// its start where it's larger than what shows.
  static void show(BuildContext context) {
    void show() {
      for (final policy in [
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ]) {
        Scrollable.ensureVisible(context, alignmentPolicy: policy);
      }
    }

    final position = Scrollable.maybeOf(context)?.position;
    position is WheelGlidePosition ? position.itself(show) : show();
  }

  @override
  State<KeptInSight> createState() => _KeptInSightState();
}

class _KeptInSightState extends State<KeptInSight> {
  /// Whether it's followed now.
  var _following = false;

  /// Its glide in over what covers its view, as it turned on: from when,
  /// and how far off it stood then; none once it's in.
  ({Duration from, double off})? _glide;
  var _turnedOn = false;

  @override
  void didUpdateWidget(KeptInSight oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.kept && !oldWidget.kept) {
      _turnedOn = true;
      _keepAfterFrame(stood: null);
      return;
    }
    // Its foot in sight in the view as it stood, laid out anew in this frame,
    // or the line you write.
    if (!widget.kept || widget.view == oldWidget.view || _following) return;
    if (context.findRenderObject() case final _RenderSight box
        when box.stood != null &&
            (box.footStoodInSight(box.stood!) || box.caretInSight)) {
      _keepAfterFrame(stood: null);
    }
  }

  /// After the next frame, while it's still kept and its size and its
  /// view's length aren't those it [stood] at, as of the frame at [since],
  /// the least scroll that shows it; then again after the frame after. What
  /// opens or gives way can stand a frame or more at one length on its way,
  /// as one of whole pixels does near its end: it's followed until it has
  /// stood for as long as anything moves, through the frames that come,
  /// asking for none.
  void _keepAfterFrame({
    required (Size?, double?)? stood,
    Duration since = Duration.zero,
  }) {
    _following = true;
    final binding = WidgetsBinding.instance
      ..addPostFrameCallback((at) => _keep(at, stood: stood, since: since));
    if (stood == null || _glide != null) binding.ensureVisualUpdate();
  }

  void _keep(
    Duration at, {
    required (Size?, double?)? stood,
    required Duration since,
  }) {
    _following = false;
    if (!mounted || !widget.kept) return;
    // As it was last laid out: a callback before this one can have what it
    // holds laid out again in the frame to come, as words sent clear a box.
    final box = context.findRenderObject();
    final stands = (
      box is _RenderSight ? box.stood : context.size,
      Scrollable.maybeOf(context)?.position.viewportDimension,
    );
    if (stands == stood && _glide == null) {
      if (at - since < Motion.full.long) {
        _keepAfterFrame(stood: stood, since: since);
      }
      return;
    }
    // One that gets shorter, as a box that folds, leaves the scroll where it
    // is.
    final shorter =
        box is _RenderSight &&
        _glide == null &&
        stood != null &&
        stands.$2 == stood.$2 &&
        (stands.$1?.height ?? 0) < (stood.$1?.height ?? 0);
    if (!shorter) _show(at);
    _keepAfterFrame(stood: stands, since: at);
  }

  void _show(Duration at) {
    final box = context.findRenderObject();
    if (box is _RenderSight) return _showOver(box, at);
    if (widget.under <= 0) return KeptInSight.show(context);
    void show() => _showWithRoom(box! as RenderBox);
    final position = Scrollable.maybeOf(context)?.position;
    position is WheelGlidePosition ? position.itself(show) : show();
  }

  /// The least scroll that shows [box] whole, with the room under it, its
  /// start when they're taller than the scroll.
  void _showWithRoom(RenderBox box) {
    final position = Scrollable.maybeOf(context)?.position;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (position == null || viewport == null) return;
    final whole = Offset.zero & box.size + Offset(0, widget.under);
    final foot = viewport.getOffsetToReveal(box, 1, rect: whole).offset;
    final head = viewport.getOffsetToReveal(box, 0, rect: whole).offset;
    final to = clampDouble(
      math.min(math.max(position.pixels, foot), head),
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (to != position.pixels) position.jumpTo(to);
  }

  /// The least scroll that has [box]'s foot over what covers its view, at
  /// once as it grows; as it turned on, what it stood off by glides away.
  void _showOver(_RenderSight box, Duration at) {
    final position = Scrollable.maybeOf(context)?.position;
    final to = box.leastShown;
    final turnedOn = _turnedOn;
    _turnedOn = false;
    if (position == null || to == null) return;
    if (turnedOn) _glide = (from: at, off: to - position.pixels);
    var left = 0.0;
    if (_glide case (:final from, :final off)) {
      final over = Motion.of(context).medium.inMicroseconds;
      final gone = (at - from).inMicroseconds;
      if (off == 0 || gone >= over) {
        _glide = null;
      } else {
        left = off * (1 - Motion.curve.transform(gone / over));
      }
    }
    if (to - left != position.pixels) position.jumpTo(to - left);
  }

  /// It's laid out taller than [was] while kept: followed as it grows,
  /// where its foot stood in sight, over what covers it, or the line you write
  /// did, pushed out of it by what came over it.
  void _grown(Size was) {
    if (_following) return;
    _following = true;
    WidgetsBinding.instance.addPostFrameCallback((at) {
      _following = false;
      if (!mounted || !widget.kept) return;
      final box = context.findRenderObject();
      if (box is! _RenderSight) return;
      if (!box.footStoodInSight(was) && !box.caretPushedOut(was)) return;
      _keep(at, stood: null, since: at);
    });
  }

  @override
  Widget build(BuildContext context) => switch (widget.covered) {
    final covered? => _Sight(
      kept: widget.kept,
      still: widget.still,
      comes: () => _turnedOn || _glide != null,
      covered: covered,
      footOf: widget.foot,
      caretOf: widget.caret,
      onGrown: _grown,
      child: widget.child,
    ),
    null => widget.child,
  };
}

/// What [KeptInSight] keeps over what covers its scroll's view.
class _Sight extends SingleChildRenderObjectWidget {
  const _Sight({
    required this.kept,
    required this.still,
    required this.comes,
    required this.covered,
    required this.footOf,
    required this.caretOf,
    required this.onGrown,
    required super.child,
  });

  final bool kept;
  final bool still;
  final ValueGetter<bool> comes;
  final EdgeInsets Function() covered;
  final double? Function()? footOf;
  final ({RenderBox field, Rect line})? Function()? caretOf;
  final ValueChanged<Size> onGrown;

  @override
  _RenderSight createRenderObject(BuildContext context) =>
      _RenderSight(kept, still, comes, covered, footOf, caretOf, onGrown);

  @override
  void updateRenderObject(BuildContext context, _RenderSight renderObject) =>
      renderObject
        ..kept = kept
        ..still = still
        ..comes = comes
        ..covered = covered
        ..footOf = footOf
        ..caretOf = caretOf
        ..onGrown = onGrown;
}

class _RenderSight extends RenderProxyBox {
  _RenderSight(
    this.kept,
    this.still,
    this.comes,
    this.covered,
    this.footOf,
    this.caretOf,
    this.onGrown,
  );

  bool kept;
  bool still;

  /// Whether it glides in now, as it turned on.
  ValueGetter<bool> comes;
  EdgeInsets Function() covered;
  double? Function()? footOf;
  ({RenderBox field, Rect line})? Function()? caretOf;

  /// How far down it what's kept in sight ends.
  double get _foot => footOf?.call() ?? size.height;

  /// The line your caret is on, where it stands down it; null for none in it.
  Rect? get _caret {
    final caret = caretOf?.call();
    if (caret == null) return null;
    for (RenderObject? at = caret.field; at != null; at = at.parent) {
      if (at != this) continue;
      return MatrixUtils.transformRect(
        caret.field.getTransformTo(this),
        caret.line,
      );
    }
    return null;
  }

  /// Whether a pointer is down in it, as one that selects.
  var _pressed = false;

  @override
  void handleEvent(PointerEvent event, covariant BoxHitTestEntry entry) {
    if (event is PointerDownEvent) _pressed = true;
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _pressed = false;
    }
  }

  /// Told as it's laid out taller while [kept], with the size it stood at.
  ValueChanged<Size> onGrown;

  /// The size it was last laid out at.
  Size? stood;

  @override
  void performLayout() {
    super.performLayout();
    final was = stood;
    stood = size;
    if (kept && was != null && size.height > was.height) onGrown(was);
  }

  /// How far down its scroll stands at the least, and at the most, with what
  /// of it goes [from] so far down it, its foot alone for none, to [foot] in
  /// sight, clear of what covers its view; none in no scroll.
  ({double least, double most})? _sightOf(double foot, {double? from}) {
    final viewport = RenderAbstractViewport.maybeOf(this);
    if (viewport == null) return null;
    double to(double edge, double at) => viewport
        .getOffsetToReveal(
          this,
          edge,
          rect: Rect.fromLTWH(0, at, size.width, 0),
        )
        .offset;
    final over = covered();
    return (
      least: to(1, foot) + over.bottom,
      most: to(0, from ?? foot) - over.top,
    );
  }

  /// How far down its scroll stands with its foot in sight, and the line your
  /// caret is on, that line alone where the view has no room for both; the
  /// least way from where it stands now.
  double? get leastShown {
    final viewport = RenderAbstractViewport.maybeOf(this);
    // One past its foot, in a line that opens there still, comes with it.
    final caret = switch (_caret) {
      final line? when line.bottom <= _foot => line,
      _ => null,
    };
    final foot = _sightOf(_shownTo(caret, _foot, covered()), from: caret?.top);
    if (viewport is! RenderViewportBase || foot == null) return null;
    final offset = viewport.offset;
    final pixels = offset.pixels;
    final to = pixels < foot.least
        ? foot.least
        : math.max(foot.least, math.min(pixels, foot.most));
    return offset is ScrollPosition
        ? to.clamp(offset.minScrollExtent, offset.maxScrollExtent)
        : to;
  }

  /// Whether its foot stood in sight as tall as it [was].
  bool footStoodInSight(Size was) {
    final viewport = RenderAbstractViewport.maybeOf(this);
    final foot = _sightOf(_foot - (size.height - was.height));
    return viewport is RenderViewportBase && _standsIn(foot, viewport);
  }

  /// Whether the line your caret is on stands in sight.
  bool get caretInSight {
    final viewport = RenderAbstractViewport.maybeOf(this);
    final caret = _caret;
    return caret != null &&
        viewport is RenderViewportBase &&
        _standsIn(_sightOf(caret.bottom, from: caret.top), viewport);
  }

  /// Whether the line your caret is on stood in sight as tall as it [was], and
  /// what came over it since pushed it out.
  bool caretPushedOut(Size was) {
    final viewport = RenderAbstractViewport.maybeOf(this);
    final caret = _caret;
    if (caret == null || viewport is! RenderViewportBase || caretInSight) {
      return false;
    }
    final stood = caret.translate(0, was.height - size.height);
    return _standsIn(_sightOf(stood.bottom, from: stood.top), viewport);
  }

  static bool _standsIn(
    ({double least, double most})? sight,
    RenderViewportBase viewport,
  ) {
    if (sight == null) return false;
    final pixels = viewport.offset.pixels;
    return sight.least <= pixels + precisionErrorTolerance &&
        pixels <= sight.most + precisionErrorTolerance;
  }

  /// How far down it shows for [asked]: to its [foot], but where the view has
  /// too little room for both, as for the caret high in a draft taller than it.
  double _shownTo(Rect? asked, double foot, EdgeInsets over) {
    if (asked == null) return foot;
    final room = switch (RenderAbstractViewport.maybeOf(this)) {
      final RenderBox view => view.size.height - over.vertical,
      _ => double.infinity,
    };
    return foot - asked.top <= room
        ? math.max(foot, asked.bottom)
        : asked.bottom;
  }

  /// Shows its foot, over what covers its view, with what of it asks to be
  /// shown, as its field's caret does; under a pointer that's down in it, what
  /// asks alone, so that a selection goes as far as the pointer does. Nothing
  /// while it's [still], as a field asks each time it has the keys, nor while
  /// it glides in ([comes]), which ends with your caret's line in sight
  /// ([leastShown]): the scroll would go on ahead of the glide, and back.
  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    if (still || kept && comes()) return;
    if (!kept) {
      return super.showOnScreen(
        descendant: descendant,
        rect: rect,
        duration: duration,
        curve: curve,
      );
    }
    final over = covered();
    final foot = _foot;
    final asks = descendant == null || descendant == this
        ? rect
        : MatrixUtils.transformRect(
            descendant.getTransformTo(this),
            rect ?? descendant.paintBounds,
          );
    // A line past all of it, as the last of many put in at once, whose room
    // opens still, comes with it as it grows ([leastShown]): the scroll would
    // go on to where that will be, and take what you write in out of sight.
    final asked = asks != null && asks.top >= size.height ? null : asks;
    super.showOnScreen(
      rect: Rect.fromLTRB(
        asked?.left ?? 0,
        asked == null ? foot : asked.top - over.top,
        asked?.right ?? size.width,
        (_pressed && asked != null
                ? asked.bottom
                : _shownTo(asked, foot, over)) +
            over.bottom,
      ),
      duration: duration,
      curve: curve,
    );
  }
}
