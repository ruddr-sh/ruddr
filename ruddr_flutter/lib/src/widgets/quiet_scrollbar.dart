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

// The app's one scrollbar (scroll.md; design page 18): a slim thumb that
// fades in as you scroll, or point at what scrolls, and out a second after
// you stop, empty at rest; widened over a faint track as you reach for it,
// where a click pages there; and still while what it measures changes,
// gliding where it belongs. On the phone, thinner, and never taking a
// touch. Every scroll view takes it ([AppScrollBehavior]); a chat's thread
// draws its line of days in its place ([QuietScrollbar.line]).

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
/// app's one scrollbar ([QuietScrollbar]), across or down, but a pager's.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final controller = details.controller;
    if (controller == null || controller is PageController) return child;
    return QuietScrollbar(
      controller: controller,
      axis: axisDirectionToAxis(details.direction),
      child: child,
    );
  }
}

/// What a scrollbar's line in place of its thumb holds of it, as
/// [QuietScrollbar.line] draws it: whether it shows, where the view
/// stands in what it measures, as the bar draws it, and what moves it.
class ScrollEdge extends ChangeNotifier {
  ScrollEdge._(this._bar);

  final _QuietScrollbarState _bar;

  /// How far it has faded in, from 0 at rest.
  Animation<double> get shown => _bar._showing;

  /// Where the view stands, gliding as a correction does.
  ScrollPlace get place => _bar._shownPlace;

  /// Where the view stands, without the glide: as the scroll stands now.
  ScrollPlace get target => _bar._target ?? ScrollPlace.none;

  /// How far the latest correction has glided, from 0 as it starts to 1,
  /// where it rests: what's drawn in the thumb's place glides as far from
  /// where it stood toward [target].
  double get correction => _bar._gliding.value;

  /// How many corrections have started: a new one glides from where what's
  /// drawn stands then.
  int get corrections => _bar._corrections;

  /// Whether the phone's handle shows, as a fling in a long scroll brings
  /// it (scroll.md, *The phone*).
  bool get handle => _bar._handle;

  /// Whether you drag it.
  bool get dragging => _bar._dragging;

  /// Keeps it while [on], as resting on it does, and fades it a second
  /// after.
  void keep(bool on) => _bar._keep(on);

  /// Shows it, and fades it a second after, as a scroll does.
  void wake() => _bar._wake();

  /// Whether you drag it, which keeps it while you do.
  set dragging(bool on) => _bar._drag(on);

  /// Scrolls the view's top to [at] in what it measures, at once.
  void scrollTo(double at) => _bar._scrollTo(at);

  void _changed() => notifyListeners();
}

/// [child], a scroll on [controller], with the app's one scrollbar at its
/// end, or its foot across (scroll.md). By default it measures what the
/// scroll holds, and follows it at once; [measure] can measure more, as a
/// chat's thread measures the whole chat from its map ([toPixels] going
/// back the other way), and a change to what it measures under a still
/// view then glides, as an estimate that was off does. Where [line]
/// draws in place of the thumb, it shows while you scroll and stays while
/// you rest on it, and pointing at the scroll alone doesn't show it; on the
/// phone, the thin thumb shows as you scroll, and a fling in a long scroll
/// brings [line]'s handle in its place.
class QuietScrollbar extends StatefulWidget {
  const QuietScrollbar({
    super.key,
    required this.controller,
    required this.child,
    this.axis = Axis.vertical,
    this.measure,
    this.toPixels,
    this.line,
    this.follows = false,
  });

  final ScrollController controller;
  final Widget child;
  final Axis axis;

  /// Where the view stands in what it measures.
  final ScrollPlace Function(ScrollMetrics metrics)? measure;

  /// The scroll offset for the view's top at [at] in what [measure]
  /// measures; [pixelsAt] by default.
  final double Function(ScrollMetrics metrics, double at)? toPixels;

  /// What is drawn in place of the thumb, along the scroll's end.
  final Widget Function(BuildContext context, ScrollEdge edge)? line;

  /// Whether its scroll follows another that you scroll, as the page's bar
  /// beside its margin follows the page: each move of it shows the bar, as
  /// only yours does otherwise.
  final bool follows;

  /// How long the thumb stays after you stop (scroll.md: a second).
  static const stays = Duration(seconds: 1);

