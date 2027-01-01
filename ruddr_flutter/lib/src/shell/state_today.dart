import '../widgets/among_words.dart';
import '../widgets/buttons.dart';
import 'chat_menu.dart' show chatActionsProvider;
import 'dart:collection' show SplayTreeSet;
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/state.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/apart.dart';
import '../widgets/chips.dart';
import '../widgets/floating.dart' show RouteTitle;
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart';
import '../widgets/popover.dart';
import '../widgets/shown_fade.dart';
import '../widgets/still_bars.dart';
import '../widgets/state_fade.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/view_swap.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_or_none.dart';
import '../widgets/whole_pixels.dart';
import 'bar_panel.dart' show PanelBack;
import 'chat_area.dart' show viewRise;
import 'chat_avatar.dart';
import 'chat_draws.dart' show drawnOf, useDrawn;
import 'on_its_way.dart' show OnItsWayLine, ViewFailed, ViewWait;
import 'state_panel.dart' show ItemHistory, StateMarker;
import 'time.dart';
import '../widgets/unselected.dart';
import '../widgets/primary_key.dart';

/// A touchpad's two fingers, taken as they come down, before the panel's
/// own scroll under them can take them (A186): a press is never its.
class _TouchpadScroll extends PanGestureRecognizer {
  _TouchpadScroll() : super(supportedDevices: {PointerDeviceKind.trackpad});

  @override
  bool isPointerAllowed(PointerEvent event) => false;

  @override
  void addAllowedPointerPanZoom(PointerPanZoomStartEvent event) {
    super.addAllowedPointerPanZoom(event);
    resolvePointer(event.pointer, GestureDisposition.accepted);
  }
}

/// A swipe of one finger across Today's day or a pinch of two, as one
/// gesture (A253). One finger's is taken as it moves sideways past a
/// touch's slop, before the state's selection, whose sideways drag waits
/// as long (L144), can take it, and never as it moves up or down, which the
/// panel's scroll takes; a second finger makes it a pinch as it comes down,
/// both fingers its own. As a finger comes or goes, the gesture goes on
/// from the fingers' middle as they stood then, where the scale measures
/// from.
class _SwipeOrPinch extends ScaleGestureRecognizer {
  _SwipeOrPinch() : super(dragStartBehavior: DragStartBehavior.start) {
    onStart = (details) {
      onBegin?.call(_changed ?? details.localFocalPoint);
      _changed = null;
    };
  }

  /// Told the fingers' middle, in its own place, as the gesture starts, and
  /// as it goes on once a finger came or went.
  ValueChanged<Offset>? onBegin;

  /// Where each finger it holds came down, in the window.
  final _downs = <int, Offset>{};

  /// Where each finger it holds is, in its own place.
  final _at = <int, Offset>{};

  /// Whether the gesture is its own.
  var _holds = false;

  /// The fingers' middle as one came or went while the gesture was its own,
  /// until the gesture goes on from there.
  Offset? _changed;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _downs[event.pointer] = event.position;
  }

  @override
  void handleEvent(PointerEvent event) {
    final ends = event is PointerUpEvent || event is PointerCancelEvent;
    if (ends) {
      _at.remove(event.pointer);
    } else if (event is PointerDownEvent || event is PointerMoveEvent) {
      _at[event.pointer] = event.localPosition;
    }
    if ((ends || event is PointerDownEvent) && _holds && _at.isNotEmpty) {
      _changed =
          _at.values.reduce((sum, each) => sum + each) / _at.length.toDouble();
    }
    super.handleEvent(event);
    final down = _downs[event.pointer];
    final pinches = event is PointerDownEvent && _downs.length > 1;
    final swipes =
        event is PointerMoveEvent &&
        down != null &&
        (event.position.dx - down.dx).abs() >
            computeHitSlop(event.kind, gestureSettings);
    if (pinches || swipes) super.resolve(GestureDisposition.accepted);
    if (ends) _downs.remove(event.pointer);
  }

  /// Its own rules alone take the fingers ([handleEvent]): a scale takes one
  /// finger's move in any direction past its slop, which would take a flick
  /// up or down from the panel's scroll. Once the gesture is its own, it
  /// takes what comes to it, as a scale does.
  @override
  void resolve(GestureDisposition disposition) {
    if (disposition == GestureDisposition.accepted && !_holds) return;
    super.resolve(disposition);
  }

  @override
  void acceptGesture(int pointer) {
    _holds = true;
    super.acceptGesture(pointer);
  }

  @override
  void rejectGesture(int pointer) {
    _downs.remove(pointer);
    _at.remove(pointer);
    super.rejectGesture(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _holds = false;
    _changed = null;
    _downs.clear();
    _at.clear();
    super.didStopTrackingLastPointer(pointer);
  }
}

/// The timeline's type (design page 8's `.tg2`), and its words under a bar
/// or a mark (`.bl2`, `.ml`).
const _type = 10.5;
const _small = 10.0;

/// The coordinator's lane, by the name its steps carry: its key, its head
/// naming its agent by its chat's name ([_LaneFace]; L539).
const _coordinator = 'coordinator';

/// Today and Next, for a coordinator's chat, whether its team has units or
/// not, and any chat with units (state.md, *Today and Next*; design page 8,
/// G, and its round 2): the selector over a lane an agent, the
/// coordinator's first with its marks, then each member's; each unit a bar
/// in its colour while it was built, reviewed or fixed, on the lane of
/// whoever did it, a wait on you hatched in the accent, a line at now and a
/// dashed one where you last closed the panel, on either device, its time
/// on the axis (state-r3/p1 A), which glides there from now's line as the
/// panel opens, sweeping over what came since; right of now, Next, each
/// member's queue in its order, a block a unit, and how many more than
/// fit, the first narrowing beside them so that each lane names its next
/// unit, and on the coordinator's lane the land queue, the land being
/// checked ringed (state-r3/p2 A). With no units, the day says "Nothing
/// landed today" and Next "No units queued", each in a muted line that
/// fades away as the first unit comes (A288). No legend: each bar and block
/// shows its unit. The wheel scrolls the day
/// back through the units' days, Ctrl with it zooms at the pointer, and a
/// touchpad's two fingers move it as the wheel does, over the lanes' heads,
/// the day and Next alike: there the panel never scrolls, and at either end
/// of the days the day stops (A186). On the phone a swipe moves it back and
/// a pinch zooms it, following the fingers; 1 h, 4 h and Today set it, the
/// lanes' heads and Next staying as it moves. A mark says its words only
/// where they fit whole, clear of a later mark's, and a lane's name that
/// doesn't fit is cut in its middle, so that names that differ at their
/// end read apart. Next › over the Next column, and Next on the selector,
/// show the queues alone, a head a queue and a row a unit, To land first
/// ([_Queues]), the day gone; the two cross-fade as the selector changes.
///
/// A rest on a bar, a block or a unit's mark shows its unit's card, and a
/// click opens it ([onOpen]); on the phone a tap opens its unit as the
/// phone's sheet, its card's words then its item's history, and tells
/// [onOpen] too. Upright on the phone (design page 8's round 2, B), each
/// lane is headed by its member's face, and the day narrows so that Next
/// keeps its place at its right with one block a member and how many more
/// under it; from [FormFactor.desktopFrom] wide, as a phone turned
/// sideways, it is the desktop's.
class TodayAndNext extends HookConsumerWidget {
  const TodayAndNext({
    super.key,
    required this.chat,
    required this.state,
    this.olderUnits = const [],
    this.older,
    required this.onOpen,
  });

  /// The coordinator's chat, whose team's members have a lane each after its
  /// own, in its order.
  final ChatId chat;
  final StateView state;

  /// The week's older units held so far, which [state] left out
  /// ([StateView.earlier]; S924).
  final List<StateUnit> olderUnits;

  /// What they wait for while more may be missing: their part of the day
  /// stands as still bars, under those held, and says so where they couldn't
  /// be read; null once they're all in, or for none.
  final ViewWait? older;

  /// Opens a unit as the state's item, or on the phone reads it as its
  /// sheet opens.
  final ValueChanged<StateUnit> onOpen;

  /// A lane's band, from its top line: where its face, its day's bars and
  /// marks and its Next's blocks stand, and the whole lane on the phone. On
  /// the desktop the lane runs on under it ([_Look.lane]).
  static const lane = 44.0;

