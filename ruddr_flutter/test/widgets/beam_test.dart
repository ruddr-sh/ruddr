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
    const colors = AvatarPalettes.herdr;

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
      'then they are herdr\'s.', () {
    final colors = AvatarPalettes.of(ProjectPalette.teal);

    expect(colors, AvatarPalettes.herdr);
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

    expect(colors, AvatarPalettes.serverpod);
  });
}
