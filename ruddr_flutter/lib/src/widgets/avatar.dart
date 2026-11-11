import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import 'beam.dart';
import 'whole_pixels.dart';

/// The dot on an avatar, its one mark besides moving (shell.md, *Avatars*).
enum AvatarMark {
  /// Its agent waits on you.
  need,

  /// Its agent stopped.
  stop,
}

/// An agent's avatar: its beam in its project's colours. A working agent's
/// rises and falls slowly, blinks, and glances aside now and then, tilting
/// toward its look, each on its own time (avatars.md); a quiet one fades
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

  /// Runs the loops while it moves, each where the clock every avatar shares
  /// and its seed set it, and stops them at rest otherwise. The beat runs up
  /// and back down in one round.
  void _move() {
    final motion = Motion.of(context);
    if (_moves) {
      if (!_bob.isAnimating) {
        final beat = motion.bob * 2;
        _bob.animateWith(_Loop(beat, _beam.startOf(beat)));
      }
      if (!_look.isAnimating) {
        _look.animateWith(_Loop(motion.look, _beam.startOf(motion.look)));
      }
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

  /// How far it has risen now, from 0 to 1: up over its beat's first half and
  /// back down over its second, on the loops' curve.
  double _rise() {
    final t = _bob.value;
    return Motion.loopCurve.transform(t < .5 ? 2 * t : 2 - 2 * t);
  }

  /// The avatar on [ground], with its [mark] and its loops: on whole pixels
  /// of the screen, so that its rim is as sharp on every side, and rising
  /// from there through fractions of a pixel.
  Widget _marked(Color ground, Color? mark, bool moves) {
    final palette = Palette.of(context);
    return SizedBox.square(
      dimension: widget.size,
      child: WholePixelSquare(child: _parts(ground, mark, moves, palette)),
    );
  }

  /// Its beam, its rings and its dot, filling its square.
  Widget _parts(Color ground, Color? mark, bool moves, Palette palette) =>
      Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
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
          // The fade around the rise, not under it: the fade keeps a layer
          // of its own, and the desktop's renderer puts a layer on whole
          // pixels of the screen, so a rise that moved it would step a pixel
          // at a time (A50). Under the fade, the rise is drawn into the
          // layer's picture, through fractions of a pixel.
          AnimatedOpacity(
            opacity: widget.dim ? Avatar.faded : 1,
            duration: Motion.of(context).short,
            curve: Motion.curve,
            child: AnimatedBuilder(
              animation: _bob,
              // It rises 2 px from half a pixel low, and comes back as
              // slowly.
              builder: (context, beam) => Transform.translate(
                offset: Offset(0, moves ? lerpDouble(.5, -1.5, _rise())! : 0),
                child: beam,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: widget.ringed
                      ? [BoxShadow(color: ground, spreadRadius: 1.5)]
                      : null,
                ),
                child: CustomPaint(
                  painter: _AvatarPainter(
                    beam: _beam,
                    look: _look,
                    round: Motion.of(context).look,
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
      );
}

/// A working avatar's loop of [period], from 0 to 1 and over again: where the
/// frames' clock, which every avatar shares, stands in it, moved on by
/// [start], its seed's point (avatars.md, *Its own time*). Two avatars of one
/// seed stand at the same point whenever each was drawn, as the page runs
/// them all on one clock, and the clock starts with the app.
class _Loop extends Simulation {
  _Loop(this.period, this.start);

  final Duration period;
  final double start;

  @override
  double x(double time) {
    final scheduler = SchedulerBinding.instance;
    // Between frames there is no frame's time, and the next frame's tick
    // sets the loop before anything paints.
    if (scheduler.schedulerPhase == SchedulerPhase.idle) return start;
    final now = scheduler.currentFrameTimeStamp.inMicroseconds;
    return (now / period.inMicroseconds + start) % 1;
  }

  @override
  double dx(double time) =>
      Duration.microsecondsPerSecond / period.inMicroseconds;

  @override
  bool isDone(double time) => false;
}

class _AvatarPainter extends CustomPainter {
  _AvatarPainter({
    required this.beam,
    required this.look,
    required this.round,
    required this.moves,
    required this.quiet,
    required this.ink,
  }) : super(repaint: look);

  final Beam beam;

  /// Where it is in its glance's [round], from 0 to 1, which its blink and
  /// its tilt ride too.
  final Animation<double> look;
  final Duration round;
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
    // The beam drawn into one layer that the clip cuts once, as
    // Clip.antiAliasWithSaveLayer does: cut part by part, each blends into
    // the rim's pixels on its own, so that the beam's ground and what lies
    // under the avatar show through its edge, more as it rises between
    // pixels.
    canvas.saveLayer(circle, Paint());
    canvas.translate(circle.left, circle.top);
    canvas.scale(side / Beam.size);
    final glance = moves ? _glance(look.value) : 0.0;
    beam.paint(
      canvas,
      look: glance * _reach,
      tilt: glance * _tilt,
      shut: moves ? _shut(look.value * round.inMilliseconds) : 0,
    );
    canvas.restore();
    canvas.restore();
    if (quiet) {
      canvas.restore();
      _dashedCircle(canvas, centre, radius + 1.5, ink);
    }
  }

  /// How far the face looks aside at the glance's height, in the beam's 36
  /// units, so it scales with the avatar (avatars.md, P1).
  static const _reach = 2.5;

  /// How far the face tilts toward its look at the glance's height, in
  /// degrees, clockwise as it looks right (avatars.md, P3).
  static const _tilt = 6.0;

  /// Where the face looks at [t] of a round, from −1, left, to 1, right:
  /// ahead, then right, then left, and back, holding each (avatars.md, *How
  /// it behaves*).
  static double _glance(double t) {
    double ease(double from, double to, double a, double b) =>
        lerpDouble(a, b, Motion.loopCurve.transform((t - from) / (to - from)))!;
    return switch (t) {
      < .22 => 0,
      < .30 => ease(.22, .30, 0, 1),
      < .52 => 1,
      < .60 => ease(.52, .60, 1, -1),
      < .82 => -1,
      _ => ease(.82, 1, -1, 0),
    };
  }

  /// How far the eyes are shut [ms] into the round, from 0 to 1: once a
  /// round, from 1.15 s, just before the glance right begins at 1.32 s, they
  /// close over 60 ms, stay shut 20 ms and open over 70 ms (avatars.md, P2),
  /// evenly, as the Avatar motion page's script has it.
  static double _shut(double ms) {
    final into = ms - 1150;
    return switch (into) {
      < 0 || >= 150 => 0,
      < 60 => into / 60,
      < 80 => 1,
      _ => 1 - (into - 80) / 70,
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
      old.round != round ||
      old.moves != moves ||
      old.quiet != quiet ||
      old.ink != ink;
}