  /// The key of the lane of [name], the member's or the coordinator's, in
  /// the day, and of its Next, each built again only as what it shows
  /// changes.
  static Key dayOf(String name) => ValueKey((#day, name));
  static Key nextOf(String name) => ValueKey((#next, name));
  static const _bar = 12.0;

  /// The still bars where the week's older units will stand, until they come
  /// ([older]).
  static const olderBars = ValueKey('older units');

  /// The least and the most the day shows, in minutes, and how far back the
  /// wheel goes at the most: the watch's week.
  static const _spanLeast = 60.0;
  static const _spanMost = 24 * 60.0;

  /// Today's span at the least, a second, so that just past midnight the
  /// day still has a width to draw.
  static const _spanTiny = 1 / 60;
  static const _kept = Duration(days: 7);

  /// How far back a state that left units out holds them all.
  static const _heldWhole = Duration(days: 1);

  /// What it shows as it opens: the last 4 hours.
  static const _opens = _Window(240, 0);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final motion = Motion.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final drawn = switch (FormFactor.wideOf(context)) {
      _ when !phone => _Look.desktop,
      true => _Look.sideways,
      false => _Look.upright,
    };
    // Its lanes grow with the phone's text, and all that stands on them, so
    // that each bar holds its title and each line its words (A496).
    final grown = TextSize.times(context, _type);
    // Over Next, now's time as this device writes the hour.
    final widens = hourWidens(context, _NextHead.typeOf(drawn)) / grown;
    final look = useMemoized(() => drawn.grownBy(grown, widens: widens), [
      drawn,
      grown,
      widens,
    ]);
    // The day's right edge is now, which moves on each minute and as what
    // the day draws changes, the team's units, its facts or when you last
    // read it, and stays where it is in between, while the day glides, a
    // chat changes, the land queue moves, the week's older units come or the
    // panel builds again (A244; A246; A697).
    final ticked = useTime(
      ref.watch(clockProvider),
      (now) => DateTime(now.year, now.month, now.day, now.hour, now.minute + 1),
    );
    final now = useMemoized(() => ticked, [
      _Listed(state.units),
      _Listed(state.facts),
      state.seenAt,
      DateTime(
        ticked.year,
        ticked.month,
        ticked.day,
        ticked.hour,
        ticked.minute,
      ),
    ]);
    // The state with the week's older units among its own (S924).
    final week = useMemoized(() => state.withEarlier(olderUnits), [
      state,
      olderUnits,
    ]);
    // What the week's units make of the team, read again only as they or
    // its facts change, its land queue apart, and the pieces each lane
    // shows, once a minute (A244; A246).
    final team = useMemoized(() => TodayTeam.of(week), [
      _Listed(week.units),
      _Listed(state.facts),
      state.earlier,
    ]);
    final toLand = useMemoized(() => landQueueOf(week), [
      _Listed(state.lands),
      _Listed(week.units),
    ]);
    // A team with no units yet keeps its heads, the day and Next each
    // saying so in a muted line (A288).
    final none = week.units.isEmpty && state.earlier == null;
    final pieces = useMemoized(
      () => {
        for (final MapEntry(key: lane, value: spans) in team.byLane.entries)
          lane: piecesOf(spans, now),
      },
      [team, now],
    );
    final extent = now.difference(team.earliestAt(now)).inSeconds / 60;
    // The spans the wheel and 1 h and 4 h set are an hour at the least;
    // Today's [least] is none.
    _Window clamped(_Window window, [double least = _spanLeast]) =>
        window.clampedTo(least, extent);

    // Today reaches back to midnight as time goes on, however little of it
    // has gone, until another span is chosen.
    final midnight = DateTime(now.year, now.month, now.day);
    final today = math.max(
      _spanTiny,
      now.difference(midnight).inMilliseconds / 60000,
    );
    final target = useState(_opens);
    final daily = useState(false);
    // Whether Next on the selector shows the queues alone.
    final alone = useState(false);
    final aim = daily.value ? _Window(today, 0) : target.value;
    final from = useRef(_opens);
    // The day glides as its frames are laid out, never built: nothing here
    // builds again as it moves (A244).
    final glide = useAnimationController(initialValue: 1);
    // What it glides between may be shorter than an hour: Today's, after
    // midnight.
    final least = math.min(_spanLeast, math.min(from.value.span, aim.span));
    _Window shown() => clamped(
      from.value.lerp(aim, Motion.curve.transform(glide.value)),
      least,
    );
    void moveTo(_Window next, Duration duration, {bool isToday = false}) {
      final to = clamped(next, isToday ? _spanTiny : _spanLeast);
      final at = clamped(aim, daily.value ? _spanTiny : _spanLeast);
      daily.value = isToday;
      target.value = to;
      if (to == at) return;
      from.value = shown();
      glide.duration = duration;
      glide.forward(from: 0);
    }

    // The dashed line, when you last closed the panel on either device
    // (state-r3/p1 A), glides there from now's line as the panel opens,
    // sweeping over what came since, and from where it stands as a close on
    // the other device moves it, as the day's frames are laid out too; none
    // for never.
    final closed = state.closedAt;
    final readGlide = useAnimationController(
      initialValue: closed == null || motion.medium == Duration.zero ? 1 : 0,
    );
    final reads = useRef<({double? from, double? to})>((
      from: now.millisecondsSinceEpoch.toDouble(),
      to: closed?.millisecondsSinceEpoch.toDouble(),
    ));
    useEffect(() {
      if (closed == null) return null;
      readGlide.duration = motion.medium;
      readGlide.forward(from: 0);
      return null;
    }, const []);
    useValueChanged<DateTime?, void>(closed, (_, _) {
      final to = closed?.millisecondsSinceEpoch.toDouble();
      final at = _DayFrame.readOf(reads.value, readGlide);
      reads.value = (from: at ?? now.millisecondsSinceEpoch.toDouble(), to: to);
      readGlide.duration = motion.medium;
      readGlide.forward(from: 0);
    });
    final frame = _DayFrame(
      now: now,
      extent: extent,
      from: from.value,
      aim: aim,
      least: least,
      glide: glide,
      reads: reads.value,
      readGlide: readGlide,
    );
    // The day its strips read as they're laid out and painted: a build that
    // moves it, as a step that moves now does, lays them out again, and
    // builds none of them (A244).
    final theDay = useMemoized(() => _Day(frame));
    useEffect(() => theDay.dispose, [theDay]);
    theDay.frame = frame;

    // Where a swipe or a pinch on the phone started: the day as it stood,
    // and its fingers' middle across it.
    final pinched = useRef<({_Window window, double x})?>(null);
    // While a touchpad's two fingers move: the day where they last set it,
    // and the pointer across it.
    final touched = useRef<({_Window window, double x})?>(null);

    final chosen = switch (aim) {
      _ when alone.value => _Zoom.next,
      _ when daily.value => _Zoom.today,
      _Window(:final span) when span == _spanLeast => _Zoom.hour,
      _Window(:final span) when span == 240 => _Zoom.four,
      _ => _Zoom.other,
    };
    // Each lane's head reads its agent's chat itself, so that another
    // chat's change builds none of Today and Next (A244).
    final members = useDrawn(
      ref,
      drawnOf(chat, (chat) => _Listed(chat.members)),
    );
    final lanes = [
      (name: _coordinator, chat: chat),
      for (final member in members?.items ?? const <Member>[])
        (name: member.name, chat: member.chat),
    ];
    // The land being checked's units, ringed on the coordinator's lane
    // (state-r3/p2 A).
    final checked = [
      for (final land in toLand)
        if (land.checking) ...[for (final unit in land.units) unit.name],
    ];
    // On the phone, a unit's card is its sheet, its item's history under
    // its words. It shows the unit where it stands now, whatever build
    // opened it.
    Widget card(StateUnit shown) {
      final unit = team.nowOf(shown);
      return UnitCard(
        unit: unit,
        place: team.placeOf(unit),
        now: now,
        history: !phone
            ? null
            : switch (unit.item) {
                final id? => switch (state.blockOf(id)) {
                  final block? => (chat: chat, block: block),
                  null => null,
                },
                null => null,
              },
        onReview: reviewsUnit(unit)
            ? () => ref
                  .read(chatActionsProvider)
                  .reviewUnit(chat, unit.name, phone: phone)
            : null,
      );
    }

    void choose(_Zoom zoom) {
      alone.value = zoom == _Zoom.next;
      if (zoom == _Zoom.next) return;
      moveTo(
        switch (zoom) {
          _Zoom.hour => _Window(60, aim.back),
          _Zoom.four => _Window(240, aim.back),
          _ => _Window(today, 0),
        },
        motion.medium,
        isToday: zoom == _Zoom.today,
      );
    }

    // A bar, a mark, a block or the selector kept from an earlier build
    // shows the card, opens the unit and moves the day as this build
    // would: it reaches them through these, which stay the same (A244).
    final latest = useRef((card: card, open: onOpen, choose: choose));
    latest.value = (card: card, open: onOpen, choose: choose);
    final cardOf = useCallback(
      (StateUnit unit) => latest.value.card(unit),
      const [],
    );
    final openOf = useCallback(
      (StateUnit unit) => latest.value.open(unit),
      const [],
    );
    final chooseOf = useCallback(
      (_Zoom zoom) => latest.value.choose(zoom),
      const [],
    );
    // The selector takes a row of its own over the axis: with Next among
    // them, its choices no longer fit the lanes' heads' column, the
    // desktop's 120 px (design page 47's `.tn`) as the phone's 30 (design
    // page 8's round 2, side).
    // It's the rail's tabs, as tall as they stand (look.md, *Tabs*), built
    // again only as its choice changes: the wheel's pan leaves it as it is.
    final selector = _Keeps(
      value: chosen,
      builder: (context) => Align(
        alignment: Alignment.centerLeft,
        child: Tabs<_Zoom>(
          height: Tabs.heightOn(context),
          values: const [_Zoom.hour, _Zoom.four, _Zoom.today, _Zoom.next],
          chosen: chosen,
          labelOf: (zoom) => zoom.label,
          onChosen: chooseOf,
        ),
      ),
    );

    // What the day can show until Today and Next builds again: the
    // window it glides from, the one it glides to, and every one
    // between (A244). What it holds is built, what shows of it is laid
    // out as each frame comes.
    final ends = [
      for (final window in [from.value, aim]) window.clampedTo(least, extent),
    ];
    final reachEnd = now.subtract(
      _minutes(ends.map((window) => window.back).reduce(math.min)),
    );
    final reachStart = now.subtract(
      _minutes(
        ends.map((window) => window.back + window.span).reduce(math.max),
      ),
    );
    // What each lane shows of it: its pieces in their units' colours,
    // whether each goes on at now, and the coordinator's marks. A lane
    // builds again only as what it shows changes, so that a unit's step,
    // or a build for anything else, leaves the others as they are (A244).
    final onLanes = useMemoized(() {
      bool reached(DateTime from, DateTime to) =>
          to.isAfter(reachStart) && from.isBefore(reachEnd);
      return {
        for (final lane in {...pieces.keys, _coordinator})
          lane: _Listed<_OnLane>([
            for (final piece in pieces[lane] ?? const <TodayPiece>[])
              if (reached(piece.from, piece.to))
                (
                  span: piece.span,
                  from: piece.from,
                  // One that goes on at now ends where the day's now is.
                  to: piece.span.to == null && !piece.to.isBefore(now)
                      ? null
                      : piece.to,
                  last: piece.last,
                  colour: team.colourOf(piece.span.unit, palette),
                ),
            if (lane == _coordinator)
              for (final (index, mark) in team.marks.indexed)
                if (!mark.at.isBefore(reachStart) && !mark.at.isAfter(reachEnd))
                  (mark: mark, order: index),
          ]),
      };
    }, [pieces, team, palette, reachStart, reachEnd, now]);
    // What a lane shows, as the day lays it out.
    List<Widget> viewsOf(_Listed<_OnLane> shown) => [
      for (final each in shown.items)
        ...switch (each) {
          final _Shown shown => _pieceViews(
            shown,
            allWords: look.allWords,
            card: cardOf,
            onOpen: openOf,
          ),
          (mark: final TodayMark mark, order: final int order) => _markViews(
            mark,
            order: order,
            card: cardOf,
            onOpen: openOf,
          ),
          _ => const <Widget>[],
        },
    ];

    return LayoutBuilder(
      builder: (context, room) {
        final rest = room.maxWidth - look.padding.horizontal - look.heads;
        // Next's room comes first, the day short enough that Next fits at
        // its right (state.md): never less than its least, its narrowest
        // block beside how many more, for which the day gives up its floor;
        // between that and a whole block beside its count, the day keeps
        // its floor; above both, the day takes the rest up to its most.
        final dayWidth = switch (look.next) {
          final next? => math.max(0.0, rest - next),
          null => math.min(
            (rest - look.nextLeast).clamp(look.dayLeast, look.dayMost),
            math.max(0.0, rest - _NextLane.leastOf(look.beside)),
          ),
        };
        final nextWidth = math.max(0.0, rest - dayWidth);

        // Where a scroll [by], as the wheel's delta, takes the day from
        // [from], the pointer [x] across the day: back or on, or zoomed at
        // the pointer with Ctrl or ⌘ on macOS, what's under it staying
        // there.
        _Window scrolled(_Window from, Offset by, double x) {
          if (primaryHeld()) {
            final span = (from.span * math.exp(by.dy / 400)).clamp(
              _spanLeast,
              _spanMost,
            );
            final after = (dayWidth - x.clamp(0, dayWidth)) / dayWidth;
            return _Window(span, from.back + after * (from.span - span));
          }
          final moved = by.dy + by.dx;
          return _Window(from.span, from.back - moved * from.span / dayWidth);
        }

        // The day as it stands, an hour at the least but Today's.
        _Window standing() =>
            clamped(aim, daily.value ? _spanTiny : _spanLeast);

        // The wheel over the lanes' heads, the day or Next is the day's
        // alone (A186): at either end of its days it stops, and the panel
        // stays where it is.
        void wheel(PointerScrollEvent notch, Offset at) {
          final stood = standing();
          final next = scrolled(stood, notch.scrollDelta, at.dx - look.heads);
          if (clamped(next) != stood) moveTo(next, motion.short);
        }

        // A touchpad's two fingers over them move the day as the wheel
        // does, each move from where the last one set it, held at either
        // end of the days: as they turn back, the day turns with them at
        // once, before the frame that draws it.
        void touchpadMoved(DragUpdateDetails details) {
          final last = touched.value;
          if (last == null || dayWidth <= 0) return;
          // The fingers move what's under them, as a scroll's drag does:
          // the wheel's way round.
          final next = clamped(scrolled(last.window, -details.delta, last.x));
          if (next == last.window) return;
          touched.value = (window: next, x: last.x);
          moveTo(next, Duration.zero);
        }

        // A swipe or a pinch on the phone: the moment under the fingers'
        // middle as they came stays under it as they move, the day as many
        // times shorter as they spread, at once, as a drag follows the
        // finger.
        void pinch(ScaleUpdateDetails details) {
          final began = pinched.value;
          if (began == null || dayWidth <= 0) return;
          double after(double x) =>
              (dayWidth - x.clamp(0, dayWidth)) / dayWidth;
          final span = (began.window.span / details.scale).clamp(
            _spanLeast,
            _spanMost,
          );
          moveTo(
            _Window(
              span,
              began.window.back +
                  after(began.x) * began.window.span -
                  after(details.localFocalPoint.dx) * span,
            ),
            Duration.zero,
          );
        }

        final reachedTicks = _ticksReached(reachStart, reachEnd, [
          for (final window in ends) _stepOf(window.span, dayWidth),
        ]);
        final axisStyle = TextStyle(
          fontSize: look.type,
          color: palette.ink3,
          fontFeatures: const [FontFeature.tabularFigures()],
        );

        // Where the week's older units will stand, until they come.
        final olderPart = switch (state.earlier) {
          final earlier? => (from: earlier.since, to: now.subtract(_heldWhole)),
          null => null,
        };
        final day = Stack(
          children: [
            // Under what the lanes hold there already.
            if (olderPart != null)
              Positioned(
                left: 0,
                right: 0,
                top: look.axis,
                height: look.lane * lanes.length,
                child: ShownFade(
                  shown: older != null,
                  rest: const SizedBox.shrink(),
                  child: CustomPaint(
                    key: olderBars,
                    size: Size.infinite,
                    painter: _OlderBars(
                      theDay,
                      from: olderPart.from,
                      to: olderPart.to,
                      lanes: lanes.length,
                      lane: look.lane,
                      grown: look.grown,
                      colour: palette.line,
                    ),
                  ),
                ),
              ),
            Column(
              children: [
                // The axis, built again as its hours, when you last closed
                // the panel or now's minute change, never for a unit's step
                // (A244).
                _Keeps(
                  value: (
                    _Listed([
                      for (final tick in reachedTicks)
                        (tick, _tickLabel(tick, now, hours)),
                    ]),
                    closed == null ? null : lineTimeLabel(closed, now, hours),
                    axisStyle,
                    palette,
                    look,
                  ),
                  builder: (_) => SizedBox(
                    height: look.axis,
                    child: _OnDay(
                      day: theDay,
                      grown: look.grown,
                      children: [
                        for (final tick in reachedTicks)
                          _At(
                            key: ValueKey(tick),
                            role: _Role.tick,
                            from: tick,
                            top: look.axisTop,
                            child: _Keeps(
                              value: (_tickLabel(tick, now, hours), axisStyle),
                              builder: (_) => Text(
                                _tickLabel(tick, now, hours),
                                maxLines: 1,
                                softWrap: false,
                                style: axisStyle,
                              ),
                            ),
                          ),
                        if (closed != null)
                          _At(
                            key: const ValueKey(_Role.readLabel),
                            role: _Role.readLabel,
                            top: look.axisTop,
                            child: Text(
                              lineTimeLabel(closed, now, hours),
                              maxLines: 1,
                              softWrap: false,
                              style: axisStyle.copyWith(
                                color: palette.ink2,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                for (final (index, lane) in lanes.indexed)
                  _Keeps(
                    key: ValueKey(lane.name),
                    value: (
                      onLanes[lane.name],
                      index == lanes.length - 1,
                      look.allWords,
                      look,
                    ),
                    builder: (_) => _LaneDay(
                      key: TodayAndNext.dayOf(lane.name),
                      height: look.lane,
                      grown: look.grown,
                      last: index == lanes.length - 1,
                      day: theDay,
                      allWords: look.allWords,
                      children: switch (onLanes[lane.name]) {
                        final shown? => viewsOf(shown),
                        null => const [],
                      },
                    ),
                  ),
                SizedBox(
                  height: _bar,
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _Thumb(theDay, palette.ink4),
                  ),
                ),
              ],
            ),
            // With no units, the day says so across its lanes, and the
            // line fades where it stands as the first unit comes, over
            // lanes that hold their place (A288).
            Positioned(
              left: 0,
              right: 0,
              top: look.axis,
              height: look.lane * lanes.length,
              child: IgnorePointer(
                child: ShownFade(
                  shown: none,
                  child: Center(
                    child: _Nothing('Nothing landed today', size: look.type),
                  ),
                ),
              ),
            ),
            // Why they couldn't be read, over their part of the day alone,
            // and with it as it goes; built wherever the day stands, since it
            // reads them again as the server can be reached.
            if ((older, olderPart) case (
              final ViewFailed failed,
              (:final from, :final to),
            ))
              Positioned(
                left: 0,
                right: 0,
                top: look.axis,
                height: look.lane * lanes.length,
                child: _OnDay(
                  day: theDay,
                  grown: look.grown,
                  children: [
                    _At(
                      role: _Role.older,
                      from: from,
                      to: to,
                      top: 0,
                      child: _OlderFailed(failed),
                    ),
                  ],
                ),
              ),
            if (closed != null)
              Positioned(
                left: 0,
                right: 0,
                top: look.axis,
                height: look.lane * lanes.length,
                child: IgnorePointer(
                  child: _OnDay(
                    day: theDay,
                    children: const [
                      _At(role: _Role.readLine, top: 0, child: ReadLine()),
                    ],
                  ),
                ),
              ),
          ],
        );
        Widget days = day;
        if (phone) {
          // Where the day stands as the fingers start, read as they do:
          // what they moved it to may not be built yet.
          void begin(double x) => pinched.value = (
            window: clamped(
              daily.value ? _Window(today, 0) : target.value,
              daily.value ? _spanTiny : _spanLeast,
            ),
            x: x,
          );
          days = RawGestureDetector(
            // The whole day takes it, the axis's band between its words
            // too.
            behavior: HitTestBehavior.opaque,
            gestures: {
              _SwipeOrPinch:
                  GestureRecognizerFactoryWithHandlers<_SwipeOrPinch>(
                    _SwipeOrPinch.new,
                    (gesture) {
                      gesture.onBegin = (middle) => begin(middle.dx);
                      gesture.onUpdate = pinch;
                      gesture.onEnd = (_) => pinched.value = null;
                    },
                  ),
            },
            child: days,
          );
        }

        Widget withDay = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: look.heads,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: look.axis),
                  for (final (index, lane) in lanes.indexed)
                    _Keeps(
                      key: ValueKey(lane.name),
                      value: (
                        lane.chat,
                        look.named,
                        index == lanes.length - 1,
                        look,
                      ),
                      builder: (_) => _LaneHead(
                        name: lane.name,
                        chat: lane.chat,
                        named: look.named,
                        height: look.lane,
                        band: TodayAndNext.lane * look.grown,
                        last: index == lanes.length - 1,
                      ),
                    ),
                ],
              ),
            ),
            // As the day glides, it alone is painted again, the lanes'
            // heads and Next as they were.
            SizedBox(
              width: dayWidth,
              child: RepaintBoundary(child: days),
            ),
            SizedBox(
              width: nextWidth,
              child: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Keeps(
                        value: (stampLabel(now, now, hours), look),
                        builder: (_) => _NextHead(
                          now: now,
                          look: look,
                          onAlone: () => chooseOf(_Zoom.next),
                        ),
                      ),
                      // Each built again only as its queue, its room or its
                      // place changes: a step of another's leaves it (A244).
                      // The coordinator's holds the land queue, a block a land:
                      // the first, the one being checked, then how many more
                      // (state-r3/p2 A).
                      for (final (index, lane) in lanes.indexed)
                        _Keeps(
                          key: ValueKey(lane.name),
                          value: (
                            lane.name == _coordinator
                                ? _Listed(toLand)
                                : _Listed(team.next[lane.name] ?? const []),
                            lane.name == _coordinator ? _Listed(checked) : null,
                            nextWidth,
                            index == lanes.length - 1,
                            look.beside,
                            look.lane,
                          ),
                          builder: (_) => _NextLane(
                            key: TodayAndNext.nextOf(lane.name),
                            height: look.lane,
                            queue: lane.name == _coordinator
                                ? [for (final land in toLand) land.units]
                                : [
                                    for (final unit
                                        in team.next[lane.name] ?? const [])
                                      [unit],
                                  ],
                            firstAlone: lane.name == _coordinator,
                            ringed: lane.name == _coordinator
                                ? {...checked}
                                : const {},
                            width: nextWidth,
                            last: index == lanes.length - 1,
                            look: look.beside,
                            card: cardOf,
                            onOpen: openOf,
                          ),
                        ),
                    ],
                  ),
                  // With no units, Next says so where its blocks would
                  // start, level with the day's line, fading as the day's
                  // does (A288).
                  Positioned(
                    left: 1.5 + look.beside.inset,
                    right: 0,
                    top: look.axis,
                    height: look.lane * lanes.length,
                    child: IgnorePointer(
                      child: ShownFade(
                        shown: none,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _Nothing('No units queued', size: look.type),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
        // The wheel and a touchpad's two fingers anywhere over the lanes'
        // heads, the day and Next, its axis too, are the day's (A186).
        withDay = ScrollMark(
          behavior: HitTestBehavior.opaque,
          taker: () => WheelTaker(context, onTurn: wheel),
          child: withDay,
        );
        // In every layout: a desktop window short enough for the phone's
        // has a touchpad too.
        withDay = RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            _TouchpadScroll:
                GestureRecognizerFactoryWithHandlers<_TouchpadScroll>(
                  _TouchpadScroll.new,
                  (scroll) {
                    scroll.onStart = (details) => touched.value = (
                      window: standing(),
                      x: details.localPosition.dx - look.heads,
                    );
                    scroll.onUpdate = touchpadMoved;
                    scroll.onEnd = (_) => touched.value = null;
                    scroll.onCancel = () => touched.value = null;
                  },
                ),
          },
          child: withDay,
        );
        withDay = KeyedSubtree(
          key: const ValueKey(_Zoom.today),
          child: withDay,
        );
        // Next alone: the queues, To land first, then each member's with
        // work queued, the day gone.
        final nextAlone = _Queues(
          key: const ValueKey(_Zoom.next),
          none: none,
          team: team,
          toLand: toLand,
          lanes: lanes,
          now: now,
          card: cardOf,
          onOpen: openOf,
        );

        return Padding(
          padding: look.padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              selector,
              // The day and Next alone cross-fade as the selector changes,
              // the panel's height gliding between theirs.
              GlideSize(
                alignment: Alignment.topLeft,
                glidesOn: alone.value,
                child: AnimatedSwitcher(
                  duration: motion.short,
                  switchInCurve: Motion.curve,
                  switchOutCurve: Motion.reverseCurve,
                  layoutBuilder: (current, previous) => Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final going in previous)
                        Positioned(left: 0, top: 0, right: 0, child: going),
                      ?current,
                    ],
                  ),
                  child: alone.value ? nextAlone : withDay,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// How Today and Next lays its parts out: the desktop's (design page 8's
/// `.tg2`), a phone turned sideways (its round 2's side, as the desktop's
/// with two blocks a member in Next), or upright on the phone (its round 2's
/// `.tgp.b`).
@immutable
class _Look {
  const _Look({
    required this.padding,
    required this.heads,
    required this.named,
    required this.axis,
    required this.type,
    required this.axisTop,
    this.next,
    this.nextLeast = 0,
    this.dayLeast = 0,
    this.dayMost = 480,
    required this.nextInset,
    required this.nextGap,
    required this.allWords,
    required this.beside,
    this.lane = TodayAndNext.lane,
    this.opensAlone = true,
    this.grown = 1,
  });

  /// The room around it, the lanes' heads' width, and whether they name
  /// their agents beside their faces.
  final EdgeInsets padding;
  final double heads;
  final bool named;

  /// The axis's height, its type and its words' top.
  final double axis;
  final double type;
  final double axisTop;

  /// Next's width beside the day, which then takes the rest; null for the
  /// rest the day leaves, once Next has [nextLeast]: its inset, its blocks
  /// and how many more, unless the day would be narrower than [dayLeast].
  /// Its head's inset and the room in it.
  final double? next;
  final double nextLeast;
  final double dayLeast;

  /// The day's width at most beside Next: on the desktop, design page 47's
  /// 326 (#next-a), so that at the page's width now stands where it draws
  /// it (state-r3/p2 A); on a phone turned sideways, round 2's 480.
  final double dayMost;
  final double nextInset;
  final double nextGap;

  /// A lane's height, from its line to the next's: on the desktop, design
  /// page 47's `.lq`, its band, its 7 px of room over its blocks and its
  /// line (#next-a), what's on it standing in its band from its top; on
  /// the phone, its band alone (round 2's `.tgp`).
  final double lane;

  /// Whether every mark whose words fit and every bar says its words, or
  /// only the latest mark and the bars at now, for the room.
  final bool allWords;

  /// How a member's Next draws its blocks beside the day.
  final _NextLook beside;

  /// Whether Next's head is Next ›, which opens the queues alone; upright
  /// on the phone, where it has no room for it beside now's time, its word
  /// alone, Next on the selector showing them (state.md, *Today and Next on
  /// the phone*).
  final bool opensAlone;

  /// How many times as tall as it's drawn at 100 % it stands, as the
  /// phone's text grows.
  final double grown;

  /// The most Next beside the day widens with its text, for the day to
  /// keep its room.
  static const _widens = 1.4;

  /// This, its axis, its lanes and its blocks [times] as tall, as the words
  /// in them are, and Next of its own width as much wider, up to [_widens],
  /// with the room its head's hour takes past 14:31, [widens].
  _Look grownBy(double times, {double widens = 0}) {
    if (times == 1 && widens == 0) return this;
    final wider = math.min(times, _widens);
    return _Look(
      padding: padding,
      heads: heads,
      named: named,
      axis: axis * times,
      type: type,
      axisTop: axisTop,
      next: switch (next) {
        final next? => (next + widens) * wider,
        null => null,
      },
      nextLeast: nextLeast + widens,
      dayLeast: dayLeast,
      dayMost: dayMost,
      nextInset: nextInset,
      nextGap: nextGap,
      allWords: allWords,
      beside: beside.grownBy(times, wider: beside.one ? wider : 1),
      lane: lane * times,
      opensAlone: opensAlone,
      grown: times,
    );
  }

  static const desktop = _Look(
    padding: EdgeInsets.fromLTRB(26, 2, 10, 0),
    // Design page 47's `.tn`, 120 + 326 + the rest (state-r3/p2 A).
    heads: 120,
    named: true,
    axis: 26,
    type: _type,
    axisTop: 7,
    nextLeast: 12 + NextBlock.desktopWidth + 6 + 24,
    dayLeast: 200,
    dayMost: 326,
    nextInset: 8,
    nextGap: 10,
    allWords: true,
    beside: _NextLook.beside,
    lane: TodayAndNext.lane + 8,
  );

  static const sideways = _Look(
    padding: EdgeInsets.fromLTRB(14, 2, 6, 0),
    heads: 118,
    named: true,
    axis: 26,
    type: _type,
    axisTop: 7,
    // The line at now, its inset, two blocks and how many more, from 600
    // px wide: the day gives way first (the page's side, rule 1).
    nextLeast: 1.5 + 12 + 2 * (NextBlock.desktopWidth + 6) + 24,
    nextInset: 8,
    nextGap: 10,
    allWords: true,
    beside: _NextLook.beside,
  );

  static const upright = _Look(
    padding: EdgeInsets.fromLTRB(4, 0, 6, 0),
    heads: 30,
    named: false,
    axis: 22,
    type: _small,
    axisTop: 5,
    next: 100,
    nextInset: 7,
    nextGap: 8,
    allWords: false,
    beside: _NextLook.under,
    opensAlone: false,
  );
}

/// How a member's Next draws its blocks: beside the day, as many as fit
/// and how many more after them (the page's `.lq`); or upright, one block
/// and how many more under it (round 2's `.tgp .lq`).
@immutable
class _NextLook {
  const _NextLook({
    required this.block,
    required this.blockHeight,
    required this.blockType,
    required this.inset,
    double? land,
    this.one = false,
    this.grown = 1,
  }) : land = land ?? block;

  /// Its blocks' width, height and type.
  final double block;

  /// The width of the land being checked's block, on the coordinator's
  /// lane.
  final double land;
  final double blockHeight;
  final double blockType;

  /// The room before its first block, after the line at now.
  final double inset;

  /// Whether it holds one block, how many more under it.
  final bool one;

  /// How many times as tall as it's drawn at 100 % it stands, as
  /// [_Look.grown].
  final double grown;

  /// This, its blocks [times] as tall and [wider] times as wide.
  _NextLook grownBy(double times, {required double wider}) => _NextLook(
    block: block * wider,
    land: land * wider,
    blockHeight: blockHeight * times,
    blockType: blockType,
    inset: inset,
    one: one,
    grown: times,
  );

  static const beside = _NextLook(
    block: NextBlock.desktopWidth,
    land: NextBlock.landWidth,
    blockHeight: NextBlock.desktopHeight,
    blockType: _type,
    inset: 12,
  );

  static const under = _NextLook(
    block: 86,
    blockHeight: NextBlock.desktopHeight,
    blockType: _type,
    inset: 7,
    one: true,
  );
}

/// How tall a line of words in [style] is drawn under [context].
double _lineOf(BuildContext context, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(
      text: ' ',
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  try {
    return painter.height;
  } finally {
    painter.dispose();
  }
}

Duration _minutes(double minutes) =>
    Duration(microseconds: (minutes * 60e6).round());

/// What the day shows: [span] minutes, up to [back] minutes before now.
@immutable
class _Window {
  const _Window(this.span, this.back);

  final double span;
  final double back;

  _Window lerp(_Window to, double t) =>
      _Window(lerpDouble(span, to.span, t)!, lerpDouble(back, to.back, t)!);

  /// This window held to what the day can show: [least] minutes at the
  /// least and a day at the most, within the [extent] minutes the wheel
  /// goes back.
  _Window clampedTo(double least, double extent) {
    final span = this.span.clamp(least, TodayAndNext._spanMost);
    return _Window(span, back.clamp(0, math.max(0, extent - span)).toDouble());
  }

  @override
  bool operator ==(Object other) =>
      other is _Window && other.span == span && other.back == back;

  @override
  int get hashCode => Object.hash(span, back);
}

/// What 1 h, 4 h and Today set, and none of them, as Ctrl's wheel leaves
/// it; and Next, the queues alone.
enum _Zoom {
  hour('1 h'),
  four('4 h'),
  today('Today'),
  next('Next'),
  other('');

  const _Zoom(this.label);

  final String label;
}

/// The hours the axis names between [start] and [end], [span] minutes over
/// [width]: the fewest apart that stand at least 100 px apart, from
/// midnight.
List<DateTime> _ticks(
  DateTime start,
  DateTime end,
  double span,
  double width,
) => _ticksAt(start, end, _stepOf(span, width));

/// How many minutes apart the axis names its hours, [span] minutes over
/// [width]: the fewest that stand at least 100 px apart.
int _stepOf(double span, double width) => _steps.firstWhere(
  (step) => step * width / span >= 100,
  orElse: () => _steps.last,
);

const _steps = [5, 10, 15, 30, 60, 120, 180, 360, 720, 1440];

/// Every hour the axis could name between [start] and [end] while the day
/// glides between windows whose hours are [ends] minutes apart (A244): at
/// each step between them, from the midnight of each day it reaches, as
/// [_ticks] counts them from its start's.
Set<DateTime> _ticksReached(DateTime start, DateTime end, List<int> ends) {
  final ticks = <DateTime>{};
  for (final step in _steps) {
    if (step < ends.reduce(math.min) || step > ends.reduce(math.max)) continue;
    final local = start.toLocal();
    var day = DateTime(local.year, local.month, local.day);
    while (!day.isAfter(end)) {
      ticks.addAll(_ticksAt(day.isBefore(start) ? start : day, end, step));
      day = DateTime(day.year, day.month, day.day + 1);
    }
  }
  return ticks;
}

/// The hours [step] minutes apart from the midnight of [start]'s day after
/// [start], up to [end].
List<DateTime> _ticksAt(DateTime start, DateTime end, int step) {
  final local = start.toLocal();
  final midnight = DateTime(local.year, local.month, local.day);
  final past = local.difference(midnight).inMinutes;
  var tick = midnight.add(Duration(minutes: (past ~/ step + 1) * step));
  final ticks = <DateTime>[];
  while (!tick.isAfter(end)) {
    ticks.add(tick);
    tick = tick.add(Duration(minutes: step));
  }
  return ticks;
}

/// [tick]'s name on the axis: its time, and its day at midnight.
String _tickLabel(DateTime tick, DateTime now, Hours hours) =>
    tick.hour == 0 && tick.minute == 0
    ? dayLabel(tick, now)
    : hourLabel(tick, hours);

/// Where a unit stands in [member]'s order, at [at], after [before] (state
/// page 8's rest card): `Second in the implementer's order, after Batch
/// retries`.
String _placeWords(String member, int at, StateUnit? before) {
  const ordinals = [
    'First',
    'Second',
    'Third',
    'Fourth',
    'Fifth',
    'Sixth',
    'Seventh',
    'Eighth',
    'Ninth',
    'Tenth',
  ];
  final ordinal = at < ordinals.length ? ordinals[at] : '${at + 1}th';
  final after = before == null ? '' : ', after ${before.title}';
  return "$ordinal in the $member's order$after";
}

/// What a bar of Today is: a unit built, reviewed or fixed, or a wait on
/// you.
enum TodayWork { build, review, fix, wait }

/// A land of the land queue (S367; state.md, *Today and Next*): its units,
/// in the order they land, as the state's units have them; whether its
/// check is under way, and since when, and since when that says nothing new,
/// once it was an hour (S905); and when it was queued.
@immutable
class ToLand {
  const ToLand({
    required this.units,
    required this.checking,
    this.checkingAt,
    this.quietSince,
    required this.queuedAt,
  });

  final List<StateUnit> units;
  final bool checking;
  final DateTime? checkingAt;
  final DateTime? quietSince;
  final DateTime queuedAt;

  @override
  bool operator ==(Object other) =>
      other is ToLand &&
      listEquals(other.units, units) &&
      other.checking == checking &&
      other.checkingAt == checkingAt &&
      other.quietSince == quietSince &&
      other.queuedAt == queuedAt;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(units),
    checking,
    checkingAt,
    quietSince,
    queuedAt,
  );
}

/// [state]'s land queue, a land at a time in its order: the land being
/// checked first, then those that wait their turn. Each unit is as the
/// state's units have it; one whose own row hasn't come yet, as its land
/// carries it, passed. Read apart from its team's units' steps, so that a
/// land queued, started or ended reads none of them again (A246).
List<ToLand> landQueueOf(StateView state) {
  final byName = {for (final unit in state.units) unit.name: unit};
  return [
    for (final land in state.lands)
      ToLand(
        units: [
          for (final unit in land.units)
            byName[unit.name] ??
                StateUnit(
                  name: unit.name,
                  title: unit.title,
                  kind: unit.kind,
                  member: _coordinator,
                  status: UnitStatus.passed,
                  place: 0,
                ),
        ],
        checking: land.checking,
        checkingAt: land.checkingAt,
        quietSince: land.quietSince,
        queuedAt: land.queuedAt,
      ),
  ];
}

/// [unit]'s marker in Next: a feature's ring or a fix's diamond.
GlyphData _markerOf(StateUnit unit) =>
    unit.kind == StateKind.feature ? Glyphs.feature : Glyphs.fix;

/// How a review ended: it passed, it asked fixes, or the unit stopped under
/// it.
enum ReviewEnd { passed, findings, stopped }

/// One span of a unit's work on a lane (state.md, *Today and Next*): from
/// the step that starts it to the one that ends it; open, to now, while none
/// has.
@immutable
class TodaySpan {
  const TodaySpan({
    required this.unit,
    required this.lane,
    required this.work,
    required this.from,
    this.to,
    this.round = 1,
    this.outcome,
  });

  final StateUnit unit;

  /// The lane it's on, by the name of whoever did it.
  final String lane;
  final TodayWork work;
  final DateTime from;

  /// When it ended; null while it goes on.
  final DateTime? to;

  /// The unit's round it was in.
  final int round;

  /// How it ended, for a review that has.
  final ReviewEnd? outcome;

  /// Whether it's a review that passed.
  bool get passed => outcome == ReviewEnd.passed;

  /// Whether it's a review that asked fixes.
  bool get askedFixes => outcome == ReviewEnd.findings;

  TodaySpan _endingAt(DateTime at, [ReviewEnd? outcome]) => TodaySpan(
    unit: unit,
    lane: lane,
    work: work,
    from: from,
    to: at,
    round: round,
    outcome: outcome,
  );

  TodaySpan _startingAt(DateTime at) => TodaySpan(
    unit: unit,
    lane: lane,
    work: work,
    from: at,
    to: to,
    round: round,
    outcome: outcome,
  );

  // A span is what it holds, so that a lane whose spans a new state leaves
  // as they were stays as it is (A244).
  @override
  bool operator ==(Object other) =>
      other is TodaySpan &&
      other.unit == unit &&
      other.lane == lane &&
      other.work == work &&
      other.from == from &&
      other.to == to &&
      other.round == round &&
      other.outcome == outcome;

  @override
  int get hashCode => Object.hash(unit, lane, work, from, to, round, outcome);
}

/// The part of a [span] that shows on its lane, from [from] to [to]; [last]
/// for the latest of its parts, which its words under it go with.
typedef TodayPiece = ({TodaySpan span, DateTime from, DateTime to, bool last});

/// The pieces of [spans], one lane's, that show at [now]: a span begun later
/// covers those begun before it, which go on where it ends, so that a lane
/// shows one bar at a time (A91b, answer 1). A wait on you is the exception
/// both ways: another unit's bar covers it whenever either began, as its
/// builder goes on with its next while it waits, and it covers its own
/// unit's bars alone.
///
/// A span not a wait is covered only by those begun at its start or after
/// it, so only those begun before it ends are read for it (A244): what each
/// lane draws is read in the time its spans take, once each, not once for
/// each pair of them.
List<TodayPiece> piecesOf(List<TodaySpan> spans, DateTime now) {
  final sorted = [for (final (at, span) in spans.indexed) (at: at, span: span)]
    ..sort(
      (a, b) => switch (a.span.from.compareTo(b.span.from)) {
        0 => a.at.compareTo(b.at),
        final by => by,
      },
    );
  // Whether [other], at [place] in the order, covers [span], at [at].
  bool covers(TodaySpan other, int place, TodaySpan span, int at) {
    final waits = span.work == TodayWork.wait;
    final otherWaits = other.work == TodayWork.wait;
    if (other.unit.name != span.unit.name && waits != otherWaits) {
      return waits;
    }
    return place > at;
  }

  // Whether [other] cuts anything: one with no length, as a park's fix,
  // cuts nothing.
  bool cuts(TodaySpan other) => (other.to ?? now).isAfter(other.from);
  final pieces = <TodayPiece>[];
  for (final (index, (at: _, :span)) in sorted.indexed) {
    final end = span.to ?? now;
    var parts = [(span.from, end)];
    final waits = span.work == TodayWork.wait;
    for (var place = waits ? 0 : index + 1; place < sorted.length; place++) {
      final other = sorted[place].span;
      // Begun once it has ended, nothing after it cuts it.
      if (!waits && !other.from.isBefore(end)) break;
      if (place == index || !covers(other, place, span, index)) continue;
      final (cutFrom, cutTo) = (other.from, other.to ?? now);
      if (!cuts(other)) continue;
      // One that misses it leaves it as it is.
      if (!cutFrom.isBefore(end) || !cutTo.isAfter(span.from)) continue;
      parts = [
        for (final (from, to) in parts) ...[
          if (cutFrom.isAfter(from))
            (from, cutFrom.isBefore(to) ? cutFrom : to),
          if (cutTo.isBefore(to)) (cutTo.isAfter(from) ? cutTo : from, to),
        ],
      ].where((part) => part.$2.isAfter(part.$1)).toList();
    }
    // A span with no length goes wherever anything could cover it, as it
    // went once every span that could was read for it.
    if (!end.isAfter(span.from) &&
        parts.isNotEmpty &&
        sorted.indexed.any(
          (each) =>
              each.$1 != index &&
              covers(each.$2.span, each.$1, span, index) &&
              cuts(each.$2.span),
        )) {
      parts = const [];
    }
    for (final (at, (from, to)) in parts.indexed) {
      pieces.add((
        span: span,
        from: from,
        to: to,
        last: at == parts.length - 1,
      ));
    }
  }
  return pieces;
}

/// What Today and Next draws of a team's units at a time: each unit's
/// spans begun, each member's Next, the coordinator's marks, and the units'
/// colours.
@immutable
class TodayTeam {
  const TodayTeam._({
    required this.next,
    required this.inHand,
    required this.waitOnYou,
    required this._places,
    required this.marks,
    required this._colours,
    required this.byLane,
    required this._first,
    required this._units,
  });

  /// [state]'s team: what its units' steps make of it, whatever the time,
  /// so that it's read once a state (A244).
  factory TodayTeam.of(StateView state) {
    final spans = <TodaySpan>[];
    final reviews = <TodaySpan>[];
    final heldFrom = <String, UnitStatus?>{};
    for (final unit in state.units) {
      final of = _spansOf(unit);
      heldFrom[unit.name] = of.heldFrom;
      for (final span in of.spans) {
        // The coordinator gates its light units as their dones come, each
        // from its done.
        final queues =
            span.work == TodayWork.review && span.lane != _coordinator;
        (queues ? reviews : spans).add(span);
      }
    }
    // When each unit came to its reviewer: its latest done by [at], read
    // once a review, as the order they're taken in compares them again and
    // again.
    DateTime doneBy(StateUnit unit, DateTime at) => unit.steps
        .lastWhere(
          (step) => step.kind == UnitStepKind.done && !step.at.isAfter(at),
        )
        .at;
    // The reviews that wait in each reviewer's Next, and when each came.
    final waiting = <String, List<({DateTime at, StateUnit unit})>>{};
    // Each reviewer takes one review at a time, as the server hands them:
    // once free, the one that came first of those waiting, else the next
    // to come. One stopped before its turn, as a hold stops it, was never
    // reviewed, and one still waiting waits in its reviewer's Next.
    final byReviewer = <String, List<TodaySpan>>{};
    final came = Map<TodaySpan, DateTime>.identity();
    for (final review in reviews) {
      (byReviewer[review.lane] ??= []).add(review);
      came[review] = doneBy(review.unit, review.from);
    }
    for (final MapEntry(key: reviewer, value: theirs) in byReviewer.entries) {
      // In the order they start, those that start together as they're told.
      final byStart =
          [
            for (final (order, review) in theirs.indexed)
              if (review.to == null || review.to!.isAfter(review.from))
                (order: order, review: review),
          ]..sort(
            (a, b) => switch (a.review.from.compareTo(b.review.from)) {
              0 => a.order.compareTo(b.order),
              final by => by,
            },
          );
      // Those begun by the time its reviewer is free, none taken yet, the
      // one that came first first: however many wait, each is read as it
      // starts and as its turn comes, never once for each of the others.
      final begun = SplayTreeSet<({int order, TodaySpan review})>(
        (a, b) => switch (came[a.review]!.compareTo(came[b.review]!)) {
          0 => a.order.compareTo(b.order),
          final by => by,
        },
      );
      var next = 0;
      void startBy(DateTime at) {
        while (next < byStart.length &&
            !byStart[next].review.from.isAfter(at)) {
          begun.add(byStart[next++]);
        }
      }

      TodaySpan? now;
      DateTime? free;
      while (now == null) {
        if (free case final free?) {
          startBy(free);
          // Those that ended as they waited go as their turn comes.
          while (begun.isNotEmpty &&
              !(begun.first.review.to?.isAfter(free) ?? true)) {
            begun.remove(begun.first);
          }
        }
        final DateTime at;
        if (begun.isNotEmpty) {
          at = free!;
        } else {
          if (next == byStart.length) break;
          at = byStart[next].review.from;
          startBy(at);
        }
        final first = begun.first;
        begun.remove(first);
        final taken = first.review;
        spans.add(taken.from.isBefore(at) ? taken._startingAt(at) : taken);
        // Under review still: the rest wait.
        if (taken.to == null) now = taken;
        free = taken.to;
      }
      for (final review in theirs) {
        if (review.to == null && !identical(review, now)) {
          (waiting[reviewer] ??= []).add((
            at: came[review]!,
            unit: review.unit,
          ));
        }
      }
    }
    // Each builder's Next: the units it builds that wait, a held one among
    // them unless the hold took it from its review, its pass or its park,
    // as the server's queue has it; one held in its review waits in its
    // reviewer's.
    final next = <String, List<StateUnit>>{};
    for (final unit in state.units) {
      final from = heldFrom[unit.name];
      final builds = switch (unit.status) {
        UnitStatus.queued => true,
        UnitStatus.held => switch (from) {
          UnitStatus.review || UnitStatus.passed || UnitStatus.parked => false,
          _ => true,
        },
        _ => false,
      };
      if (builds) (next[unit.member] ??= []).add(unit);
      if (unit.status == UnitStatus.held && from == UnitStatus.review) {
        if (unit.reviewer case final reviewer?) {
          (waiting[reviewer] ??= []).add((
            at: doneBy(unit, unit.steps.last.at),
            unit: unit,
          ));
        }
      }
    }
    for (final units in next.values) {
      units.sort((a, b) => a.place.compareTo(b.place));
    }
    for (final MapEntry(key: reviewer, value: theirs) in waiting.entries) {
      theirs.sort((a, b) => a.at.compareTo(b.at));
      (next[reviewer] ??= []).addAll([
        for (final (at: _, :unit) in theirs) unit,
      ]);
    }
    final places = <String, String>{
      for (final MapEntry(key: member, value: units) in next.entries)
        for (final (at, unit) in units.indexed)
          unit.name: _placeWords(member, at, at > 0 ? units[at - 1] : null),
    };
    // What each member has in hand, in its order: what it builds, fixes or
    // reviews now, and what it built that's parked.
    final inHand = <String, List<StateUnit>>{};
    void take(String member, StateUnit unit) {
      final theirs = inHand[member] ??= [];
      if (!theirs.any((each) => each.name == unit.name)) theirs.add(unit);
    }

    for (final span in spans) {
      if (span.to == null && span.work != TodayWork.wait) {
        take(span.lane, span.unit);
      }
    }
    for (final unit in state.units) {
      if (unit.status == UnitStatus.parked) take(unit.member, unit);
    }
    for (final units in inHand.values) {
      units.sort((a, b) => a.place.compareTo(b.place));
    }
    final waitOnYou = {
      for (final span in spans)
        if (span.to == null && span.work == TodayWork.wait) span.unit.name,
      for (final unit in state.units)
        if (unit.status == UnitStatus.parked) unit.name,
    };
    final marks = [
      for (final unit in state.units)
        for (final step in unit.steps)
          ?switch (step.kind) {
            UnitStepKind.landed => TodayMark(
              at: step.at,
              unit: unit,
              glyph: unit.kind == StateKind.feature
                  ? Glyphs.featureDone
                  : Glyphs.fixDone,
              landed: true,
              label: '${unit.title} ${unit.reports ? 'reported' : 'landed'}',
            ),
            UnitStepKind.done when step.round >= 2 && unit.reviewer != null =>
              TodayMark(
                at: step.at,
                unit: unit,
                glyph: unit.kind == StateKind.feature
                    ? Glyphs.feature
                    : Glyphs.fix,
                label: 'To re-review',
              ),
            UnitStepKind.moved => TodayMark(
              at: step.at,
              unit: unit,
              glyph: unit.kind == StateKind.feature
                  ? Glyphs.feature
                  : Glyphs.fix,
              label: 'Handed over',
            ),
            _ => null,
          },
      // Only a release's mark is the routine's, at its fact's time.
      for (final fact in state.facts)
        if ((fact.title ?? '').toLowerCase().startsWith('released'))
          for (final line in fact.lines)
            TodayMark(
              at: line.at,
              glyph: Glyphs.flag,
              label: switch (line.text.trim().split(' ').first) {
                '' => 'Released',
                final version => '$version released',
              },
            ),
    ];
    final begun = {for (final span in spans) span.unit.name};
    // A unit with a bar has a step: its first gives its colour's turn.
    final firsts = {
      for (final unit in state.units)
        if (begun.contains(unit.name)) unit.name: unit.steps.first.at,
    };
    final coloured =
        [
          for (final (at, unit) in state.units.indexed)
            if (begun.contains(unit.name)) (at: at, unit: unit),
        ]..sort(
          (a, b) =>
              switch (firsts[a.unit.name]!.compareTo(firsts[b.unit.name]!)) {
                0 => a.at.compareTo(b.at),
                final by => by,
              },
        );
    DateTime? first;
    for (final at in [
      for (final unit in state.units)
        for (final step in unit.steps) step.at,
      for (final mark in marks) mark.at,
      ?state.closedAt,
      ?state.earlier?.since,
    ]) {
      if (first == null || at.isBefore(first)) first = at;
    }
    final byLane = <String, List<TodaySpan>>{};
    for (final span in spans) {
      (byLane[span.lane] ??= []).add(span);
    }
    return TodayTeam._(
      next: next,
      inHand: inHand,
      waitOnYou: waitOnYou,
      places: places,
      marks: marks,
      colours: {
        for (final (at, (at: _, :unit)) in coloured.indexed) unit.name: at,
      },
      byLane: byLane,
      first: first,
      units: {for (final unit in state.units) unit.name: unit},
    );
  }

  /// The team's units by their names.
  final Map<String, StateUnit> _units;

  /// [unit] where it stands now, as its team's state tells it, whatever
  /// build its bar, block, mark or list was drawn in: a card shows it so,
  /// held, passed or landed as the state last said (state.md, *Today and
  /// Next*); [unit] itself once the state no longer holds it.
  StateUnit nowOf(StateUnit unit) => _units[unit.name] ?? unit;

  /// The spans begun, a review's from when its reviewer took it, by the
  /// name of the lane each is on, in their order.
  final Map<String, List<TodaySpan>> byLane;

  /// Each member's Next by its name: the units it builds that wait, in its
  /// order, then the reviews that wait for it, held ones too, in the order
  /// they came.
  final Map<String, List<StateUnit>> next;

  /// Each member's units in hand by its name, in its order: what it builds,
  /// fixes or reviews now, and what it built that's parked.
  final Map<String, List<StateUnit>> inHand;

  /// The names of the units that wait on you: an ask that blocks them has
  /// no answer yet, or they're parked.
  final Set<String> waitOnYou;

  /// Where each unit stands in its member's Next, by its name.
  final Map<String, String> _places;

  /// Where [unit] stands in its member's order while it waits in its Next,
  /// as `Second in the implementer's order, after Batch retries`; null
  /// while it doesn't wait there.
  String? placeOf(StateUnit unit) => _places[unit.name];

  /// The coordinator's marks: landings, releases and hand-overs.
  final List<TodayMark> marks;

  /// Each unit with a bar's place in the order they first appeared, by its
  /// name, which gives each its colour from a server before S924.
  final Map<String, int> _colours;

  /// The units' earliest step or mark, those the state left out among them,
  /// or when you last closed the panel where that's earlier; null for none.
  final DateTime? _first;

  /// How far back the wheel goes at [now]: the units' earliest step, or
  /// when you last closed the panel where that's earlier, so the dashed line
  /// is always in reach; a week back at the most, and now for none.
  DateTime earliestAt(DateTime now) {
    final week = now.subtract(TodayAndNext._kept);
    final first = _first;
    if (first == null || first.isAfter(now)) return now;
    return first.isBefore(week) ? week : first;
  }

  /// [unit]'s colour, the same for its whole life ([StateUnit.turn]): the
  /// drawing's hues, in the order the team's units were added, again from the
  /// first after the fourth.
  Color colourOf(StateUnit unit, Palette palette) {
    final at = unit.turn ?? _colours[unit.name] ?? 0;
    final (hue, share) = switch (at % 4) {
      0 => (palette.kind1, .32),
      1 => (palette.kind2, .32),
      2 => (palette.kind3, .30),
      _ => (palette.kind4, .34),
    };
    return Color.lerp(palette.page, hue, share)!;
  }

  /// [unit]'s spans from its steps: built from a start to its done, reviewed
  /// from a done to its findings or its pass, by its reviewer of the time
  /// or, a light unit's, its coordinator, fixed from findings to the next
  /// done and from a parked unit's release for another fix, a wait on you
  /// from an ask that blocks to its answer and, on its builder's lane, from
  /// a park to its release, its drop or its land. A pass ends the work and an
  /// ask not answered too, of a unit read by mail as it was worked on (S1031).
  /// A hold ends the work, the review or the park it takes, which goes on from
  /// its release;
  /// `heldFrom` is where a hold not released yet took it from, as the
  /// server keeps it. A move of its review (S395) leaves its builder's work
  /// as it is, and a review waiting then goes on its new reviewer's lane
  /// from the move, none on its old one's, which never took it.
  static ({List<TodaySpan> spans, UnitStatus? heldFrom}) _spansOf(
    StateUnit unit,
  ) {
    final spans = <TodaySpan>[];
    TodaySpan? work;
    TodaySpan? review;
    TodaySpan? wait;
    // Where it stands as its steps go, where a hold took it from while one
    // is on, and the work or review the hold took, if any.
    var stands = UnitStatus.queued;
    UnitStatus? heldFrom;
    TodayWork? heldWork;
    var builder = unit.member;
    // Its reviewer as its steps go: the one its first review move moved it
    // from, till then.
    var reviewer =
        unit.steps.map((step) => step.reviewMove).nonNulls.firstOrNull?.from ??
        unit.reviewer ??
        _coordinator;
    void endWork(DateTime at) {
      if (work case final open?) spans.add(open._endingAt(at));
      work = null;
    }

    void endReview(DateTime at, ReviewEnd outcome) {
      if (review case final open?) spans.add(open._endingAt(at, outcome));
      review = null;
    }

    void endWait(DateTime at) {
      if (wait case final open?) spans.add(open._endingAt(at));
      wait = null;
    }

    TodaySpan parkedAt(DateTime at, int round) => TodaySpan(
      unit: unit,
      lane: builder,
      work: TodayWork.wait,
      from: at,
      round: round,
    );

    for (final (index, step) in unit.steps.indexed) {
      final at = step.at;
      switch (step.kind) {
        case UnitStepKind.started:
          endWork(at);
          builder = step.by;
          work = TodaySpan(
            unit: unit,
            lane: builder,
            work: TodayWork.build,
            from: at,
            round: step.round,
          );
          stands = UnitStatus.working;
        case UnitStepKind.done:
          endWork(at);
          endReview(at, ReviewEnd.stopped);
          review = TodaySpan(
            unit: unit,
            lane: reviewer,
            work: TodayWork.review,
            from: at,
            round: step.round,
          );
          stands = UnitStatus.review;
        case UnitStepKind.findings:
          endReview(at, ReviewEnd.findings);
          endWork(at);
          work = TodaySpan(
            unit: unit,
            lane: builder,
            work: TodayWork.fix,
            from: at,
            round: step.round,
          );
          stands = UnitStatus.fixing;
        // Passed to go in with others (S1031), it may come from its
        // builder's hand or a hold, whose work ends there, and what it asked
        // waits on you no longer, as on the server.
        case UnitStepKind.passed:
          endWork(at);
          endReview(at, ReviewEnd.passed);
          endWait(at);
          stands = UnitStatus.passed;
          heldFrom = null;
          heldWork = null;
        // Parked, it waits on you on its builder's lane until its release.
        case UnitStepKind.parked:
          endWork(at);
          endWait(at);
          wait = parkedAt(at, step.round);
          stands = UnitStatus.parked;
        case UnitStepKind.blocked:
          endWait(at);
          wait = TodaySpan(
            unit: unit,
            lane: step.by,
            work: TodayWork.wait,
            from: at,
          );
        case UnitStepKind.answered:
          endWait(at);
        // Held, a parked unit waits on you no longer, as it reads Held.
        case UnitStepKind.held:
          heldFrom = stands;
          heldWork = review != null ? TodayWork.review : work?.work;
          endWork(at);
          endReview(at, ReviewEnd.stopped);
          if (stands == UnitStatus.parked) endWait(at);
          stands = UnitStatus.held;
        // A held unit released goes on where it was held.
        case UnitStepKind.released when heldFrom != null:
          stands = heldFrom;
          if (heldFrom == UnitStatus.parked) {
            wait = parkedAt(at, step.round);
          } else if (heldWork == TodayWork.review) {
            review = TodaySpan(
              unit: unit,
              lane: reviewer,
              work: TodayWork.review,
              from: at,
              round: step.round,
            );
          } else if (heldWork case final kind?) {
            work = TodaySpan(
              unit: unit,
              lane: builder,
              work: kind,
              from: at,
              round: step.round,
            );
          }
          heldFrom = null;
          heldWork = null;
        // A parked unit released goes back to its builder for another fix,
        // unless its repeat is kept as a flag, which passes it at once.
        case UnitStepKind.released when stands == UnitStatus.parked:
          endWait(at);
          final next = unit.steps.elementAtOrNull(index + 1);
          if (next?.kind != UnitStepKind.passed) {
            work = TodaySpan(
              unit: unit,
              lane: builder,
              work: TodayWork.fix,
              from: at,
              round: step.round,
            );
            stands = UnitStatus.fixing;
          }
        // Its review moved to another reviewer, as it waited, never taken
        // by the one before: it goes on that one's lane from the move, its
        // builder's work goes on.
        case UnitStepKind.moved when step.reviewMove != null:
          final waiting = review;
          review = null;
          reviewer = step.reviewMove!.to;
          if (waiting != null) {
            review = TodaySpan(
              unit: unit,
              lane: reviewer,
              work: TodayWork.review,
              from: at,
              round: waiting.round,
            );
          }
        case UnitStepKind.moved:
          endWork(at);
          heldWork = null;
        // Over, it leaves its hold too, as the server clears it.
        case UnitStepKind.dropped || UnitStepKind.landed:
          endWork(at);
          endReview(at, ReviewEnd.stopped);
          endWait(at);
          stands = step.kind == UnitStepKind.dropped
              ? UnitStatus.dropped
              : UnitStatus.landed;
          heldFrom = null;
          heldWork = null;
        case _:
          break;
      }
    }
    return (spans: [...spans, ?work, ?review, ?wait], heldFrom: heldFrom);
  }
}

/// A mark on the coordinator's lane: a unit landed or reported, handed over
/// or back to its review, or a release, the routine's.
@immutable
class TodayMark {
  const TodayMark({
    required this.at,
    this.unit,
    required this.glyph,
    this.landed = false,
    required this.label,
  });

  final DateTime at;

  /// The unit it marks; null for a release.
  final StateUnit? unit;
  final GlyphData glyph;

  /// Whether it marks a landing, or a report (S794), in the positive's
  /// colour.
  final bool landed;
  final String label;

  @override
  bool operator ==(Object other) =>
      other is TodayMark &&
      other.at == at &&
      other.unit == unit &&
      other.glyph == glyph &&
      other.landed == landed &&
      other.label == label;

  @override
  int get hashCode => Object.hash(at, unit, glyph, landed, label);
}

/// Where [unit] stands, as its marker draws it.
Stand _standOf(StateUnit unit) => switch (unit) {
  StateUnit(underWay: true) => Stand.on,
  StateUnit(status: UnitStatus.landed) => Stand.done,
  _ => Stand.next,
};

/// Where [unit] stands, in a few words (A91b, its card): `Up next`, `Under
/// way since 18:12`, `In review`, `Fixing round 2's findings`, `Passed, to
/// land`, or `Passed · goes in with the seventh part` for one that waits to
/// land with others (S1031), `Parked, waits on you`, `Held`, `Landed at 17:30`,
/// or `Reported at 17:30` for one whose result is a report (S794), `Dropped`.
String unitStatusWords(StateUnit unit, DateTime now, Hours hours) {
  UnitStep? last(UnitStepKind kind) =>
      unit.steps.where((step) => step.kind == kind).lastOrNull;
  final findings = last(UnitStepKind.findings);
  return switch (unit.status) {
    UnitStatus.queued => 'Up next',
    UnitStatus.working => switch (unit.startedAt) {
      final at? => 'Under way since ${lineTimeLabel(at, now, hours)}',
      null => 'Under way',
    },
    UnitStatus.review => 'In review',
    UnitStatus.fixing => switch (findings) {
      final step? when step.round > 0 =>
        "Fixing round ${step.round}'s findings",
      _ => 'Fixing its findings',
    },
    UnitStatus.passed => switch (unit.goesInWith) {
      final others? => 'Passed · goes in with $others',
      null => 'Passed, to land',
    },
    UnitStatus.parked => 'Parked, waits on you',
    UnitStatus.held => 'Held',
    UnitStatus.landed => [
      unit.reports ? 'Reported' : 'Landed',
      if (last(UnitStepKind.landed) case final step?)
        'at ${lineTimeLabel(step.at, now, hours)}',
    ].join(' '),
    UnitStatus.dropped => 'Dropped',
    UnitStatus.other => '',
  };
}

/// A unit's card, as a rest on its bar, its block or its mark shows it
/// (design page 8's `.qcard`): its marker and its title whole, wrapped over
/// as many lines as it takes, where it stands and its kind, and its place
/// in its member's order while it waits there. It keeps its width and
/// grows down, or opens over what it's of where there's no room under it
/// (L166). As the phone's sheet, its words are at the phone's sizes, and
/// its own steps in its item's [history] follow them, then its item by its
/// title, which opens the item's whole history in the sheet, every unit's
/// steps, ‹ and Back coming back (state-r3/p3 A; A225); a click opens the
/// item's on the desktop. A unit with a patch not landed has Review at its
/// foot ([onReview]; A117), opening its row in its team's review.
class UnitCard extends HookWidget {
  const UnitCard({
    super.key,
    required this.unit,
    required this.place,
    required this.now,
    this.history,
    this.onReview,
  });

  final StateUnit unit;

  /// Its place in its member's order, while it waits there.
  final String? place;
  final DateTime now;

  /// Its item, in its chat's state, whose history shows in it, where it
  /// shows.
  final ({ChatId chat, StateBlock block})? history;

  /// Opens its row in its team's review; null for a unit with nothing to
  /// review ([reviewsUnit]).
  final VoidCallback? onReview;

  /// Its width, as the page draws it.
  static const width = 244.0;

  /// The room between its marker and its title.
  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final sheet = Popover.inSheet(context);
    final stands = unitStatusWords(unit, now, hours);
    final history = this.history;
    final kind = unit.kind == StateKind.feature ? 'a feature' : 'a fix';
    final itemOpen = useState(false);
    final titleStyle = TextStyle(
      fontSize: sheet ? SheetSizes.words : FontSizes.s,
      fontWeight: sheet ? FontWeight.w600 : FontWeight.w500,
      color: palette.ink,
    );
    final unitView = [
      // The title whole, over as many lines as it takes: it's where a bar
      // cut short can be read (L166).
      _CardTitle(
        marker: StateMarker(kind: unit.kind, stand: _standOf(unit)),
        title: unit.title,
        style: titleStyle,
      ),
      // Where it stands, then its kind: "Up next · a feature".
      Text(
        stands.isEmpty ? kind : '$stands · $kind',
        style: TextStyle(
          fontSize: sheet ? 13.5 : FontSizes.s,
          color: palette.ink3,
        ),
      ),
      if (place case final place?)
        Text(
          place,
          style: TextStyle(
            fontSize: sheet ? 13 : FontSizes.xs,
            color: palette.ink3,
          ),
        ),
      // Its own steps, never its siblings', then its item, whose whole
      // history its title opens (page 47's hist, A).
      if (history case (:final chat, :final block)) ...[
        // Its item's row follows its last step at page 47's room, its
        // steps' 6.5 px and the row's 4 (`.itl`, `.iall`), the panel's gap
        // and a little more.
        ItemHistory(
          chat: chat,
          block: block,
          unit: unit.name,
          now: now,
          titleAt: StateMarker.size + _gap,
          end: 2,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Button(
            label: block.title ?? block.name,
            after: Glyphs.chevronRight,
            look: ButtonLook.ghost,
            onPressed: () => itemOpen.value = true,
          ),
        ),
      ],
      if (onReview case final onReview?)
        Align(
          alignment: Alignment.centerLeft,
          child: Button(
            label: 'Review',
            look: ButtonLook.ghost,
            small: !sheet,
            glyph: Glyphs.review,
            onPressed: () {
              _CardCloses.of(context)?.call();
              onReview();
            },
          ),
        ),
    ];
    if (history == null) return PopPanel(width: width, children: unitView);
    final (:chat, :block) = history;
    Widget view(Object key, List<Widget> parts) => Column(
      key: ValueKey(key),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PopPanel.gap,
      children: parts,
    );
    // Its item opens as another view in the unit's place, rising from
    // below, and ‹ or Back brings the unit's back from above, as Machine's
    // project does (motion.md).
    return PopPanel(
      width: width,
      children: [
        ViewSwap(
          rise: itemOpen.value ? viewRise : -viewRise,
          expand: false,
          child: itemOpen.value
              ? view(#item, [
                  _CardTitle(
                    onBack: () => itemOpen.value = false,
                    marker: StateMarker(kind: block.kind, stand: block.stand),
                    title: block.title ?? block.name,
                    style: titleStyle,
                  ),
                  ItemHistory(
                    chat: chat,
                    block: block,
                    now: now,
                    titleAt: _CardTitle.titleAt(back: true),
                  ),
                ])
              : view(#unit, unitView),
        ),
      ],
    );
  }
}

/// A card's title (design page 8's `.qcard`): its [marker], then its
/// [title] whole, over as many lines as it takes, in [style], after ‹ when
/// it goes back ([onBack]), as a unit's item's in its sheet does. What
/// leads it stands level with its first line.
class _CardTitle extends StatelessWidget {
  const _CardTitle({
    required this.marker,
    required this.title,
    required this.style,
    this.onBack,
  });

  final Widget marker;
  final String title;
  final TextStyle style;
  final VoidCallback? onBack;

  /// The room between its parts.
  static const _gap = UnitCard._gap;

  /// How tall ‹ is.
  static final _back = IconButtonGhost.sideOf(small: true);

  /// Where its title starts, from its left, after ‹ when it has one
  /// ([back]).
  static double titleAt({bool back = false}) =>
      (back ? _back + _gap : 0) + StateMarker.size + _gap;

  @override
  Widget build(BuildContext context) {
    final line = _lineOf(context, style);
    final onBack = this.onBack;
    // The middle of its first line, which what leads it stands on.
    final middle =
        [line, StateMarker.size, if (onBack != null) _back].reduce(math.max) /
        2;
    Widget level(double height, Widget child) => Padding(
      padding: EdgeInsets.only(top: middle - height / 2),
      child: child,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _gap,
      children: [
        if (onBack != null) level(_back, PanelBack(onPressed: onBack)),
        level(StateMarker.size, marker),
        Expanded(
          child: level(line, RouteTitle(child: Text(title, style: style))),
        ),
      ],
    );
  }
}

/// What closes the card [child] is, where it floats: its Review closes it
/// as it opens the review (A117).
class _CardCloses extends InheritedWidget {
  const _CardCloses({required this.close, required super.child});

  final VoidCallback close;

  static VoidCallback? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CardCloses>()?.close;

  @override
  bool updateShouldNotify(_CardCloses oldWidget) => oldWidget.close != close;
}

/// Whether [unit] has something to review in its team's review (S131): a
/// patch handed in, its done, never a report alone (S794), and not landed or
/// dropped.
bool reviewsUnit(StateUnit unit) =>
    !unit.reports &&
    unit.status != UnitStatus.landed &&
    unit.status != UnitStatus.dropped &&
    unit.steps.any((step) => step.kind == UnitStepKind.done);

/// [child], something of [unit]'s on Today and Next: a rest on it shows
/// its [card], and a click opens it ([onOpen]); [opensCard], as a row of
/// Next alone, a click opens its card instead (state-r3/p2 A). On the
/// phone a tap opens its card as the phone's sheet, and tells [onOpen] too,
/// taking a finger's touch around it.
Widget _ofUnit({
  required StateUnit unit,
  required Widget Function(StateUnit unit) card,
  required ValueChanged<StateUnit> onOpen,
  bool opensCard = false,
  required Widget child,
}) => _unitCard(
  unit: () => unit,
  card: card,
  hover: !opensCard,
  anchor: (context, toggle) {
    final sheet = FormFactor.of(context) == FormFactor.phone;
    return TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Unselected(
          joins: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (sheet || opensCard) toggle();
              if (sheet || !opensCard) onOpen(unit);
            },
            child: child,
          ),
        ),
      ),
    );
  },
);

/// A unit's card on Today and Next, floating from what [anchor] builds, as
/// the phone's sheet on the phone: [unit]'s as it opens, by [card]. A rest
/// on what [anchor] builds opens it where it [hover]s, and [asks] from
/// elsewhere.
Widget _unitCard({
  required StateUnit Function() unit,
  required Widget Function(StateUnit unit) card,
  bool hover = false,
  PopoverAsks? asks,
  required Widget Function(BuildContext context, VoidCallback toggle) anchor,
}) => Popover(
  hover: hover,
  asks: asks,
  anchor: anchor,
  // Its Review closes it as it opens the review (A117).
  panel: (context, close) => _CardCloses(close: close, child: card(unit())),
);

/// The bar and its words under it for [piece], as the day lays them out
/// ([_OnDay]): a bar that ended says its words only with [allWords], for
/// the room. The bar is built again only as what it draws changes, or as
/// the day's edge cuts it otherwise (A244), and its card and its click
/// reach [card] and [onOpen] as they stand.
List<Widget> _pieceViews(
  _Shown piece, {
  required bool allWords,
  required Widget Function(StateUnit unit) card,
  required ValueChanged<StateUnit> onOpen,
}) {
  final span = piece.span;
  final colour = piece.colour;
  // It goes on at now: its span hasn't ended, and nothing covers it since.
  final open = piece.to == null;
  final live = open && span.work != TodayWork.wait;
  final under = !piece.last
      ? null
      : switch (span.work) {
          TodayWork.wait when open => 'waits on you',
          TodayWork.review when open =>
            span.round >= 2 ? 're-review' : 'review',
          TodayWork.review when span.askedFixes && allWords =>
            'asked for fixes',
          _ => null,
        };
  final which = (span.unit.name, span.work, span.round, piece.from);
  return [
    _At(
      key: ValueKey((_Role.bar, which)),
      role: _Role.bar,
      from: piece.from,
      to: piece.to,
      top: TodayBar.top,
      // What a rest or a click on it does stays as the day's edge cuts it:
      // only the bar is built again.
      child: _Keeps(
        value: (span.unit, span.work, span.outcome, colour, live),
        builder: (_) => _ofUnit(
          unit: span.unit,
          card: card,
          onOpen: onOpen,
          child: _CutBar(
            value: (span.unit, span.work, span.outcome, colour, live),
            builder: (context, look) => TodayBar(
              span: span,
              colour: colour,
              live: live,
              cutStart: look.start,
              cutEnd: look.end,
            ),
          ),
        ),
      ),
    ),
    if (under != null)
      _At(
        key: ValueKey((_Role.barWords, which)),
        role: _Role.barWords,
        from: piece.from,
        to: piece.to,
        top: 28,
        atEnd: open,
        child: _Keeps(
          value: (under, span.work == TodayWork.wait),
          builder: (context) {
            final palette = Palette.of(context);
            final waits = span.work == TodayWork.wait;
            return Text(
              under,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: _small,
                color: waits ? palette.ink : palette.ink3,
                fontWeight: waits ? FontWeight.w500 : FontWeight.w400,
              ),
            );
          },
        ),
      ),
  ];
}

/// A bar on a lane (the page's `.bar`): a unit built, reviewed or fixed,
/// in its colour, its title in it, or ✓ for a review that passed; while it
/// goes on, a ring of ink around it; a wait on you, hatched in the accent.
/// Cut at the day's edge, its corners there are square.
class TodayBar extends StatelessWidget {
  const TodayBar({
    super.key,
    required this.span,
    required this.colour,
    required this.live,
    required this.cutStart,
    required this.cutEnd,
  });

  final TodaySpan span;
  final Color colour;

  /// Whether it goes on at now.
  final bool live;

  /// Whether the day's edges cut it at its start, or at its end.
  final bool cutStart;
  final bool cutEnd;

  /// The width a bar shows its title in at the least, ending in … when it
  /// has less room; narrower, only words that fit whole show.
  static const titleLeast = 44.0;

  /// How tall it stands on its lane.
  static const height = 20.0;

  /// How far down its lane it stands.
  static const top = 6.0;

  /// The room at its title's sides.
  static const _sides = 5.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // A bar with its title in it, a control, its corner its height's
    // (look.md, *Corners*), square where the day's edge cuts it.
    const corner = Radius.circular(height * Radii.ofHeight);
    final radius = BorderRadius.horizontal(
      left: cutStart ? Radius.zero : corner,
      right: cutEnd ? Radius.zero : corner,
    );
    if (span.work == TodayWork.wait) {
      return CustomPaint(
        painter: _Hatch(
          stripe: palette.accentSoft,
          ring: palette.accent,
          radius: radius,
          gap: 10,
        ),
        child: const SizedBox.expand(),
      );
    }
    final words = switch (span.work) {
      TodayWork.review => span.passed ? '✓' : '',
      _ => span.unit.title,
    };
    final style = TextStyle(
      fontSize: _type,
      fontWeight: FontWeight.w500,
      height: 20 / _type,
      color: palette.ink,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: _sides),
      decoration: BoxDecoration(color: colour, borderRadius: radius),
      foregroundDecoration: live
          ? BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: palette.ink2, width: 1.5),
            )
          : null,
      alignment: Alignment.centerLeft,
      child: switch (words) {
        '' => null,
        _ => _Title(
          ellipsisFrom: titleLeast - 2 * _sides,
          child: Text(words, maxLines: 1, softWrap: false, style: style),
        ),
      },
    );
  }
}

