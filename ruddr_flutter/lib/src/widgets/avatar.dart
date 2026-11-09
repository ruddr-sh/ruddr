import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import 'beam.dart';

/// The dot on an avatar, its one mark besides moving (shell.md, *Avatars*).
enum AvatarMark {
  /// Its agent waits on you.
  need,

  /// Its agent stopped.
  stop,
}

/// An agent's avatar: its beam in its project's colours. A working agent's
/// rises and falls slowly and glances aside now and then, a quiet one fades
/// behind a dashed ring, and a dot marks one that needs you or stopped.
class Avatar extends StatefulWidget {
  const Avatar({
    super.key,
    required this.seed,
    required this.colors,
    this.size = 32,
    this.mark,
    this.working = false,
    this.quiet = false,
    this.ring,
    this.ringed = false,
    this.dim = false,
  });

  final String seed;

  /// Its project's colours, from [AvatarPalettes].
  final List<Color> colors;

  final double size;

  final AvatarMark? mark;

  /// Whether its agent works. It moves, or wears a still ring under reduced
  /// motion, unless it is [quiet].
  final bool working;

  /// Whether its agent has been quiet: working, with nothing running and
  /// nothing new for 10 minutes.
  final bool quiet;

  /// The ground it sits on, which rings its marks (app.css's `--ring`): the
  /// rail's surface unless given.
  final Color? ring;

  /// Whether the ground rings it too, 1.5 px, as a team's avatars have it,
  /// each over the one before (app.css's `.av.xs`).
  final bool ringed;

  /// Whether it is drawn faded, as a member that isn't working is in its
  /// team's avatars (app.css's `.av.dim`). It fades as a small change of
  /// state does (motion.md).
  final bool dim;

  /// How much of a faded avatar shows (app.css's `.av.dim`), as of what
  /// fades with it.
  static const faded = .4;

  @override
  State<Avatar> createState() => _AvatarState();
}

