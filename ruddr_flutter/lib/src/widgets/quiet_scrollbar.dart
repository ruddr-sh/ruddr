import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'touch_target.dart';
import 'wheel_glide.dart' show ScrollMark, ScrollsHeld;

// The app's one scrollbar (scroll.md; design page 18): a slim thumb that
// fades in as you scroll, or point at what scrolls, and out a second after
// you stop, empty at rest; widened over a faint track as you reach for it,
// where a click pages there; and still while what it measures changes,
// gliding where it belongs. As you drag it, what its scroll says of where
// you'd land rides beside it, as a chat's thread names the day and time
// (scroll.md, *The thumb alone*). On the phone, while it shows, a touch
// near it at the edge takes it, and it widens as you hold it (*The
// phone*). Every scroll view takes it ([AppScrollBehavior]), and nothing
// else stands beside it: no other bar, and no handle.

/// Where a scroll's view stands in what its scrollbar measures: the whole,
/// [whole] long, and the view, [view] long, its top [at] from the whole's.
@immutable
class ScrollPlace {
  const ScrollPlace({
    required this.whole,
    required this.at,
    required this.view,
  });

  /// Where [metrics]' view stands in what its scroll holds, its top counted
  /// from the top, or the start, whichever way it scrolls.
  factory ScrollPlace.of(ScrollMetrics metrics) {
    final view = metrics.extentInside;
    return ScrollPlace(
      whole: metrics.extentBefore + view + metrics.extentAfter,
      at: _fromEnd(metrics) ? metrics.extentAfter : metrics.extentBefore,
      view: view,
    );
  }

  static const none = ScrollPlace(whole: 0, at: 0, view: 0);

  final double whole;
  final double at;
  final double view;

  /// Whether there's more than the view holds.
  bool get scrolls => whole - view > .5;

  /// How far through the whole the view stands, 0 at its top and 1 at its
  /// foot.
  double get through => scrolls ? clampDouble(at / (whole - view), 0, 1) : 0;

  /// This place, [by] further on, field by field.
  ScrollPlace shifted(ScrollPlace by, double share) => ScrollPlace(
    whole: whole + by.whole * share,
    at: at + by.at * share,
    view: view + by.view * share,
  );

  /// How far [other] stands from this place, field by field.
  ScrollPlace from(ScrollPlace other) => ScrollPlace(
    whole: whole - other.whole,
    at: at - other.at,
    view: view - other.view,
  );

  @override
  bool operator ==(Object other) =>
      other is ScrollPlace &&
      (other.whole - whole).abs() < .01 &&
      (other.at - at).abs() < .01 &&
      (other.view - view).abs() < .01;

  @override
  int get hashCode => Object.hash(whole.round(), at.round(), view.round());

  @override
  String toString() => 'ScrollPlace(whole: $whole, at: $at, view: $view)';
}

/// [metrics]' scroll offset for its view's top [at] from its top, as
/// [ScrollPlace.of] counts it.
double pixelsAt(ScrollMetrics metrics, double at) => _fromEnd(metrics)
    ? metrics.maxScrollExtent - at
    : metrics.minScrollExtent + at;

/// Whether [metrics] scrolls from its end, as a thread does from its foot.
bool _fromEnd(ScrollMetrics metrics) =>
    metrics.axisDirection == AxisDirection.up ||
    metrics.axisDirection == AxisDirection.left;

/// The app's scroll behavior: Material's, every scroll view taking the
/// app's one scrollbar ([QuietScrollbar]), across or down, but a pager's, and
/// every one marked, for each scroll to stay with what it began on
/// ([ScrollsHeld]).
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  /// Marked here as in [buildScrollbar], as a scroll can ask for either alone:
  /// one with no scrollbar, or a field's with nothing past its end.
  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => ScrollMark.round(
    context,
    super.buildOverscrollIndicator(context, child, details),
  );

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => ScrollMark.round(context, switch (details.controller) {
    null || PageController() => child,
    final controller => QuietScrollbar(
      controller: controller,
      axis: axisDirectionToAxis(details.direction),
      child: child,
    ),
  });
}

/// Tells what's around a scroll that you take its thumb, [held], or let it
/// go, its [depth] counted as a scroll's own notifications count theirs: 0
/// from the scroll itself, more from one inside it. The scroll it moves is the
/// one whose own notifications come from [at]; null for none, as before a
/// page's web view.
class ThumbHoldNotification extends Notification
    with ViewportNotificationMixin {
  ThumbHoldNotification({required this.held, this.at});

  final bool held;
  final BuildContext? at;
}

