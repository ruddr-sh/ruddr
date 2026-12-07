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

  /// A chat's in no project (agents.md, *Chats with no project*): design
  /// page 64's greys, zinc's five, never a project's.
  static const noProject = [
    Color(0xFFE4E4E7),
    Color(0xFF3F3F46),
    Color(0xFF71717A),
    Color(0xFFA1A1AA),
    Color(0xFFD4D4D8),
  ];

  /// Ruddr's own, for its face where what a view reads will stand while
  /// it is on its way, everywhere but a chat's history, pages and threads
  /// (loading.md, *Whose face*): the app's slate, as design page 26 draws
  /// it.
  static const ruddr = [
    Color(0xFFE3E6EE),
    Color(0xFF22252E),
    Color(0xFF4A5062),
    Color(0xFF7E879C),
    Color(0xFFB9C0D0),
  ];

  /// The colours of the avatars of a project with [palette]: the server's
  /// named one's, or the five shades of the colour picked for it.
  static List<Color> of(ProjectPalette palette) => switch (palette) {
    NamedPalette.warm => larch,
    NamedPalette.green => fieldNotebook,
    NamedPalette.purple => pebbleSync,
    NamedPalette.blue => serverpod,
    NamedPalette.teal => herdr,
    PickedPalette(:final colour) => familyOf(colour),
    NoProjectPalette() => noProject,
  };

  /// The colour of a project with [palette] on its own, as its dot in the
  /// list of projects (app.css's `.pdot`, the page's `--pc`): its main
  /// colour, the one a swatch held by it compares.
  static Color dotOf(ProjectPalette palette) => switch (palette) {
    NamedPalette.warm => const Color(0xFFD45A68),
    NamedPalette.green => const Color(0xFF3D8A5A),
    NamedPalette.purple => const Color(0xFF7A5BD3),
    NamedPalette.blue => const Color(0xFF2F6FCF),
    NamedPalette.teal => const Color(0xFF24898A),
    PickedPalette(:final colour) => colour,
    // Page 64's `--none-dot`.
    NoProjectPalette() => const Color(0xFF8E8E96),
  };

  /// The colours New project and a project's Overview offer (agents.md,
  /// *A project of your own*), each a hue's main colour by its name, rose to
  /// slate, in their order.
  static const swatches = [
    (colour: Color(0xFFD45A68), name: 'rose'),
    (colour: Color(0xFFE0773A), name: 'orange'),
    (colour: Color(0xFFD9A21B), name: 'amber'),
    (colour: Color(0xFF97A52B), name: 'olive'),
    (colour: Color(0xFF3D8A5A), name: 'green'),
    (colour: Color(0xFF24898A), name: 'teal'),
    (colour: Color(0xFF1C8DB5), name: 'cyan'),
    (colour: Color(0xFF2F6FCF), name: 'blue'),
    (colour: Color(0xFF5160C8), name: 'indigo'),
    (colour: Color(0xFF7A5BD3), name: 'purple'),
    (colour: Color(0xFFB04FA8), name: 'magenta'),
    (colour: Color(0xFF6B7280), name: 'slate'),
  ];

  /// The five shades made from [main], as design page 17's round 2 makes
  /// them (its `family()`), in HSL: a tint at its hue, 0.55 of its
  /// saturation and 0.86 lightness; a dark at 0.9 of its saturation, at
  /// most 1, and 0.2; [main] itself; a lighter one at its saturation and
  /// its lightness + 0.14, at most 0.6; and a light one at 0.7 of its
  /// saturation and 0.74. Each colour's are made once, so that its avatars
  /// keep one list of them.
  static List<Color> familyOf(Color main) =>
      _families[main.toARGB32()] ??= List.unmodifiable(_family(main));

  static final _families = <int, List<Color>>{};

  static List<Color> _family(Color main) {
    final (hue, saturation, lightness) = _hslOf(main);
    return [
      _ofHsl(hue, saturation * .55, .86),
      _ofHsl(hue, math.min(1, saturation * .9), .2),
      main,
      _ofHsl(hue, saturation, math.min(.6, lightness + .14)),
      _ofHsl(hue, saturation * .7, .74),
    ];
  }

  /// [colour]'s hue in degrees, its saturation and its lightness, each
  /// lightness and saturation from 0 to 1, as the page reads them.
  static (double, double, double) _hslOf(Color colour) {
    final (r, g, b) = (colour.r, colour.g, colour.b);
    final most = math.max(r, math.max(g, b));
    final least = math.min(r, math.min(g, b));
    final lightness = (most + least) / 2;
    if (most == least) return (0, 0, lightness);
    final span = most - least;
    final saturation = lightness > .5
        ? span / (2 - most - least)
        : span / (most + least);
    final hue = most == r
        ? (g - b) / span + (g < b ? 6 : 0)
        : most == g
        ? (b - r) / span + 2
        : (r - g) / span + 4;
    return (hue * 60, saturation, lightness);
  }

  /// The colour at [hue], [saturation] and [lightness], each channel
  /// rounded to a whole step, as the page writes it in hex.
  static Color _ofHsl(double hue, double saturation, double lightness) {
    final a = saturation * math.min(lightness, 1 - lightness);
    int channel(int n) {
      final k = (n + hue / 30) % 12;
      final step = math.max(-1.0, math.min(math.min(k - 3, 9 - k), 1.0));
      return (255 * (lightness - a * step)).round();
    }

    return Color.fromARGB(255, channel(0), channel(8), channel(4));
  }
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