  /// The thumb's room along the edge: its band's width, how far in from
  /// the scroll's top and foot it runs, and its shortest.
  static const band = 16.0, inset = 6.0, shortest = 36.0;

  /// The phone's band: narrower, as its thumb is.
  static const phoneBand = 12.0;

  /// How fast a touch's fling goes, in pixels a second, for a long
  /// scroll's handle to come on the phone.
  static const flingFrom = 1500.0;

  /// How many views long a scroll is, at the least, for a fling to bring
  /// its handle.
  static const longFrom = 4.0;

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

  /// How far the thumb has widened, as you reach for it.
  late final _wide = AnimationController(vsync: this);
  late final _widening = Motion.curved(_wide);

  /// How far it has darkened, as you drag it.
  late final _held = AnimationController(vsync: this);
  late final _holding = Motion.curved(_held);

  /// The glide of a correction, from [_off] away to none.
  late final _glide = AnimationController(vsync: this, value: 1);
  late final _gliding = Motion.curved(_glide);

  late final _edge = ScrollEdge._(this);

  /// Each time where the view stands changed, for the thumb to be drawn
  /// again, and nothing else to be built.
  final _placed = ValueNotifier(0);

  /// Where the view stands, as the scroll stands now.
  ScrollPlace? _target;

  /// How far from [_target] the bar stood as its correction began.
  var _off = ScrollPlace.none;

  /// How many corrections have started.
  var _corrections = 0;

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
  var _handle = false;

  /// Where on the thumb you took it, along it.
  double _grab = 0;

  final _fling = <int, VelocityTracker>{};

  ScrollPlace get _shownPlace =>
      (_target ?? ScrollPlace.none).shifted(_off, 1 - _gliding.value);

  /// Whether what's drawn in the thumb's place shows, or is held.
  bool get _seen => _show.value > 0 || _dragging || _handle;

  @override
  void initState() {
    super.initState();
    _glide.addListener(_changed);
    _show.addStatusListener((status) {
      if (status.isDismissed && _handle && mounted) {
        setState(() => _handle = false);
      }
    });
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
    _glide.duration = motion.correction;
  }

  @override
  void didUpdateWidget(QuietScrollbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // What it measures may have changed with it, as a page that came in
    // above: once the scroll is laid out again.
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void dispose() {
    _fade?.cancel();
    _edge.dispose();
    _placed.dispose();
    _showing.dispose();
    _widening.dispose();
    _holding.dispose();
    _gliding.dispose();
    _show.dispose();
    _wide.dispose();
    _held.dispose();
    _glide.dispose();
    super.dispose();
  }

  bool get _phone => FormFactor.of(context) == FormFactor.phone;

  ScrollPosition? get _position =>
      widget.controller.hasClients && widget.controller.positions.length == 1
      ? widget.controller.position
      : null;

  /// Where the view stands changed: while the bar shows, the thumb is
  /// drawn again and what's drawn in its place is told. At rest nothing is
  /// drawn, and nothing asks for a frame: the bar fading in draws where
  /// the view stands then.
  void _changed() {
    if (!_seen) return;
    _placed.value++;
    _edge._changed();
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
    if (was != null &&
        next != was &&
        widget.measure != null &&
        !scrolled &&
        !_scrolling &&
        _seen) {
      _off = _shownPlace.from(next);
      _corrections++;
      _glide.forward(from: 0);
    } else if (!_seen && _glide.isAnimating) {
      _glide.value = 1;
    }
    _target = next;
    if (next != was) _changed();
    if (scrolled && (_yours || widget.follows)) _wake();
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
    final hidden = !_seen;
    _showUp();
    if (hidden) _edge._changed();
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
      if (_target?.scrolls ?? false) {
        final hidden = !_seen;
        _showUp();
        if (hidden) _edge._changed();
      }
    } else if (_keeps == 0) {
      _fade?.cancel();
      _fade = Timer(QuietScrollbar.stays, _fadeOut);
    }
  }

  void _drag(bool on) {
    if (_dragging == on) return;
    _dragging = on;
    on ? _held.forward() : _held.reverse();
    _keep(on);
    _edge._changed();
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

  // A touch's fling, on the phone, in a long scroll with a line, brings
  // its handle.
  void _down(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.touch) return;
    _fling[event.pointer] = VelocityTracker.withKind(event.kind)
      ..addPosition(event.timeStamp, event.position);
  }