/// Around the scroll in [child], the [room] at its foot that something else
/// takes, as a thread's buttons that jump through it on the phone: its thumb's
/// way ends over that, whether they show or not, so that the thumb never jumps
/// as one comes or goes, and a touch is always the one's it falls on (scroll.md,
/// *The phone*; A699). As the room changes, the way's end glides with it. Where
/// that leaves less than [least], as with the keyboard up on a short phone, no
/// thumb shows, and a touch scrolls what's there. A scroll inside that scroll
/// has its whole way.
class ThumbFoot extends InheritedWidget {
  const ThumbFoot({super.key, required this.room, required super.child});

  final double room;

  /// The shortest way over a [room] that has a thumb: its shortest thumb, and
  /// as much again for that to move along.
  static const least = 2 * QuietScrollbar.shortest;

  @override
  bool updateShouldNotify(ThumbFoot oldWidget) => room != oldWidget.room;
}

/// [child], a scroll on [controller], with the app's one scrollbar at its
/// end, or its foot across (scroll.md). By default it measures what the
/// scroll holds, and follows it at once; [measure] can measure more, as a
/// chat's thread measures the whole chat from its map ([toPixels] going
/// back the other way), and a change to what it measures under a still
/// view then glides, as an estimate that was off does. As you drag its
/// thumb, [label] rides beside it, a [ThumbHoldNotification] tells what's
/// around it, and [onLetGo] tells the scroll's owner where, as a chat's
/// thread opens where its scroll can't stand: while it's [going] there, the
/// thumb and its label stay where you let go.
/// [over] stands over the scroll and its thumb, and under the label.
class QuietScrollbar extends StatefulWidget {
  const QuietScrollbar({
    super.key,
    required this.controller,
    required this.child,
    this.axis = Axis.vertical,
    this.measure,
    this.toPixels,
    this.label,
    this.onLetGo,
    this.going,
    this.over,
    this.follows = false,
    this.lane,
  });

  final ScrollController controller;
  final Widget child;
  final Axis axis;

  /// Where the view stands in what it measures.
  final ScrollPlace Function(ScrollMetrics metrics)? measure;

  /// The scroll offset for the view's top at [at] in what [measure]
  /// measures; [pixelsAt] by default.
  final double Function(ScrollMetrics metrics, double at)? toPixels;

  /// What rides beside the thumb down a scroll as you drag it, for the
  /// view's top at [at] in what it measures, as a [ThumbLabel] says it; none
  /// while it gives none.
  final Widget? Function(BuildContext context, double at)? label;

  /// Told, after [ThumbHoldNotification], where in what it measures the view's
  /// top stands as you let go of the thumb: where its scroll can't stand
  /// there, as a chat's thread above what it has read, its owner can open
  /// there.
  final ValueChanged<double>? onLetGo;

  /// Whether its owner is still on its way to where you let go of the thumb
  /// ([onLetGo]), as a chat's thread is while it reads the part of the chat
  /// there: until it isn't, the thumb stands where you let it go, and its
  /// label beside it says where you're going.
  final ValueListenable<bool>? going;

  /// What stands over the scroll, under the label, a [Positioned], as a
  /// thread's buttons to the latest: on the phone, under the thumb's way, which
  /// ends over them ([ThumbFoot]).
  final Widget? over;

  /// Whether its scroll follows another that you scroll, as the page's bar
  /// beside its margin follows the page: each move of it shows the bar, as
  /// only yours does otherwise.
  final bool follows;

  /// How tall a lane of its own it has at the foot of [child], across, under
  /// all it holds, as a wide table's under its last row, so that it never lies
  /// on words (scroll.md, *What's wider than its room*): its thumb stands in
  /// the lane's middle, and what's over the lane keeps its pointer and its
  /// touches. Null for one that lies over the scroll's edge.
  final double? lane;

  /// How long the thumb stays after you stop (scroll.md: a second).
  static const stays = Duration(seconds: 1);

  /// The thumb's room along the edge: its band's width, how far in from
  /// the scroll's top and foot it runs, and its shortest.
  static const band = 16.0, inset = 6.0, shortest = 36.0;

  /// How far in from its lane's sides its thumb runs (page 152's `.wln`).
  static const laneInset = 10.0;

  /// How near a touch takes the phone's thumb while it shows (scroll.md,
  /// *The phone*): within this of the edge, and along it, on the thumb or
  /// this long at the least about its middle, however short the thumb.
  static const phoneReach = 48.0;

  /// How far in from the edge the label beside the dragged thumb ends
  /// (page 18's `.lab`), and on the phone, clear of the finger holding it.
  static const labelIn = 22.0, phoneLabelIn = 64.0;

  @override
  State<QuietScrollbar> createState() => _QuietScrollbarState();
}

