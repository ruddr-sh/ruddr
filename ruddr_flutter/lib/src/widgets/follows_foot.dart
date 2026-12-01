import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'glyph.dart';
import 'jump_button.dart';
import 'popover.dart';
import 'wheel_glide.dart';

/// How near its end a thread's view is at its foot, the chat's and every
/// other thread's alike.
const footNear = .5;

/// Whether [metrics], a thread's view, stands at its foot ([footNear]): at
/// its end, which a reversed view, as the chat's, has at its start.
bool atFoot(ScrollMetrics metrics) => metrics.axisDirection == AxisDirection.up
    ? metrics.pixels <= metrics.minScrollExtent + footNear
    : metrics.pixels >= metrics.maxScrollExtent - footNear;

/// A thread's scroll outside the chat, a card's, a thread given the whole
/// panel, a page's sheet or a decision's, by the chat's rules (L69;
/// motion.md, *The thread*; threads.md, *One core*): at its foot, what
/// comes in at its end, your reply as you send it and the agent's as it
/// lands, keeps the view on the foot as it opens in, the view gliding up
/// off it; scrolled up, the view stays where you are. What settles in as it
/// opens, before anything came in, leaves it at its top, where it opened.
/// In a phone's sheet that pulls up, it hands the sheet its pulls as the
/// sheet's list does ([SheetPulls]; A96). With [holdsHeight], as a margin's
/// card you read does, what comes in once it stands changes nothing of its
/// height: it comes under its scroll, which follows it only at the foot
/// (patches/c6, rule 11).
///
/// Away from its foot, it shows the chat's To the latest at its foot's
/// right ([JumpButton]; chat.md, *Scrolled up*): once the view has left the
/// foot, and with its dot once what calls you came in since it stood there
/// ([calls]), by the chat's rule ([arrivedCalls]). A press takes the view there, a jump then a
/// glide ([jumpThenGlide]). The chat's own thread pages what it holds from
/// the server, and lays out a reversed list of them; this lays out all a
/// thread holds, a few entries, so the two share the rules and their
/// pieces, and each keeps its list.
class FollowsFoot extends StatefulWidget {
  const FollowsFoot({
    super.key,
    required this.entries,
    this.calls = const {},
    this.padding,
    this.opensAtFoot = false,
    this.holdsHeight = false,
    required this.child,
  });

  /// Whether, once something comes in, it keeps the height it stood at.
  final bool holdsHeight;

  /// How many entries its thread holds. Once that changes, it follows its
  /// foot from a view the thread doesn't fill yet too, as what came in
  /// fills it.
  final int entries;

  /// Those of its entries that came in and call you, as an agent's reply
  /// does ([callsYou]), by their keys, as the chat's thread tells what
  /// arrived ([arrivedCalls]): one the view hasn't stood at its foot since
  /// it came marks To the latest with its dot, until the view comes back
  /// there. What it holds as it opens, and what comes in above, as an
  /// older page, never does.
  final Set<Object> calls;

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

  /// Its own scroll, which opens at its foot as it does; a sheet's
  /// [_scroll] in its place there.
  late final _own = WheelGlideController(opensAtEnd: widget.opensAtFoot);

  /// Whether the view has stood at its foot; whether it stands away from
  /// it, and has left it, standing there before; those of its entries
  /// that called you as it opened or last stood at its foot; whether To
  /// the latest has
  /// shown, so that it's built from then on, fading as it comes and goes;
  /// and whether a press of it is taking the view there.
  var _footSeen = false;
  var _away = false;
  var _left = false;
  late final _seen = {...widget.calls};
  var _built = false;
  var _heading = false;

  /// To the latest's glide to the foot: when it ends, while it goes there,
  /// the foot it heads for, and the glide itself, the last one [_headOn]
  /// started in its place.
  Duration? _glideEnds;
  var _glideRun = 0;
  var _glideTo = 0.0;
  Future<void>? _glide;