/// A wait on you, hatched in the accent's soft colour at 135°, a stripe
/// every [gap] px, with the accent's ring inside its edge.
class _Hatch extends CustomPainter {
  const _Hatch({
    required this.stripe,
    required this.ring,
    required this.radius,
    required this.gap,
  });

  final Color stripe;
  final Color ring;
  final BorderRadius radius;
  final double gap;

  /// How thick its ring is.
  static const ringWidth = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = radius.toRRect(Offset.zero & size);
    canvas
      ..save()
      ..clipRRect(shape);
    final stripes = Paint()
      ..color = stripe
      ..strokeWidth = gap / 2;
    // Along 135°, a stripe a [gap]: across, √2 of it apart.
    final step = gap * math.sqrt2;
    for (var x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        stripes,
      );
    }
    canvas.restore();
    canvas.drawRRect(
      shape.deflate(ringWidth / 2),
      Paint()
        ..color = ring
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringWidth,
    );
  }

  @override
  bool shouldRepaint(_Hatch old) =>
      old.stripe != stripe ||
      old.ring != ring ||
      old.radius != radius ||
      old.gap != gap;
}

/// A mark on the coordinator's lane (the page's `.mark`), the [order]th of
/// them: a ring on the page, its glyph in it, and its words under it,
/// where the day finds them room ([_OnDay]). A rest on a unit's ring shows
/// its card, and on a release's, its words in a tip, which a tap shows on
/// the phone. Each is built again only as what it shows changes (A244).
List<Widget> _markViews(
  TodayMark mark, {
  required int order,
  required Widget Function(StateUnit unit) card,
  required ValueChanged<StateUnit> onOpen,
}) {
  final which = (mark.unit?.name, mark.at, mark.label);
  return [
    _At(
      key: ValueKey((_Role.mark, which)),
      role: _Role.mark,
      from: mark.at,
      top: 5,
      child: _Keeps(
        value: (mark.unit, mark.glyph, mark.landed),
        builder: (_) => switch (mark.unit) {
          final unit? => _ofUnit(
            unit: unit,
            card: card,
            onOpen: onOpen,
            child: TodayMarkView(mark: mark),
          ),
          // A release has no card: a rest on it says its words, whether
          // they show under it or gave way to a later mark's, and on the
          // phone a tap does (A186).
          null => Tip(
            tip: mark.label,
            onPhoneTap: true,
            child: TodayMarkView(mark: mark),
          ),
        },
      ),
    ),
    _At(
      key: ValueKey((_Role.markWords, which)),
      role: _Role.markWords,
      from: mark.at,
      top: 25,
      order: order,
      child: _Keeps(
        value: mark.label,
        builder: (context) {
          final palette = Palette.of(context);
          return IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              color: palette.page,
              child: Text(
                mark.label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(fontSize: _small, color: palette.ink3),
              ),
            ),
          );
        },
      ),
    ),
  ];
}