class _QuietScrollbarState extends State<QuietScrollbar>
    with TickerProviderStateMixin {
  late final _show = AnimationController(vsync: this);
  late final _showing = CurvedAnimation(
    parent: _show,
    curve: Motion.curve,
    reverseCurve: Motion.reverseCurve,
  );

  /// How far the thumb has widened, as you reach for it, or hold it on the
  /// phone.
  late final _wide = AnimationController(vsync: this);
  late final _widening = Motion.curved(_wide);

  /// How far it has darkened, as you drag it.
  late final _held = AnimationController(vsync: this);
  late final _holding = Motion.curved(_held);

  /// How far the label beside the thumb has faded in: in as you take the
  /// thumb, out as you let it go, or once what scrolls gets there
  /// ([QuietScrollbar.going]), as the thumb itself fades.
  late final _labelIn = AnimationController(vsync: this);
  late final _labelShowing = CurvedAnimation(
    parent: _labelIn,
    curve: Motion.curve,
    reverseCurve: Motion.reverseCurve,
  );

  /// The glide of a correction, from [_off] away to none.
  late final _glide = AnimationController(vsync: this, value: 1);
  late final _gliding = Motion.curved(_glide);

  /// Each time where the view stands changed, for the thumb to be drawn
  /// again, and nothing else to be built.
  final _placed = ValueNotifier(0);

  /// Where the view stands, as the scroll stands now.
  ScrollPlace? _target;

  /// How far from [_target] the bar stood as its correction began.
  var _off = ScrollPlace.none;

  /// Whether you scroll it, by a drag, a wheel or a fling, rather than
  /// the app, as a landing does: only yours shows the bar.
  var _yours = false;

  /// Whether it scrolls, between a scroll's start and its end: what the
  /// bar measures changing meanwhile, as a list's estimates do as it
  /// builds what it reaches, the bar follows at once.
  var _scrolling = false;

  Timer? _fade;
  var _keeps = 0;
  var _reaching = false;
  var _dragging = false;

  /// Whether you let go of the thumb where its owner is still going
  /// ([QuietScrollbar.going]).
  var _waits = false;

  /// Where on the thumb you took it, along it.
  double _grab = 0;

  /// While you drag the thumb, and while its owner goes where you let it
  /// go, how far through its track it stands: under your pointer, however
  /// what it measures changes meanwhile, as a thread lays out what it
  /// scrolls to, or where its scroll can't follow, above what a thread has
  /// read.
  double? _dragThrough;

  /// What the label beside the thumb says as you drag it, which fades out
  /// as it last was once you let go, and goes once it has.
  final _words = ValueNotifier<Widget?>(null);

  /// Whether what the label says is told again once this frame is done.
  var _saying = false;

  /// Where the view stands as the thumb is drawn: gliding as a correction
  /// does, and where you hold it as you drag it, or let it go while its
  /// owner goes there.
  ScrollPlace get _shownPlace {
    final place = (_target ?? ScrollPlace.none).shifted(
      _off,
      1 - _gliding.value,
    );
    final through = _dragThrough;
    if (through == null) return place;
    return ScrollPlace(
      whole: place.whole,
      at: through * (place.whole - place.view),
      view: place.view,
    );
  }

  /// Whether the thumb shows, or is held.
  bool get _seen => _show.value > 0 || _dragging || _waits;

  @override
  void initState() {
    super.initState();
    _glide.addListener(_changed);
    _labelIn.addStatusListener((status) {
      if (status.isDismissed) _words.value = null;
    });
    widget.going?.addListener(_got);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = Motion.of(context);
    _show
      ..duration = motion.short
      ..reverseDuration = motion.long;
    _wide.duration = motion.short;
    _held.duration = motion.short;
    _labelIn
      ..duration = motion.short
      ..reverseDuration = motion.long;
    _glide.duration = motion.correction;
  }

  @override
  void didUpdateWidget(QuietScrollbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.going != widget.going) {
      oldWidget.going?.removeListener(_got);
      widget.going?.addListener(_got);
    }
    // What it measures may have changed with it, as a page that came in
    // above: once the scroll is laid out again.
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void dispose() {
    widget.going?.removeListener(_got);
    _fade?.cancel();
    _placed.dispose();
    _words.dispose();
    _showing.dispose();
    _widening.dispose();
    _holding.dispose();
    _labelShowing.dispose();
    _gliding.dispose();
    _show.dispose();
    _wide.dispose();
    _held.dispose();
    _labelIn.dispose();
    _glide.dispose();
    super.dispose();
  }

  bool get _phone => FormFactor.of(context) == FormFactor.phone;

  /// How much of its foot is another's ([ThumbFoot]).
  var _room = 0.0;

  /// Whether the thumb has a way along its band, [length] long, to move along:
  /// one that ends over another's room can be too short for any.
  bool _hasWay(double length) => _room == 0 || length >= ThumbFoot.least;

  ScrollPosition? get _position =>
      widget.controller.hasClients && widget.controller.positions.length == 1
      ? widget.controller.position
      : null;

  /// Where the view stands changed: while the bar shows, the thumb, and
  /// the label beside it, are drawn again, and as you drag the thumb, what
  /// the label says is told again once the frame is done, as what it
  /// measures can change while the scroll lays out. At rest nothing is
  /// drawn, and nothing asks for a frame: the bar fading in draws where the
  /// view stands then.
  void _changed() {
    if (!_seen) return;
    _placed.value++;
    if (_dragging) _say();
  }

  /// Tells the label where the thumb stands, once this frame has laid out
  /// what it scrolled to, while the label shows; but where its owner is
  /// still going, it says that until it gets there.
  void _say() {
    if (widget.label == null || _saying) return;
    _saying = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _saying = false;
      if (!mounted || _waits || _labelIn.isDismissed) return;
      _words.value = widget.label?.call(context, _shownPlace.at);
    });
  }

  /// Measures the scroll as it stands, a change under a still view gliding.
  void _measure() {
    if (!mounted) return;
    final position = _position;
    if (position == null ||
        !position.hasContentDimensions ||
        !position.hasPixels) {
      return;
    }
    _heard(position, scrolled: false);
  }

  /// Where the view stands in [metrics]: as it scrolled, the bar follows at
  /// once, and shows when you scrolled it; as what it measures changed
  /// under it, it glides there while it shows, and goes there at rest.
  void _heard(ScrollMetrics metrics, {required bool scrolled}) {
    final next = (widget.measure ?? ScrollPlace.of)(metrics);
    final was = _target;
    // Only what measures more than the scroll holds, as a chat's whole
    // history does, glides: what the scroll holds changes as you see it.
    // Held, the thumb stays under your pointer, and let go, where you left
    // it until its owner gets there.
    if (was != null &&
        next != was &&
        widget.measure != null &&
        !scrolled &&
        !_scrolling &&
        _dragThrough == null &&
        _seen) {
      final stood = _shownPlace;
      _target = next;
      _glideFrom(stood);
    } else if (!_seen && _glide.isAnimating) {
      _glide.value = 1;
    }
    _target = next;
    if (next != was) _changed();
    if (scrolled && (_yours || widget.follows)) _wake();
  }

  /// Glides the thumb from [stood], where it was drawn, to where the view
  /// stands now.
  void _glideFrom(ScrollPlace stood) {
    final target = _target;
    if (target == null) return;
    _off = stood.from(target);
    _glide.forward(from: 0);
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    switch (notification) {
      case UserScrollNotification(:final direction):
        _yours = direction != ScrollDirection.idle;
      case ScrollUpdateNotification(:final scrollDelta):
        _heard(notification.metrics, scrolled: (scrollDelta ?? 0) != 0);
      case ScrollStartNotification():
        _scrolling = true;
        _heard(notification.metrics, scrolled: false);
      case ScrollEndNotification():
        _scrolling = false;
        _heard(notification.metrics, scrolled: false);
      default:
    }
    return false;
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    if (notification.depth == 0) _heard(notification.metrics, scrolled: false);
    return false;
  }

  /// Shows the bar, and fades it a second after, unless something keeps
  /// it.
  void _wake() {
    if (!(_target?.scrolls ?? false)) return;
    _showUp();
    _fade?.cancel();
    _fade = Timer(QuietScrollbar.stays, _fadeOut);
  }

  /// Fades the bar in, unless it is already, so that each step of a
  /// scroll doesn't start its fade again.
  void _showUp() {
    if (_show.status
        case AnimationStatus.forward || AnimationStatus.completed) {
      return;
    }
    _show.forward();
  }

  void _fadeOut() {
    _fade = null;
    if (_keeps > 0 || !mounted) return;
    _show.reverse();
  }

  void _keep(bool on) {
    _keeps = math.max(0, _keeps + (on ? 1 : -1));
    if (on) {
      _fade?.cancel();
      _fade = null;
      if (_target?.scrolls ?? false) _showUp();
    } else if (_keeps == 0) {
      _fade?.cancel();
      _fade = Timer(QuietScrollbar.stays, _fadeOut);
    }
  }

  void _drag(bool on) {
    if (_dragging == on) return;
    _dragging = on;
    on ? _held.forward() : _held.reverse();
    // Held on the phone, it widens as reaching for it does on the desktop.
    if (_phone) on ? _wide.forward() : _wide.reverse();
  }

  /// Shows what the label says beside the thumb, both staying while it's
  /// [on].
  void _tell(bool on) {
    on ? _labelIn.forward() : _labelIn.reverse();
    _keep(on);
  }

  /// You take the thumb at [along] its track, [length] long: what scrolls
  /// stops where it stands, as a fling's glide does under a touch, and
  /// where you took the thumb, it stays under your pointer, or its middle
  /// does when you took the track beside it.
  void _take(double along, double length) {
    if (_target == null) return;
    // Where its owner was still going, it stands as you left it.
    final place = _waits ? _shownPlace : _target!;
    if (_position case final position?) position.jumpTo(position.pixels);
    final (size, start) = _thumbIn(length, place);
    _grab = along >= start && along <= start + size ? along - start : size / 2;
    _dragThrough = place.through;
    _drag(true);
    _waits ? _waits = false : _tell(true);
    _tellHeld(true);
    _changed();
  }

  void _tellHeld(bool held) => ThumbHoldNotification(
    held: held,
    at: _position?.context.notificationContext,
  ).dispatch(context);

  /// You drag the thumb to [along] its track, [length] long: the view goes
  /// where it then stands, as far as its scroll can.
  void _move(double along, double length) {
    final place = _target;
    if (place == null || _dragThrough == null) return;
    final (size, _) = _thumbIn(length, place);
    final room = length - size;
    if (room <= 0) return;
    final through = _dragThrough = clampDouble((along - _grab) / room, 0, 1);
    _scrollTo(through * (place.whole - place.view));
    _changed();
  }

  /// You let go of the thumb: its scroll's owner is told where. Where that's
  /// still to come, the thumb stays there and its label says it; where it's
  /// there, the label says what stands there as it fades.
  void _letGo() {
    if (!_dragging) return;
    final at = _shownPlace.at;
    _words.value = widget.label?.call(context, at);
    _drag(false);
    _tellHeld(false);
    widget.onLetGo?.call(at);
    if (widget.going?.value ?? false) {
      _waits = true;
      return;
    }
    _dragThrough = null;
    _tell(false);
    _changed();
    _say();
  }

  /// Its owner got where you let go of the thumb, or gave it up: once the
  /// frame lays that out, the thumb goes to where the view stands, and its
  /// label fades.
  void _got() {
    if (!_waits || (widget.going?.value ?? false)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_waits || (widget.going?.value ?? false)) return;
      _waits = false;
      final stood = _shownPlace;
      _dragThrough = null;
      _tell(false);
      _measure();
      _glideFrom(stood);
      _changed();
    });
  }

  void _reach(bool on) {
    if (_reaching == on) return;
    _reaching = on;
    on ? _wide.forward() : _wide.reverse();
    _keep(on);
  }

  void _scrollTo(double at) {
    final position = _position;
    if (position == null) return;
    final pixels = (widget.toPixels ?? pixelsAt)(position, at);
    position.jumpTo(
      clampDouble(pixels, position.minScrollExtent, position.maxScrollExtent),
    );
  }

  /// A page toward where you clicked on the track, gliding there.
  void _page(bool back) {
    final position = _position;
    final place = _target;
    if (position == null || place == null) return;
    final at = place.at + (back ? -.8 : .8) * place.view;
    final pixels = (widget.toPixels ?? pixelsAt)(position, at);
    final to = clampDouble(
      pixels,
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    final glide = Motion.of(context).medium;
    if (glide == Duration.zero) return position.jumpTo(to);
    unawaited(position.animateTo(to, duration: glide, curve: Motion.curve));
  }

  @override
  Widget build(BuildContext context) {
    final phone = _phone;
    final over = widget.over;
    final foot = widget.axis == Axis.vertical
        ? context.dependOnInheritedWidgetOfExactType<ThumbFoot>()
        : null;
    _room = foot?.room ?? 0;
    // What scrolls in it has its own way's foot.
    final child = foot == null
        ? widget.child
        : ThumbFoot(room: 0, child: widget.child);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        MouseRegion(
          // Pointing at what scrolls shows the thumb.
          onHover: phone ? null : (_) => _wake(),
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: _onMetrics,
            child: NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: child,
            ),
          ),
        ),
        _band(phone: phone, foot: foot?.room),
        ?over,
        if (widget.label != null && widget.axis == Axis.vertical)
          _down(
            foot: foot?.room,
            child: _beside(phone: phone),
          ),
      ],
    );
  }

  /// [child] down the scroll, [across] wide at its end or as wide as it is,
  /// [inset] in from its top and from the end of the thumb's way: its foot, or
  /// with a [foot], over that room ([ThumbFoot]), gliding as the room does.
  Widget _down({
    required double? foot,
    double inset = 0,
    double? across,
    required Widget child,
  }) => foot == null
      ? Positioned(
          top: inset,
          bottom: inset,
          left: across == null ? 0 : null,
          right: 0,
          width: across,
          child: child,
        )
      : AnimatedPositioned(
          duration: Motion.of(context).medium,
          curve: Motion.curve,
          top: inset,
          bottom: inset + foot,
          left: across == null ? 0 : null,
          right: 0,
          width: across,
          child: child,
        );

  /// The thumb's band along the scroll's end, or its foot across: drawn
  /// as the scroll moves, and built once. On the desktop, it takes the
  /// pointer while the thumb shows, or as you reach for it, a click beside
  /// the thumb paging; on the phone, a touch within
  /// [QuietScrollbar.phoneReach] of the edge, around the thumb, while it
  /// shows, before the scroll under it can (scroll.md, *The phone*). At
  /// rest, the pointer and the touch go through it to what's under it. Down a
  /// scroll, it ends over what stands at its [foot]; with a lane of its own
  /// ([QuietScrollbar.lane]), it's that lane.
  Widget _band({required bool phone, required double? foot}) {
    final down = widget.axis == Axis.vertical;
    final lane = widget.lane;
    final band =
        lane ?? (phone ? QuietScrollbar.phoneReach : QuietScrollbar.band);
    final inset = lane == null
        ? QuietScrollbar.inset
        : QuietScrollbar.laneInset;
    final painter = ScrollThumbPainter._(
      this,
      down: down,
      phone: phone,
      lane: lane,
      ink: Palette.of(context).ink,
      repaint: Listenable.merge([
        _showing,
        _widening,
        _holding,
        _gliding,
        _placed,
      ]),
    );
    bool shows() =>
        (_target?.scrolls ?? false) && (_show.value > 0 || _reaching);
    Widget thumb = CustomPaint(size: Size.infinite, painter: painter);
    thumb = _Gate(
      open: phone ? _touches : (_, _) => shows(),
      drawn: (at, size) => painter.shapeIn(size).contains(at),
      child: _Takes(
        down: down,
        atOnce: phone,
        onTrack: phone
            ? null
            : (along, length) {
                final place = _target;
                if (place == null) return;
                final (size, start) = _thumbIn(length, place);
                if (along < start) return _page(true);
                if (along > start + size) return _page(false);
              },
        onDragStart: _take,
        onDrag: _move,
        onDragEnd: _letGo,
        child: thumb,
      ),
    );
    if (!phone) {
      thumb = MouseRegion(
        hitTestBehavior: HitTestBehavior.translucent,
        onEnter: (_) => _reach(true),
        onExit: (_) => _reach(false),
        child: thumb,
      );
    }
    return down
        ? _down(foot: foot, inset: inset, across: band, child: thumb)
        : Positioned(
            left: inset,
            right: inset,
            bottom: 0,
            height: band,
            child: thumb,
          );
  }

  /// Whether a touch at [local] in the phone's band, [size] big, takes the
  /// thumb: while it shows, on it, or within [QuietScrollbar.phoneReach]
  /// along the edge about its middle, however short it is.
  bool _touches(Offset local, Size size) {
    final down = widget.axis == Axis.vertical;
    final track = down ? size.height : size.width;
    if (!(_target?.scrolls ?? false) ||
        !(_show.value > 0 || _dragging) ||
        !_hasWay(track)) {
      return false;
    }
    final (length, start) = _thumbIn(track, _shownPlace);
    final reach = math.max(length, QuietScrollbar.phoneReach);
    final along = down ? local.dy : local.dx;
    return (along - (start + length / 2)).abs() <= reach / 2;
  }

  /// The label beside the thumb as you drag it, level with its middle,
  /// placed as the thumb is painted: fading in as you take it, and out, as
  /// it last was, as you let go.
  Widget _beside({required bool phone}) => IgnorePointer(
    child: Flow(
      delegate: _BesideThumb(
        this,
        right: phone ? QuietScrollbar.phoneLabelIn : QuietScrollbar.labelIn,
        repaint: _placed,
      ),
      children: [
        FadeTransition(
          opacity: _labelShowing,
          child: ValueListenableBuilder(
            valueListenable: _words,
            builder: (context, words, _) => words ?? const SizedBox.shrink(),
          ),
        ),
      ],
    ),
  );
}

