import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'loop_steps.dart';
import 'under_sheet.dart';

/// [child], turning while the work it asked for runs: an icon that asked
/// for work turns until the work is done (motion.md, *Nothing else moves*),
/// as This PC's ↻ while the disk is measured (page 66) and the sign-in's
/// mark while your browser signs you in (design page 79's `.si-spin`). A
/// round every [Motion.turn], at a steady rate, a step at a time on the
/// loops' clock ([LoopSteps]), as a working avatar does, while it is in
/// sight ([TickerMode]). Once the work ends it stands where it started, and
/// under reduced motion it never turns.
class Turning extends StatelessWidget {
  const Turning({super.key, required this.turning, required this.child});

  /// Whether the work it asked for runs.
  final bool turning;

  final Widget child;

  @override
  Widget build(BuildContext context) => LoopRounds(
    going: turning,
    every: (motion) => motion.turn,
    builder: (context, round, child) =>
        Transform.rotate(angle: round * 2 * math.pi, child: child),
    child: child,
  );
}

/// Draws [child] by how far a loop is through its round, from 0 to 1, a round
/// [every] so long, while it's [going] and in sight, a step at a time on the
/// loops' clock ([LoopSteps]): what [Turning] turns by, and the light that
/// goes over a bar ([ShareBar.sweeps]). At rest, and under reduced motion,
/// it's at 0.
class LoopRounds extends StatelessWidget {
  const LoopRounds({
    super.key,
    required this.going,
    required this.every,
    required this.builder,
    this.child,
  });

  final bool going;
  final Duration Function(Motion motion) every;
  final ValueWidgetBuilder<double> builder;
  final Widget? child;

  // Whole under a phone's sheet, it stands still, as out of sight (A647).
  @override
  Widget build(BuildContext context) => StillUnderSheet(child: _Rounds(this));
}

class _Rounds extends StatefulWidget {
  const _Rounds(this.loop);

  final LoopRounds loop;

  @override
  State<_Rounds> createState() => _RoundsState();
}

class _RoundsState extends State<_Rounds> {
  /// How far it is through its round, from 0 to 1: 0 at rest.
  final _round = ValueNotifier(0.0);

  /// One round, as of its latest dependencies: none under reduced motion.
  Duration _turn = Duration.zero;

  /// The loops' clock when it started turning, while it turns.
  Duration? _from;

  /// Whether it steps on the loops' clock now.
  var _stepping = false;

  /// Whether it is in sight, as [TickerMode] says it, heard rather than
  /// depended on, as an avatar's: out of sight it stops stepping, and goes
  /// on from the clock as it shows.
  ValueListenable<TickerModeData>? _inSight;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final inSight = TickerMode.getValuesNotifier(context);
    if (!identical(inSight, _inSight)) {
      _inSight?.removeListener(_move);
      _inSight = inSight..addListener(_move);
    }
    _turn = widget.loop.every(Motion.of(context));
    _move();
  }

  @override
  void didUpdateWidget(_Rounds oldWidget) {
    super.didUpdateWidget(oldWidget);
    _move();
  }

  /// Steps it while it turns in sight, from where the clock stands it by then;
  /// stands it where it started once its work ends. Its turn starts with its
  /// work, in sight or not (A647).
  void _move() {
    final turns = widget.loop.going && _turn > Duration.zero;
    if (turns) {
      _from ??= LoopSteps.instance.now;
    } else {
      _from = null;
      _round.value = 0;
    }
    if (turns && (_inSight?.value.enabled ?? true)) {
      if (!_stepping) {
        LoopSteps.instance.join(_step);
        _stepping = true;
        _step();
      }
    } else if (_stepping) {
      LoopSteps.instance.leave(_step);
      _stepping = false;
    }
  }

  /// Sets it where the loops' clock stands it, a steady round every
  /// [_turn].
  void _step() {
    final from = _from;
    if (from == null) return;
    _round.value =
        (LoopSteps.instance.now - from).inMicroseconds /
        _turn.inMicroseconds %
        1;
  }

  @override
  void dispose() {
    _inSight?.removeListener(_move);
    if (_stepping) LoopSteps.instance.leave(_step);
    _round.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ValueListenableBuilder(
      valueListenable: _round,
      builder: widget.loop.builder,
      child: widget.loop.child,
    ),
  );
}

/// A ring [size] across, its line in [ring] but for its top quarter, in
/// [lead], turning ([Turning]) unless it stands still: design page 79's
/// `.si-spin`, and a step on its way, as design page 95's `.stp.cb`.
class TurningRing extends StatelessWidget {
  const TurningRing({
    super.key,
    required this.size,
    required this.ring,
    required this.lead,
    this.turning = true,
  });

  final double size;
  final Color ring;
  final Color lead;

  /// Whether it turns, while the work it asked for runs.
  final bool turning;

  @override
  Widget build(BuildContext context) => Turning(
    turning: turning,
    child: CustomPaint(
      size: Size.square(size),
      painter: _RingPainter(ring: ring, lead: lead),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.ring, required this.lead});

  final Color ring;
  final Color lead;

  /// How thick its line is, as the page's border.
  static const _line = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = (Offset.zero & size).deflate(_line / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _line;
    // Its top quarter, as a border's top side runs round a circle: from
    // its top left to its top right; the rest of the way round, the ring.
    canvas
      ..drawArc(
        bounds,
        -3 * math.pi / 4,
        math.pi / 2,
        false,
        paint..color = lead,
      )
      ..drawArc(
        bounds,
        -math.pi / 4,
        3 * math.pi / 2,
        false,
        paint..color = ring,
      );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.ring != ring || old.lead != lead;
}
