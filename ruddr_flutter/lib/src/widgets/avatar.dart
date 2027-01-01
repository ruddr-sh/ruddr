import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import 'beam.dart';
import 'kept_paint.dart';
import 'loop_steps.dart';
import 'shown_fade.dart';
import 'under_sheet.dart';
import 'whole_pixels.dart';
import 'window_focus.dart';

/// The dot on an avatar, its one mark besides moving (shell.md, *Avatars*).
enum AvatarMark {
  /// Its agent waits on you.
  need,

  /// Its agent stopped.
  stop,

  /// Its agent's turn ended short, and Ruddr or the agent goes on with it
  /// on its own (agents.md, *Auto resume*, *Its mark*; L217): nothing waits
  /// on you, so it calls for no one.
  interrupted,
}

/// An agent's avatar: its beam in its project's colours. A working agent's
/// rises and falls slowly, blinks, and glances aside now and then, tilting
/// toward its look, each on its own time, a step at a time, while the window
/// is in use ([WindowFocus.inUse]) and it is in sight (avatars.md); a quiet
/// one fades behind a dashed ring, and a dot marks one that needs you,
/// stopped, or was interrupted and goes on by itself.
class Avatar extends StatelessWidget {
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
    this.dimTo = faded,
    this.ball,
    this.dotApart = false,
    this.bare = false,
  });

  final String seed;

  /// What it draws in place of its face, if anything: a ball of its
  /// colour holding its label, as the rest of a row's working members are
  /// (shell.md, *A row shows up to nine working members' faces*). It moves
  /// as a face does, from its [seed], and never glances.
  final ({String label, Color colour})? ball;

  /// Its project's colours, from [AvatarPalettes].
  final List<Color> colors;

  final double size;

  final AvatarMark? mark;

  /// Whether what stacks it draws its dot ([AvatarDot]), over the avatar
  /// that reaches over this one.
  final bool dotApart;

  /// Whether it wears no ring of its own, a working one's or a quiet one's, as
  /// in the ring of its pull request's checks: there it only moves, or stands.
  final bool bare;

  /// Whether its agent works. It moves, or wears a still ring under reduced
  /// motion, while the window isn't focused or nobody touches it
  /// ([WindowFocus.inUse]), unless it is [quiet].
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

  /// How much of it shows while it is [dim]: [faded] unless given.
  final double dimTo;

  /// How much of a faded avatar shows (app.css's `.av.dim`), as of what
  /// fades with it.
  static const faded = .4;

  /// How far a working avatar draws past its square: its ring where
  /// nothing may move, which spreads this far, past the 1.5 px its rise
  /// takes it up. What stands it at an edge that cuts keeps this room
  /// there, or its head is cut (L247).
  static const reach = 3.0;

  // Whole under a phone's sheet, it stands still, as out of sight (A647).
  @override
  Widget build(BuildContext context) =>
      StillUnderSheet(child: _AvatarLoops(this));
}

/// [avatar], drawn, and moving while it works.
class _AvatarLoops extends StatefulWidget {
  const _AvatarLoops(this.avatar);

  final Avatar avatar;

  @override
  State<_AvatarLoops> createState() => _AvatarLoopsState();
}

class _AvatarLoopsState extends State<_AvatarLoops> {
  Avatar get _avatar => widget.avatar;

  /// Where it stands in its beat and in its glance's round, each from 0 to
  /// 1, as of the latest step: 0 while it stands still.
  final _bob = ValueNotifier(0.0);
  final _look = ValueNotifier(0.0);
  late Beam _beam = Beam(_avatar.seed, _avatar.colors);

  /// The motion its loops step by, while it moves.
  Motion? _stepping;

  /// Whether it is in sight, as [TickerMode] says it: heard rather than
  /// depended on, so that going out of sight and coming back builds
  /// nothing of it, its steps alone stopping and going on (A181).
  ValueListenable<TickerModeData>? _inSight;

