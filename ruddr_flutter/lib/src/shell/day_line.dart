import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../widgets/quiet_scrollbar.dart';
import 'time.dart';

// A chat's line of days (scroll.md, *A chat's thread shows its days*;
// design page 18, 5 and 6; scroll/p3 A): in place of the thumb while you
// scroll its thread, a hairline with no background, each day a small dot
// named beside it, the day you're in darker, the stretch on screen a
// thicker part of the line. Days get less room the further back they go,
// on a log scale, and older days fold up into its top, named by week, then
// by month where they'd crowd.

/// A day of a chat as its line places it: its [date], when its first
/// message came, [at], and where it starts in what the thread's scrollbar
/// measures, [y].
@immutable
class LineDay {
  const LineDay({required this.date, required this.at, required this.y});

  final DateTime date;
  final DateTime at;
  final double y;
}

/// What a share of the line stands for: one day, or a week or a month of
/// them folded where they'd crowd, from its first day on.
@immutable
class _Unit {
  const _Unit({required this.first, required this.name});

  /// Its first day.
  final LineDay first;

  /// What the line names it.
  final String name;
}

/// How the line's days fold: one a unit, a week of them, or a month.
enum _Fold { day, week, month }

/// The room the newest unit's rank gives it on the line: the log scale's
/// step, today and yesterday taking nearly half (page 18's `.tl`).
double _weightOf(int rank) => 1 / (rank + 1.4);

/// The line of [days], the oldest first, in [edge]'s place: as page 18
/// draws it (`.tl`), [now] naming today and yesterday so. Resting on it
/// keeps it, and a day underlines as you rest on it; a click on a day goes
/// to it ([onDay]). Dragging the stretch on screen scrolls there ([onDrag]),
/// the day and time beside it as [timeAt] tells them, and letting go opens
/// the thread there ([onLetGo]): each told where the stretch stands in what
/// the line measures, and when that is by the line's own days, where it
/// stands among them. On the [phone], only a handle shows over
/// it, as a fling brings it, and the line with its days while you drag it.
class DayLine extends StatefulWidget {
  const DayLine({
    super.key,
    required this.edge,
    required this.days,
    required this.now,
    required this.timeAt,
    required this.onDay,
    required this.onDrag,
    required this.onLetGo,
    this.phone = false,
  });

  final ScrollEdge edge;

  /// The chat's days as the line places them now, the oldest first.
  final List<LineDay> Function() days;

  final DateTime now;

  /// When the message at [at] in what the line measures came, [onTheLine]
  /// by where it stands among the line's days.
  final DateTime? Function(double at, DateTime? onTheLine) timeAt;

  final ValueChanged<LineDay> onDay;
  final ValueChanged<double> onDrag;
  final void Function(double at, DateTime? onTheLine) onLetGo;
  final bool phone;

  /// How far in from the thread's top and foot the line runs (`.tl`).
  static const inset = 14.0;

  /// How far in from the edge the hairline stands (`.tl .ln`), its days'
  /// names stand (`.dn`), and how wide the band is that reaching for the
  /// line takes.
  static const lineIn = 10.0, namesIn = 24.0, band = 20.0;

  /// The least room a day takes on the line before older ones fold.
  static const minRoom = 16.0;

  @override
  State<DayLine> createState() => _DayLineState();
}

class _DayLineState extends State<DayLine> {
  /// The unit you rest on, by its first day's date.
  DateTime? _resting;

  /// While you drag the stretch on screen: where its top stands on the
  /// line, under your pointer, however what the line measures changes
  /// meanwhile, as the thread lays out what it scrolls to.
  double? _dragLine;

  /// The units of the last layout, for a drag to go back from the line to
  /// the thread.
  _Layout? _layout;