/// Places the label beside the thumb, in what stands as tall as the thumb's way
/// and its insets, [right] in from the scroll's end, its middle level with the
/// thumb's, each time the thumb is painted.
class _BesideThumb extends FlowDelegate {
  _BesideThumb(this._bar, {required this.right, required super.repaint});

  final _QuietScrollbarState _bar;
  final double right;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      constraints.loosen();

  @override
  void paintChildren(FlowPaintingContext context) {
    final label = context.getChildSize(0);
    if (label == null) return;
    const inset = QuietScrollbar.inset;
    final track = context.size.height - 2 * inset;
    if (!_bar._hasWay(track)) return;
    final (length, start) = _thumbIn(track, _bar._shownPlace);
    context.paintChild(
      0,
      transform: Matrix4.translationValues(
        context.size.width - right - label.width,
        inset + start + length / 2 - label.height / 2,
        0,
      ),
    );
  }

  @override
  bool shouldRepaint(_BesideThumb oldDelegate) =>
      oldDelegate._bar != _bar || oldDelegate.right != right;
}

/// The thumb's length and where it starts along a [track] long, for the
/// view at [place].
(double, double) _thumbIn(double track, ScrollPlace place) {
  final length = place.whole <= 0
      ? track
      : clampDouble(
          track * place.view / place.whole,
          math.min(QuietScrollbar.shortest, track),
          track,
        );
  return (length, (track - length) * place.through);
}