  /// How tall it stood as it last laid out, and the height it holds once
  /// something came in, [FollowsFoot.holdsHeight].
  double? _stood;
  double? _held;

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
    if (widget.entries != oldWidget.entries) {
      _cameIn = true;
      // Only what comes in once it holds and shows something, never what
      // it shows as it begins to, nor its first entries coming.
      if (widget.holdsHeight &&
          oldWidget.holdsHeight &&
          oldWidget.entries > 0 &&
          (_stood ?? 0) > 0) {
        _held ??= _stood;
      }
    }
    if (!widget.holdsHeight) _held = null;
  }

  @override
  void dispose() {
    _scroll?.dispose();
    _own.dispose();
    super.dispose();
  }

  ScrollController get _controller => _scroll ?? _own;

  /// Reads where the view stands, as it scrolls or what it holds changes:
  /// at its foot, what called you is seen; away, it has left the foot once
  /// it stood there.
  bool _heard(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    _stands(notification.metrics);
    // A scroll of yours as To the latest glides takes the view: the glide
    // goes on to no new foot.
    if (notification case UserScrollNotification(
      :final direction,
    ) when direction != ScrollDirection.idle) {
      _glideEnds = null;
    }
    return false;
  }

  bool _measured(ScrollMetricsNotification notification) {
    if (notification.depth != 0) return false;
    _stands(notification.metrics);
    _headOn(notification.metrics);
    return false;
  }

  void _stands(ScrollMetrics metrics) {
    final (:away, :left) = _standing(metrics);
    if (away == _away && left == _left) return;
    // Out of the frame that laid it out, as a scroll's notification can
    // come in the middle of one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _away = away;
        _left = left;
      });
    });
  }

  /// As what comes in below moves the foot on while To the latest glides
  /// there, heads the glide on to where the foot is now, in the time the
  /// glide has left, so that it ends when it would have; its time up, at
  /// once. From there the view stands at its foot, which follows what comes
  /// in.
  void _headOn(ScrollMetrics metrics) {
    final ends = _glideEnds;
    if (ends == null || metrics.maxScrollExtent <= _glideTo + footNear) {
      return;
    }
    final left = ends - SchedulerBinding.instance.currentSystemFrameTimeStamp;
    _glideTo = metrics.maxScrollExtent;
    // Its time up as its last frame moved the foot: there at once.
    if (left <= Duration.zero) return _controller.position.jumpTo(_glideTo);
    _glide = _controller.position.animateTo(
      _glideTo,
      duration: left,
      curve: Motion.curve,
    );
  }

  /// Whether [metrics] stand away from the foot, and have left it,
  /// standing there before; at the foot, what called you is seen.
  ({bool away, bool left}) _standing(ScrollMetrics metrics) {
    final away = !atFoot(metrics);
    if (!away) {
      _footSeen = true;
      _seen.addAll(widget.calls);
    }
    return (away: away, left: away && _footSeen);
  }

  /// Takes the view to its foot, a jump from far then a glide, as the
  /// chat's To the latest does. What comes in below as it glides moves its
  /// foot on, which the chat's, whose foot is its list's start, never does:
  /// the glide heads on to where the foot is then ([_headOn]), ending when
  /// it would have, within motion.md's limit.
  Future<void> _toTheLatest() async {
    final scroll = _controller;
    if (!scroll.hasClients) return;
    final position = scroll.position;
    final glide = Motion.of(context).medium;
    setState(() => _heading = true);
    // It ends a glide's time after the frame it starts in, by the frames'
    // own clock, which a view's measures, coming between frames, read too.
    final run = ++_glideRun;
    final scheduler = SchedulerBinding.instance;
    scheduler.scheduleFrameCallback((_) {
      if (run != _glideRun || !_heading) return;
      _glideEnds ??= scheduler.currentSystemFrameTimeStamp + glide;
    });
    _glideTo = position.maxScrollExtent;
    _glide = jumpThenGlide(position, _glideTo, glide);
    // Until the last glide ends, each one [_headOn] started in its place.
    for (Future<void>? last; last != _glide;) {
      last = _glide;
      await last;
    }
    _glideEnds = null;
    _glideRun++;
    if (!mounted) return;
    // Where the glide left it, in the same frame, so that To the latest
    // never shows again for the frame before the view tells it.
    setState(() {
      _heading = false;
      if (position.hasContentDimensions) {
        final (:away, :left) = _standing(position);
        _away = away;
        _left = left;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final news = widget.calls.any((call) => !_seen.contains(call));
    final shown = _away && (_left || news) && !_heading;
    if (shown) _built = true;
    final view = NotificationListener<ScrollMetricsNotification>(
      onNotification: _measured,
      child: NotificationListener<ScrollNotification>(
        onNotification: _heard,
        child: GlideScrollView(
          scrollbar: true,
          controller: _controller,
          physics: _physics,
          padding: widget.padding,
          child: widget.child,
        ),
      ),
    );
    return _HeldHeight(
      held: _held,
      onLaid: (height) => _stood = height,
      // Always in its stack, so that its view stays the one it was as To
      // the latest comes, its place where you scrolled.
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          view,
          // At its foot's right, over what it holds, as the chat's waits
          // over its composer (the chat page's `.jumps`); built once it
          // first shows, fading as it comes and goes from then on.
          if (_built)
            Positioned(
              right: _jumpInset,
              bottom: _jumpInset,
              child: JumpButton(
                glyph: Glyphs.chevronsDown,
                label: 'To the latest',
                shown: shown,
                dot: news,
                onPressed: () => unawaited(_toTheLatest()),
              ),
            ),
        ],
      ),
    );
  }

  /// How far in from its foot and its side To the latest stands.
  static const _jumpInset = 8.0;
}

/// [child], at most [held] tall when given, telling how tall it was laid
/// out each time, [onLaid].
class _HeldHeight extends SingleChildRenderObjectWidget {
  const _HeldHeight({
    required this.held,
    required this.onLaid,
    required super.child,
  });

  final double? held;
  final ValueChanged<double> onLaid;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHeldHeight(held, onLaid);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderHeldHeight renderObject,
  ) {
    renderObject
      ..held = held
      ..onLaid = onLaid;
  }
}

class _RenderHeldHeight extends RenderProxyBox {
  _RenderHeldHeight(this._held, this.onLaid);

  double? _held;
  set held(double? held) {
    if (held == _held) return;
    _held = held;
    markNeedsLayout();
  }

  ValueChanged<double> onLaid;

  @override
  void performLayout() {
    final held = _held;
    final child = this.child!;
    child.layout(
      held == null
          ? constraints
          : constraints.copyWith(
              maxHeight: math.max(
                constraints.minHeight,
                math.min(constraints.maxHeight, held),
              ),
            ),
      parentUsesSize: true,
    );
    size = constraints.constrain(child.size);
    onLaid(size.height);
  }
}

/// The platform's scrolling, which, at the foot as what's in the view or the
/// view itself changes size, keeps the foot.
class _FootPhysics extends ScrollPhysics {
  const _FootPhysics(this.cameIn, {super.parent});

  /// Whether something came in since the scroll opened.
  final bool Function() cameIn;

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
    final onFoot = newPosition.pixels >= oldPosition.maxScrollExtent - footNear;
    // A view it fills is at its foot only once you scroll there; one it
    // doesn't fill yet shows its foot already, and follows it once
    // something came in.
    final scrolls = oldPosition.maxScrollExtent > oldPosition.minScrollExtent;
    if (onFoot && (scrolls || cameIn())) {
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