  /// Where the stretch on screen was last drawn on the line, its top and
  /// its foot; where it stood as the latest correction began, which it
  /// glides from; and which correction that was.
  (double, double)? _drawn;
  (double, double)? _gliding;
  int? _correction;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) => AnimatedBuilder(
      animation: Listenable.merge([widget.edge, widget.edge.shown]),
      builder: (context, _) => _line(context, room.biggest),
    ),
  );

  Widget _line(BuildContext context, Size size) {
    final palette = Palette.of(context);
    final height = math.max(0.0, size.height - 2 * DayLine.inset);
    final edge = widget.edge;
    final place = edge.target;
    final layout = _layout = _Layout.of(
      widget.days(),
      widget.now,
      height: height,
      whole: place.whole,
    );
    final dragLine = _dragLine;
    final at = dragLine == null ? place.at : layout.atOf(dragLine);
    var top = dragLine ?? layout.lineOf(at);
    var foot = math.max(top + 6, layout.lineOf(at + place.view));
    // A correction, as a page that came in above moves the days under a
    // still view, glides the stretch on screen from where it was drawn on
    // the line, across the line, to where it now stands (scroll.md).
    if (edge.corrections != _correction) {
      _correction = edge.corrections;
      _gliding = _drawn;
    }
    if (_gliding case (
      final fromTop,
      final fromFoot,
    ) when dragLine == null && edge.correction < 1) {
      top = lerpDouble(fromTop, top, edge.correction)!;
      foot = lerpDouble(fromFoot, foot, edge.correction)!;
    }
    _drawn = (top, foot);
    final here = layout.unitAt(at + place.view / 2);
    final shown = edge.shown.value;
    final dragging = dragLine != null;
    final phone = widget.phone;
    // On the phone, the line, its dots and the stretch on screen show only
    // as you drag its handle, and the day beside the handle alone names one
    // (scroll.md; the coordinator, A105).
    final line = !phone || dragging;
    final ink = palette.ink;

    Widget name(int index, double y) {
      final unit = layout.units[index];
      final current = index == here;
      final resting = _resting == unit.first.date;
      return Positioned(
        right: 0,
        top: DayLine.inset + y - DayLine.minRoom / 2,
        height: DayLine.minRoom,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) {
            widget.edge.keep(true);
            setState(() => _resting = unit.first.date);
          },
          onExit: (_) {
            widget.edge.keep(false);
            if (_resting == unit.first.date) setState(() => _resting = null);
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onDay(unit.first),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _DayName(name: unit.name, current: current, resting: resting),
                const SizedBox(width: DayLine.namesIn),
              ],
            ),
          ),
        ),
      );
    }

    // Beside the stretch you drag, the day and time it stands at; beside
    // the phone's handle, the day, as it comes (page 18, 2 on the phone).
    final label = switch ((
      dragging || phone,
      widget.timeAt(at, switch (dragLine) {
        final line? => layout.timeOf(line, widget.now),
        null => null,
      }),
    )) {
      (true, final time?) => _Label(
        day: phone ? dayNameLabel(time, widget.now) : null,
        time: phone ? null : buildLabel(time, widget.now),
      ),
      _ => null,
    };

    return Opacity(
      opacity: shown,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (line)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: DayLinePainter(
                    tops: [for (final y in layout.tops) DayLine.inset + y],
                    here: (DayLine.inset + top, DayLine.inset + foot),
                    resting: [
                      for (final (index, unit) in layout.units.indexed)
                        if (unit.first.date == _resting) index,
                    ].firstOrNull,
                    line: ink.withValues(alpha: ink.a * .22),
                    dot: ink.withValues(alpha: ink.a * .46),
                    hereInk: ink.withValues(alpha: ink.a * .58),
                    restingInk: ink,
                  ),
                ),
              ),
            ),
          // Reaching for the line, at the edge, shows it and keeps it.
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: DayLine.band,
            child: MouseRegion(
              hitTestBehavior: HitTestBehavior.translucent,
              onEnter: (_) => widget.edge.keep(true),
              onExit: (_) => widget.edge.keep(false),
            ),
          ),
          if (!phone && shown > 0)
            for (final (index, y) in layout.tops.indexed) name(index, y),
          if (shown > 0 || dragging)
            Positioned(
              // Known by its key, so that the line coming in before it as
              // the phone's handle is dragged leaves its drag alone (A106).
              key: const ValueKey('stretch'),
              right: 0,
              width: phone ? 12 : DayLine.band,
              top:
                  DayLine.inset +
                  (phone ? (top + foot) / 2 - _Handle.length / 2 : top) -
                  6,
              height: (phone ? _Handle.length : foot - top) + 12,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragStart: (_) {
                  widget.edge.dragging = true;
                  setState(() => _dragLine = top);
                },
                onVerticalDragUpdate: (details) {
                  final layout = _layout;
                  if (layout == null) return;
                  final line = clampDouble(
                    (_dragLine ?? top) + details.delta.dy,
                    0,
                    layout.height,
                  );
                  setState(() => _dragLine = line);
                  widget.onDrag(layout.atOf(line));
                },
                onVerticalDragEnd: (_) => _letGo(),
                onVerticalDragCancel: _letGo,
                child: phone
                    ? Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 2),
                          child: _Handle(palette: palette),
                        ),
                      )
                    : const SizedBox.expand(),
              ),
            ),
          if (label != null)
            Positioned(
              right: phone ? 18 : 22,
              top: DayLine.inset + (top + foot) / 2,
              child: FractionalTranslation(
                translation: const Offset(0, -.5),
                child: label,
              ),
            ),
        ],
      ),
    );
  }

  void _letGo() {
    final line = _dragLine;
    final layout = _layout;
    widget.edge.dragging = false;
    setState(() => _dragLine = null);
    if (line != null && layout != null) {
      widget.onLetGo(layout.atOf(line), layout.timeOf(line, widget.now));
    }
  }
}