/// [child], hit only where [open] says so, of a point in it, [size] big,
/// as it's asked: at rest, the pointer goes through it to what's under it.
/// So does a touch beside what it draws, where [drawn] says so, that falls
/// in the touch of a control drawn over it, which is the control's
/// ([RenderTouchTargets.coveredOver]); one on what it draws stays its own.
class _Gate extends SingleChildRenderObjectWidget {
  const _Gate({required this.open, required this.drawn, super.child});

  final bool Function(Offset position, Size size) open;
  final bool Function(Offset position, Size size) drawn;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGate(open, drawn);

  @override
  void updateRenderObject(BuildContext context, _RenderGate renderObject) =>
      renderObject
        ..open = open
        ..drawn = drawn;
}

class _RenderGate extends RenderProxyBox {
  _RenderGate(this.open, this.drawn);

  bool Function(Offset position, Size size) open;
  bool Function(Offset position, Size size) drawn;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      open(position, size) &&
      (drawn(position, size) || !RenderTouchTargets.coveredOver(this)) &&
      super.hitTest(result, position: position);
}

/// The band's clicks and drags, along it, [length] long: a click on the
/// track pages, and a drag takes the thumb, [atOnce] as a touch comes
/// down, before the scroll under it can take it.
class _Takes extends StatelessWidget {
  const _Takes({
    required this.down,
    required this.atOnce,
    required this.onTrack,
    required this.onDragStart,
    required this.onDrag,
    required this.onDragEnd,
    required this.child,
  });