/// A mark's ring and its glyph.
class TodayMarkView extends StatelessWidget {
  const TodayMarkView({super.key, required this.mark});

  final TodayMark mark;

  static const size = 18.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.page,
        shape: BoxShape.circle,
        border: Border.all(color: palette.line2),
      ),
      child: Glyph(
        mark.glyph,
        size: 11,
        color: mark.landed ? palette.positive : palette.ink2,
      ),
    );
  }
}

/// The dashed line where you last closed the panel (the page's `.rdl`).
class ReadLine extends StatelessWidget {
  const ReadLine({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Dashes(Palette.of(context).ink4),
    child: const SizedBox(width: 1, height: double.infinity),
  );
}

/// A dashed line down the middle of its box.
class _Dashes extends CustomPainter {
  const _Dashes(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colour
      ..strokeWidth = 1;
    final x = size.width / 2;
    for (var y = 0.0; y < size.height; y += 6) {
      canvas.drawLine(
        Offset(x, y),
        Offset(x, math.min(y + 3, size.height)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.colour != colour;
}

/// A lane's head (the page's `.lh`): its [_LaneFace], between its lines,
/// in the lane's [band], [height] tall.
class _LaneHead extends StatelessWidget {
  const _LaneHead({
    required this.name,
    required this.chat,
    required this.named,
    required this.height,
    required this.band,
    required this.last,
  });

  final String name;
  final ChatId chat;
  final bool named;
  final double height;
  final double band;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    padding: EdgeInsets.only(bottom: height - band),
    decoration: _laneEdges(Palette.of(context), last: last),
    child: _LaneFace(name: name, chat: chat, named: named),
  );
}

/// Whose a lane is: its agent's avatar, and its name beside it where the
/// lanes are [named], a member's by its name in its team, [name], and the
/// coordinator's by its chat's name, as the app names it everywhere
/// ([Chat.agentName]; L539), cut in its middle where it doesn't fit; upright
/// on the phone, its face alone (design page 8's round 2, `.tgp .lh`).
class _LaneFace extends ConsumerWidget {
  const _LaneFace({
    required this.name,
    required this.chat,
    required this.named,
    this.after,
    this.face = _LaneAvatar.lane,
    this.apart = gap,
    this.weight = FontWeight.w500,
  });

  /// Its lane's name, as its steps carry it: a member's name in its team,
  /// or the coordinator's lane's key, whose chat's name it shows instead
  /// while the window has it.
  final String name;

  /// Its agent's chat; it shows no avatar while the window doesn't have
  /// it.
  final ChatId chat;
  final bool named;

  /// What follows its name, as how many it has queued over its rows in
  /// Next alone.
  final Widget? after;

  /// Its face's size, the room after it and its name's weight: a lane's,
  /// or a queue's head's in Next alone (page 47's `.nq .qh`).
  final double face;
  final double apart;
  final FontWeight weight;

  /// The room after a lane's face, and its name's words but for their ink
  /// and weight.
  static const gap = 7.0;
  static const nameStyle = TextStyle(
    fontSize: FontSizes.s,
    fontWeight: FontWeight.w500,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // Whether the window has its chat: what the chat says shows in its
    // avatar alone, which reads it itself (A244).
    final has = ref.watch(
      chatsProvider.select(
        (chats) => chats.value?.any((each) => each.id == chat) ?? false,
      ),
    );
    // The coordinator's lane by its chat's name, a member's by the name its
    // steps carry, its name in its team.
    final shown = named && name == _coordinator
        ? ref.watch(
                chatsProvider.select(
                  (chats) => chats.value
                      ?.where((each) => each.id == chat)
                      .firstOrNull
                      ?.agentName,
                ),
              ) ??
              name
        : name;
    return Row(
      spacing: apart,
      children: [
        // Apart from the lane: it steps while its agent works and builds
        // again as its chat changes, Today and Next standing as it was.
        if (has)
          Apart(
            size: Size.square(face),
            child: _LaneAvatar(chat: chat, size: face),
          ),
        // Cut in its middle where it doesn't fit, so that names that
        // differ at their end read apart (A186).
        if (named)
          Flexible(
            child: MiddleCut(
              shown,
              style: nameStyle.copyWith(color: palette.ink, fontWeight: weight),
            ),
          ),
        ?after,
      ],
    );
  }
}

/// A lane's agent's avatar, built again as its [chat] changes, the rest of
/// its lane's head as it was.
class _LaneAvatar extends ConsumerWidget {
  const _LaneAvatar({required this.chat, required this.size});

  final ChatId chat;

  /// How large it is.
  final double size;

  /// How large a lane's is.
  static const lane = 24.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == this.chat).firstOrNull,
      ),
    );
    if (chat == null) return const SizedBox.shrink();
    return ChatAvatar(
      chat: chat,
      size: size,
      dot: false,
      ring: Palette.of(context).page,
    );
  }
}

