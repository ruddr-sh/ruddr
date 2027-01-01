import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'glyph.dart';
import 'jump_button.dart';
import 'popover.dart';
import 'quiet_scrollbar.dart' show ThumbFoot;
import 'still_list.dart';
import 'thread_keyboard.dart';
import 'wheel_glide.dart';

/// How many [times] your words went from the message box known by [box], in
/// this window.
typedef BoxSends = ({Object? box, int times});

/// How near its end a thread's view is at its foot, the chat's and every
/// other thread's alike.
const footNear = .5;

/// Whether [metrics], a thread's view, stands at its foot ([footNear]): at
/// its end, which a reversed view, as the chat's, has at its start.
bool atFoot(ScrollMetrics metrics) => metrics.axisDirection == AxisDirection.up
    ? metrics.pixels <= metrics.minScrollExtent + footNear
    : metrics.pixels >= metrics.maxScrollExtent - footNear;

/// Where a view that follows its foot stood as you left it ([FollowsFoot.spot]):
/// at its foot, however much came in since, or where you had scrolled to.
class FootSpot extends ScrollSpot {
  var atFoot = true;

  @override
  bool get opens => !atFoot;
}

/// A thread's scroll outside the chat, a card's, a thread given the whole
/// panel, a page's sheet or a decision's, by the chat's rules (L69;
/// motion.md, *The thread*; threads.md, *One core*): at its foot, what
/// comes in at its end, your reply as you send it and the agent's as it
/// lands, keeps the view on the foot as it opens in, the view gliding up
/// off it; scrolled up, the view stays where you are, and what you read of
/// it where it stands, whatever changes above it ([StillList.read]). What
/// settles in as it opens, before anything came in, leaves it at its top,
/// where it opened.
/// In a phone's sheet that pulls up, it hands the sheet its pulls as the
/// sheet's list does ([SheetPulls]; A96). As tall as what it holds, within
/// its room, it grows as something comes in, as tall as it opens with it,
/// so that what came is read in it (the owner, 2026-12-02, L310); the
/// margin keeps the card you rest on or clicked where it stands.
///
/// Away from its foot, it shows the chat's To the latest at its foot's
/// right ([JumpButton]; chat.md, *Scrolled up*): once the view has left the
/// foot, or once something of yours ([said]) or what calls you came in under
/// one that never stood there, and with its dot for what calls you, come in
/// since it stood there ([calls]), by the chat's rule ([arrivedCalls]). A press
/// takes the view
/// there, a jump then a glide ([WheelGlidePosition.glideToFoot]). In a list
/// that scrolls it, as tall as what it holds, it has no foot to leave: the list
/// shows the same button over itself ([LatestOver]).
///
/// What you send from its box ([sends]) takes the view there the same way,
/// unless you've scrolled it since it opened or last stood at its foot (A579,
/// A768): one that opened at its top goes too, and a box that grows as you
/// write in it, or a keyboard, takes room from the view, and is no scroll of
/// yours.
///
/// The chat's own thread pages what it holds from the server, and lays out a
/// reversed list of them; this lays out all a thread holds, a few entries,
/// so the two share the rules and their pieces, and each keeps its list. A
/// thread that can hold many, as an issue's comments, lays them out lazily
/// as [slivers] ([FollowsFoot.slivers]), filling its room, so that only
/// what's near the view is built.
class FollowsFoot extends StatefulWidget {
  const FollowsFoot({
    super.key,
    required this.entries,
    this.calls = const {},
    this.said = const {},
    this.sends,
    this.padding,
    this.opensAtFoot = false,
    this.spot,
    this.toFoot,
    this.onToFoot,
    this.onAway,
    this.thread,
    this.yours = const {},
    required Widget this.child,
  }) : slivers = null,
       controller = null;

  /// It over [slivers], which it lays out as they scroll into view: it
  /// fills its room, rather than growing as tall as they are.
  const FollowsFoot.slivers({
    super.key,
    required this.entries,
    this.calls = const {},
    this.said = const {},
    this.sends,
    this.padding,
    this.opensAtFoot = false,
    this.spot,
    this.toFoot,
    this.onToFoot,
    this.onAway,
    this.controller,
    required List<Widget> this.slivers,
  }) : child = null,
       thread = null,
       yours = const {};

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

