import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import 'middle_cut.dart' show lineWidthOf;
import 'touch_target.dart';
import 'unselected.dart';

/// A slider with a stop for each of [values] (design page 28's `.ssl`;
/// picker.md, *Effort*), as an agent's card's efforts: its track, solid
/// from its first stop to its thumb, steps from light gray to dark between
/// its stops, a stair of colours rather than a gradient (other-agents/p6 n1:
/// "no gradient, but a "stair" of colors"); each value's word stands whole
/// under its stop, the first from the track's start and the last to its
/// end, inside the slider (L380), [chosen]'s in ink, and its thumb sits on
/// [chosen], none while it's null, as an effort the server doesn't name.
///
/// A click or a tap on a stop, or on its word, picks it ([onChosen]), the
/// nearest to where it fell; a drag carries the thumb from stop to stop
/// and picks the one it's let go on; with no values, neither picks. The
/// thumb glides between stops, as a
/// row's mark slides to its pick (motion.md). [large], it is at the phone's
/// sizes, as in its sheet.
class StairSlider extends StatefulWidget {
  const StairSlider({
    super.key,
    required this.values,
    required this.chosen,
    required this.onChosen,
    required this.label,
    this.large = false,
  });

  final List<String> values;

  /// The value its thumb sits on; none while it's null, or not among
  /// [values].
  final String? chosen;

  final ValueChanged<String> onChosen;

  /// What a screen reader names it, as its row's label.
  final String label;

  final bool large;

  /// The colours its track steps through, from its first interval to its
  /// last, each the ink this much over the well (`.ssl .s1` to `.s4`): the
  /// top steps of the page's four, its last always the darkest, and evenly
  /// from the lightest to it with more intervals than that.
  static List<double> stairOf(int intervals) {
    const steps = [.18, .32, .48, .66];
    if (intervals <= steps.length) {
      return steps.sublist(steps.length - intervals);
    }
    return [
      for (var step = 0; step < intervals; step++)
        steps.first +
            (steps.last - steps.first) * step / math.max(1, intervals - 1),
    ];
  }

  @override
  State<StairSlider> createState() => _StairSliderState();
}

class _StairSliderState extends State<StairSlider> {
  /// The stop a drag holds the thumb on until it's let go; null without one.
  int? _dragged;

  _Sizes get _sizes => widget.large ? _Sizes.large : _Sizes.small;

  int? get _chosen {
    final at = widget.values.indexOf(widget.chosen ?? '');
    return at < 0 ? null : at;
  }

  /// The stop nearest [x], across [width]; none with no values.
  int? _stopAt(double x, double width) {
    final stops = widget.values.length;
    if (stops == 0) return null;
    if (stops == 1) return 0;
    final inset = _sizes.inset;
    final step = (width - 2 * inset) / (stops - 1);
    return ((x - inset) / step).round().clamp(0, stops - 1);
  }

