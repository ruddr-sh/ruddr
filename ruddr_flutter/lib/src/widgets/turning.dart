import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'loop_steps.dart';

/// [child], turning a whole turn each [Motion.turn] for as long as it
/// shows: an icon that asked for work, which turns until the work is done
/// (motion.md, *Nothing else moves*), as the sign-in's mark while your
/// browser signs you in (design page 79's `.si-spin`). It steps on the
/// loops' clock ([LoopSteps]), as a working avatar does; out of sight
/// ([TickerMode]) it stops where it stood, and reduced motion holds it
/// still, upright.
class Turning extends StatefulWidget {
  const Turning({super.key, required this.child});

  final Widget child;

  @override
  State<Turning> createState() => _TurningState();
}

class _TurningState extends State<Turning> {
  /// How far round it stands, from 0 to 1.
  final _round = ValueNotifier(0.0);

  /// Whether it is in sight, as [TickerMode] says it, heard rather than
  /// depended on, as an avatar's.
  ValueListenable<TickerModeData>? _inSight;

  /// One turn's time, as of its latest dependencies; zero under reduced
  /// motion.
  Duration _turn = Duration.zero;

  /// Whether it steps with the loops' clock now.
  var _stepping = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final inSight = TickerMode.getValuesNotifier(context);
    if (!identical(inSight, _inSight)) {
      _inSight?.removeListener(_move);
      _inSight = inSight..addListener(_move);
    }
    _turn = Motion.of(context).turn;
    _move();
  }

  /// Steps it while it turns in sight; stands it upright under reduced
  /// motion.
  void _move() {
    final moves = _turn > Duration.zero;
    if (moves && (_inSight?.value.enabled ?? true)) {
      if (!_stepping) LoopSteps.instance.join(_step);
      _stepping = true;
      _step();
    } else {
      if (_stepping) LoopSteps.instance.leave(_step);
      _stepping = false;
      if (!moves) _round.value = 0;
    }
  }

  void _step() {
    final now = LoopSteps.instance.now.inMicroseconds;
    _round.value = (now / _turn.inMicroseconds) % 1;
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
      builder: (context, round, child) =>
          Transform.rotate(angle: round * 2 * math.pi, child: child),
      child: widget.child,
    ),
  );
}

/// A ring [size] across, its line in [ring] but for its top quarter, in
/// [lead], turning ([Turning]): design page 79's `.si-spin`.
class TurningRing extends StatelessWidget {
  const TurningRing({
    super.key,
    required this.size,
    required this.ring,
    required this.lead,
  });

  final double size;
  final Color ring;
  final Color lead;

  @override
  Widget build(BuildContext context) => Turning(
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
