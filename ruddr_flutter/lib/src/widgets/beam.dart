import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../model/project.dart';

/// The colours each project's avatars are drawn in, the shell page's `PAL`
/// table (shell.md, *Avatars*), by the palette the server gives the project.
abstract final class AvatarPalettes {
  /// Larch, warm.
  static const larch = [
    Color(0xFFF0A35E),
    Color(0xFFE06C75),
    Color(0xFFC678A6),
    Color(0xFF7D4E6D),
    Color(0xFFF2D1A8),
  ];

  /// field_notebook, green.
  static const fieldNotebook = [
    Color(0xFFD2E8B8),
    Color(0xFF22543D),
    Color(0xFF3D8A5A),
    Color(0xFF7DBE6A),
    Color(0xFFB0DA88),
  ];

  /// pebble_sync, purple.
  static const pebbleSync = [
    Color(0xFFDDD2F6),
    Color(0xFF3B2A6E),
    Color(0xFF6B4BC4),
    Color(0xFF9B7FE6),
    Color(0xFFC2ACF0),
  ];

  /// Basalt upkeep, blue.
  static const serverpod = [
    Color(0xFFCFE1F8),
    Color(0xFF1C3D78),
    Color(0xFF2F6FCF),
    Color(0xFF5E9BEA),
    Color(0xFF9FC6F3),
  ];

  /// herdr, teal.
  static const herdr = [
    Color(0xFFC5EBE4),
    Color(0xFF174F4C),
    Color(0xFF24898A),
    Color(0xFF4DB8B0),
    Color(0xFF8DD5CB),
  ];

  /// An agent's of a repository with no project yet, as Bring in lists it:
  /// slate's five, #6B7280's as design page 17's round 2's `family()` makes
  /// them (a tint, a dark, the colour, a lighter one and a light one), a
  /// grey of its own, never a project's.
  static const slate = [
    Color(0xFFDADBDD),
    Color(0xFF2F3237),
    Color(0xFF6B7280),
    Color(0xFF9096A2),
    Color(0xFFB9BBC1),
  ];

  /// The colours of the avatars of a project with [palette], the key the
  /// server gives it.
  static List<Color> of(ProjectPalette palette) => switch (palette) {
    ProjectPalette.warm => larch,
    ProjectPalette.green => fieldNotebook,
    ProjectPalette.purple => pebbleSync,
    ProjectPalette.blue => serverpod,
    ProjectPalette.teal => herdr,
  };

  /// The colour of a project with [palette] on its own, as its dot in the
  /// list of projects (app.css's `.pdot`, the page's `--pc`).
  static Color dotOf(ProjectPalette palette) => switch (palette) {
    ProjectPalette.warm => const Color(0xFFD45A68),
    ProjectPalette.green => const Color(0xFF3D8A5A),
    ProjectPalette.purple => const Color(0xFF7A5BD3),
    ProjectPalette.blue => const Color(0xFF2F6FCF),
    ProjectPalette.teal => const Color(0xFF24898A),
  };
}

/// Boring Avatars' beam (MIT), as the shell page draws it: a face on a body
/// over a ground, each part placed by the hash of a seed. It is drawn in a
/// 36 by 36 box.
@immutable
class Beam {
  /// The beam [seed] draws in [colors].
  factory Beam(String seed, List<Color> colors) {
    final n = _hash(seed);
    Color pick(int k) => colors[k % colors.length];
    var tx = _unit(n, 10, 1);
    var ty = _unit(n, 10, 2);
    if (tx < 5) tx += size / 9;
    if (ty < 5) ty += size / 9;
    final body = pick(n);
    return Beam._(
      hash: n,
      ground: pick(n + 13),
      body: body,
      face: _faceOn(body),
      tx: tx,
      ty: ty,
      rotation: _unit(n, 360),
      scale: 1 + _unit(n, size ~/ 12) / 10,
      round: _digit(n, 1).isEven,
      open: _digit(n, 2).isEven,
      eye: _unit(n, 5),
      mouth: _unit(n, 3),
      turn: _unit(n, 10, 3),
      fx: tx > size / 6 ? tx / 2 : _unit(n, 8, 1),
      fy: ty > size / 6 ? ty / 2 : _unit(n, 7, 2),
    );
  }

  const Beam._({
    required int hash,
    required this.ground,
    required this.body,
    required this.face,
    required this.tx,
    required this.ty,
    required this.rotation,
    required this.scale,
    required this.round,
    required this.open,
    required this.eye,
    required this.mouth,
    required this.turn,
    required this.fx,
    required this.fy,
  }) : _n = hash;