  /// Whether it is drawn moving ([_moves]), and the motion it would step
  /// by, as of its latest dependencies and widget: what its steps go by as
  /// it comes in sight, read without its context.
  bool _drawnMoving = false;
  Motion _motion = Motion.full;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final inSight = TickerMode.getValuesNotifier(context);
    if (!identical(inSight, _inSight)) {
      _inSight?.removeListener(_move);
      _inSight = inSight..addListener(_move);
    }
    _motion = Motion.of(context);
    _drawnMoving = _moves;
    _move();
  }

  @override
  void didUpdateWidget(_AvatarLoops oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_avatar.seed != oldWidget.avatar.seed ||
        _avatar.colors != oldWidget.avatar.colors) {
      _beam = Beam(_avatar.seed, _avatar.colors);
    }
    _drawnMoving = _moves;
    _move();
  }

  /// Whether it is drawn moving: the system allows motion, the window is in
  /// use, and its agent works without being quiet.
  bool get _moves =>
      _avatar.working &&
      !_avatar.quiet &&
      Motion.of(context).bob > Duration.zero &&
      WindowFocus.inUse(context);

  /// Steps the loops while it moves in sight, and stands them at rest while
  /// it doesn't move. Out of sight is what [TickerMode] mutes, such as a
  /// phone's screen an opaque one covers, which stays mounted under it, or
  /// a view the rail keeps: there its loops stop where they stood, unseen,
  /// and go on from the shared clock as it shows.
  void _move() {
    if (_drawnMoving && (_inSight?.value.enabled ?? true)) {
      if (_stepping == null) LoopSteps.instance.join(_step);
      _stepping = _motion;
      _step();
    } else {
      if (_stepping != null) LoopSteps.instance.leave(_step);
      _stepping = null;
      if (!_drawnMoving) {
        _bob.value = 0;
        _look.value = 0;
      }
    }
  }

  /// Sets each loop where the steps' clock, which every avatar shares, and
  /// its seed stand it, from 0 to 1 and over again (avatars.md, *Its own
  /// time*): two avatars of one seed stand at the same point whenever each
  /// was drawn. The beat runs up and back down in one round.
  void _step() {
    final motion = _stepping!;
    final now = LoopSteps.instance.now.inMicroseconds;
    double at(Duration loop) =>
        (now / loop.inMicroseconds + _beam.startOf(loop)) % 1;
    _bob.value = at(motion.bob * 2);
    _look.value = at(motion.look);
  }

  @override
  void dispose() {
    _inSight?.removeListener(_move);
    if (_stepping != null) LoopSteps.instance.leave(_step);
    _bob.dispose();
    _look.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final moves = _moves;
    final mark = switch (_avatar.mark) {
      final mark? when !_avatar.dotApart => _dotColour(mark, palette),
      _ => null,
    };
    final short = Motion.of(context).short;
    return _OnGround(
      ground: _avatar.ring ?? palette.surface,
      // Its colours change as a small change of state does (motion.md), as
      // a colour tried or picked on its project draws it (A94): each part
      // goes from its old colour to its new one, the face staying.
      builder: (context, ground) => TweenAnimationBuilder<_Colours>(
        tween: _ColoursTween(end: _Colours(_avatar.colors)),
        duration: short,
        curve: Motion.curve,
        builder: (context, colours, _) => _marked(
          ground,
          mark,
          moves,
          listEquals(colours.list, _avatar.colors)
              ? _beam
              : Beam(_avatar.seed, colours.list),
        ),
      ),
    );
  }

  /// The avatar on [ground], with its [mark] and its loops, its [beam] in
  /// the colours it stands in: on whole pixels of the screen, so that its
  /// rim is as sharp on every side, and rising from there through fractions
  /// of a pixel.
  Widget _marked(Color ground, Color? mark, bool moves, Beam beam) {
    final palette = Palette.of(context);
    return SizedBox.square(
      dimension: _avatar.size,
      child: WholePixelSquare(
        child: _parts(ground, mark, moves, palette, beam),
      ),
    );
  }

  /// Its beam, its rings and its dot, filling its square.
  Widget _parts(
    Color ground,
    Color? mark,
    bool moves,
    Palette palette,
    Beam beam,
  ) => Stack(
    clipBehavior: Clip.none,
    fit: StackFit.expand,
    children: [
      if (_avatar.working && !_avatar.quiet && !_avatar.bare)
        // Working where nothing may move, or while the window isn't in
        // use: a ring of the ground, then one of ink (app.css,
        // reduced motion), which comes and goes as a small change of
        // state does (motion.md).
        Positioned.fill(
          child: ShownFade(
            shown: !moves,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: palette.ink3, spreadRadius: Avatar.reach),
                  BoxShadow(color: ground, spreadRadius: 1.5),
                ],
              ),
            ),
          ),
        ),
      // The fade around the rise, not under it: the fade keeps a layer
      // of its own, and the desktop's renderer puts a layer on whole
      // pixels of the screen, so a rise that moved it would step a pixel
      // at a time (A50). Under the fade, the rise is drawn into the
      // layer's picture, through fractions of a pixel.
      AnimatedOpacity(
        opacity: _avatar.dim ? _avatar.dimTo : 1,
        duration: Motion.of(context).short,
        curve: Motion.curve,
        child: _Rising(
          beat: moves ? _bob : null,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: _avatar.ringed
                  ? [BoxShadow(color: ground, spreadRadius: 1.5)]
                  : null,
            ),
            child: switch (_avatar.ball) {
              (:final label, :final colour) => DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colour,
                ),
                child: Center(
                  // White and bold, half as tall as the ball (design page
                  // 51's `.lm .ball`).
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: const Color(0xFFFFFFFF),
                      fontSize: _avatar.size / 2,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                ),
              ),
              // Its face kept as an image while it draws the same, so that
              // a frame draws it with no layer of its own (A428): its
              // circle is cut once, as its painter draws it.
              null => KeptPaint(
                painter: _AvatarPainter(
                  beam: beam,
                  look: _look,
                  round: Motion.of(context).look,
                  moves: moves,
                  quiet: _avatar.quiet && !_avatar.bare,
                  ink: palette.ink3,
                ),
                reach: _AvatarPainter.reach,
                moving: moves,
              ),
            },
          ),
        ),
      ),
      if (mark != null) _dotOf(_avatar.size, mark, ground),
    ],
  );
}