  final bool down;
  final bool atOnce;
  final void Function(double along, double length)? onTrack;
  final void Function(double along, double length) onDragStart;
  final void Function(double along, double length) onDrag;
  final VoidCallback onDragEnd;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final length = down ? room.maxHeight : room.maxWidth;
      double along(Offset local) => down ? local.dy : local.dx;
      void drags(DragGestureRecognizer drag) => drag
        ..onStart = ((details) =>
            onDragStart(along(details.localPosition), length))
        ..onUpdate = ((details) => onDrag(along(details.localPosition), length))
        ..onEnd = ((_) => onDragEnd())
        ..onCancel = onDragEnd;
      return RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        // The pointer's alone: a screen reader scrolls the view itself.
        excludeFromSemantics: true,
        gestures: {
          if (onTrack case final onTrack?)
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  TapGestureRecognizer.new,
                  (tap) =>
                      tap.onTapUp = (details) =>
                          onTrack(along(details.localPosition), length),
                ),
          if (down)
            _DownDrag: GestureRecognizerFactoryWithHandlers<_DownDrag>(
              _DownDrag.new,
              (drag) => drags(drag..atOnce = atOnce),
            )
          else
            _AcrossDrag: GestureRecognizerFactoryWithHandlers<_AcrossDrag>(
              _AcrossDrag.new,
              (drag) => drags(drag..atOnce = atOnce),
            ),
        },
        child: child,
      );
    },
  );
}