  /// Your messages it holds, by their keys, from this window or your other
  /// device, those on their way too: one the view hasn't stood at its foot
  /// since it came shows To the latest, with no dot. None from a thread whose
  /// older ones come in above, which has those that came in among its [calls].
  final Set<Object> said;

  /// What you sent from its box in this window ([BoxSends]): each time more
  /// goes, the view goes to the foot with it, unless you've scrolled it; null
  /// for a thread with no box.
  final BoxSends? sends;

  /// Whether it opens at its foot, its newest line's end in sight, rather
  /// than at its top. In a phone's sheet that pulls up, it opens at its top.
  final bool opensAtFoot;

  /// Where it stood as you left it, which it opens at again: at its foot, or
  /// where you had scrolled to, with To the latest over it. Null for one that
  /// keeps none, as one in a sheet does.
  final FootSpot? spot;

  /// An ask that it bring its newest entry into sight, by its number, as a
  /// chip of a chat's answers makes it of a thread (A236): once laid out,
  /// it takes the view to its foot, as To the latest does, a sheet's too,
  /// which otherwise opens at its top, and tells [onToFoot] it did. One it
  /// opens with opens its own scroll there. Null for none.
  final int? toFoot;
  final ValueChanged<int>? onToFoot;

  /// Told whether the view stands away from its foot, each time that
  /// changes, so that what stands at the foot keeps its place while you
  /// read above it, as the line of what a thread's agent does now does
  /// (chat.md, *Its next step*, 7).
  final ValueChanged<bool>? onAway;

  /// The block its thread stands in, where it holds more over that
  /// ([StillList.thread]).
  final Object? thread;

  /// What your own presses did that it shows, besides what you sent
  /// ([StillList.yours]).
  final Set<Object> yours;

  /// Its scroll, where what holds it moves it too, as a pull request's
  /// Conversation goes to an answer in it; its own for null.
  final WheelGlideController? controller;

  final EdgeInsetsGeometry? padding;
  final Widget? child;
  final List<Widget>? slivers;

  /// How far in from its foot and its side To the latest stands.
  static const jumpInset = 8.0;

  @override
  State<FollowsFoot> createState() => _FollowsFootState();
}

class _FollowsFootState extends State<FollowsFoot> {
  /// Whether something came in since it opened.
  var _cameIn = false;

  /// Its own scroll, which opens at its foot as it does; a sheet's
  /// [_scroll] in its place there.
  late final _own = WheelGlideController(
    opensAtEnd: widget.opensAtFoot || widget.toFoot != null,
    spot: widget.spot,
  );

  @override
  void initState() {
    super.initState();
    _sees();
    // It opens where you had scrolled to, away from its foot.
    if (widget.spot case FootSpot(atFoot: false)) {
      _scrolled = true;
      _stood = (entries: widget.entries, view: 0);
    }
    if (widget.toFoot case final asked?) _toFootOnceLaidOut(asked);
  }

  /// What it holds of yours and of what calls you is none that came in since.
  void _sees() => _seen
    ..addAll(widget.calls)
    ..addAll(widget.said);

  /// Whether the view stands away from its foot, and has left it, standing
  /// there before; those of its entries that called you, and yours, as it
  /// opened or last stood at its foot; whether To the latest has shown, so that
  /// it's built from then on, fading as it comes and goes; and whether a press
  /// of it is taking the view there.
  var _away = false;
  var _left = false;
  final _seen = <Object>{};
  var _built = false;
  var _heading = false;

  /// Whether you've scrolled the view since it opened or last stood at its
  /// foot: what the room it's in or what it holds takes from it, as a box that
  /// grows under it, is no scroll of yours.
  var _scrolled = false;

  /// How many entries it held and how tall the view was as it last stood at
  /// its foot; null where it never has.
  ({int entries, double view})? _stood;

  /// Whether the view goes to its foot with what you sent, from the frame you
  /// sent it, when it counts as there; and the latest of its ways there, by
  /// its number.
  var _withYours = false;
  var _way = 0;