/// A lane's lines: one over it, and one under the last.
BoxDecoration _laneEdges(Palette palette, {required bool last, Color? left}) =>
    BoxDecoration(
      border: Border(
        top: BorderSide(color: palette.line),
        bottom: last ? BorderSide(color: palette.line) : BorderSide.none,
        left: left == null
            ? BorderSide.none
            : BorderSide(color: left, width: 1.5),
      ),
    );

/// A lane's day (the page's `.lb`): its gridlines at the axis's hours, and
/// what's on it, cut at its edges, laid out where [frame] shows them.
class _LaneDay extends StatelessWidget {
  const _LaneDay({
    super.key,
    required this.height,
    required this.grown,
    required this.last,
    required this.day,
    required this.allWords,
    required this.children,
  });

  /// Its height: its gridlines run all of it, what's on it in its band,
  /// [grown] times as tall as it's drawn ([_Look.grown]).
  final double height;
  final double grown;
  final bool last;
  final _Day day;
  final bool allWords;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      height: height,
      decoration: _laneEdges(palette, last: last),
      child: ClipRect(
        child: CustomPaint(
          painter: _Gridlines(day, palette.line),
          child: Padding(
            padding: EdgeInsets.only(
              bottom: height - TodayAndNext.lane * grown,
            ),
            child: _OnDay(
              day: day,
              allWords: allWords,
              grown: grown,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

/// A lane's gridlines at the axis's hours, painted again at each frame of
/// the day's glide.
class _Gridlines extends CustomPainter {
  _Gridlines(this.day, this.colour) : super(repaint: day);

  final _Day day;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = colour;
    final (:start, :end, :span) = day.frame.edges;
    for (final tick in _ticks(start, end, span, size.width)) {
      final x = _DayFrame.xIn(tick, start, span, size.width);
      canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_Gridlines old) => old.day != day || old.colour != colour;
}

/// Where the day sits in the days the wheel goes back through (the page's
/// `.sb`): a thumb as long as it is of them, none while it shows them all,
/// painted again at each frame of the day's glide.
class _Thumb extends CustomPainter {
  _Thumb(this.day, this.colour) : super(repaint: day);

  final _Day day;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = day.frame;
    final extent = frame.extent;
    final _Window(:span, :back) = frame.shown;
    if (extent <= span) return;
    final track = size.width - 1;
    final thumb = math.max(16.0, track * span / extent);
    final left = (extent - back - span) / (extent - span) * (track - thumb);
    canvas.drawRRect(
      BorderRadius.circular(
        Radii.round,
      ).toRRect(Rect.fromLTWH(left, 4, thumb, 4)),
      Paint()..color = colour,
    );
  }

  @override
  bool shouldRepaint(_Thumb old) => old.day != day || old.colour != colour;
}

/// Why the week's older units couldn't be read, over their part of the day, on
/// a ground of its own, since those held stand under it; its words read them
/// again (loading.md).
class _OlderFailed extends StatelessWidget {
  const _OlderFailed(this.failed);

  final ViewFailed failed;

  /// The least of their part the day shows for it to say so, unless it shows
  /// all of it, and the most it takes, at 100 %.
  static const least = 160.0;
  static const most = 420.0;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxWidth: most * TextSize.times(context, FontSizes.s),
    ),
    child: DecoratedBox(
      decoration: ControlDecoration(color: Palette.of(context).page),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: OnItsWayLine.failed(failed),
      ),
    ),
  );
}

/// The day's part from [from] to [to] while the units there are on their way
/// (loading.md, *Motion*; S924): still bars down each of its [lanes], where a
/// unit's would stand, each as long as a unit might take, in turn
/// ([StillBars]). They never move, but with the day, painted again at each
/// frame of its glide.
class _OlderBars extends CustomPainter {
  _OlderBars(
    this.day, {
    required this.from,
    required this.to,
    required this.lanes,
    required this.lane,
    required this.grown,
    required this.colour,
  }) : super(repaint: day);