class _AvatarState extends State<Avatar> with TickerProviderStateMixin {
  late final _bob = AnimationController(vsync: this);
  late final _look = AnimationController(vsync: this);
  late Beam _beam = Beam(widget.seed, widget.colors);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _move();
  }

  @override
  void didUpdateWidget(Avatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.seed != oldWidget.seed || widget.colors != oldWidget.colors) {
      _beam = Beam(widget.seed, widget.colors);
    }
    _move();
  }

  /// Whether it moves: the system allows motion and its agent works without
  /// being quiet.
  bool get _moves =>
      widget.working && !widget.quiet && Motion.of(context).bob > Duration.zero;

  /// Starts the loops while it moves, and stops them at rest otherwise.
  void _move() {
    final motion = Motion.of(context);
    if (_moves) {
      if (!_bob.isAnimating) _bob.repeat(reverse: true, period: motion.bob);
      if (!_look.isAnimating) _look.repeat(period: motion.look);
    } else {
      _bob.value = 0;
      _look.value = 0;
    }
  }

  @override
  void dispose() {
    _bob.dispose();
    _look.dispose();
    super.dispose();
  }

  /// The theme's colours at the last build, which tell a theme turning.
  Palette? _palette;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // Its ring fades as its ground changes, a row's hover or choice; while
    // the theme turns, it follows the theme at once, as StateFade's colours
    // do, instead of chasing it.
    final turning = _palette != null && !identical(palette, _palette);
    _palette = palette;
    final moves = _moves;
    final mark = switch (widget.mark) {
      AvatarMark.need => palette.accent,
      AvatarMark.stop => palette.negative,
      null => null,
    };
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: widget.ring ?? palette.surface),
      duration: turning ? Duration.zero : Motion.of(context).short,
      curve: Motion.curve,
      builder: (context, ground, _) => _marked(ground!, mark, moves),
    );
  }

  /// Whether it is as small as a team's avatars, whose dot is smaller.
  bool get _small => widget.size <= 16;

  /// The avatar on [ground], with its [mark] and its loops.
  Widget _marked(Color ground, Color? mark, bool moves) {
    final palette = Palette.of(context);
    return SizedBox.square(
      dimension: widget.size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (widget.working && !widget.quiet && !moves)
            // Working where nothing may move: a ring of the ground, then one
            // of ink (app.css, reduced motion).
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: palette.ink3, spreadRadius: 3),
                    BoxShadow(color: ground, spreadRadius: 1.5),
                  ],
                ),
              ),
            ),
          AnimatedBuilder(
            animation: _bob,
            // It rises 2 px from half a pixel low, and comes back as slowly.
            builder: (context, beam) => Transform.translate(
              offset: Offset(
                0,
                moves
                    ? lerpDouble(
                        .5,
                        -1.5,
                        Motion.loopCurve.transform(_bob.value),
                      )!
                    : 0,
              ),
              child: beam,
            ),
            child: AnimatedOpacity(
              opacity: widget.dim ? Avatar.faded : 1,
              duration: Motion.of(context).short,
              curve: Motion.curve,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: widget.ringed
                      ? [BoxShadow(color: ground, spreadRadius: 1.5)]
                      : null,
                ),
                child: CustomPaint(
                  size: Size.square(widget.size),
                  painter: _AvatarPainter(
                    beam: _beam,
                    look: _look,
                    moves: moves,
                    quiet: widget.quiet,
                    ink: palette.ink3,
                  ),
                ),
              ),
            ),
          ),
          if (mark != null)
            // A dot over the corner, 2 px past it, ringed by the ground: 10
            // px, or 7 on a team's avatars (app.css's `.av.xs .st`).
            Positioned(
              right: -2,
              bottom: -2,
              width: _small ? 7 : 10,
              height: _small ? 7 : 10,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: mark,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: ground, spreadRadius: _small ? 1.5 : 2),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AvatarPainter extends CustomPainter {
  _AvatarPainter({
    required this.beam,
    required this.look,
    required this.moves,
    required this.quiet,
    required this.ink,
  }) : super(repaint: look);

  final Beam beam;
  final Animation<double> look;
  final bool moves;
  final bool quiet;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final centre = size.center(Offset.zero);
    final radius = side / 2;
    final circle = Rect.fromCircle(center: centre, radius: radius);
    if (quiet) {
      canvas.saveLayer(circle, Paint()..color = const Color(0x80000000));
    }
    canvas.save();
    canvas.clipPath(Path()..addOval(circle));
    canvas.translate(circle.left, circle.top);
    canvas.scale(side / Beam.size);
    beam.paint(canvas, look: moves ? _glance(look.value) : 0);
    canvas.restore();
    if (quiet) {
      canvas.restore();
      _dashedCircle(canvas, centre, radius + 1.5, ink);
    }
  }

  /// Where the face looks at [t] of a round: ahead, then right, then left,
  /// and back, holding each (app.css's `av-look`), in the beam's units.
  static double _glance(double t) {
    double ease(double from, double to, double a, double b) =>
        lerpDouble(a, b, Motion.loopCurve.transform((t - from) / (to - from)))!;
    return switch (t) {
      < .22 => 0,
      < .30 => ease(.22, .30, 0, 1.2),
      < .52 => 1.2,
      < .60 => ease(.52, .60, 1.2, -1.2),
      < .82 => -1.2,
      _ => ease(.82, 1, -1.2, 0),
    };
  }

  /// A 1 px dashed circle, as a browser draws a dashed outline around a
  /// round box.
  static void _dashedCircle(
    Canvas canvas,
    Offset centre,
    double radius,
    Color color,
  ) {
    const dash = 3.0;
    final circumference = 2 * math.pi * radius;
    final dashes = (circumference / (2 * dash)).round();
    final sweep = 2 * math.pi / dashes;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final bounds = Rect.fromCircle(center: centre, radius: radius);
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(bounds, i * sweep, sweep / 2, false, paint);
    }
  }

  @override
  bool shouldRepaint(_AvatarPainter old) =>
      old.beam != beam ||
      old.moves != moves ||
      old.quiet != quiet ||
      old.ink != ink;
}