  void _moveOn(PointerMoveEvent event) =>
      _fling[event.pointer]?.addPosition(event.timeStamp, event.position);

  void _up(PointerUpEvent event) {
    final tracker = _fling.remove(event.pointer);
    final place = _target;
    if (tracker == null || place == null || widget.line == null) return;
    final velocity = tracker.getVelocity().pixelsPerSecond;
    final along = widget.axis == Axis.vertical ? velocity.dy : velocity.dx;
    if (along.abs() < QuietScrollbar.flingFrom ||
        place.whole < QuietScrollbar.longFrom * place.view) {
      return;
    }
    setState(() => _handle = true);
    _wake();
    _edge._changed();
  }

  @override
  Widget build(BuildContext context) {
    final phone = _phone;
    Widget child = NotificationListener<ScrollMetricsNotification>(
      onNotification: _onMetrics,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: widget.child,
      ),
    );
    final line = widget.line;
    final flings = phone && line != null;
    // The same wrappers whatever it draws, so that a line coming, as a
    // chat's map does, keeps what scrolls as it was.
    child = Listener(
      // A touch's fling, on the phone, in a long chat, brings its handle.
      onPointerDown: flings ? _down : null,
      onPointerMove: flings ? _moveOn : null,
      onPointerUp: flings ? _up : null,
      onPointerCancel: flings ? (event) => _fling.remove(event.pointer) : null,
      child: MouseRegion(
        // Pointing at what scrolls shows the thumb.
        onHover: !phone && line == null ? (_) => _wake() : null,
        child: child,
      ),
    );
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        if (line != null && (!phone || _handle))
          Positioned.fill(child: line(context, _edge))
        else
          _band(phone: phone),
      ],
    );
  }

  /// The thumb's band along the scroll's end, or its foot across: drawn
  /// as the scroll moves, and built once.
  Widget _band({required bool phone}) {
    final down = widget.axis == Axis.vertical;
    final band = phone ? QuietScrollbar.phoneBand : QuietScrollbar.band;
    const inset = QuietScrollbar.inset;
    Widget thumb = CustomPaint(
      size: Size.infinite,
      painter: ScrollThumbPainter._(
        this,
        down: down,
        phone: phone,
        ink: Palette.of(context).ink,
        repaint: Listenable.merge([
          _showing,
          _widening,
          _holding,
          _gliding,
          _placed,
        ]),
      ),
    );
    if (phone) {
      // On the phone it never takes a touch: the thread is under your
      // thumb.
      thumb = IgnorePointer(child: thumb);
    } else {
      // It takes the pointer while it shows, or as you reach for it, and
      // lets it through to what's under it at rest.
      thumb = MouseRegion(
        hitTestBehavior: HitTestBehavior.translucent,
        onEnter: (_) => _reach(true),
        onExit: (_) => _reach(false),
        child: _Gate(
          open: () =>
              (_target?.scrolls ?? false) && (_show.value > 0 || _reaching),
          child: _Takes(
            down: down,
            onTrack: (along, length) {
              final place = _target;
              if (place == null) return;
              final (size, start) = _thumbIn(length, place);
              if (along < start) return _page(true);
              if (along > start + size) return _page(false);
            },
            onDragStart: (along, length) {
              final place = _target;
              if (place == null) return;
              final (size, start) = _thumbIn(length, place);
              _grab = along >= start && along <= start + size
                  ? along - start
                  : size / 2;
              _drag(true);
            },
            onDrag: (along, length) {
              final place = _target;
              if (place == null) return;
              final (size, _) = _thumbIn(length, place);
              final room = length - size;
              if (room <= 0) return;
              final through = clampDouble((along - _grab) / room, 0, 1);
              _scrollTo(through * (place.whole - place.view));
            },
            onDragEnd: () => _drag(false),
            child: thumb,
          ),
        ),
      );
    }
    return down
        ? Positioned(
            top: inset,
            bottom: inset,
            right: 0,
            width: band,
            child: thumb,
          )
        : Positioned(
            left: inset,
            right: inset,
            bottom: 0,
            height: band,
            child: thumb,
          );
  }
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

/// [child], hit only while [open] says so, as it's asked: at rest, the
/// pointer goes through it to what's under it.
class _Gate extends SingleChildRenderObjectWidget {
  const _Gate({required this.open, super.child});