  final _Day day;
  final DateTime from;
  final DateTime to;
  final int lanes;
  final double lane;
  final double grown;
  final Color colour;

  /// The room each bar has, in minutes.
  static const _room = 180.0;

  @override
  void paint(Canvas canvas, Size size) {
    final (:start, :end, :span) = day.frame.edges;
    if (!start.isBefore(to)) return;
    final paint = Paint()..color = colour;
    double minutesTo(DateTime at) => at.difference(from).inSeconds / 60;
    final first = math.max(0, minutesTo(start) ~/ _room);
    final last = math.min(minutesTo(to), minutesTo(end));
    final height = TodayBar.height * grown;
    canvas.clipRect(Offset.zero & size);
    for (var at = first; at * _room < last; at++) {
      for (var each = 0; each < lanes; each++) {
        final begins = at * _room;
        final ends = math.min(
          minutesTo(to),
          begins + _room * StillBars.lengthOf(at + 3 * each),
        );
        if (ends <= begins) continue;
        double x(double minutes) =>
            (minutes - minutesTo(start)) / span * size.width;
        canvas.drawRRect(
          BorderRadius.circular(height * Radii.ofHeight).toRRect(
            Rect.fromLTRB(
              x(begins),
              lane * each + TodayBar.top * grown,
              x(ends),
              lane * each + TodayBar.top * grown + height,
            ),
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_OlderBars old) =>
      old.day != day ||
      old.from != from ||
      old.to != to ||
      old.lanes != lanes ||
      old.lane != lane ||
      old.grown != grown ||
      old.colour != colour;
}

/// What Today and Next says where its team has no units yet (A288): one
/// muted line, the day's or Next's in the timeline's type, or the queues'
/// in theirs.
class _Nothing extends StatelessWidget {
  const _Nothing(this.words, {required this.size});

  final String words;

  /// Its type's size: the timeline's, or the queues' muted one.
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    words,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: size, color: Palette.of(context).ink3),
  );
}

/// Next's head (the page's `.nx`): now's time, in the accent, on the line
/// at now, and Next.
class _NextHead extends StatelessWidget {
  const _NextHead({
    required this.now,
    required this.look,
    required this.onAlone,
  });

  final DateTime now;

  /// Its height, type and room, as the axis beside it has them.
  final _Look look;

  /// Opens the queues alone, as Next on the selector does.
  final VoidCallback onAlone;

  /// Its words' type in [look].
  static TextStyle typeOf(_Look look) =>
      TextStyle(fontSize: look.type, fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final style = typeOf(look);
    return Container(
      height: look.axis,
      padding: EdgeInsets.only(left: look.nextInset),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: palette.accent, width: 1.5)),
      ),
      child: LayoutBuilder(
        builder: (context, room) => _parts(context, palette, style, room),
      ),
    );
  }

  /// Now's time and Next ›, or upright on the phone its word, in the
  /// head's [room].
  Widget _parts(
    BuildContext context,
    Palette palette,
    TextStyle style,
    BoxConstraints room,
  ) {
    final hour = hourLabel(now, Hours.of(context));
    Widget words(String words) => Text(
      words,
      maxLines: 1,
      softWrap: false,
      style: style.copyWith(color: palette.accent),
    );
    // Never a piece of it: the hour alone where its words have no room, and
    // nothing where the hour has none, the line at now saying it (L743).
    final time = WholeOrElse(
      between: false,
      whole: words('now $hour'),
      instead: WholeOrNone(child: words(hour)),
    );
    // Upright on the phone, its word, Next on the selector opening the
    // queues: the button would cut both it and the time.
    if (!look.opensAlone) {
      final next = Text(
        'Next',
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style.copyWith(color: palette.ink3),
      );
      return Row(
        spacing: look.nextGap,
        children: [
          // Its own width first, Next taking what's left.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.max(0, room.maxWidth - look.nextGap),
            ),
            child: time,
          ),
          // Whole or none in the phone's larger text, which would leave but
          // an … of it.
          Flexible(
            child: TextSize.larger(context) ? WholeOrNone(child: next) : next,
          ),
        ],
      );
    }
    // Next ›, which opens the queues alone (design page 47's `.nxl.go`;
    // state.md, *Today and Next*), as the shared button a unit's item
    // opens with in its sheet does, at every width: whole where the head
    // holds it, now's time giving way before it; narrower, its word cut
    // short; narrower than its room and its ›, cut at the head's edge. It
    // stands in the kit's line at rest, as the page draws it (state-r3/p2 A).
    final button = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.control(Button.smallHeight)),
        border: PixelBorder.allOf(context, color: palette.line2),
      ),
      child: Button(
        label: 'Next',
        after: Glyphs.chevronRight,
        look: ButtonLook.ghost,
        small: true,
        onPressed: onAlone,
      ),
    );
    final wide = Button.widthOf(
      context,
      'Next',
      small: true,
      after: Glyphs.chevronRight,
    );
    final least = Button.widthOf(
      context,
      '',
      small: true,
      after: Glyphs.chevronRight,
    );
    final left = room.maxWidth - wide - look.nextGap;
    return Row(
      spacing: look.nextGap,
      children: [
        if (left > 0) Flexible(child: time),
        if (wide <= room.maxWidth)
          button
        else if (least <= room.maxWidth)
          Expanded(child: button)
        else
          Expanded(
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.centerLeft,
                minWidth: least,
                maxWidth: least,
                child: button,
              ),
            ),
          ),
      ],
    );
  }
}

/// A lane's Next (the page's `.lq`): its queue in its order, a block a
/// unit, as many as fit in [width], and how many more after them, which a
/// rest on lists, each by its marker and title (L136); where not one whole
/// block fits beside how many more, the first narrowed to the room left,
/// down to [_narrowest] (design page 47's `.qb.nar`; state-r3/p2 A), so
/// that each lane names its next unit; upright on the phone, one block and
/// how many more under it ([_NextLook]). The
/// coordinator's holds the land queue, a block a land, named by its first
/// unit: the land being checked alone, its units [ringed], then how many
/// more ([firstAlone]). A block that comes opens in at its place, and one
/// that goes folds away as the rest glide to theirs.
class _NextLane extends HookWidget {
  const _NextLane({
    super.key,
    required this.queue,
    this.firstAlone = false,
    this.ringed = const {},
    required this.width,
    required this.height,
    required this.last,
    required this.look,
    required this.card,
    required this.onOpen,
  });

  /// Its queue in its order, a block a group, named by its first unit: a
  /// member's a unit each, the coordinator's a land each.
  final List<List<StateUnit>> queue;

  /// Whether its first block alone shows, whatever its room, then how many
  /// more: the coordinator's, the land being checked (state.md, *Today and
  /// Next*).
  final bool firstAlone;

  /// The names of the units drawn ringed: the land being checked's.
  final Set<String> ringed;
  final double width;

  /// Its height, its blocks standing from its top line.
  final double height;
  final bool last;
  final _NextLook look;
  final Widget Function(StateUnit unit) card;
  final ValueChanged<StateUnit> onOpen;

  /// The room between blocks, and how many more's.
  static const _gap = 6.0;
  static const _more = 24.0;

  /// How narrow a block gets beside how many more (state-r3/p2 A).
  static const _narrowest = 56.0;

  /// How many more's line under a block, upright.
  static const _moreUnder = 14.0;