/// A drag that, [atOnce], takes its pointer as it comes down, as the
/// phone's thumb takes a touch over the scroll's own drag under it.
mixin _AtOnce on OneSequenceGestureRecognizer {
  bool atOnce = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    if (atOnce) resolvePointer(event.pointer, GestureDisposition.accepted);
  }
}

class _DownDrag extends VerticalDragGestureRecognizer with _AtOnce {}

class _AcrossDrag extends HorizontalDragGestureRecognizer with _AtOnce {}

/// The thumb (page 18's `.sb .th`), over its track (`.tr`), drawn along
/// its band: 6 px wide and round, the ink at a quarter, 5 px in from the
/// edge; reaching for it, 10 px over the track, the ink at 6 %, 3 px in,
/// darker; darker again as you drag it. The phone's, 6 px, 3 px in, and
/// as you hold it, as the desktop's dragged (scroll.md, *The phone*).
class ScrollThumbPainter extends CustomPainter {
  ScrollThumbPainter._(
    this._bar, {
    required this.down,
    required this.phone,
    required this.lane,
    required this.ink,
    required super.repaint,
  });

  final _QuietScrollbarState _bar;
  final bool down;
  final bool phone;

  /// The lane it stands in the middle of ([QuietScrollbar.lane]); null for
  /// none.
  final double? lane;
  final Color ink;