/// The line's layout: its units, the oldest first, where each stands on
/// the line from its top, and how much room each takes.
class _Layout {
  _Layout(this.units, this.tops, this.rooms, this.ends);

  /// [days] on a line [height] tall, of a chat [whole] long as its
  /// scrollbar measures it, as page 18 draws them.
  factory _Layout.of(
    List<LineDay> days,
    DateTime now, {
    required double height,
    required double whole,
  }) {
    final units = _unitsOf(days, now, height);
    final weights = [
      for (var at = 0; at < units.length; at++)
        _weightOf(units.length - 1 - at),
    ];
    final sum = weights.fold(0.0, (sum, weight) => sum + weight);
    final rooms = [for (final weight in weights) height * weight / sum];
    final tops = <double>[];
    var top = 0.0;
    for (final room in rooms) {
      tops.add(top);
      top += room;
    }
    // Where each unit starts in what the line measures, never before the
    // one before it, and where the last ends: at the whole's end.
    final ends = <double>[];
    var from = 0.0;
    for (final unit in units) {
      from = math.max(from, unit.first.y);
      ends.add(from);
    }
    ends.add(math.max(from, whole));
    return _Layout(units, tops, rooms, ends);
  }

  final List<_Unit> units;
  final List<double> tops;
  final List<double> rooms;

  /// How tall the line is: its units' rooms together.
  double get height => tops.isEmpty ? 0 : tops.last + rooms.last;

  /// Where each unit starts in what the line measures, and, last, where
  /// the last one ends.
  final List<double> ends;

  /// The unit that holds [at], or the first.
  int unitAt(double at) {
    for (var index = units.length - 1; index > 0; index--) {
      if (at >= ends[index]) return index;
    }
    return 0;
  }

  /// Where on the line [at] stands, from its top.
  double lineOf(double at) {
    if (units.isEmpty) return 0;
    if (at <= ends.first) return 0;
    final index = unitAt(at);
    final span = ends[index + 1] - ends[index];
    final share = span <= 0 ? 0.0 : (at - ends[index]) / span;
    return tops[index] + clampDouble(share, 0, 1) * rooms[index];
  }

  /// When what [line], from the line's top, stands for came, by the days:
  /// its share of its unit's room, of the time from the unit's first day
  /// to the next unit's, or to [now] in the last.
  DateTime? timeOf(double line, DateTime now) {
    if (units.isEmpty) return null;
    final index = _unitOn(line);
    final share = rooms[index] <= 0
        ? 0.0
        : clampDouble((line - tops[index]) / rooms[index], 0, 1);
    final from = units[index].first.at;
    final to = index + 1 < units.length ? units[index + 1].first.at : now;
    return to.isAfter(from) ? from.add(to.difference(from) * share) : from;
  }

  /// The unit [line], from the line's top, stands in.
  int _unitOn(double line) {
    for (var at = units.length - 1; at >= 0; at--) {
      if (line >= tops[at]) return at;
    }
    return 0;
  }

  /// What [line], from the line's top, stands for.
  double atOf(double line) {
    if (units.isEmpty) return 0;
    var index = 0;
    for (var at = units.length - 1; at >= 0; at--) {
      if (line >= tops[at]) {
        index = at;
        break;
      }
    }
    final share = rooms[index] <= 0
        ? 0.0
        : clampDouble((line - tops[index]) / rooms[index], 0, 1);
    return ends[index] + share * (ends[index + 1] - ends[index]);
  }
}

/// [days] in units for a line [height] tall: each a unit while each has
/// [DayLine.minRoom] at the least, else the oldest folded by week, the
/// newest as many days as can stand, then by month, the newest as many
/// weeks.
List<_Unit> _unitsOf(List<LineDay> days, DateTime now, double height) {
  if (days.isEmpty) return const [];
  var sum = 0.0;
  var most = 0;
  for (var count = 1; count <= days.length; count++) {
    sum += _weightOf(count - 1);
    if (height * _weightOf(count - 1) / sum < DayLine.minRoom) break;
    most = count;
  }
  most = math.max(1, most);
  if (days.length <= most) {
    return [
      for (final day in days)
        _Unit(first: day, name: _nameOf(day, now, _Fold.day)),
    ];
  }
  List<_Unit> folded(List<LineDay> days, _Fold fold) {
    final units = <_Unit>[];
    Object? last;
    for (final day in days) {
      final key = switch (fold) {
        _Fold.day => day.date,
        _Fold.week => _weekOf(day.date),
        _Fold.month => (day.date.year, day.date.month),
      };
      if (key == last) continue;
      last = key;
      units.add(_Unit(first: day, name: _nameOf(day, now, fold)));
    }
    return units;
  }

  for (var kept = most - 1; kept >= 0; kept--) {
    final cut = days.length - kept;
    final units = [
      ...folded(days.sublist(0, cut), _Fold.week),
      ...folded(days.sublist(cut), _Fold.day),
    ];
    if (units.length <= most) return units;
  }
  final weeks = folded(days, _Fold.week);
  for (var kept = most - 1; kept >= 0; kept--) {
    final cut = weeks.length - kept;
    final older = [for (final unit in weeks.sublist(0, cut)) unit.first];
    final units = [...folded(older, _Fold.month), ...weeks.sublist(cut)];
    if (units.length <= most) return units;
  }
  return folded(days, _Fold.month);
}

