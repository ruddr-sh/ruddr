import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../model/review_checks.dart' show CheckCounts;
import '../theme/motion.dart';
import '../theme/palette.dart';

/// The ring of a pull request's [checks] around what it's drawn on, [child]
/// (review.md, *The door says how its chat's pull request goes*; beside-chat/p1
/// D; design page 161's `.cdr` and `.fr`): from the top around, green for those
/// that passed, then red for those that failed or were cancelled, faint for
/// what's to go. None is drawn for no checks, or while they aren't known, null,
/// and the room is the same either way, [across]. Its line is [stroke] wide,
/// inside that room.
///
/// A part that holds any check is never shorter than the line is wide, so that
/// one that failed of 164 is seen. As checks come in, the parts glide to where
/// they end; the ring itself fades in and out (motion.md, *The rule*). It's
/// left out of what's heard: what it's drawn on says it.
class ChecksRing extends StatelessWidget {
  const ChecksRing({
    super.key,
    required this.checks,
    required this.across,
    required this.stroke,
    this.child,
  });

  final CheckCounts? checks;
  final double across;
  final double stroke;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TweenAnimationBuilder<_Parts>(
      tween: _PartsTween(
        end: _Parts.of(checks, least: stroke / (math.pi * (across - stroke))),
      ),
      duration: Motion.of(context).medium,
      curve: Motion.curve,
      builder: (context, parts, child) => CustomPaint(
        painter: _RingPainter(
          parts,
          stroke: stroke,
          passed: palette.positive,
          failed: palette.negative,
          toGo: palette.line2,
        ),
        child: child,
      ),
      child: SizedBox.square(
        dimension: across,
        child: switch (child) {
          final child? => Center(child: child),
          null => null,
        },
      ),
    );
  }
}

/// How much of the ring those that [passed] take, and those that [failed], each
/// of 1, the rest what's to go; and how far the ring itself is [shown].
@immutable
class _Parts {
  const _Parts({
    required this.passed,
    required this.failed,
    required this.shown,
  });

  static const none = _Parts(passed: 0, failed: 0, shown: 0);

  /// The parts of [checks], each that holds any at [least] so much of the ring:
  /// the largest gives what the others lack.
  factory _Parts.of(CheckCounts? checks, {required double least}) {
    if (checks == null || checks.checks == 0) return none;
    final failed = checks.failedChecks + checks.cancelledChecks;
    final toGo = checks.runningChecks;
    final parts = [
      for (final each in [checks.checks - failed - toGo, failed, toGo])
        each <= 0 ? 0.0 : math.max(least, each / checks.checks),
    ];
    final largest = parts.reduce(math.max);
    parts[parts.indexOf(largest)] -= parts.fold(0.0, (a, b) => a + b) - 1;
    return _Parts(passed: parts[0], failed: parts[1], shown: 1);
  }

  final double passed;
  final double failed;
  final double shown;

  @override
  bool operator ==(Object other) =>
      other is _Parts &&
      other.passed == passed &&
      other.failed == failed &&
      other.shown == shown;

  @override
  int get hashCode => Object.hash(passed, failed, shown);
}

class _PartsTween extends Tween<_Parts> {
  _PartsTween({required super.end});

  @override
  _Parts lerp(double t) {
    final begin = this.begin!;
    final end = this.end!;
    // One that comes or goes fades where it stands.
    final from = begin.shown == 0 ? end : begin;
    final to = end.shown == 0 ? begin : end;
    double at(double a, double b) => a + (b - a) * t;
    return _Parts(
      passed: at(from.passed, to.passed),
      failed: at(from.failed, to.failed),
      shown: at(begin.shown, end.shown),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(
    this.parts, {
    required this.stroke,
    required this.passed,
    required this.failed,
    required this.toGo,
  });

  final _Parts parts;
  final double stroke;
  final Color passed;
  final Color failed;
  final Color toGo;

  @override
  void paint(Canvas canvas, Size size) {
    if (parts.shown == 0) return;
    final ring = (Offset.zero & size).deflate(stroke / 2);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    void part(double from, double share, Color color) {
      if (share <= 0) return;
      canvas.drawArc(
        ring,
        (from - .25) * 2 * math.pi,
        share * 2 * math.pi,
        false,
        line..color = color.withValues(alpha: color.a * parts.shown),
      );
    }

    final ended = parts.passed + parts.failed;
    part(0, parts.passed, passed);
    part(parts.passed, parts.failed, failed);
    part(ended, 1 - ended, toGo);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.parts != parts ||
      old.stroke != stroke ||
      old.passed != passed ||
      old.failed != failed ||
      old.toGo != toGo;
}