  /// Picks the value at [stop], unless it's chosen already; none for null.
  void _pick(int? stop) {
    if (stop == null) return;
    final value = widget.values[stop];
    if (value != widget.chosen) widget.onChosen(value);
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final sizes = _sizes;
    final values = widget.values;
    final at = _dragged ?? _chosen;
    final words = TextStyle(
      fontSize: sizes.words,
      height: 1.2,
      color: palette.ink3,
    );
    return LayoutBuilder(
      builder: (context, room) {
        final width = room.maxWidth;
        final step = values.length < 2
            ? 0.0
            : (width - 2 * sizes.inset) / (values.length - 1);
        double xOf(num stop) => sizes.inset + stop * step;
        // Every word shows, but where the row is too narrow for them, or the
        // phone's text too large, those that stand clear of the others.
        final clear = _clear(context, values, at: at, words: words, xOf: xOf);
        final wordsGrow =
            (TextSize.times(context, sizes.words) - 1) * sizes.words * 1.2;
        // Its track, its stair up to [thumb] and its thumb there; none for
        // null.
        Widget track(double? thumb) => Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _StairPainter(
                  stops: values.length,
                  thumb: thumb,
                  sizes: sizes,
                  well: palette.well,
                  ink: palette.ink,
                  dot: palette.line2,
                  ground: palette.page,
                ),
              ),
            ),
            if (thumb != null)
              Positioned(
                left: xOf(thumb) - sizes.thumb / 2,
                top: sizes.middle - sizes.thumb / 2,
                width: sizes.thumb,
                height: sizes.thumb,
                child: const StairThumb(),
              ),
          ],
        );
        return Semantics(
          slider: true,
          label: widget.label,
          value: widget.chosen,
          increasedValue: switch (_chosen) {
            final at? when at + 1 < values.length => values[at + 1],
            _ => null,
          },
          decreasedValue: switch (_chosen) {
            final at? when at > 0 => values[at - 1],
            _ => null,
          },
          onIncrease: switch (_chosen) {
            final at? when at + 1 < values.length => () => _pick(at + 1),
            _ => null,
          },
          onDecrease: switch (_chosen) {
            final at? when at > 0 => () => _pick(at - 1),
            _ => null,
          },
          child: TouchTarget(
            // What it says of itself as a slider is said round it.
            apart: false,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Unselected(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (tap) => _pick(_stopAt(tap.localPosition.dx, width)),
                  onHorizontalDragStart: (drag) => setState(
                    () => _dragged = _stopAt(drag.localPosition.dx, width),
                  ),
                  onHorizontalDragUpdate: (drag) {
                    final stop = _stopAt(drag.localPosition.dx, width);
                    if (stop != _dragged) setState(() => _dragged = stop);
                  },
                  onHorizontalDragEnd: (_) {
                    final stop = _dragged;
                    setState(() => _dragged = null);
                    if (stop != null) _pick(stop);
                  },
                  onHorizontalDragCancel: () => setState(() => _dragged = null),
                  child: SizedBox(
                    height: sizes.height + wordsGrow,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          // It goes at once to or from none, and glides
                          // between stops.
                          child: switch (at) {
                            null => track(null),
                            final at => TweenAnimationBuilder<double>(
                              tween: Tween(end: at.toDouble()),
                              duration: motion.medium,
                              curve: Motion.curve,
                              builder: (context, thumb, _) => track(thumb),
                            ),
                          },
                        ),
                        for (final (stop, value) in values.indexed)
                          if (clear.contains(stop))
                            _word(
                              stop: stop,
                              last: values.length - 1,
                              top: sizes.wordsTop,
                              inset: sizes.inset,
                              x: xOf(stop),
                              child: Text(
                                value,
                                maxLines: 1,
                                softWrap: false,
                                style: stop == at
                                    ? words.copyWith(
                                        color: palette.ink,
                                        fontWeight: FontWeight.w600,
                                      )
                                    : words,
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The stops of a slider's [values] whose words, in [words], stand clear of
/// each other under stops at [xOf]: the one it is [at] first, then its first
/// and its last, then the rest in their order, each where it meets none
/// before it. A stop with no word keeps its dot, its word showing as the
/// thumb comes to it. None with no values.
Set<int> _clear(
  BuildContext context,
  List<String> values, {
  required int? at,
  required TextStyle words,
  required double Function(num stop) xOf,
}) {
  if (values.isEmpty) return const {};
  final last = values.length - 1;
  final taken = <int, (double, double)>{};
  for (final stop in {?at, 0, last, ...Iterable<int>.generate(last + 1)}) {
    final wide = lineWidthOf(
      context,
      values[stop],
      style: words.copyWith(fontWeight: FontWeight.w600),
    );
    final left = switch (stop) {
      0 => xOf(0),
      _ when stop == last => xOf(last) - wide,
      _ => xOf(stop) - wide / 2,
    };
    final right = left + wide;
    if (taken.values.every(
      (other) => right + _apart <= other.$1 || left >= other.$2 + _apart,
    )) {
      taken[stop] = (left, right);
    }
  }
  return {...taken.keys};
}

/// The least room between two words under a slider, once they don't all
/// have it.
const _apart = 6.0;

/// The word [child] of stop [stop] of a slider whose last is [last], [top]
/// down from its top: the first's from the track's start, [inset] in, the
/// last's to its end, [inset] in from the other side, and each between
/// centred under its stop, at [x], so that every word stands whole inside
/// the slider at any width (L380; the owner: "The `xhigh` is being cut").
Widget _word({
  required int stop,
  required int last,
  required double top,
  required double inset,
  required double x,
  required Widget child,
}) {
  if (stop == 0) return Positioned(top: top, left: inset, child: child);
  if (stop == last) return Positioned(top: top, right: inset, child: child);
  return Positioned(
    top: top,
    left: x,
    child: FractionalTranslation(
      translation: const Offset(-.5, 0),
      child: child,
    ),
  );
}

/// A [StairSlider]'s thumb (`.ssl .th`): the page's ground, ringed by the
/// line, on a soft shadow.
class StairThumb extends StatelessWidget {
  const StairThumb({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: palette.page,
        border: Border.all(color: palette.line),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, .18),
            offset: Offset(0, 1),
            blurRadius: 3,
          ),
        ],
      ),
    );
  }
}

/// A [StairSlider]'s sizes (`.ssl`), on the desktop and in the phone's
/// sheet.
class _Sizes {
  const _Sizes({
    required this.height,
    required this.inset,
    required this.track,
    required this.middle,
    required this.dot,
    required this.thumb,
    required this.wordsTop,
    required this.words,
  });

  /// The page's `.ssl`: 44 tall, its track 6 tall 10 px in from its sides,
  /// its thumb 18 across, its words at 11 px under them.
  static const small = _Sizes(
    height: 44,
    inset: 10,
    track: 6,
    middle: 12,
    dot: 4,
    thumb: 18,
    wordsTop: 27,
    words: 11,
  );

  /// The phone's: as tall as a thumb wants, its words at the sheet's
  /// smaller size.
  static const large = _Sizes(
    height: 56,
    inset: 14,
    track: 8,
    middle: 16,
    dot: 5,
    thumb: 26,
    wordsTop: 34,
    words: 13,
  );

  final double height;
  final double inset;
  final double track;

  /// Where the middle of its track and its thumb stand, down from its top.
  final double middle;

  final double dot;
  final double thumb;
  final double wordsTop;
  final double words;
}

/// A [StairSlider]'s track, its stair up to [thumb] and the dots of its
/// other stops (`.ssl .tr`, `.sg` and `.dot`), under its thumb.
class _StairPainter extends CustomPainter {
  const _StairPainter({
    required this.stops,
    required this.thumb,
    required this.sizes,
    required this.well,
    required this.ink,
    required this.dot,
    required this.ground,
  });

  final int stops;

  /// Where the thumb stands, in stops from the first; none for null.
  final double? thumb;

  final _Sizes sizes;
  final Color well;
  final Color ink;
  final Color dot;
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = sizes.inset;
    final step = stops < 2 ? 0.0 : (size.width - 2 * inset) / (stops - 1);
    double xOf(double stop) => inset + stop * step;
    final middle = sizes.middle;
    final half = sizes.track / 2;
    final track = RRect.fromLTRBR(
      inset,
      middle - half,
      size.width - inset,
      middle + half,
      Radius.circular(half),
    );
    canvas.drawRRect(track, Paint()..color = well);
    final thumb = this.thumb;
    if (thumb != null && thumb > 0) {
      canvas
        ..save()
        ..clipRRect(track);
      final stair = StairSlider.stairOf(math.max(1, stops - 1));
      for (var interval = 0; interval < stops - 1; interval++) {
        if (interval >= thumb) break;
        final to = math.min(interval + 1.0, thumb);
        canvas.drawRect(
          Rect.fromLTRB(
            xOf(interval.toDouble()),
            middle - half,
            xOf(to),
            middle + half,
          ),
          Paint()..color = Color.lerp(well, ink, stair[interval])!,
        );
      }
      canvas.restore();
    }
    for (var stop = 1; stop < stops; stop++) {
      final inStair = thumb != null && stop <= thumb;
      canvas.drawCircle(
        Offset(xOf(stop.toDouble()), middle),
        sizes.dot / 2,
        Paint()
          ..color = inStair ? ground.withValues(alpha: ground.a * .85) : dot,
      );
    }
  }

  @override
  bool shouldRepaint(_StairPainter old) =>
      old.stops != stops ||
      old.thumb != thumb ||
      old.sizes != sizes ||
      old.well != well ||
      old.ink != ink ||
      old.dot != dot ||
      old.ground != ground;
}
