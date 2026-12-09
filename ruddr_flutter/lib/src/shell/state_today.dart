import '../widgets/buttons.dart';
import 'chat_menu.dart' show chatActionsProvider;
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/state.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/chips.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/view_swap.dart';
import 'bar_panel.dart' show PanelBack;
import 'chat_area.dart' show viewRise;
import 'chat_avatar.dart';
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

/// The coordinator's lane, by the name its steps carry.
const _coordinator = 'coordinator';

/// Today and Next, for a chat with units (state.md, *Today and Next*; design
/// page 8, G, and its round 2): the selector over a lane an agent, the
/// coordinator's first with its marks, then each member's; each unit a bar
/// in its colour while it was built, reviewed or fixed, on the lane of
/// whoever did it, a wait on you hatched in the accent, a line at now and a
/// dashed one where you last read it; right of now, Next, each member's
/// queue in its order, a block a unit, and how many more than fit. No
/// legend: each bar and block shows its unit. The wheel scrolls the day
/// back through the units' days, Ctrl with it zooms at the pointer, and a
/// touchpad's two fingers move it as the wheel does, over the lanes' heads,
/// the day and Next alike: there the panel never scrolls, and at either end
/// of the days the day stops (A186). On the phone a swipe moves it back and
/// a pinch zooms it, following the fingers; 1 h, 4 h and Today set it, the
/// lanes' heads and Next staying as it moves. A mark says its words only
/// where they fit whole, clear of a later mark's, and a lane's name that
/// doesn't fit is cut in its middle, so that names that differ at their
/// end read apart. Next on the selector shows the queues alone: each member
/// with work queued keeps its head, then every block in its order, wrapping
/// as they run past the width, the day and the coordinator's lane gone; the
/// two cross-fade as the selector changes.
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
    required this.onOpen,
  });

  /// The coordinator's chat.
  final Chat chat;
  final StateView state;

  /// Opens a unit as the state's item, or on the phone reads it as its
  /// sheet opens.
  final ValueChanged<StateUnit> onOpen;

  /// The day's width at most beside Next, on the desktop and a phone turned
  /// sideways.
  static const _dayMost = 480.0;

  /// A lane's height, and the scrollbar's under the lanes.
  static const lane = 44.0;
  static const _bar = 12.0;

  /// The least and the most the day shows, in minutes, and how far back the
  /// wheel goes at the most: the watch's week.
  static const _spanLeast = 60.0;
  static const _spanMost = 24 * 60.0;

  /// Today's span at the least, a second, so that just past midnight the
  /// day still has a width to draw.
  static const _spanTiny = 1 / 60;
  static const _kept = Duration(days: 7);

  /// What it shows as it opens: the last 4 hours.
  static const _opens = _Window(240, 0);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final look = switch (FormFactor.wideOf(context)) {
      _ when !phone => _Look.desktop,
      true => _Look.sideways,
      false => _Look.upright,
    };
    // The day's right edge is now, which moves on each minute.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => DateTime(now.year, now.month, now.day, now.hour, now.minute + 1),
    );
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final team = useMemoized(() => TodayTeam.of(state, now), [state, now]);
    final extent = now.difference(team.earliest).inSeconds / 60;
    // The spans the wheel and 1 h and 4 h set are an hour at the least;
    // Today's [least] is none.
    _Window clamped(_Window window, [double least = _spanLeast]) {
      final span = window.span.clamp(least, _spanMost);
      return _Window(
        span,
        window.back.clamp(0, math.max(0, extent - span)).toDouble(),
      );
    }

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
    final glide = useAnimationController(initialValue: 1);
    useAnimation(glide);
    // What it glides between may be shorter than an hour: Today's, after
    // midnight.
    final shown = clamped(
      from.value.lerp(aim, Motion.curve.transform(glide.value)),
      math.min(_spanLeast, math.min(from.value.span, aim.span)),
    );
    void moveTo(_Window next, Duration duration, {bool isToday = false}) {
      final to = clamped(next, isToday ? _spanTiny : _spanLeast);
      final at = clamped(aim, daily.value ? _spanTiny : _spanLeast);
      daily.value = isToday;
      target.value = to;
      if (to == at) return;
      from.value = shown;
      glide.duration = duration;
      glide.forward(from: 0);
    }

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
    final lanes = [
      (name: _coordinator, chat: chat),
      for (final member in chat.members)
        (
          name: member.name,
          chat: chats.where((each) => each.id == member.chat).firstOrNull,
        ),
    ];
    // On the phone, a unit's card is its sheet, its item's history under
    // its words.
    Widget card(StateUnit unit) => UnitCard(
      unit: unit,
      place: team.placeOf(unit),
      now: now,
      history: !phone
          ? null
          : switch (unit.item) {
              final id? => switch (state.blockOf(id)) {
                final block? => (chat: chat.id, block: block),
                null => null,
              },
              null => null,
            },
      onReview: reviewsUnit(unit)
          ? () => ref
                .read(chatActionsProvider)
                .reviewUnit(chat.id, unit.name, phone: phone)
          : null,
    );
    // The selector takes a row of its own over the axis: with Next among
    // them, its choices no longer fit the lanes' heads' column, the
    // desktop's 112 px as the phone's 30 (design page 8's round 2, side).
    // It's the rail's tabs, as tall as they stand (look.md, *Tabs*).
    final selector = Align(
      alignment: Alignment.centerLeft,
      child: Tabs<_Zoom>(
        height: Tabs.heightOn(context),
        values: const [_Zoom.hour, _Zoom.four, _Zoom.today, _Zoom.next],
        chosen: chosen,
        labelOf: (zoom) => zoom.label,
        onChosen: (zoom) {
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
        },
      ),
    );

    return LayoutBuilder(
      builder: (context, room) {
        final rest = room.maxWidth - look.padding.horizontal - look.heads;
        final dayWidth = switch (look.next) {
          final next? => math.max(0.0, rest - next),
          null => (rest - look.nextLeast).clamp(look.dayLeast, _dayMost),
        };
        final nextWidth = math.max(0.0, rest - dayWidth);
        final end = now.subtract(_minutes(shown.back));
        final start = end.subtract(_minutes(shown.span));
        double xOf(DateTime at) =>
            at.difference(start).inMilliseconds / 60000 / shown.span * dayWidth;
        final ticks = _ticks(start, end, shown.span, dayWidth);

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
        void wheel(PointerSignalEvent event) {
          if (event is! PointerScrollEvent) return;
          final at = standing();
          final next = scrolled(
            at,
            event.scrollDelta,
            event.localPosition.dx - look.heads,
          );
          final moves = clamped(next) != at;
          GestureBinding.instance.pointerSignalResolver.register(event, (_) {
            if (moves) moveTo(next, motion.short);
          });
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

        // The pieces of each lane's spans that show, those begun later
        // covering those before.
        final pieces = {
          for (final lane in lanes)
            lane.name: [
              for (final piece in piecesOf([
                for (final span in team.spans)
                  if (span.lane == lane.name) span,
              ], now))
                if (piece.to.isAfter(start) && piece.from.isBefore(end)) piece,
            ],
        };
        final marks = [
          for (final mark in team.marks)
            if (!mark.at.isBefore(start) && !mark.at.isAfter(end)) mark,
        ];
        // Where each mark in sight says its words, by its place in [marks]:
        // the latest first, each where its words fit whole in the day and
        // clear of a later one's, else none, its card telling them (A186);
        // upright, only the latest's, for the room.
        final latestFirst = [...marks.indexed]
          ..sort(
            (a, b) => switch (b.$2.at.compareTo(a.$2.at)) {
              0 => b.$1.compareTo(a.$1),
              final by => by,
            },
          );
        final wordsLeft = <int, double>{};
        final worded = <({double left, double right})>[];
        for (final (index, mark)
            in look.allWords ? latestFirst : latestFirst.take(1)) {
          final (:left, :width) = _markWordsOf(
            context,
            mark,
            x: xOf(mark.at),
            width: dayWidth,
          );
          final right = left + width;
          final fits =
              left >= 0 &&
              right <= dayWidth + .5 &&
              worded.every(
                (other) => right <= other.left || left >= other.right,
              );
          if (!fits) continue;
          wordsLeft[index] = left;
          worded.add((left: left, right: right));
        }
        final seen = state.seenAt;

        Widget day(double? readMs) {
          final readX = readMs == null
              ? null
              : xOf(DateTime.fromMillisecondsSinceEpoch(readMs.round()));
          final readShows = readX != null && readX >= 0 && readX <= dayWidth;
          return Stack(
            children: [
              Column(
                children: [
                  SizedBox(
                    height: look.axis,
                    child: _Axis(
                      ticks: [
                        for (final tick in ticks)
                          (x: xOf(tick), label: _tickLabel(tick, now)),
                      ],
                      read: readShows && seen != null
                          ? (
                              x: readX,
                              label: 'read ${lineTimeLabel(seen, now)}',
                            )
                          : null,
                      width: dayWidth,
                      look: look,
                    ),
                  ),
                  for (final (index, lane) in lanes.indexed)
                    _LaneDay(
                      last: index == lanes.length - 1,
                      gridlines: [for (final tick in ticks) xOf(tick)],
                      children: [
                        for (final piece in pieces[lane.name]!)
                          ..._pieceViews(
                            context,
                            piece,
                            now: now,
                            xOf: xOf,
                            width: dayWidth,
                            colour: team.colourOf(piece.span.unit, palette),
                            allWords: look.allWords,
                            card: card,
                            onOpen: onOpen,
                          ),
                        if (lane.name == _coordinator)
                          for (final (index, mark) in marks.indexed)
                            ..._markViews(
                              context,
                              mark,
                              x: xOf(mark.at),
                              wordsLeft: wordsLeft[index],
                              card: card,
                              onOpen: onOpen,
                            ),
                      ],
                    ),
                  SizedBox(
                    height: _bar,
                    child: _Scrollbar(
                      extent: extent,
                      span: shown.span,
                      back: shown.back,
                    ),
                  ),
                ],
              ),
              if (readShows)
                Positioned(
                  left: readX - .5,
                  top: look.axis,
                  height: lane * lanes.length,
                  child: const IgnorePointer(child: ReadLine()),
                ),
            ],
          );
        }

        Widget days = seen == null
            ? day(null)
            : TweenAnimationBuilder<double>(
                // Mark all read glides it to the time it reads up to.
                tween: Tween(end: seen.millisecondsSinceEpoch.toDouble()),
                duration: motion.medium,
                curve: Motion.curve,
                builder: (context, readMs, _) => day(readMs),
              );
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
                    _LaneHead(
                      name: lane.name,
                      chat: lane.chat,
                      named: look.named,
                      last: index == lanes.length - 1,
                    ),
                ],
              ),
            ),
            SizedBox(width: dayWidth, child: days),
            SizedBox(
              width: nextWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _NextHead(now: now, look: look),
                  for (final (index, lane) in lanes.indexed)
                    _NextLane(
                      units: team.next[lane.name] ?? const [],
                      width: nextWidth,
                      last: index == lanes.length - 1,
                      look: look.beside,
                      card: card,
                      onOpen: onOpen,
                    ),
                ],
              ),
            ),
          ],
        );
        // The wheel and a touchpad's two fingers anywhere over the lanes'
        // heads, the day and Next, its axis too, are the day's (A186).
        withDay = Listener(
          behavior: HitTestBehavior.opaque,
          onPointerSignal: wheel,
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
        // Next alone: each member with work queued, its head then its
        // blocks, the coordinator's lane, which holds only marks, gone with
        // the day. A member's lane opens in as work comes to its queue, and
        // folds away with its last block as that starts (motion.md,
        // *Lists*).
        final queued = [
          for (final lane in lanes)
            if (lane.name != _coordinator &&
                (team.next[lane.name] ?? const []).isNotEmpty)
              lane,
        ];
        final nextAlone = GlideColumn(
          key: const ValueKey(_Zoom.next),
          children: [
            for (final (index, lane) in queued.indexed)
              Container(
                key: ValueKey((_Zoom.next, lane.name)),
                constraints: const BoxConstraints(minHeight: TodayAndNext.lane),
                decoration: _laneEdges(
                  palette,
                  last: index == queued.length - 1,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: look.heads,
                      child: _LaneFace(
                        name: lane.name,
                        chat: lane.chat,
                        named: look.named,
                      ),
                    ),
                    _NextLane(
                      units: team.next[lane.name]!,
                      width: rest,
                      last: index == queued.length - 1,
                      look: look.alone,
                      card: card,
                      onOpen: onOpen,
                    ),
                  ],
                ),
              ),
          ],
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
    required this.nextInset,
    required this.nextGap,
    required this.allWords,
    required this.beside,
    required this.alone,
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
  final double nextInset;
  final double nextGap;

  /// Whether every mark whose words fit and every bar says its words, or
  /// only the latest mark and the bars at now, for the room.
  final bool allWords;

  /// How a member's Next draws its blocks beside the day, and alone.
  final _NextLook beside;
  final _NextLook alone;

  static const desktop = _Look(
    padding: EdgeInsets.fromLTRB(26, 2, 10, 0),
    heads: 112,
    named: true,
    axis: 26,
    type: _type,
    axisTop: 7,
    nextLeast: 12 + NextBlock.desktopWidth + 6 + 24,
    dayLeast: 200,
    nextInset: 8,
    nextGap: 10,
    allWords: true,
    beside: _NextLook.beside,
    alone: _NextLook.alone,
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
    alone: _NextLook.alone,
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
    alone: _NextLook.alone,
  );
}