  late final _physics = FootPhysics(
    () => _cameIn,
    stood: () => switch (_controller.positions.lastOrNull) {
      final WheelGlidePosition position =>
        position.opensYours ? false : position.stoodAtFoot,
      _ => null,
    },
  );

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
    _scroll = sheet == null
        ? null
        : SheetScroll(
            sheet,
            holdsSheet: () => ThreadKeyboard.editing(context) != null,
          );
    // Once the scroll has let it go.
    if (gone != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => gone.dispose());
    }
  }

  @override
  void didUpdateWidget(FollowsFoot oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sent = switch ((oldWidget.sends, widget.sends)) {
      (final was?, final now?) => now.box == was.box && now.times > was.times,
      _ => false,
    };
    if (widget.entries != oldWidget.entries || sent) _cameIn = true;
    if (sent && !_scrolled) _goWithYours(held: oldWidget.entries);
    if (widget.toFoot case final asked? when asked != oldWidget.toFoot) {
      _toFootOnceLaidOut(asked);
    }
  }

  /// Takes the view to its foot for ask [asked], once what it holds now is
  /// laid out, and serves it.
  void _toFootOnceLaidOut(int asked) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onToFoot?.call(asked);
      unawaited(_toTheLatest());
    });
  }

  /// Takes the view to its foot with what you sent, once that frame is laid
  /// out, unless it stands there. What its box and the keyboard took they
  /// give back as it goes, which isn't far off: only what came in under the
  /// view is, once the thread, which [held] as many entries before you sent,
  /// holds more than it did there, or all of it that a view which never stood
  /// there has under it.
  void _goWithYours({required int held}) {
    _withYours = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_withYours) return;
      if (!_controller.hasClients || atFoot(_controller.position)) {
        _withYours = false;
        return;
      }
      final position = _controller.position;
      final given = switch (_stood) {
        null => 0.0,
        (:final entries, view: _) when entries == held => double.infinity,
        (entries: _, :final view) => math.max(
          0.0,
          view - position.viewportDimension,
        ),
      };
      _standAt(away: false, left: false);
      unawaited(_toTheLatest(given: given));
    });
  }

  @override
  void dispose() {
    _scroll?.dispose();
    _own.dispose();
    super.dispose();
  }

  ScrollController get _controller => _scroll ?? widget.controller ?? _own;

  /// Where its scroll stands, each of [_controller]'s.
  WheelGlidePosition get _position =>
      _controller.position as WheelGlidePosition;

  /// Reads where the view stands, as it scrolls or what it holds changes:
  /// at its foot, what called you is seen; away, it has left the foot once
  /// it stood there, by a scroll of yours or not ([_scrolled]).
  bool _heard(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollUpdateNotification && !_position.movesItself) {
      _scrolled = true;
      _withYours = false;
    }
    _stands(notification.metrics);
    return false;
  }

  bool _measured(ScrollMetricsNotification notification) {
    if (notification.depth != 0) return false;
    _stands(notification.metrics);
    return false;
  }

  void _stands(ScrollMetrics metrics) {
    final (:away, :left) = _standing(metrics);
    if (away == _away && left == _left) return;
    // Out of the frame that laid it out, as a scroll's notification can
    // come in the middle of one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _standAt(away: away, left: left);
    });
  }

  /// Where the view stands now: away from its foot or not, and whether it
  /// left it, standing there before; [FollowsFoot.onAway] hears a change.
  void _standAt({required bool away, required bool left}) {
    final moved = away != _away;
    setState(() {
      _away = away;
      _left = left;
    });
    if (moved) widget.onAway?.call(away);
  }

  /// Whether [metrics] stand away from the foot, and have left it,
  /// standing there before; at the foot, what called you is seen.
  ({bool away, bool left}) _standing(ScrollMetrics metrics) {
    final there = atFoot(metrics);
    widget.spot?.atFoot = there;
    if (there) {
      _scrolled = false;
      _stood = (entries: widget.entries, view: metrics.viewportDimension);
      _sees();
    }
    final away = !there && !_withYours;
    return (away: away, left: away && _stood != null);
  }

  /// Takes the view to its foot, a jump from far, past what's [given] back
  /// on the way, then a glide, as the chat's To the latest does. What comes in
  /// below as it glides moves its foot on, which the chat's, whose foot is its
  /// list's start, never does: the glide goes with it, ending when it would
  /// have, within motion.md's limit ([WheelGlidePosition.glideToFoot]).
  Future<void> _toTheLatest({double given = 0}) async {
    if (!_controller.hasClients) return;
    final position = _position;
    final way = ++_way;
    setState(() => _heading = true);
    await position.glideToFoot(Motion.of(context).medium, given: given);
    if (!mounted || way != _way) return;
    // Where the glide left it, in the same frame, so that To the latest
    // never shows again for the frame before the view tells it.
    setState(() => _heading = _withYours = false);
    if (position.hasContentDimensions) {
      final (:away, :left) = _standing(position);
      _standAt(away: away, left: left);
    }
  }

  @override
  Widget build(BuildContext context) {
    bool cameIn(Object message) => !_seen.contains(message);
    final news = widget.calls.any(cameIn);
    final shown =
        _away &&
        (_left || news || widget.said.any(cameIn)) &&
        !_heading &&
        !_withYours;
    if (shown) _built = true;
    final view = NotificationListener<ScrollMetricsNotification>(
      onNotification: _measured,
      child: NotificationListener<ScrollNotification>(
        onNotification: _heard,
        child: switch (widget.slivers) {
          final slivers? => GlideScrollView.slivers(
            scrollbar: true,
            controller: _controller,
            physics: _physics,
            padding: widget.padding,
            slivers: slivers,
          ),
          null => GlideScrollView(
            scrollbar: true,
            controller: _controller,
            physics: _physics,
            padding: widget.padding,
            child: StillList.read(
              atFoot: atFoot,
              thread: widget.thread,
              yours: {...widget.yours, ?widget.sends},
              padding:
                  widget.padding?.resolve(Directionality.of(context)) ??
                  EdgeInsets.zero,
              child: widget.child!,
            ),
          ),
        },
      ),
    );
    // Always in its stack, so that its view stays the one it was as To the
    // latest comes, its place where you scrolled.
    return Stack(
      fit: StackFit.passthrough,
      children: [
        ThumbFoot(
          room: JumpButton.footOf(context, above: FollowsFoot.jumpInset),
          child: ThreadKeyboard(child: view),
        ),
        // At its foot's right, over what it holds, as the chat's waits
        // over its composer (the chat page's `.jumps`), its thumb's way on the
        // phone ending over it; built once it first shows, fading as it comes
        // and goes from then on.
        if (_built)
          Positioned(
            right: FollowsFoot.jumpInset,
            bottom: FollowsFoot.jumpInset,
            child: JumpButton(
              glyph: Glyphs.chevronsDown,
              label: 'To the latest',
              shown: shown,
              dot: news,
              onPressed: () => unawaited(_toTheLatest()),
            ),
          ),
      ],
    );
  }
}

/// The platform's scrolling, which, at the foot as what's in the view or the
/// view itself changes size, keeps the foot: a thread's, and a row rolled
/// sideways at its end, as the path over the code rests (SideRoll).
class FootPhysics extends ScrollPhysics {
  const FootPhysics(this.cameIn, {this.stood, super.parent});

  /// Whether something came in since the scroll opened.
  final bool Function() cameIn;

  /// Whether the view stood at its foot, as what it shows tells it as it's
  /// laid out, having moved the view since ([WheelGlidePosition.keepsRead]);
  /// null where it moves it by nothing, and the view stands where it stood.
  final bool? Function()? stood;

  @override
  FootPhysics applyTo(ScrollPhysics? ancestor) =>
      FootPhysics(cameIn, stood: stood, parent: buildParent(ancestor));

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    // Where the view is now, against where its end was: the old metrics
    // keep where it was laid out last, before a scroll moved it.
    final onFoot =
        stood?.call() ??
        newPosition.pixels >= oldPosition.maxScrollExtent - footNear;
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