/// What an avatar draws on the [ground] that rings it, which fades as it
/// changes, a row's hover or choice; while the theme turns, it follows the
/// theme at once, as StateFade's colours do, instead of chasing it.
class _OnGround extends StatefulWidget {
  const _OnGround({required this.ground, required this.builder});

  final Color ground;
  final Widget Function(BuildContext context, Color ground) builder;

  @override
  State<_OnGround> createState() => _OnGroundState();
}

class _OnGroundState extends State<_OnGround> {
  /// The theme's colours at the last build, which tell a theme turning.
  Palette? _palette;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final turning = _palette != null && !identical(palette, _palette);
    _palette = palette;
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: widget.ground),
      duration: turning ? Duration.zero : Motion.of(context).short,
      curve: Motion.curve,
      builder: (context, ground, _) => widget.builder(context, ground!),
    );
  }
}

/// What colour [mark]'s dot is.
Color _dotColour(AvatarMark mark, Palette palette) => switch (mark) {
  AvatarMark.need => palette.accent,
  AvatarMark.stop => palette.negative,
  AvatarMark.interrupted => palette.ink3,
};

/// The dot of an avatar [size] across, over its corner, 2 px past it, ringed
/// by the [ground]: 10 px, or 7 on one as small as a team's avatars (app.css's
/// `.av.xs .st`).
Widget _dotOf(double size, Color colour, Color ground) {
  final small = size <= 16;
  return Positioned(
    right: -2,
    bottom: -2,
    width: small ? 7 : 10,
    height: small ? 7 : 10,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: colour,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: ground, spreadRadius: small ? 1.5 : 2)],
      ),
    ),
  );
}

/// The dot of an avatar [size] across that wears [mark], where that avatar
/// draws it on the same spot, for what stacks avatars to draw over them all
/// ([Avatar.dotApart]). It takes no pointer: what's under it does.
class AvatarDot extends StatelessWidget {
  const AvatarDot({
    super.key,
    required this.mark,
    required this.ring,
    required this.size,
  });

  final AvatarMark mark;

  /// The ground it sits on, which rings it.
  final Color ring;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SizedBox.square(
      dimension: size,
      child: WholePixelSquare(
        child: _OnGround(
          ground: ring,
          builder: (context, ground) => Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              _dotOf(size, _dotColour(mark, Palette.of(context)), ground),
            ],
          ),
        ),
      ),
    ),
  );
}

/// [child] rising and falling on [beat], from 0 to 1 and over again: 2 px up
/// from half a pixel low over its first half, and back as slowly over its
/// second, on the loops' curve; at rest with none. A step paints it and
/// builds nothing: built, its rise laid out again whatever lays out as it
/// builds over it, as a chat's head does, and painted that whole layer
/// (docs/probes/l586-idle-window.md).
class _Rising extends SingleChildRenderObjectWidget {
  const _Rising({required this.beat, super.child});

  final ValueListenable<double>? beat;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderRising(beat);

  @override
  void updateRenderObject(BuildContext context, _RenderRising renderObject) =>
      renderObject.beat = beat;
}

class _RenderRising extends RenderProxyBox {
  _RenderRising(this._beat);

  ValueListenable<double>? _beat;
  set beat(ValueListenable<double>? beat) {
    if (identical(beat, _beat)) return;
    if (attached) _beat?.removeListener(markNeedsPaint);
    _beat = beat;
    if (attached) _beat?.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _beat?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _beat?.removeListener(markNeedsPaint);
    super.detach();
  }

  /// How far down it is drawn now, above 0 below its own place.
  double get _down {
    final beat = _beat;
    if (beat == null) return 0;
    final t = beat.value;
    final risen = Motion.loopCurve.transform(t < .5 ? 2 * t : 2 - 2 * t);
    return lerpDouble(.5, -1.5, risen)!;
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset.translate(0, _down));

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(0, _down, 0, 1);
}

/// An avatar's colours, compared by what they are rather than by which list
/// holds them, so that a list made again with the same colours moves
/// nothing.
@immutable
class _Colours {
  const _Colours(this.list);

  final List<Color> list;

  @override
  bool operator ==(Object other) =>
      other is _Colours && listEquals(other.list, list);

  @override
  int get hashCode => Object.hashAll(list);
}

/// From one avatar's colours to another's, each in its place; to a list of
/// another length at once.
class _ColoursTween extends Tween<_Colours> {
  _ColoursTween({super.end});

  @override
  _Colours lerp(double t) {
    final from = begin!.list;
    final to = end!.list;
    if (from.length != to.length) return end!;
    return _Colours([
      for (var index = 0; index < to.length; index++)
        Color.lerp(from[index], to[index], t)!,
    ]);
  }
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
  final ValueListenable<double> look;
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

  /// How far it draws past its box: a quiet one's dashed ring, 1.5 px past
  /// its circle and 1 px thick.
  static const reach = 2.0;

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