/// How a member's Next draws its blocks: beside the day, as many as fit
/// and how many more after them (the page's `.lq`); upright, one block and
/// how many more under it (round 2's `.tgp .lq`); or alone, every block,
/// wrapping as they run past the width (round 2's `.lnq`).
@immutable
class _NextLook {
  const _NextLook({
    required this.block,
    required this.blockHeight,
    required this.blockType,
    required this.inset,
    this.one = false,
    this.wraps = false,
  });

  /// Its blocks' width, height and type.
  final double block;
  final double blockHeight;
  final double blockType;

  /// The room before its first block, after the line at now.
  final double inset;

  /// Whether it holds one block, how many more under it.
  final bool one;

  /// Whether it holds every block, in lines.
  final bool wraps;

  static const beside = _NextLook(
    block: NextBlock.desktopWidth,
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

  static const alone = _NextLook(
    block: 108,
    blockHeight: 22,
    blockType: 11,
    inset: 4,
    wraps: true,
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

/// How wide [words] are drawn in [style] under [context], on one line.
double _widthOf(BuildContext context, String words, TextStyle style) =>
    (TextPainter(
      text: TextSpan(
        text: words,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout()).width;

/// What the day shows: [span] minutes, up to [back] minutes before now.
@immutable
class _Window {
  const _Window(this.span, this.back);

  final double span;
  final double back;

  _Window lerp(_Window to, double t) =>
      _Window(lerpDouble(span, to.span, t)!, lerpDouble(back, to.back, t)!);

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
List<DateTime> _ticks(DateTime start, DateTime end, double span, double width) {
  const steps = [5, 10, 15, 30, 60, 120, 180, 360, 720, 1440];
  final step = steps.firstWhere(
    (step) => step * width / span >= 100,
    orElse: () => steps.last,
  );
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
String _tickLabel(DateTime tick, DateTime now) =>
    tick.hour == 0 && tick.minute == 0
    ? dayLabel(tick, now)
    : stampLabel(tick, tick);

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

  final pieces = <TodayPiece>[];
  for (final (index, (at: _, :span)) in sorted.indexed) {
    var parts = [(span.from, span.to ?? now)];
    for (final (place, (at: _, span: other)) in sorted.indexed) {
      if (place == index || !covers(other, place, span, index)) continue;
      final (cutFrom, cutTo) = (other.from, other.to ?? now);
      // One with no length, as a park's fix, cuts nothing.
      if (!cutTo.isAfter(cutFrom)) continue;
      parts = [
        for (final (from, to) in parts) ...[
          if (cutFrom.isAfter(from))
            (from, cutFrom.isBefore(to) ? cutFrom : to),
          if (cutTo.isBefore(to)) (cutTo.isAfter(from) ? cutTo : from, to),
        ],
      ].where((part) => part.$2.isAfter(part.$1)).toList();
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
    required this.spans,
    required this.next,
    required this.inHand,
    required this.waitOnYou,
    required this._places,
    required this.marks,
    required this.coloured,
    required this.earliest,
  });

  /// [state]'s team at [now].
  factory TodayTeam.of(StateView state, DateTime now) {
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
    // When each unit came to its reviewer: its latest done by [at].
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
    for (final review in reviews) {
      (byReviewer[review.lane] ??= []).add(review);
    }
    for (final MapEntry(key: reviewer, value: theirs) in byReviewer.entries) {
      bool takes(TodaySpan review, DateTime at) =>
          !review.from.isAfter(at) &&
          (review.to == null || review.to!.isAfter(at));
      final left = [
        for (final review in theirs)
          if (review.to == null || review.to!.isAfter(review.from)) review,
      ];
      DateTime? free;
      while (true) {
        final from = free;
        if (from != null) {
          left.removeWhere(
            (review) => review.to != null && !review.to!.isAfter(from),
          );
        }
        if (left.isEmpty) break;
        final at = from != null && left.any((review) => takes(review, from))
            ? from
            : left
                  .map((review) => review.from)
                  .reduce((a, b) => a.isBefore(b) ? a : b);
        final taken = left
            .where((review) => takes(review, at))
            .reduce(
              (a, b) => doneBy(b.unit, b.from).isBefore(doneBy(a.unit, a.from))
                  ? b
                  : a,
            );
        left.remove(taken);
        spans.add(taken.from.isBefore(at) ? taken._startingAt(at) : taken);
        // Under review still: the rest wait.
        if (taken.to == null) break;
        free = taken.to;
      }
      for (final review in left) {
        if (review.to == null) {
          (waiting[reviewer] ??= []).add((
            at: doneBy(review.unit, review.from),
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
              label: '${unit.title} landed',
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
    final firsts = {
      for (final unit in state.units)
        unit.name: unit.steps.firstOrNull?.at ?? now,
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
    final week = now.subtract(TodayAndNext._kept);
    var earliest = now;
    for (final at in [
      for (final unit in state.units)
        for (final step in unit.steps) step.at,
      for (final mark in marks) mark.at,
    ]) {
      if (at.isBefore(earliest)) earliest = at;
    }
    return TodayTeam._(
      spans: spans,
      next: next,
      inHand: inHand,
      waitOnYou: waitOnYou,
      places: places,
      marks: marks,
      coloured: [for (final (at: _, :unit) in coloured) unit],
      earliest: earliest.isBefore(week) ? week : earliest,
    );
  }

  /// The spans begun, a review's from when its reviewer took it.
  final List<TodaySpan> spans;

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

  /// The units with a bar, in the order each first appeared, which gives
  /// each its colour.
  final List<StateUnit> coloured;

  /// How far back the wheel goes: the units' earliest step, a week back at
  /// the most.
  final DateTime earliest;

  /// [unit]'s colour: the drawing's hues, in the order the units first
  /// appeared, again from the first after the fourth.
  Color colourOf(StateUnit unit, Palette palette) {
    final at = coloured.indexWhere((each) => each.name == unit.name);
    final (hue, share) = switch (at < 0 ? 0 : at % 4) {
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
  /// a park to its release, its drop or its land. A hold ends the work, the
  /// review or the park it takes, which goes on from its release;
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
        case UnitStepKind.passed:
          endReview(at, ReviewEnd.passed);
          stands = UnitStatus.passed;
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

/// A mark on the coordinator's lane: a unit landed, handed over or back to
/// its review, or a release, the routine's.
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

  /// Whether it marks a landing, in the positive's colour.
  final bool landed;
  final String label;
}

/// Where [unit] stands, as its marker draws it.
Stand _standOf(StateUnit unit) => switch (unit.status) {
  UnitStatus.queued ||
  UnitStatus.held ||
  UnitStatus.dropped ||
  UnitStatus.other => Stand.next,
  UnitStatus.landed => Stand.done,
  _ => Stand.on,
};

/// Where [unit] stands, in a few words (A91b, its card): `Up next`, `Under
/// way since 18:12`, `In review`, `Fixing round 2's findings`, `Passed, to
/// land`, `Parked, waits on you`, `Held`, `Landed at 17:30`, `Dropped`.
String unitStatusWords(StateUnit unit, DateTime now) {
  UnitStep? last(UnitStepKind kind) =>
      unit.steps.where((step) => step.kind == kind).lastOrNull;
  final findings = last(UnitStepKind.findings);
  return switch (unit.status) {
    UnitStatus.queued => 'Up next',
    UnitStatus.working => switch (unit.startedAt) {
      final at? => 'Under way since ${lineTimeLabel(at, now)}',
      null => 'Under way',
    },
    UnitStatus.review => 'In review',
    UnitStatus.fixing => switch (findings) {
      final step? => "Fixing round ${step.round}'s findings",
      null => 'Fixing its findings',
    },
    UnitStatus.passed => 'Passed, to land',
    UnitStatus.parked => 'Parked, waits on you',
    UnitStatus.held => 'Held',
    UnitStatus.landed => switch (last(UnitStepKind.landed)) {
      final step? => 'Landed at ${lineTimeLabel(step.at, now)}',
      null => 'Landed',
    },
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
    final sheet = Popover.inSheet(context);
    final stands = unitStatusWords(unit, now);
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
        ItemHistory(
          chat: chat,
          block: block,
          unit: unit.name,
          now: now,
          titleAt: StateMarker.size + _gap,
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
        Expanded(child: level(line, Text(title, style: style))),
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
/// patch handed in, its done, and not landed or dropped.
bool reviewsUnit(StateUnit unit) =>
    unit.status != UnitStatus.landed &&
    unit.status != UnitStatus.dropped &&
    unit.steps.any((step) => step.kind == UnitStepKind.done);

/// [child], something of [unit]'s on Today and Next: a rest on it shows
/// its [card], and a click opens it ([onOpen]). On the phone a tap opens
/// its card as the phone's sheet, and tells [onOpen] too, taking a
/// finger's touch around it.
Widget _ofUnit({
  required StateUnit unit,
  required Widget Function(StateUnit unit) card,
  required ValueChanged<StateUnit> onOpen,
  required Widget child,
}) => Popover(
  hover: true,
  // Its card grows down with its title, and over it near the window's foot
  // (L166).
  orAbove: true,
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
              if (sheet) toggle();
              onOpen(unit);
            },
            child: child,
          ),
        ),
      ),
    );
  },
  // Its Review closes it as it opens the review (A117).
  panel: (context, close) => _CardCloses(close: close, child: card(unit)),
);

/// The bar and its words under it for [piece], in a lane [width] wide: a
/// bar that ended says its words only with [allWords], for the room.
List<Widget> _pieceViews(
  BuildContext context,
  TodayPiece piece, {
  required DateTime now,
  required double Function(DateTime at) xOf,
  required double width,
  required Color colour,
  required bool allWords,
  required Widget Function(StateUnit unit) card,
  required ValueChanged<StateUnit> onOpen,
}) {
  final span = piece.span;
  final left = xOf(piece.from);
  final right = xOf(piece.to);
  final shownLeft = math.max(0.0, left);
  final shownRight = math.min(width, right);
  if (shownRight - shownLeft < 1) return const [];
  final palette = Palette.of(context);
  // It goes on at now: its span hasn't ended, and nothing covers it since.
  final open = span.to == null && !piece.to.isBefore(now);
  final under = !piece.last
      ? null
      : switch (span.work) {
          TodayWork.wait when open => 'waits on you',
          TodayWork.review when open =>
            span.round >= 2 ? 're-review' : 'review',
          TodayWork.review when span.askedFixes && allWords => 'asked fixes',
          _ => null,
        };
  final style = TextStyle(
    fontSize: _small,
    color: span.work == TodayWork.wait ? palette.ink : palette.ink3,
    fontWeight: span.work == TodayWork.wait ? FontWeight.w500 : FontWeight.w400,
  );
  return [
    Positioned(
      left: shownLeft,
      top: 6,
      width: shownRight - shownLeft,
      height: TodayBar.height,
      child: _ofUnit(
        unit: span.unit,
        card: card,
        onOpen: onOpen,
        child: TodayBar(
          span: span,
          colour: colour,
          live: open && span.work != TodayWork.wait,
          cutStart: left < 0,
          cutEnd: right > width,
          width: shownRight - shownLeft,
        ),
      ),
    ),
    if (under != null)
      if (open)
        Positioned(
          right: math.max(3.0, width - shownRight + 3),
          top: 28,
          child: Text(under, maxLines: 1, softWrap: false, style: style),
        )
      else
        Positioned(
          left: shownLeft,
          top: 28,
          child: Text(under, maxLines: 1, softWrap: false, style: style),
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
    required this.width,
  });

  final TodaySpan span;
  final Color colour;

  /// Whether it goes on at now.
  final bool live;

  /// Whether the day's edges cut it at its start, or at its end.
  final bool cutStart;
  final bool cutEnd;
  final double width;

  /// The width a bar shows its title in at the least, ending in … when it
  /// has less room; narrower, only words that fit whole show.
  static const _titleLeast = 44.0;

  /// How tall it stands on its lane.
  static const height = 20.0;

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
    final room = width - 10;
    final shows =
        words.isNotEmpty &&
        (width >= _titleLeast || _widthOf(context, words, style) <= room);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(color: colour, borderRadius: radius),
      foregroundDecoration: live
          ? BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: palette.ink2, width: 1.5),
            )
          : null,
      alignment: Alignment.centerLeft,
      child: shows
          ? Text(
              words,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: style,
            )
          : null,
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

/// A mark's words under it (the page's `.ml`), in the faint ink.
TextStyle _markWordsStyle(BuildContext context) =>
    TextStyle(fontSize: _small, color: Palette.of(context).ink3);

/// Where [mark]'s words would stand under it, at [x] in a lane [width]
/// wide, and how wide they are with the page's room around them: in the
/// middle under it, or at its right end near the day's where they'd run
/// past it.
({double left, double width}) _markWordsOf(
  BuildContext context,
  TodayMark mark, {
  required double x,
  required double width,
}) {
  final words = _widthOf(context, mark.label, _markWordsStyle(context)) + 6;
  final centred = x - words / 2;
  return (
    left: centred + words > width
        ? math.min(width, x + 19) - words
        : math.max(0.0, centred),
    width: words,
  );
}

/// A mark on the coordinator's lane (the page's `.mark`), at [x]: a ring on
/// the page, its glyph in it, and its words under it from [wordsLeft] where
/// they show ([_markWordsOf]). A rest on a unit's ring shows its card, and
/// on a release's, its words in a tip, which a tap shows on the phone.
List<Widget> _markViews(
  BuildContext context,
  TodayMark mark, {
  required double x,
  required double? wordsLeft,
  required Widget Function(StateUnit unit) card,
  required ValueChanged<StateUnit> onOpen,
}) {
  final palette = Palette.of(context);
  final ring = TodayMarkView(mark: mark);
  return [
    Positioned(
      left: x - TodayMarkView.size / 2,
      top: 5,
      child: switch (mark.unit) {
        final unit? => _ofUnit(
          unit: unit,
          card: card,
          onOpen: onOpen,
          child: ring,
        ),
        // A release has no card: a rest on it says its words, whether they
        // show under it or gave way to a later mark's, and on the phone a
        // tap does (A186).
        null => Tip(tip: mark.label, onPhoneTap: true, child: ring),
      },
    ),
    if (wordsLeft != null)
      Positioned(
        left: wordsLeft,
        top: 25,
        child: IgnorePointer(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            color: palette.page,
            child: Text(
              mark.label,
              maxLines: 1,
              softWrap: false,
              style: _markWordsStyle(context),
            ),
          ),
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

/// The dashed line where you last read it (the page's `.rdl`).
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

/// The axis over the day (the page's `.ax`): each hour's time at its
/// gridline, and where you last read it, in ink; an hour's too near those
/// words, or the day's edges, goes unsaid.
class _Axis extends StatelessWidget {
  const _Axis({
    required this.ticks,
    required this.read,
    required this.width,
    required this.look,
  });

  final List<({double x, String label})> ticks;
  final ({double x, String label})? read;
  final double width;

  /// Its type and where its words stand, as Today and Next lays it out.
  final _Look look;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final style = TextStyle(
      fontSize: look.type,
      color: palette.ink3,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Widget at(double x, String label, TextStyle style) => Positioned(
      left: x,
      top: look.axisTop,
      child: FractionalTranslation(
        translation: const Offset(-.5, 0),
        child: Text(label, maxLines: 1, softWrap: false, style: style),
      ),
    );
    final read = this.read;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final tick in ticks)
          if (tick.x >= 14 &&
              tick.x <= width - 14 &&
              (read == null || (tick.x - read.x).abs() >= 52))
            at(tick.x, tick.label, style),
        if (read != null)
          at(
            read.x,
            read.label,
            style.copyWith(color: palette.ink2, fontWeight: FontWeight.w500),
          ),
      ],
    );
  }
}

/// A lane's head (the page's `.lh`): its [_LaneFace], between its lines.
class _LaneHead extends StatelessWidget {
  const _LaneHead({
    required this.name,
    required this.chat,
    required this.named,
    required this.last,
  });

  final String name;
  final Chat? chat;
  final bool named;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
    height: TodayAndNext.lane,
    decoration: _laneEdges(Palette.of(context), last: last),
    child: _LaneFace(name: name, chat: chat, named: named),
  );
}

/// Whose a lane is: its agent's avatar, and its name beside it where the
/// lanes are [named], cut in its middle where it doesn't fit; upright on
/// the phone, its face alone (design page 8's round 2, `.tgp .lh`).
class _LaneFace extends StatelessWidget {
  const _LaneFace({
    required this.name,
    required this.chat,
    required this.named,
  });

  final String name;

  /// Its agent's chat; null for one the window doesn't have.
  final Chat? chat;
  final bool named;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final chat = this.chat;
    return Row(
      spacing: 7,
      children: [
        if (chat != null)
          ChatAvatar(chat: chat, size: 24, dot: false, ring: palette.page),
        // Cut in its middle where it doesn't fit, so that names that
        // differ at their end read apart (A186).
        if (named)
          Flexible(
            child: MiddleCut(
              name,
              style: TextStyle(
                fontSize: FontSizes.s,
                fontWeight: FontWeight.w500,
                color: palette.ink,
              ),
            ),
          ),
      ],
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
/// what's on it, cut at its edges.
class _LaneDay extends StatelessWidget {
  const _LaneDay({
    required this.last,
    required this.gridlines,
    required this.children,
  });

  final bool last;
  final List<double> gridlines;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      height: TodayAndNext.lane,
      decoration: _laneEdges(palette, last: last),
      child: ClipRect(
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _Gridlines(gridlines, palette.line)),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _Gridlines extends CustomPainter {
  const _Gridlines(this.xs, this.colour);

  final List<double> xs;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = colour;
    for (final x in xs) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_Gridlines old) =>
      old.colour != colour || !_same(old.xs, xs);

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var at = 0; at < a.length; at++) {
      if (a[at] != b[at]) return false;
    }
    return true;
  }
}

/// Where the day sits in the days the wheel goes back through (the page's
/// `.sb`): a thumb as long as it is of them, none while it shows them all.
class _Scrollbar extends StatelessWidget {
  const _Scrollbar({
    required this.extent,
    required this.span,
    required this.back,
  });

  final double extent;
  final double span;
  final double back;

  @override
  Widget build(BuildContext context) {
    if (extent <= span) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, room) {
        final track = room.maxWidth - 1;
        final thumb = math.max(16.0, track * span / extent);
        final left = (extent - back - span) / (extent - span) * (track - thumb);
        return Stack(
          children: [
            Positioned(
              left: left,
              top: 4,
              width: thumb,
              height: 4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Palette.of(context).ink4,
                  borderRadius: BorderRadius.circular(Radii.round),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Next's head (the page's `.nx`): now's time, in the accent, on the line
/// at now, and Next.
class _NextHead extends StatelessWidget {
  const _NextHead({required this.now, required this.look});

  final DateTime now;

  /// Its height, type and room, as the axis beside it has them.
  final _Look look;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final style = TextStyle(fontSize: look.type, fontWeight: FontWeight.w600);
    return Container(
      height: look.axis,
      padding: EdgeInsets.only(left: look.nextInset),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: palette.accent, width: 1.5)),
      ),
      child: Row(
        spacing: look.nextGap,
        children: [
          // Cut short too where the chat area narrows, as a page given the
          // window takes its room.
          Flexible(
            child: Text(
              'now ${stampLabel(now, now)}',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(color: palette.accent),
            ),
          ),
          Flexible(
            child: Text(
              'Next',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(color: palette.ink3),
            ),
          ),
        ],
      ),
    );
  }
}

/// A member's Next (the page's `.lq`): its queue in its order, a block a
/// unit, as many as fit in [width], and how many more, which a rest on
/// lists, each by its marker and title (L136); upright on the phone, one
/// block and how many more under it; alone, every block, in as many lines
/// as they take ([_NextLook]). A block that comes opens in at its place,
/// and one that goes folds away as the rest glide to theirs.
class _NextLane extends StatelessWidget {
  const _NextLane({
    required this.units,
    required this.width,
    required this.last,
    required this.look,
    required this.card,
    required this.onOpen,
  });

  final List<StateUnit> units;
  final double width;
  final bool last;
  final _NextLook look;
  final Widget Function(StateUnit unit) card;
  final ValueChanged<StateUnit> onOpen;

  /// The room between blocks, and how many more's.
  static const _gap = 6.0;
  static const _more = 24.0;

  /// How many more's line under a block, upright.
  static const _moreUnder = 14.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final step = look.block + _gap;
    // Alone it stands in its lane's row, which draws its lines; beside the
    // day, after the line at now.
    final room = width - (look.wraps ? 0 : 1.5) - look.inset;
    // As many places as the lane has room for, whatever comes and goes, so
    // that a block keeps its size and place as it folds away, the last one
    // too.
    final places = look.one
        ? 1
        : math.max(look.wraps ? 1 : 0, (room + _gap) ~/ step);
    final fit = switch (look) {
      _NextLook(wraps: true) => units.length,
      _NextLook(one: true) => math.min(1, units.length),
      _ when units.length * step - _gap <= room => units.length,
      _ => math.max(0, (room - _more) ~/ step),
    };
    final more = units.length - fit;
    final blocks = SizedBox(
      width: places * step - _gap,
      child: GlideColumn(
        children: [
          for (final unit in units.take(fit))
            GlideTile(
              key: ValueKey(unit.name),
              columns: places,
              across: _gap,
              down: _gap,
              child: _ofUnit(
                unit: unit,
                card: card,
                onOpen: onOpen,
                child: NextBlock(
                  unit: unit,
                  width: look.block,
                  height: look.blockHeight,
                  fontSize: look.blockType,
                ),
              ),
            ),
        ],
      ),
    );
    if (look.wraps) {
      return Container(
        width: width,
        padding: EdgeInsets.fromLTRB(look.inset, 11, 0, 10),
        alignment: Alignment.topLeft,
        child: blocks,
      );
    }
    return Container(
      height: TodayAndNext.lane,
      padding: EdgeInsets.fromLTRB(look.inset, 6, 0, 0),
      decoration: _laneEdges(palette, last: last, left: palette.accent),
      alignment: Alignment.topLeft,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (places > 0) blocks,
          if (more > 0)
            Positioned(
              left: look.one ? 0 : fit * step,
              top: look.one ? look.blockHeight + 1 : 0,
              child: _MoreUnits(
                units: units.skip(fit).toList(),
                height: look.one ? _moreUnder : look.blockHeight,
                fontSize: look.one ? _small : _type,
                onOpen: onOpen,
              ),
            ),
        ],
      ),
    );
  }
}

/// How many more units than fit, as `+3` (the page's `.qm`), on a line
/// [height] tall, which a rest on lists, each by its marker and title, in
/// their order (L136), as a block's card shows: a click on one opens it
/// ([onOpen]).
class _MoreUnits extends StatelessWidget {
  const _MoreUnits({
    required this.units,
    required this.height,
    this.fontSize = _type,
    required this.onOpen,
  });

  final List<StateUnit> units;
  final double height;
  final double fontSize;
  final ValueChanged<StateUnit> onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Popover(
      hover: true,
      anchor: (context, _) => Text(
        '+${units.length}',
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w500,
          height: height / fontSize,
          color: palette.ink3,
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
                onOpen(unit);
              },
            ),
        ],
      ),
    );
  }
}

/// A unit in a member's Next (the page's `.qb`): its marker, empty, and its
/// title, all the same size, with no estimate; raised in ink under the
/// pointer. Its size is the desktop's unless given, as upright on the
/// phone and in Next alone there (design page 8's round 2).
class NextBlock extends HookWidget {
  const NextBlock({
    super.key,
    required this.unit,
    this.width = NextBlock.desktopWidth,
    this.height = NextBlock.desktopHeight,
    this.fontSize = _type,
  });

  final StateUnit unit;
  final double width;
  final double height;
  final double fontSize;

  /// Its size on the desktop.
  static const desktopWidth = 96.0;
  static const desktopHeight = 20.0;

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
            border: Border.all(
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
                unit.kind == StateKind.feature ? Glyphs.feature : Glyphs.fix,
                size: 11,
                color: palette.ink3,
              ),
              Flexible(
                child: Text(
                  unit.title,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w500,
                    color: Color.lerp(palette.ink2, palette.ink, t),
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
    required this.team,
    required this.member,
    required this.now,
    required this.onOpen,
    this.onReview,
  });

  final TodayTeam team;

  /// The member's name in its team.
  final String member;
  final DateTime now;

  /// Opens a unit as the state's item.
  final ValueChanged<StateUnit> onOpen;

  /// Opens a unit's row in its team's review, from its card (A117).
  final ValueChanged<StateUnit>? onReview;

  /// The column's width, as the page draws it.
  static const width = 84.0;

  /// The room a dot takes with the gap after it, and how many more's.
  static const _step = UnitDot.size + 6;
  static const _more = 24.0;

  @override
  Widget build(BuildContext context) {
    final held = {
      for (final unit in team.inHand[member] ?? const <StateUnit>[]) unit.name,
    };
    final seen = <String>{};
    final units = [
      for (final unit in [...?team.inHand[member], ...?team.next[member]])
        if (seen.add(unit.name)) unit,
    ];
    // In the room its row gives it, which a narrow window makes less than
    // the page's.
    return LayoutBuilder(
      builder: (context, room) =>
          _dots(units, held, room.hasBoundedWidth ? room.maxWidth : width),
    );
  }

  /// [units], those [held] in hand filled, as many as fit in [room] and how
  /// many more.
  Widget _dots(List<StateUnit> units, Set<String> held, double room) {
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
                        card: (unit) => UnitCard(
                          unit: unit,
                          place: team.placeOf(unit),
                          now: now,
                          onReview: switch (onReview) {
                            final onReview? when reviewsUnit(unit) =>
                              () => onReview(unit),
                            _ => null,
                          },
                        ),
                        onOpen: onOpen,
                        child: UnitDot(
                          unit: unit,
                          inHand: held.contains(unit.name),
                          waits: team.waitOnYou.contains(unit.name),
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
                units: units.skip(fit).toList(),
                height: UnitDot.height,
                onOpen: onOpen,
              ),
            ),
        ],
      ),
    );
  }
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