  /// The least width a lane drawn as [look] takes: the line at now, its
  /// inset, its narrowest block, the gap and how many more after it.
  static double leastOf(_NextLook look) =>
      1.5 + look.inset + _narrowest + _gap + _more;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final count = queue.length;
    // After the line at now.
    final room = width - 1.5 - look.inset;
    // The land being checked's block, alone on the coordinator's lane, is
    // the page's `.qb.land`, wider than a member's (state-r3/p2 A).
    final widest = switch (queue) {
      [[final first, ...], ...]
          when firstAlone && ringed.contains(first.name) =>
        look.land,
      _ => look.block,
    };
    final whole = widest + _gap;
    final most = firstAlone ? math.min(1, count) : count;
    // As many whole blocks as fit, beside how many more where more wait.
    var fit = switch (look) {
      _NextLook(one: true) => math.min(1, count),
      _ when most == count && count * whole - _gap <= room => count,
      _ => math.min(most, math.max(0, (room - _more * look.grown) ~/ whole)),
    };
    // Not one whole block: the first narrows to the room left, beside how
    // many more where more wait, down to [_narrowest], so that the lane
    // still names its next unit (state-r3/p2 A); Next's column keeps room
    // for that ([leastOf]). Where no whole block fits, the lane's one
    // place is that narrowed one, so that its last block folds away where
    // it stood.
    var block = widest;
    if (!look.one && fit == 0) {
      final narrowed = count > 1 ? room - _gap - _more * look.grown : room;
      if (count > 0 && narrowed >= _narrowest) {
        fit = 1;
        block = narrowed;
      } else if (room < widest) {
        block = room;
      }
    }
    // As many places as the lane has room for, whatever comes and goes, so
    // that a block keeps its size and place as it folds away, the last one
    // too.
    final places = look.one
        ? 1
        : block <= 0
        ? 0
        : math.max(fit, (room + _gap) ~/ (block + _gap));
    final more = count - fit;
    // A block that narrows or widens as how many more comes or goes beside
    // it glides to its width (motion.md); one the lane's room changes
    // takes it at once, as nothing else moves.
    final glide = useAnimationController(initialValue: 1)
      ..duration = Motion.of(context).short;
    final from = useRef(block);
    final to = useRef(block);
    final roomWas = useRef(room);
    if (block != to.value) {
      final moved = room == roomWas.value;
      from.value = moved
          ? lerpDouble(
              from.value,
              to.value,
              Motion.curve.transform(glide.value),
            )!
          : block;
      to.value = block;
      if (moved) glide.forward(from: 0);
    }
    roomWas.value = room;
    final column = GlideColumn(
      children: [
        for (final [unit, ...] in queue.take(fit))
          GlideTile(
            key: ValueKey(unit.name),
            columns: places,
            across: _gap,
            down: _gap,
            // Built again only as its unit changes (A244).
            child: _Keeps(
              value: (unit, look, block, ringed.contains(unit.name)),
              builder: (_) => _ofUnit(
                unit: unit,
                card: card,
                onOpen: onOpen,
                child: NextBlock(
                  unit: unit,
                  width: block,
                  height: look.blockHeight,
                  fontSize: look.blockType,
                  ringed: ringed.contains(unit.name),
                ),
              ),
            ),
          ),
      ],
    );
    return Container(
      height: height,
      padding: EdgeInsets.fromLTRB(look.inset, 6 * look.grown, 0, 0),
      decoration: _laneEdges(palette, last: last, left: palette.accent),
      alignment: Alignment.topLeft,
      // The blocks and how many more laid out together, the count after
      // the blocks as their width moves, in the room the lane leaves it,
      // so that it stands inside the lane on every frame; upright, under
      // its block. They stand in the whole of the lane's room, which a
      // pointer finds the count in, past the blocks' places too.
      child: AnimatedBuilder(
        animation: glide,
        child: column,
        builder: (context, column) {
          final shown = lerpDouble(
            from.value,
            to.value,
            Motion.curve.transform(glide.value),
          )!;
          final after = look.one ? 0.0 : math.min(fit * (shown + _gap), room);
          return SizedBox.expand(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (places > 0)
                  SizedBox(
                    width: places * (shown + _gap) - _gap,
                    child: column,
                  ),
                if (more > 0)
                  Positioned(
                    left: after,
                    top: look.one ? look.blockHeight + 1 : 0,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: look.one
                            ? double.infinity
                            : math.max(0.0, room - after),
                      ),
                      child: _MoreUnits(
                        count: more,
                        units: [for (final group in queue.skip(fit)) ...group],
                        height: look.one
                            ? _moreUnder * look.grown
                            : look.blockHeight,
                        fontSize: look.one ? _small : _type,
                        card: card,
                        onOpen: onOpen,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// How many more than fit, [count], as `+3` (the page's `.qm`), on a line
/// [height] tall, which a rest on, a click or a tap lists (L422), each unit
/// by its marker and title, in their order (L136), as a block's card
/// shows. A lane's are its units; the coordinator's, its lands, each with
/// its units. Choosing one opens its unit's [card] from the count, the
/// list gone, as a click on a row of Next does (state-r3/p2 A): the
/// popover on the desktop, the sheet on the phone; and it tells [onOpen],
/// as a click or a tap on its block does, which opens its item and reads
/// it. The card shows its unit where it stands now, as [card] does for
/// any (TodayTeam.nowOf), in the queue or out of it.
class _MoreUnits extends HookWidget {
  const _MoreUnits({
    required this.count,
    required this.units,
    required this.height,
    this.fontSize = _type,
    required this.card,
    required this.onOpen,
  });

  final int count;
  final List<StateUnit> units;
  final double height;
  final double fontSize;
  final Widget Function(StateUnit unit) card;
  final ValueChanged<StateUnit> onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // The unit chosen last, whose card opens from the count: one chosen
    // while another's shows takes its place.
    final chosen = useState<StateUnit?>(null);
    final asks = useMemoized(PopoverAsks.new);
    useEffect(() => asks.dispose, [asks]);
    return _unitCard(
      unit: () => chosen.value!,
      card: card,
      asks: asks,
      anchor: (context, _) => Popover(
        hover: true,
        // The count is its control: a click or a tap opens the list as a
        // rest does, on what it draws alone, its own though it falls in the
        // touch of the block above it on the phone (L422).
        anchor: (context, toggle) => TouchTarget.only(
          apart: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Unselected(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: toggle,
                child: Text(
                  '+$count',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w500,
                    height:
                        height / TextSize.line(context, fontSize, height: 1),
                    color: palette.ink3,
                  ),
                ),
              ),
            ),
          ),
        ),
        panel: (context, close) => MenuPanel(
          children: [
            for (final unit in units)
              MenuItem(
                key: ValueKey(unit.name),
                glyph: unit.kind == StateKind.feature
                    ? Glyphs.feature
                    : Glyphs.fix,
                label: unit.title,
                onTap: () {
                  close();
                  chosen.value = unit;
                  asks.ask();
                  onOpen(unit);
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// A unit in a member's Next (the page's `.qb`): its marker, empty, and its
/// title, all the same size, with no estimate; raised in ink under the
/// pointer. Its size is the desktop's unless given, as upright on the
/// phone (design page 8's round 2), or narrowed beside how many more
/// (design page 47's `.qb.nar`). [ringed], it is the land being checked on
/// the coordinator's lane (the page's `.qb.land`): a ring for its marker,
/// itself ringed in ink, and its unit's code before its title, as Next's
/// rows name a unit (state-r3/p2 A).
class NextBlock extends HookWidget {
  const NextBlock({
    super.key,
    required this.unit,
    this.width = NextBlock.desktopWidth,
    this.height = NextBlock.desktopHeight,
    this.fontSize = _type,
    this.ringed = false,
  });

  final StateUnit unit;
  final double width;
  final double height;
  final double fontSize;
  final bool ringed;

  /// Its size on the desktop: design page 47's `.qb`, 96 wide and 6 of
  /// room each side, as the page draws it (state-r3/p2 A).
  static const desktopWidth = 108.0;
  static const desktopHeight = 20.0;

  /// The land being checked's width on the desktop: the page's
  /// `.qb.land`, 104 wide and its room.
  static const landWidth = 116.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return MouseRegion(
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: StateFade(
        on: hovered.value,
        builder: (context, t, child) => Container(
          width: width,
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: palette.page,
            borderRadius: BorderRadius.circular(Radii.control(height)),
            border: ringed
                ? Border.all(
                    color: Color.lerp(palette.ink2, palette.ink, t)!,
                    width: 1.5,
                  )
                : Border.all(
                    color: Color.lerp(palette.line2, palette.ink3, t)!,
                  ),
            boxShadow: [
              BoxShadow(
                color: palette.hoverRaised.withValues(
                  alpha: palette.hoverRaised.a * t,
                ),
                spreadRadius: 3,
              ),
            ],
          ),
          child: Row(
            spacing: 5,
            children: [
              Glyph(
                ringed ? Glyphs.ring : _markerOf(unit),
                size: 11,
                color: ringed ? palette.ink2 : palette.ink3,
              ),
              Flexible(
                child: Text(
                  ringed ? '${unit.name} ${unit.title}' : unit.title,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w500,
                    color: ringed
                        ? palette.ink
                        : Color.lerp(palette.ink2, palette.ink, t),
                  ),
                ),
              ),
            ],
          ),
        ),
        child: const SizedBox.shrink(),
      ),
    );
  }
}

/// The queues alone, as Next › and Next on the selector show them (state.md,
/// *Today and Next*; design page 47's `#next-alone`; state-r3/p2 A): a head
/// a queue and a row a unit, its title whole. To land first, with how many
/// lands: the land being checked, its rows ringed, with when its check
/// started, or since when it says nothing new, once that was an hour (S905),
/// then the others in their order, with how long each has waited; five
/// lands, then how many more and how long the oldest of those has waited.
/// Then each member with work queued, under its face, name and count: its
/// units in its order, each with what it waits on. A click on a row opens its
/// unit's card. A head or a row that comes opens in at its place, and one
/// that goes folds away as the rest glide to theirs (motion.md, *Lists*).
class _Queues extends StatelessWidget {
  const _Queues({
    super.key,
    required this.none,
    required this.team,
    required this.toLand,
    required this.lanes,
    required this.now,
    required this.card,
    required this.onOpen,
  });

  /// Whether the team has no units yet: then a muted line says none is
  /// queued, and folds away as the first comes (A288).
  final bool none;

  final TodayTeam team;

  /// The land queue, a land at a time.
  final List<ToLand> toLand;

  /// The lanes, the coordinator's first, then each member's in its team's
  /// order.
  final List<({String name, ChatId chat})> lanes;
  final DateTime now;
  final Widget Function(StateUnit unit) card;
  final ValueChanged<StateUnit> onOpen;

  /// How many lands of To land show before how many more.
  static const _landsShown = 5;

  /// A queue's head's face, the room after it and its name's weight
  /// (page 47's `.nq .qh`).
  static const _face = 20.0;
  static const _apart = 8.0;
  static const _head = FontWeight.w600;

  /// How far a row stands in, its marker under its head's name (the
  /// page's `.nq .qr`).
  static const _inset = _face + _apart;

  /// How many a head counts, in its words.
  static TextStyle _countIn(Palette palette) => TextStyle(
    fontSize: FontSizes.s,
    fontWeight: FontWeight.w500,
    color: palette.ink3,
  );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    // Each head and row built again only as what it says changes (A244;
    // L387): a step builds its own member's alone.
    Widget row(
      String queue,
      StateUnit unit,
      String words, {
      bool on = false,
      bool quiet = false,
    }) => _Keeps(
      key: ValueKey((#row, queue, unit.name)),
      value: (unit, words, on, quiet),
      builder: (_) => _ofUnit(
        unit: unit,
        card: card,
        onOpen: onOpen,
        opensCard: true,
        child: NextRow(
          unit: unit,
          words: words,
          ringed: on,
          long: quiet,
          inset: _inset,
        ),
      ),
    );
    final more = toLand.skip(_landsShown).toList();
    final waited = [
      for (final land in more)
        if (!land.checking) land.queuedAt,
    ];
    final oldest = waited.isEmpty
        ? null
        : waited.reduce((a, b) => a.isBefore(b) ? a : b);
    return GlideColumn(
      children: [
        if (none)
          Padding(
            key: const ValueKey(_Nothing),
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: _Nothing('No units queued', size: FontSizes.xs),
          ),
        if (toLand.isNotEmpty) ...[
          _Keeps(
            key: const ValueKey((#head, _coordinator)),
            value: toLand.length,
            builder: (context) {
              final palette = Palette.of(context);
              return _QueueHead(
                child: Row(
                  spacing: _apart,
                  children: [
                    SizedBox.square(
                      dimension: _face,
                      child: Center(
                        child: Glyph(
                          Glyphs.land,
                          size: 15,
                          color: palette.ink3,
                        ),
                      ),
                    ),
                    Text(
                      'To land',
                      style: _LaneFace.nameStyle.copyWith(
                        color: palette.ink,
                        fontWeight: _head,
                      ),
                    ),
                    Text('${toLand.length}', style: _countIn(palette)),
                  ],
                ),
              );
            },
          ),
          for (final land in toLand.take(_landsShown))
            for (final unit in land.units)
              row(
                _coordinator,
                unit,
                switch (land) {
                  ToLand(checking: true, quietSince: final since?) =>
                    'Nothing new from its check since '
                        '${sinceTimeLabel(since, now, hours)}',
                  ToLand(checking: true, checkingAt: final at?) =>
                    'checked since ${sinceTimeLabel(at, now, hours)}',
                  _ => 'waits ${spanLabel(now.difference(land.queuedAt))}',
                },
                on: land.checking,
                quiet: land.checking && land.quietSince != null,
              ),
          if (more.isNotEmpty)
            Padding(
              key: const ValueKey((#more, _coordinator)),
              padding: const EdgeInsets.fromLTRB(
                _inset + NextRow.inside + NextRow.marker + NextRow.gap,
                2,
                0,
                2,
              ),
              child: Text(switch (oldest) {
                final at? =>
                  'and ${more.length} more, the oldest waiting '
                      '${spanLabel(now.difference(at))}',
                null => 'and ${more.length} more',
              }, style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3)),
            ),
        ],
        for (final lane in lanes)
          if (lane.name != _coordinator)
            if (team.next[lane.name] case final units?
                when units.isNotEmpty) ...[
              _Keeps(
                key: ValueKey((#head, lane.name)),
                value: (lane.chat, units.length),
                builder: (context) => _QueueHead(
                  child: _LaneFace(
                    name: lane.name,
                    chat: lane.chat,
                    named: true,
                    face: _face,
                    apart: _apart,
                    weight: _head,
                    after: Text(
                      '${units.length}',
                      style: _countIn(Palette.of(context)),
                    ),
                  ),
                ),
              ),
              for (final unit in units) row(lane.name, unit, _waitsOn(unit)),
            ],
      ],
    );
  }
}

/// What [unit] waits on, as its row in Next alone says it (state.md, *Today
/// and Next*: "as held or after another lands"; S407): `held until A244
/// lands` for a hold that A244's land ends, `held` for another, `after A244
/// lands` for a unit that starts after it; nothing for one that waits on
/// nothing, or from a server before S407 for one that isn't held.
String _waitsOn(StateUnit unit) => switch (unit) {
  StateUnit(status: UnitStatus.held, heldUntil: final until?) =>
    'held until $until lands',
  StateUnit(status: UnitStatus.held) => 'held',
  StateUnit(afterLand: final first?) => 'after $first lands',
  _ => '',
};

/// A queue's head in Next alone (design page 47's `.nq .qh`): what [child]
/// says, its face or To land's mark, its name and how many, with room over
/// it.
class _QueueHead extends StatelessWidget {
  const _QueueHead({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 2),
    child: SizedBox(height: TextSize.box(context, 28), child: child),
  );
}

/// A unit's row in Next alone (design page 47's `.nq .qr`; state-r3/p2 A),
/// [inset] in: its marker, its name, its title whole, over as many lines as
/// it takes, and [words], when its land's check started or how long it has
/// waited, or what it waits on. [ringed], it is the land being checked: a
/// ring for its marker, and its words in a darker ink. Its words stand under
/// its title where its text is larger, or, [long], on the phone, which leave
/// its title too little beside them: they open there, and fold away. Raised
/// under the pointer.
class NextRow extends HookWidget {
  const NextRow({
    super.key,
    required this.unit,
    required this.words,
    this.ringed = false,
    this.long = false,
    this.inset = 0,
  });

  final StateUnit unit;
  final String words;
  final bool ringed;
  final bool long;
  final double inset;

  /// The room inside its ground before its marker, its marker's column,
  /// its name's, and the room between its columns.
  static const inside = 0.0;
  static const marker = 16.0;
  static const name = 40.0;
  static const gap = 8.0;

  /// A one-line row's height (the page's `.nq .qr`).
  static const least = 24.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final title = TextStyle(fontSize: FontSizes.s, color: palette.ink);
    final says = Text(
      words,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: FontSizes.xs,
        color: ringed ? palette.ink2 : palette.ink3,
      ),
    );
    final under =
        words.isNotEmpty &&
        (TextSize.larger(context) ||
            long && FormFactor.of(context) == FormFactor.phone);
    return MouseRegion(
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: StateFade(
        on: hovered.value,
        builder: (context, t, child) => Container(
          // A row a line tall is the page's 24 px, as tight as the page
          // sets them; a title over more lines takes them, with a little
          // room over and under.
          constraints: const BoxConstraints(minHeight: least),
          padding: EdgeInsets.fromLTRB(inset + inside, 2, 6, 2),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: palette.hover.withValues(alpha: palette.hover.a * t),
            borderRadius: BorderRadius.circular(Radii.control(24)),
          ),
          child: child,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: gap,
          children: [
            // Level with its title's first line.
            SizedBox(
              width: marker,
              child: Text.rich(
                AmongWords(
                  alignment: PlaceholderAlignment.middle,
                  child: Glyph(
                    ringed ? Glyphs.ring : _markerOf(unit),
                    size: 12,
                    color: ringed ? palette.ink2 : palette.ink3,
                  ),
                ),
                style: title,
              ),
            ),
            SizedBox(
              // As wide as its name grows with the phone's text.
              width: name * TextSize.times(context, FontSizes.xs),
              child: Text(
                unit.name,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: Fonts.mono,
                  fontSize: FontSizes.xs,
                  fontWeight: FontWeight.w500,
                  color: palette.ink3,
                ),
              ),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(unit.title, style: title),
                  Fold(child: under ? says : null),
                ],
              ),
            ),
            if (words.isNotEmpty && !under) says,
          ],
        ),
      ),
    );
  }
}

/// A member's units in its row of the team's strip (state.md, *The team's
/// strip*; design page 8's `.qd`): a dot a unit, those it has in hand, then
/// its Next in its order, as many as fit and how many more, as its Next's
/// lane says them. A rest on a dot shows its unit's card, as its block's
/// does, and a click opens it as the state's item ([onOpen]). A dot that
/// comes opens in at its place, and one that goes folds away as the rest
/// glide to theirs.
class UnitDots extends StatelessWidget {
  const UnitDots({
    super.key,
    required this.units,
    required this.card,
    required this.onOpen,
  });

  /// The member's own.
  final MemberUnits units;

  /// A unit's card, as a rest on its dot shows it.
  final Widget Function(StateUnit unit) card;

  /// Opens a unit as the state's item.
  final ValueChanged<StateUnit> onOpen;

  /// The column's width, as the page draws it.
  static const width = 84.0;

  /// The room a dot takes with the gap after it, and how many more's.
  static const _step = UnitDot.size + 6;
  static const _more = 24.0;

  @override
  Widget build(BuildContext context) =>
      // In the room its row gives it, which a narrow window makes less than
      // the page's.
      LayoutBuilder(
        builder: (context, room) =>
            _dots(room.hasBoundedWidth ? room.maxWidth : width),
      );

  /// Its [units], those in hand filled, as many as fit in [room] and how many
  /// more.
  Widget _dots(double room) {
    final MemberUnits(:units, :inHand, :waitOnYou) = this.units;
    // As many places as the column has room for, whatever comes and goes,
    // so that a dot keeps its place as it folds away, the last one too.
    final places = (room + 6) ~/ _step;
    final fit = units.length * _step - 6 <= room
        ? units.length
        : math.max(0, (room - _more) ~/ _step);
    final more = units.length - fit;
    return SizedBox(
      width: room,
      height: UnitDot.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (places > 0)
            SizedBox(
              width: places * _step - 6,
              child: GlideColumn(
                children: [
                  for (final unit in units.take(fit))
                    GlideTile(
                      key: ValueKey(unit.name),
                      columns: places,
                      across: 6,
                      child: _ofUnit(
                        unit: unit,
                        card: card,
                        onOpen: onOpen,
                        child: UnitDot(
                          unit: unit,
                          inHand: inHand.contains(unit.name),
                          waits: waitOnYou.contains(unit.name),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (more > 0)
            Positioned(
              left: fit * _step,
              top: 0,
              child: _MoreUnits(
                count: more,
                units: units.skip(fit).toList(),
                height: UnitDot.height,
                card: card,
                onOpen: onOpen,
              ),
            ),
        ],
      ),
    );
  }
}

/// What of its [team]'s units a member's row draws ([UnitDots]): those it has
/// in hand, then its Next's, each once, and which of them wait on you. It's the
/// same as another that draws the same, so that a step of one unit builds the
/// rows it shows in, and no other of a long team's (A738). What its [units] say
/// beyond that may be behind: a card reads its unit as it stands
/// ([TodayTeam.nowOf]).
@immutable
class MemberUnits {
  const MemberUnits._({
    required this.units,
    required this.inHand,
    required this.waitOnYou,
  });

  factory MemberUnits.of(TodayTeam team, String member) {
    final held = team.inHand[member] ?? const <StateUnit>[];
    final names = <String>{};
    final units = [
      for (final unit in [...held, ...?team.next[member]])
        if (names.add(unit.name)) unit,
    ];
    return MemberUnits._(
      units: units,
      inHand: {for (final unit in held) unit.name},
      waitOnYou: names.intersection(team.waitOnYou),
    );
  }

  final List<StateUnit> units;

  /// The names of those it has in hand, and of those that wait on you.
  final Set<String> inHand;
  final Set<String> waitOnYou;

  /// What a dot, or a row of the list behind +N, draws of [unit], and the item
  /// a click on it opens.
  static Object _draws(StateUnit unit) =>
      (unit.name, unit.title, unit.kind, unit.item);

  @override
  bool operator ==(Object other) =>
      other is MemberUnits &&
      listEquals(
        [for (final unit in other.units) _draws(unit)],
        [for (final unit in units) _draws(unit)],
      ) &&
      setEquals(other.inHand, inHand) &&
      setEquals(other.waitOnYou, waitOnYou);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(units.map(_draws)),
    Object.hashAllUnordered(inHand),
    Object.hashAllUnordered(waitOnYou),
  );
}

/// A unit's dot in its member's row of the team's strip (the page's
/// `.qd i`): a circle for a feature and a diamond for a fix, ringed while
/// it waits in Next, filled while its member has it in hand, and in the
/// accent while it waits on you; ringed in ink, with a halo, under the
/// pointer. It fills as its unit starts, and takes the accent and the halo,
/// in the time a small change takes.
class UnitDot extends HookWidget {
  const UnitDot({
    super.key,
    required this.unit,
    required this.inHand,
    required this.waits,
  });

  final StateUnit unit;

  /// Whether its member has it in hand.
  final bool inHand;

  /// Whether it waits on you.
  final bool waits;

  /// How wide the dot is, and how tall the room it takes the pointer in.
  static const size = 9.0;
  static const height = 18.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final fix = unit.kind == StateKind.fix;
    return MouseRegion(
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: SizedBox(
        width: size,
        height: height,
        child: Center(
          child: StateFade(
            on: inHand,
            builder: (context, filled, _) => StateFade(
              on: waits,
              builder: (context, accent, _) => StateFade(
                on: hovered.value,
                builder: (context, hover, _) {
                  final ink = Color.lerp(palette.ink3, palette.accent, accent)!;
                  final ring = Color.lerp(
                    Color.lerp(
                      Color.lerp(palette.ink4, palette.accent, accent),
                      ink,
                      filled,
                    ),
                    palette.ink2,
                    hover,
                  )!;
                  final dot = Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color: ink.withValues(alpha: ink.a * filled),
                      shape: fix ? BoxShape.rectangle : BoxShape.circle,
                      borderRadius: fix
                          ? BorderRadius.circular(Radii.fixMark)
                          : null,
                      border: Border.all(color: ring, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: palette.hoverRaised.withValues(
                            alpha: palette.hoverRaised.a * hover,
                          ),
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                  );
                  if (!fix) return dot;
                  return Transform.rotate(
                    angle: math.pi / 4,
                    child: Transform.scale(scale: .82, child: dot),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The day as Today and Next shows it at each frame (A244): its window
/// gliding [from] one [aim]'s to another's, held to [least] minutes at the
/// least and the [extent] the wheel goes back, its right edge [now], and
/// when you last closed the panel, gliding there as it opens. What the day
/// draws is laid out and painted by it as each frame comes, and built only
/// as Today and Next builds.
@immutable
class _DayFrame implements Listenable {
  _DayFrame({
    required this.now,
    required this.extent,
    required this.from,
    required this.aim,
    required this.least,
    required this.glide,
    required this.reads,
    required this.readGlide,
  }) : _moves = Listenable.merge([glide, readGlide]);

  final DateTime now;
  final double extent;
  final _Window from;
  final _Window aim;
  final double least;
  final Animation<double> glide;

  /// Where the dashed line glides from and to, when you last closed the
  /// panel, in milliseconds since the epoch, as [readGlide] goes; null for
  /// never.
  final ({double? from, double? to}) reads;
  final Animation<double> readGlide;

  final Listenable _moves;

  @override
  void addListener(VoidCallback listener) => _moves.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _moves.removeListener(listener);

  /// The window shown at this frame.
  _Window get shown => from
      .lerp(aim, Motion.curve.transform(glide.value))
      .clampedTo(least, extent);

  /// The moments at the day's left and right edges at this frame, and the
  /// minutes between.
  ({DateTime start, DateTime end, double span}) get edges {
    final _Window(:span, :back) = shown;
    final end = now.subtract(_minutes(back));
    return (start: end.subtract(_minutes(span)), end: end, span: span);
  }

  /// Where the dashed line stands at this frame, in milliseconds since the
  /// epoch; null for never.
  double? get readMs => readOf(reads, readGlide);

  /// Where [reads] stands as [glide] goes.
  static double? readOf(
    ({double? from, double? to}) reads,
    Animation<double> glide,
  ) => switch (reads) {
    (from: final from?, to: final to?) => lerpDouble(
      from,
      to,
      Motion.curve.transform(glide.value),
    ),
    (from: _, :final to) => to,
  };

  /// Where [at] stands across a day [width] wide from [start], [span]
  /// minutes long.
  static double xIn(DateTime at, DateTime start, double span, double width) =>
      at.difference(start).inMilliseconds / 60000 / span * width;

  /// The same day: at the same now, from and to the same windows, read to
  /// the same place, as the same glides go. A build that changes none of
  /// them, as another chat's change does, lays out and paints none of the
  /// day again.
  @override
  bool operator ==(Object other) =>
      other is _DayFrame &&
      other.now == now &&
      other.extent == extent &&
      other.from == from &&
      other.aim == aim &&
      other.least == least &&
      other.glide == glide &&
      other.reads == reads &&
      other.readGlide == readGlide;

  @override
  int get hashCode =>
      Object.hash(now, extent, from, aim, least, glide, reads, readGlide);
}

/// The day Today and Next shows, one for as long as it stands (A244): the
/// [frame] its latest build made, which tells its listeners as it changes,
/// and as either of the frame's glides moves it. Its strips read it as
/// they're laid out and painted, so that a build that moves the day, as a
/// step that moves now does, lays them out again and builds none of them.
class _Day extends ChangeNotifier {
  _Day(this._frame) {
    _frame.addListener(notifyListeners);
  }

  _DayFrame _frame;
  _DayFrame get frame => _frame;
  set frame(_DayFrame value) {
    if (value == _frame) return;
    _frame.removeListener(notifyListeners);
    _frame = value;
    value.addListener(notifyListeners);
    notifyListeners();
  }

  @override
  void dispose() {
    _frame.removeListener(notifyListeners);
    super.dispose();
  }
}

/// What a piece of the day is, which says where the day lays it out.
enum _Role {
  /// A unit's bar, from its start to its end, cut at the day's edges.
  bar,

  /// The words under a bar, at its start, or at its end while it goes on.
  barWords,

  /// A mark's ring, at its moment.
  mark,

  /// A mark's words under it, where they fit whole, clear of a later
  /// mark's.
  markWords,

  /// An hour on the axis, away from the day's edges and the time you last
  /// closed the panel.
  tick,

  /// When you last closed the panel, on the axis.
  readLabel,

  /// The dashed line where you last closed the panel, down the lanes.
  readLine,

  /// Why the units from its start to its end couldn't be read, in the middle
  /// of what the day shows of that, where it shows enough to say it; and past
  /// its end, as far as its words need, where the day shows it all, since a
  /// short one has no more to show.
  older,
}

/// Where a piece of the day stands: its [role], its moments, its top, and,
/// as the day last laid it out, whether it [shows] and its cut.
class _OnDayData extends ContainerBoxParentData<RenderBox> {
  _Role role = _Role.bar;
  DateTime? from;
  DateTime? to;
  double top = 0;

  /// For a bar's words: whether they stand at its end.
  bool atEnd = false;

  /// For a mark's words: their mark's place among the marks, which a later
  /// one's words at the same moment go before.
  int order = 0;

  /// Whether it shows at this frame.
  bool shows = false;
}

/// A piece of the day [_OnDay] lays out: what [role] it has, from [from]
/// to [to] (at [from] for one with no length), [top] down its lane.
class _At extends ParentDataWidget<_OnDayData> {
  const _At({
    super.key,
    required this.role,
    this.from,
    this.to,
    required this.top,
    this.atEnd = false,
    this.order = 0,
    required super.child,
  });

  final _Role role;
  final DateTime? from;
  final DateTime? to;
  final double top;
  final bool atEnd;
  final int order;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _OnDayData;
    if (data.role == role &&
        data.from == from &&
        data.to == to &&
        data.top == top &&
        data.atEnd == atEnd &&
        data.order == order) {
      return;
    }
    data
      ..role = role
      ..from = from
      ..to = to
      ..top = top
      ..atEnd = atEnd
      ..order = order;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => _OnDay;
}

/// A strip of the day, the axis's, a lane's or the one the dashed line
/// stands in: it lays out each piece where [frame] shows it, again at each
/// frame of a glide, and draws those that show (A244). A bar is laid out
/// as wide as it shows, cut where the day's edges cut it ([_Cut]); a
/// mark's words where they fit whole and clear of a later mark's, the
/// latest first, or only the latest's without [allWords], for the room.
class _OnDay extends MultiChildRenderObjectWidget {
  const _OnDay({
    required this.day,
    this.allWords = true,
    this.grown = 1,
    required super.children,
  });

  final _Day day;
  final bool allWords;

  /// How many times as tall as they're drawn at 100 % its bars stand, as
  /// far down its pieces, and as far apart its ticks ([_Look.grown]).
  final double grown;

  @override
  MultiChildRenderObjectElement createElement() => _OnDayElement(this);

  @override
  _RenderOnDay createRenderObject(BuildContext context) =>
      _RenderOnDay(day: day, allWords: allWords, grown: grown);

  @override
  void updateRenderObject(BuildContext context, _RenderOnDay renderObject) =>
      renderObject
        ..day = day
        ..allWords = allWords
        ..grown = grown;
}

/// What the day leaves out at its frame is off the screen: a finder passes
/// it by, as it does what an Offstage holds.
class _OnDayElement extends MultiChildRenderObjectElement {
  _OnDayElement(super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    for (final child in children) {
      if (child.renderObject?.parentData case _OnDayData(shows: true)) {
        visitor(child);
      }
    }
  }
}

class _RenderOnDay extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _OnDayData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _OnDayData> {
  _RenderOnDay({
    required this._day,
    required this._allWords,
    required this._grown,
  });

  _Day _day;
  set day(_Day value) {
    if (value == _day) return;
    if (attached) {
      _day.removeListener(markNeedsLayout);
      value.addListener(markNeedsLayout);
    }
    _day = value;
    markNeedsLayout();
  }

  bool _allWords;
  set allWords(bool value) {
    if (value == _allWords) return;
    _allWords = value;
    markNeedsLayout();
  }

  double _grown;
  set grown(double value) {
    if (value == _grown) return;
    _grown = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _OnDayData) child.parentData = _OnDayData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _day.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _day.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final width = size.width;
    final frame = _day.frame;
    final (:start, :end, :span) = frame.edges;
    double xOf(DateTime at) => _DayFrame.xIn(at, start, span, width);
    bool inDay(DateTime at) => !at.isBefore(start) && !at.isAfter(end);
    final readMs = frame.readMs;
    final readX = readMs == null
        ? null
        : xOf(DateTime.fromMillisecondsSinceEpoch(readMs.round()));
    // Within half a pixel of either end of the day, it stands at that end,
    // as at the earliest the wheel goes back to, when you last closed the
    // panel.
    final read = readX != null && readX >= -.5 && readX <= width + .5
        ? readX.clamp(0.0, width)
        : null;
    final ticks = _ticks(start, end, span, width).toSet();
    final words = <(RenderBox, _OnDayData)>[];
    // Each lays out with the room the day gives it, as a Stack's piece
    // placed by its corner does: anything it likes, or a bar's cut. One
    // that doesn't show at this frame is laid out all the same, where it
    // would stand, for what reads its size, as a selection does.
    const free = BoxConstraints();
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as _OnDayData;
      data.shows = false;
      switch (data.role) {
        case _Role.bar || _Role.barWords:
          // A bar's length from its own times, so that it stays the same
          // to the last bit as the day pans and nothing in it is laid out
          // again.
          final left = xOf(data.from!);
          // One that goes on ends at now, wherever the day has it.
          final length = _DayFrame.xIn(
            data.to ?? frame.now,
            data.from!,
            span,
            width,
          );
          final right = left + length;
          final shownLeft = math.max(0.0, left);
          final shownRight = math.min(width, right);
          final shows = shownRight - shownLeft >= 1;
          if (data.role == _Role.bar) {
            if (shows) {
              child.layout(
                _Cut(
                  // Whole, its own length, to the last bit, as the day
                  // pans.
                  width: left >= 0 && right <= width
                      ? length
                      : shownRight - shownLeft,
                  height: TodayBar.height * _grown,
                  start: left < 0,
                  end: right > width,
                ),
              );
            } else if (!child.hasSize) {
              child.layout(
                _Cut(
                  width: math.max(0, right - left),
                  height: TodayBar.height * _grown,
                  start: false,
                  end: false,
                ),
              );
            } else {
              child.layout(child.constraints);
            }
            data.offset = Offset(shows ? shownLeft : left, data.top * _grown);
          } else {
            child.layout(free, parentUsesSize: true);
            data.offset = Offset(
              data.atEnd
                  ? math.min(width - 3, shownRight - 3) - child.size.width
                  : shownLeft,
              data.top * _grown,
            );
            // Placed with the marks' words, clear of a later one's.
            if (shows) words.add((child, data));
          }
          if (data.role == _Role.bar) data.shows = shows;
        case _Role.mark:
          child.layout(free);
          data
            ..offset = Offset(
              xOf(data.from!) - TodayMarkView.size / 2,
              data.top * _grown,
            )
            ..shows = inDay(data.from!);
        case _Role.markWords:
          child.layout(free, parentUsesSize: true);
          data.offset = Offset(
            xOf(data.from!) - child.size.width / 2,
            data.top * _grown,
          );
          if (inDay(data.from!)) words.add((child, data));
        case _Role.tick:
          child.layout(free, parentUsesSize: true);
          final x = xOf(data.from!);
          // At either end of the day, its words stand 4 px past it at the
          // most, as 2:30 PM would further than 14:30.
          final half = child.size.width / 2;
          final least = math.max(14 * _grown, half - 4);
          data
            ..offset = Offset(x - half, data.top * _grown)
            ..shows =
                ticks.contains(data.from) &&
                x >= least &&
                x <= width - least &&
                (read == null || (x - read).abs() >= 52 * _grown);
        case _Role.readLabel:
          child.layout(free, parentUsesSize: true);
          data
            ..offset = Offset(
              (read ?? 0) - child.size.width / 2,
              data.top * _grown,
            )
            ..shows = read != null;
        case _Role.readLine:
          child.layout(BoxConstraints.tightFor(height: size.height));
          data
            ..offset = Offset((read ?? 0) - .5, data.top * _grown)
            ..shows = read != null;
        case _Role.older:
          final from = xOf(data.from!);
          final left = math.max(0.0, from);
          final shown = math.min(width, xOf(data.to!)) - left;
          // All of it, to half a pixel, as the wheel stops at its start.
          final whole = from >= -.5;
          final room = whole
              ? math.max(shown, math.min(width, _OlderFailed.most * _grown))
              : shown;
          // On a day narrower than that, once it's all theirs.
          final least = math.min(width, _OlderFailed.least * _grown);
          child.layout(
            BoxConstraints(maxWidth: math.max(least, room)),
            parentUsesSize: true,
          );
          data
            ..offset = Offset(
              (left + (room - child.size.width) / 2).clamp(
                0.0,
                math.max(0.0, width - child.size.width),
              ),
              (size.height - child.size.height) / 2,
            )
            ..shows = shown > 0 && room >= least - .5;
      }
    }
    // Each mark's and each bar's words, the latest first, where they fit
    // whole in the day clear of a later one's, else none, its card telling
    // them (A186): a mark's under it in the middle, or at its right end
    // near the day's where they'd run past it; a bar's at its start, or at
    // its end while it goes on. Without room for every mark's, only the
    // latest mark's.
    DateTime momentOf(_OnDayData data) =>
        data.atEnd ? data.to ?? frame.now : data.from!;
    words.sort(
      (a, b) => switch (momentOf(b.$2).compareTo(momentOf(a.$2))) {
        0 => b.$2.order.compareTo(a.$2.order),
        final by => by,
      },
    );
    final latestMark = words
        .where((word) => word.$2.role == _Role.markWords)
        .firstOrNull;
    final worded = <({double left, double right})>[];
    for (final word in words) {
      final (child, data) = word;
      final isMark = data.role == _Role.markWords;
      if (isMark && !_allWords && word != latestMark) continue;
      final wide = child.size.width;
      final double left;
      if (isMark) {
        final x = xOf(data.from!);
        final centred = x - wide / 2;
        left = centred + wide > width
            ? math.min(width, x + 19) - wide
            : math.max(0.0, centred);
      } else {
        left = data.offset.dx;
      }
      final right = left + wide;
      final fits =
          left >= 0 &&
          right <= width + .5 &&
          worded.every((other) => right <= other.left || left >= other.right);
      if (!fits) continue;
      data
        ..offset = Offset(left, data.top * _grown)
        ..shows = true;
      worded.add((left: left, right: right));
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as _OnDayData;
      if (data.shows) context.paintChild(child, data.offset + offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (var child = lastChild; child != null; child = childBefore(child)) {
      final data = child.parentData! as _OnDayData;
      if (!data.shows) continue;
      final hit = child;
      if (result.addWithPaintOffset(
        offset: data.offset,
        position: position,
        hitTest: (result, transformed) =>
            hit.hitTest(result, position: transformed),
      )) {
        return true;
      }
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if ((child.parentData! as _OnDayData).shows) visitor(child);
    }
  }
}

/// A bar's room on its lane: as wide as it shows, and whether the day's
/// edge cuts it at its [start] or its [end].
@immutable
class _Cut extends BoxConstraints {
  const _Cut({
    required double width,
    required double height,
    required this.start,
    required this.end,
  }) : super(
         minWidth: width,
         maxWidth: width,
         minHeight: height,
         maxHeight: height,
       );

  final bool start;
  final bool end;

  @override
  bool operator ==(Object other) =>
      other is _Cut &&
      super == other &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(super.hashCode, start, end);
}

/// What a bar's look takes from its room on its lane ([_Cut]): whether the
/// day's edges cut it at its [start] or its [end].
typedef _BarLook = ({bool start, bool end});

/// A bar, built from its look as the day lays it out ([_BarLook]): again
/// only as its look changes, or as [value], what it draws, does (A244). A
/// bar that grows with now, or shrinks as another covers it, is laid out
/// again at its new width, never built again for it.
class _CutBar extends AbstractLayoutBuilder<_BarLook> {
  const _CutBar({required this.value, required this.builder});

  final Object? value;

  @override
  final Widget Function(BuildContext context, _BarLook look) builder;

  @override
  bool updateShouldRebuild(_CutBar oldWidget) => oldWidget.value != value;

  @override
  _RenderCutBar createRenderObject(BuildContext context) => _RenderCutBar();
}

/// A [_CutBar]'s bar, as wide as its [_Cut], which builds it from its
/// look, as a [LayoutBuilder]'s render object builds from its constraints.
class _RenderCutBar extends RenderBox
    with
        RenderObjectWithChildMixin<RenderBox>,
        RenderObjectWithLayoutCallbackMixin,
        RenderAbstractLayoutBuilderMixin<_BarLook, RenderBox> {
  @override
  _BarLook get layoutInfo => switch (constraints) {
    final _Cut cut => (start: cut.start, end: cut.end),
    _ => (start: false, end: false),
  };

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    runLayoutCallback();
    child?.layout(constraints);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child case final child?) context.paintChild(child, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      child?.hitTest(result, position: position) ?? false;
}

/// What [builder] builds, built again only as [value] changes, or what it
/// reads above it does (A244): a piece of Today and Next that another's
/// change leaves as it is.
/// What a lane shows of the day: a piece of a span ([_Shown]), or one of
/// the coordinator's marks, at its place in their order.
typedef _OnLane = Object;

/// A piece of [span] as its lane shows it, from [from] to [to], or on to
/// the day's now while [to] is null, which moves with the day and builds
/// nothing again; [last] for the latest of its span's pieces, which its
/// words under it go with; in its unit's [colour].
typedef _Shown = ({
  TodaySpan span,
  DateTime from,
  DateTime? to,
  bool last,
  Color colour,
});

/// [items] as a value: equal to another holding equal items in the same
/// order, as a list is not, so that what they build is kept while a new
/// list of the same comes (A244).
@immutable
class _Listed<T> {
  const _Listed(this.items);

  final List<T> items;

  @override
  bool operator ==(Object other) =>
      other is _Listed<T> && listEquals(other.items, items);

  @override
  int get hashCode => Object.hashAll(items);
}

class _Keeps extends StatefulWidget {
  const _Keeps({super.key, required this.value, required this.builder});

  final Object? value;
  final WidgetBuilder builder;

  @override
  State<_Keeps> createState() => _KeepsState();
}

class _KeepsState extends State<_Keeps> {
  Widget? _built;

  @override
  void didUpdateWidget(_Keeps oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _built = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _built = null;
  }

  @override
  Widget build(BuildContext context) => _built ??= widget.builder(context);
}

/// A bar's words, [child], on one line, laid out once at their own width
/// (A244): whole where they fit their room; where they don't, ending in …
/// where the room is [ellipsisFrom] wide or wider, as a [Text] cut by
/// [TextOverflow.ellipsis] ends; else not at all. As the day's edge cuts
/// their bar, they're only painted again, never measured.
class _Title extends SingleChildRenderObjectWidget {
  const _Title({required this.ellipsisFrom, required super.child});

  final double ellipsisFrom;

  @override
  SingleChildRenderObjectElement createElement() => _TitleElement(this);

  @override
  _RenderTitle createRenderObject(BuildContext context) =>
      _RenderTitle(ellipsisFrom: ellipsisFrom);

  @override
  void updateRenderObject(BuildContext context, _RenderTitle renderObject) =>
      renderObject.ellipsisFrom = ellipsisFrom;
}

/// Words that don't show are off the screen: a finder passes them by.
class _TitleElement extends SingleChildRenderObjectElement {
  _TitleElement(super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    if ((renderObject as _RenderTitle).shows) {
      super.debugVisitOnstageChildren(visitor);
    }
  }
}

class _RenderTitle extends RenderProxyBox {
  _RenderTitle({required this._ellipsisFrom});

  double _ellipsisFrom;
  set ellipsisFrom(double value) {
    if (value == _ellipsisFrom) return;
    _ellipsisFrom = value;
    markNeedsLayout();
  }

  /// Whether its words show as it was last laid out.
  bool get shows => _shows;
  bool _shows = false;

  /// Where its words are cut for the … after them, as it was last laid
  /// out; null where they show whole.
  double? _cut;

  /// The … its words end in where they're cut, in their style, made the
  /// first time they are.
  TextPainter? _ellipsis;

  final _clip = LayerHandle<ClipRectLayer>();

  /// The paragraph its words are laid out in.
  RenderParagraph? get _paragraph {
    RenderObject? object = child;
    while (object is RenderObjectWithChildMixin<RenderObject> &&
        object is! RenderParagraph) {
      object = object.child;
    }
    return object is RenderParagraph ? object : null;
  }

  BoxConstraints _free(BoxConstraints constraints) =>
      BoxConstraints(maxHeight: constraints.maxHeight);

  @override
  Size computeDryLayout(BoxConstraints constraints) => switch (child) {
    final child? => constraints.constrain(
      child.getDryLayout(_free(constraints)),
    ),
    null => constraints.smallest,
  };

  @override
  void performLayout() {
    final child = this.child;
    _cut = null;
    if (child == null) {
      _shows = false;
      size = constraints.smallest;
      return;
    }
    // At their own width, the same at every frame: laid out once.
    child.layout(_free(constraints), parentUsesSize: true);
    size = constraints.constrain(child.size);
    final room = constraints.maxWidth;
    _shows = child.size.width <= room;
    if (_shows || room < _ellipsisFrom) return;
    final paragraph = _paragraph;
    if (paragraph == null) return;
    final ellipsis = _ellipsisIn(paragraph);
    // The last place between its letters where they and the … fit.
    final limit = room - ellipsis.width;
    var fit = 0.0;
    var low = 0;
    var high = paragraph.text.toPlainText().length;
    while (low <= high) {
      final at = (low + high) ~/ 2;
      final x = paragraph
          .getOffsetForCaret(TextPosition(offset: at), Rect.zero)
          .dx;
      if (x <= limit) {
        fit = math.max(fit, x);
        low = at + 1;
      } else {
        high = at - 1;
      }
    }
    _cut = fit;
    _shows = true;
  }

  /// The … in [paragraph]'s style, laid out once in it.
  TextPainter _ellipsisIn(RenderParagraph paragraph) {
    final text = TextSpan(text: '…', style: paragraph.text.style);
    final ellipsis = _ellipsis ??= TextPainter(
      text: text,
      textDirection: paragraph.textDirection,
      textScaler: paragraph.textScaler,
      strutStyle: paragraph.strutStyle,
      textHeightBehavior: paragraph.textHeightBehavior,
      locale: paragraph.locale,
      maxLines: 1,
    );
    if (ellipsis.text != text) ellipsis.text = text;
    return ellipsis..layout();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    final cut = _cut;
    if (child == null || !_shows || cut == null) {
      _clip.layer = null;
      if (child != null && _shows) context.paintChild(child, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTWH(0, 0, cut, size.height),
      (context, offset) => context.paintChild(child, offset),
      oldLayer: _clip.layer,
    );
    if (_paragraph case final paragraph?) {
      _ellipsisIn(paragraph).paint(context.canvas, offset + Offset(cut, 0));
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _shows && super.hitTestChildren(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_shows) super.visitChildrenForSemantics(visitor);
  }

  @override
  void dispose() {
    _clip.layer = null;
    _ellipsis?.dispose();
    super.dispose();
  }
}