  /// The side of the box a beam is drawn in.
  static const size = 36;

  /// Its seed's hash, which places its parts.
  final int _n;

  final Color ground;
  final Color body;
  final Color face;
  final double tx;
  final double ty;
  final double rotation;
  final double scale;

  /// A round body, or a square one with soft corners.
  final bool round;

  /// An open smile, or a closed one.
  final bool open;

  final double eye;
  final double mouth;
  final double turn;
  final double fx;
  final double fy;

  /// How far its seed moves a working avatar's [loop] on from the clock every
  /// avatar shares, from 0 to 1, so a list rarely moves in step and an agent
  /// keeps its beat each time the app opens (avatars.md, *Its own time*): the
  /// Avatar motion page's `phase`, from the beam's own hash, which is the
  /// same on every run, as Dart's `String.hashCode` isn't. The page takes it
  /// in the loops' common round, 42 s, which each loop's length divides.
  double startOf(Duration loop) {
    final length = loop.inMilliseconds;
    return _n * 7919 % length / length;
  }

  /// Paints this beam into its 36 by 36 box at the canvas' origin, its face
  /// moved [look] to the side and tilted [tilt] degrees more than its own
  /// turn, its eyes [shut] from 0, open, to 1, closed to 12% of their height
  /// about their middle (avatars.md).
  void paint(
    Canvas canvas, {
    double look = 0,
    double tilt = 0,
    double shut = 0,
  }) {
    const box = Rect.fromLTWH(0, 0, 36, 36);
    canvas.drawRect(box, Paint()..color = ground);

    canvas.save();
    canvas.translate(tx, ty);
    _rotateAboutCentre(canvas, rotation);
    canvas.scale(scale);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(round ? size / 2 : 6)),
      Paint()..color = body,
    );
    canvas.restore();

    canvas.save();
    canvas.translate(look + fx, fy);
    _rotateAboutCentre(canvas, turn + tilt);
    final lips = 19 + mouth;
    if (open) {
      canvas.drawPath(
        Path()
          ..moveTo(15, lips)
          ..relativeCubicTo(2, 1, 4, 1, 6, 0),
        // SVG's stroke, 1 unit of the beam's box, so it scales with it.
        Paint()
          ..color = face
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..strokeCap = StrokeCap.round,
      );
    } else {
      // The arc's radii grow until it spans the mouth, as SVG's do.
      canvas.drawPath(
        Path()
          ..moveTo(13, lips)
          ..arcToPoint(
            Offset(23, lips),
            radius: const Radius.elliptical(1, .75),
            clockwise: false,
          ),
        Paint()..color = face,
      );
    }
    final eyes = Paint()..color = face;
    final height = 2 * (1 - .88 * shut);
    final top = 15 - height / 2;
    canvas.drawOval(Rect.fromLTWH(14 - eye, top, 1.5, height), eyes);
    canvas.drawOval(Rect.fromLTWH(20 + eye, top, 1.5, height), eyes);
    canvas.restore();
  }

  static void _rotateAboutCentre(Canvas canvas, double degrees) {
    canvas.translate(size / 2, size / 2);
    canvas.rotate(degrees * math.pi / 180);
    canvas.translate(-size / 2, -size / 2);
  }

  /// The page's hash: Java's string hash on 32 bits, made positive.
  static int _hash(String seed) {
    var hash = 0;
    for (final unit in seed.codeUnits) {
      hash = ((hash << 5) - hash + unit).toSigned(32);
    }
    return hash.abs();
  }

  static int _digit(int n, int place) => n ~/ math.pow(10, place) % 10;

  /// [n] modulo [range], negative when the digit at [place] is even.
  static double _unit(int n, int range, [int? place]) {
    final value = (n % range).toDouble();
    return place != null && place > 0 && _digit(n, place).isEven
        ? -value
        : value;
  }

  /// A dark face on a light body and a white one on a dark body.
  static Color _faceOn(Color body) {
    final argb = body.toARGB32();
    final r = argb >> 16 & 0xFF;
    final g = argb >> 8 & 0xFF;
    final b = argb & 0xFF;
    return (r * 299 + g * 587 + b * 114) / 1000 >= 128
        ? const Color(0xFF191A1E)
        : const Color(0xFFFFFFFF);
  }
}