/// The Monday of [date]'s week.
DateTime _weekOf(DateTime date) =>
    DateTime(date.year, date.month, date.day - (date.weekday - 1));

/// What the line names [day]'s unit, folded by [fold]: today and yesterday
/// so, a day or a week by its first day's date, a month by its name.
String _nameOf(LineDay day, DateTime now, _Fold fold) => switch (fold) {
  _Fold.month => monthLabel(day.date, now),
  _ => dayNameLabel(day.date, now),
};

/// A day's name on the line (`.dn`): the ink's third, the day you're in in
/// the ink and bolder, and the one you rest on underlined, each change at
/// [Motion.quick].
class _DayName extends StatelessWidget {
  const _DayName({
    required this.name,
    required this.current,
    required this.resting,
  });

  final String name;
  final bool current;
  final bool resting;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: current || resting ? 1 : 0),
      duration: Motion.of(context).quick,
      curve: Motion.curve,
      builder: (context, t, _) => Text(
        name,
        style: TextStyle(
          fontSize: 11,
          height: 1,
          fontWeight: current ? FontWeight.w600 : FontWeight.w500,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: Color.lerp(palette.ink3, palette.ink, t),
          decoration: resting ? TextDecoration.underline : null,
          decorationColor: palette.ink,
          decorationThickness: 1,
        ),
      ),
    );
  }
}

/// The line's hairline, its days' dots, the one you rest on larger, and
/// the stretch on screen, thicker (`.ln`, `.tk`, `.here`): [tops], where
/// each dot stands, and [here], the stretch's top and foot.
class DayLinePainter extends CustomPainter {
  const DayLinePainter({
    required this.tops,
    required this.here,
    required this.resting,
    required this.line,
    required this.dot,
    required this.hereInk,
    required this.restingInk,
  });

  final List<double> tops;
  final (double, double)? here;
  final int? resting;
  final Color line;
  final Color dot;
  final Color hereInk;
  final Color restingInk;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width - DayLine.lineIn - .5;
    canvas.drawRect(
      Rect.fromLTRB(x - .5, DayLine.inset, x + .5, size.height - DayLine.inset),
      Paint()..color = line,
    );
    for (final (index, top) in tops.indexed) {
      final rests = index == resting;
      canvas.drawCircle(
        Offset(x, top),
        rests ? 2.5 : 1.5,
        Paint()..color = rests ? restingInk : dot,
      );
    }
    if (here case (final from, final to)) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x - 1.5, from, x + 1.5, to),
          const Radius.circular(2),
        ),
        Paint()..color = hereInk,
      );
    }
  }

  @override
  bool shouldRepaint(DayLinePainter old) =>
      old.here != here ||
      old.resting != resting ||
      old.line != line ||
      old.hereInk != hereInk ||
      !_sameTops(old.tops, tops);

  static bool _sameTops(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var at = 0; at < a.length; at++) {
      if (a[at] != b[at]) return false;
    }
    return true;
  }
}

/// The day and time beside the stretch you drag (page 18's `.lab`): the
/// ink's ground, the page's words, the time lighter, its figures even.
class _Label extends StatelessWidget {
  const _Label({this.day, this.time});

  /// The day alone, as the phone's handle says it, or the day and its time.
  final String? day;
  final String? time;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final words = time ?? day ?? '';
    final split = words.lastIndexOf(' ');
    final timed = time != null && split > 0;
    final style = TextStyle(
      fontSize: 12,
      height: 1.3,
      fontWeight: FontWeight.w500,
      color: palette.page,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.ink,
        borderRadius: BorderRadius.circular(7),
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

/// The phone's handle (page 18's `.sb .hd`): 8 by 44, round, the ink at
/// near half, ringed in the page.
class _Handle extends StatelessWidget {
  const _Handle({required this.palette});

  final Palette palette;

  static const length = 44.0;

  @override
  Widget build(BuildContext context) => Container(
    width: 8,
    height: length,
    decoration: BoxDecoration(
      color: palette.ink.withValues(alpha: palette.ink.a * .46),
      borderRadius: BorderRadius.circular(999),
      boxShadow: [
        BoxShadow(
          color: palette.page.withValues(alpha: palette.page.a * .7),
          spreadRadius: 3,
        ),
      ],
    ),
  );
}