  final bool Function() open;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGate(open);

  @override
  void updateRenderObject(BuildContext context, _RenderGate renderObject) =>
      renderObject.open = open;
}

class _RenderGate extends RenderProxyBox {
  _RenderGate(this.open);

  bool Function() open;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      open() && super.hitTest(result, position: position);
}

/// The band's clicks and drags, along it, [length] long: a click on the
/// track pages, and a drag takes the thumb.
class _Takes extends StatelessWidget {
  const _Takes({
    required this.down,
    required this.onTrack,
    required this.onDragStart,
    required this.onDrag,
    required this.onDragEnd,
    required this.child,
  });

  final bool down;
  final void Function(double along, double length) onTrack;
  final void Function(double along, double length) onDragStart;
  final void Function(double along, double length) onDrag;
  final VoidCallback onDragEnd;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final length = down ? room.maxHeight : room.maxWidth;
      double along(Offset local) => down ? local.dy : local.dx;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) => onTrack(along(details.localPosition), length),
        onVerticalDragStart: down
            ? (details) => onDragStart(along(details.localPosition), length)
            : null,
        onVerticalDragUpdate: down
            ? (details) => onDrag(along(details.localPosition), length)
            : null,
        onVerticalDragEnd: down ? (_) => onDragEnd() : null,
        onVerticalDragCancel: down ? onDragEnd : null,
        onHorizontalDragStart: down
            ? null
            : (details) => onDragStart(along(details.localPosition), length),
        onHorizontalDragUpdate: down
            ? null
            : (details) => onDrag(along(details.localPosition), length),
        onHorizontalDragEnd: down ? null : (_) => onDragEnd(),
        onHorizontalDragCancel: down ? null : onDragEnd,
        child: child,
      );
    },
  );
}

/// The thumb (page 18's `.sb .th`), over its track (`.tr`), drawn along
/// its band: 6 px wide and round, the ink at a quarter, 5 px in from the
/// edge; reaching for it, 10 px over the track, the ink at 6 %, 3 px in,
/// darker; darker again as you drag it. The phone's, 4 px, 3 px in.
class ScrollThumbPainter extends CustomPainter {
  ScrollThumbPainter._(
    this._bar, {
    required this.down,
    required this.phone,
    required this.ink,
    required super.repaint,
  });

  final _QuietScrollbarState _bar;
  final bool down;
  final bool phone;
  final Color ink;

  /// How thick it's drawn (page 18's `.th`): at rest, reached for, and on
  /// the phone.
  static const thin = 6.0, reached = 10.0, phoneThin = 4.0;

  /// How far in from the edge it's drawn: at rest, and reached for, as on
  /// the phone, where its track stands.
  static const restsIn = 5.0, reachedIn = 3.0;

  /// How far it has faded in, from 0 at rest.
  double get shown => _bar._showing.value;

  /// Whether what it measures scrolls: else it draws no thumb.
  bool get scrolls => _bar._target?.scrolls ?? false;

  /// How far it has widened, as you reach for it.
  double get wide => phone ? 0 : _bar._widening.value;

  /// How thick it's drawn, and how far in from the edge.
  double get thickness => phone ? phoneThin : lerpDouble(thin, reached, wide)!;
  double get fromEdge =>
      phone ? reachedIn : lerpDouble(restsIn, reachedIn, wide)!;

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

  @override
  void paint(Canvas canvas, Size size) {
    final shown = this.shown;
    if (shown == 0 || !scrolls) return;
    if (wide > 0) {
      const across = reachedIn + reached;
      final track = down
          ? Rect.fromLTWH(size.width - across, 0, reached, size.height)
          : Rect.fromLTWH(0, size.height - across, size.width, reached);
      canvas.drawRRect(
        RRect.fromRectAndRadius(track, const Radius.circular(999)),
        Paint()..color = ink.withValues(alpha: ink.a * .06 * wide * shown),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(thumbIn(size), const Radius.circular(999)),
      Paint()..color = ink.withValues(alpha: ink.a * darkness * shown),
    );
  }

  @override
  bool shouldRepaint(ScrollThumbPainter oldDelegate) =>
      oldDelegate.ink != ink ||
      oldDelegate.down != down ||
      oldDelegate.phone != phone;
}
