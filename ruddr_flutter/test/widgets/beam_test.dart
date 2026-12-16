import 'dart:ui';

import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart';
import 'package:flutter_test/flutter_test.dart';

/// Where a beam's parts sit, as the page's script computes them.
typedef Parts = ({
  int body,
  int ground,
  double tx,
  double ty,
  double rotation,
  double scale,
  bool round,
  bool open,
  double eye,
  double mouth,
  double turn,
  double fx,
  double fy,
});

/// Where [beam]'s parts sit, its colours by their place in [colors].
Parts partsOf(Beam beam, List<Color> colors) => (
  body: colors.indexOf(beam.body),
  ground: colors.indexOf(beam.ground),
  tx: beam.tx,
  ty: beam.ty,
  rotation: beam.rotation,
  scale: beam.scale,
  round: beam.round,
  open: beam.open,
  eye: beam.eye,
  mouth: beam.mouth,
  turn: beam.turn,
  fx: beam.fx,
  fy: beam.fy,
);

void main() {
  test(
    'Given the page\'s smiling beam, '
    'when its mouth is painted, '
    'then its stroke scales with the avatar instead of using a device hairline.',
    () {
      final canvas = TestRecordingCanvas();
      final beam = Beam('aa53', AvatarPalettes.pebbleSync);

      beam.paint(canvas);
      final paint =
          canvas.invocations
                  .singleWhere(
                    (call) => call.invocation.memberName == #drawPath,
                  )
                  .invocation
                  .positionalArguments[1]
              as Paint;

      expect(beam.open, isTrue);
      expect(paint.strokeWidth, greaterThan(0));
    },
  );

  test('Given the seed of the page\'s Retry fix, '
      'when its beam is drawn, '
      'then its parts sit where the page\'s script puts them.', () {
    const colors = AvatarPalettes.pebbleSync;

    final parts = partsOf(Beam('aa53', colors), colors);

    expect(parts, (
      body: 3,
      ground: 1,
      tx: 8.0,
      ty: -4.0,
      rotation: 238.0,
      scale: 1.1,
      round: false,
      open: true,
      eye: 3.0,
      mouth: 1.0,
      turn: -8.0,
      fx: 4.0,
      fy: -6.0,
    ));
  });

  test('Given a seed whose hash runs past 32 bits, '
      'when its beam is drawn, '
      'then its parts sit where the page\'s script puts them.', () {
    const colors = AvatarPalettes.kestrel;

    final parts = partsOf(Beam('chat 1', colors), colors);

    expect(parts, (
      body: 4,
      ground: 2,
      tx: 9.0,
      ty: 9.0,
      rotation: 239.0,
      scale: 1.2,
      round: false,
      open: false,
      eye: 4.0,
      mouth: 2.0,
      turn: -9.0,
      fx: 4.5,
      fy: 4.5,
    ));
  });

  test('Given a project the server gives the purple palette, '
      'when its avatars\' colours are looked up, '
      'then they are pebble_sync\'s.', () {
    final colors = AvatarPalettes.of(ProjectPalette.purple);

    expect(colors, AvatarPalettes.pebbleSync);
  });

  test('Given a project the server gives the teal palette, '
      'when its avatars\' colours are looked up, '
      'then they are kestrel\'s.', () {
    final colors = AvatarPalettes.of(ProjectPalette.teal);

    expect(colors, AvatarPalettes.kestrel);
  });

  test('Given a project named Larch that the server gives the blue palette, '
      'when its avatars\' colours are looked up, '
      'then they are Basalt upkeep\'s, whatever its name.', () {
    const project = Project(
      id: ProjectId(1),
      name: 'Larch',
      folder: '/home/you/code/Larch',
      palette: ProjectPalette.blue,
    );

    final colors = AvatarPalettes.of(project.palette);

    expect(colors, AvatarPalettes.basalt);
  });

  // A colour's five shades, as design page 17's round 2's family() makes
  // them, which its own script gave for each of these colours (A94).

  test(
    'Given slate, the last swatch, '
    'when its five shades are made, '
    'then they are the slate Bring in draws a repository with no project in.',
    () {
      final shades = AvatarPalettes.familyOf(const Color(0xFF6B7280));

      expect(shades, AvatarPalettes.slate);
    },
  );

  test(
    'Given orange, '
    'when its five shades are made, '
    'then they are its tint, its dark, itself, its lighter and its light, as the page makes them.',
    () {
      final shades = AvatarPalettes.familyOf(const Color(0xFFE0773A));

      expect(shades, const [
        Color(0xFFEAD8CD),
        Color(0xFF542A12),
        Color(0xFFE0773A),
        Color(0xFFE3854F),
        Color(0xFFDEB49B),
      ]);
    },
  );

  test(
    'Given cyan, '
    'when its five shades are made, '
    'then its lighter one takes 0.6 lightness at most, as the page makes it.',
    () {
      final shades = AvatarPalettes.familyOf(const Color(0xFF1C8DB5));

      expect(shades, const [
        Color(0xFFCDE2EA),
        Color(0xFF114355),
        Color(0xFF1C8DB5),
        Color(0xFF38B4E0),
        Color(0xFF9BCDDF),
      ]);
    },
  );

  test('Given white, a colour with no hue, '
      'when its five shades are made, '
      'then they are greys, as the page makes them.', () {
    final shades = AvatarPalettes.familyOf(const Color(0xFFFFFFFF));

    expect(shades, const [
      Color(0xFFDBDBDB),
      Color(0xFF333333),
      Color(0xFFFFFFFF),
      Color(0xFF999999),
      Color(0xFFBDBDBD),
    ]);
  });

  test('Given a project whose colour was picked as #123456, '
      'when its avatars\' colours are looked up, '
      'then they are its five shades.', () {
    final colors = AvatarPalettes.of(
      const ProjectPalette.of(Color(0xFF123456)),
    );

    expect(colors, const [
      Color(0xFFCEDBE8),
      Color(0xFF153351),
      Color(0xFF123456),
      Color(0xFF1E5891),
      Color(0xFF9EBDDB),
    ]);
  });

  test('Given a project whose colour was picked as #123456, '
      'when its dot\'s colour is looked up, '
      'then it is #123456.', () {
    final dot = AvatarPalettes.dotOf(
      const ProjectPalette.of(Color(0xFF123456)),
    );

    expect(dot, const Color(0xFF123456));
  });
}