  /// How thick it's drawn (page 18's `.th`): at rest, reached for, or
  /// held on the phone, and on the phone.
  static const thin = 6.0, reached = 10.0, phoneThin = 6.0;

  /// How far in from the edge it's drawn: at rest, and reached for, as on
  /// the phone, where its track stands.
  static const restsIn = 5.0, reachedIn = 3.0;

  /// How far it has faded in, from 0 at rest.
  double get shown => _bar._showing.value;

  /// Whether what it measures scrolls: else it draws no thumb.
  bool get scrolls => _bar._target?.scrolls ?? false;

  /// Where the view stands in what it measures, as the thumb is drawn.
  ScrollPlace get place => _bar._shownPlace;

  /// How far it has widened, as you reach for it, or hold it on the phone.
  double get wide => _bar._widening.value;

  /// How thick it's drawn, and how far in from the edge.
  double get thickness => lerpDouble(phone ? phoneThin : thin, reached, wide)!;
  double get fromEdge => switch (lane) {
    final lane? => (lane - thickness) / 2,
    null => phone ? reachedIn : lerpDouble(restsIn, reachedIn, wide)!,
  };

  /// How dark it's drawn: the ink's share.
  double get darkness =>
      lerpDouble(lerpDouble(.26, .40, wide)!, .54, _bar._holding.value)!;

  /// Its rect in a band [size] big.
  Rect thumbIn(Size size) {
    final track = down ? size.height : size.width;
    final (length, start) = _thumbIn(track, _bar._shownPlace);
    return down
        ? Rect.fromLTWH(
            size.width - fromEdge - thickness,
            start,
            thickness,
            length,
          )
        : Rect.fromLTWH(
            start,
            size.height - fromEdge - thickness,
            length,
            thickness,
          );
  }

  /// Its shape in a band [size] big, round at its ends, as it's drawn.
  RRect shapeIn(Size size) => RRect.fromRectAndRadius(
    thumbIn(size),
    const Radius.circular(Radii.round),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final shown = this.shown;
    if (shown == 0 || !scrolls) return;
    if (!_bar._hasWay(down ? size.height : size.width)) return;
    if (wide > 0) {
      final across =
          reached +
          switch (lane) {
            final lane? => (lane - reached) / 2,
            null => reachedIn,
          };
      final track = down
          ? Rect.fromLTWH(size.width - across, 0, reached, size.height)
          : Rect.fromLTWH(0, size.height - across, size.width, reached);
      canvas.drawRRect(
        RRect.fromRectAndRadius(track, const Radius.circular(Radii.round)),
        Paint()..color = ink.withValues(alpha: ink.a * .06 * wide * shown),
      );
    }
    canvas.drawRRect(
      shapeIn(size),
      Paint()..color = ink.withValues(alpha: ink.a * darkness * shown),
    );
  }

  @override
  bool shouldRepaint(ScrollThumbPainter oldDelegate) =>
      oldDelegate.ink != ink ||
      oldDelegate.down != down ||
      oldDelegate.phone != phone ||
      oldDelegate.lane != lane;
}

/// What rides beside the thumb as you drag it (page 18's `.lab`): the
/// ink's ground, the page's words, the time lighter, its figures even.
class ThumbLabel extends StatelessWidget {
  const ThumbLabel({super.key, this.day, this.time});

  /// The day alone, as the phone says it, or the day and its time, the time
  /// last, as `buildLabel` says them.
  final String? day;
  final String? time;

  /// What it says, its day, then its time.
  String get words => time ?? day ?? '';

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final words = this.words;
    final split = words.lastIndexOf(' ');
    final timed = time != null && split > 0;
    final style = TextStyle(
      fontSize: 12,
      height: 1.3,
      fontWeight: FontWeight.w500,
      color: palette.page,
    );
    return DecoratedBox(
      decoration: ControlDecoration(
        color: palette.ink,
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: timed ? words.substring(0, split) : words),
              if (timed)
                TextSpan(
                  text: '  ${words.substring(split + 1)}',
                  style: TextStyle(
                    color: palette.page.withValues(alpha: palette.page.a * .72),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          style: style,
          maxLines: 1,
        ),
      ),
    );
  }
}
