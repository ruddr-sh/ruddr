import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/kept_paint.dart';

import '../support/captures.dart';

// A428: a drawing kept as an image of the screen's pixels while it draws
// the same, so that a frame draws it with no layer of its own, as an
// avatar's face is.

/// Two squares, the second over the first's lower right, cut by the circle
/// of the box once, in a layer, as an avatar's face is: [colours] holds
/// theirs, and it paints again once they change.
class CutSquares extends CustomPainter {
  CutSquares(this.colours) : super(repaint: colours);

  final ValueNotifier<(Color, Color)> colours;

  @override
  void paint(Canvas canvas, Size size) =>
      paintCutSquares(canvas, size, colours.value);

  @override
  bool shouldRepaint(CutSquares oldDelegate) => false;
}

/// [CutSquares]' drawing in the [colours] it's made with, which another in
/// others draws otherwise ([shouldRepaint]), as an avatar's painter is made
/// anew once its agent goes quiet, or its project's colour changes.
class GivenSquares extends CustomPainter {
  const GivenSquares(this.colours);

  final (Color, Color) colours;

  @override
  void paint(Canvas canvas, Size size) =>
      paintCutSquares(canvas, size, colours);

  @override
  bool shouldRepaint(GivenSquares oldDelegate) =>
      oldDelegate.colours != colours;
}

/// Two squares, the second over the first's lower right, in [colours],
/// cut by the circle of the box once, in a layer.
void paintCutSquares(Canvas canvas, Size size, (Color, Color) colours) {
  final box = Offset.zero & size;
  final (under, over) = colours;
  canvas
    ..save()
    ..clipPath(Path()..addOval(box))
    ..saveLayer(box, Paint())
    ..drawRect(box, Paint()..color = under)
    ..drawRect(
      Rect.fromLTWH(size.width / 3, size.height / 3, size.width, size.height),
      Paint()..color = over,
    )
    ..restore()
    ..restore();
}

/// A light ground, with [kept] on it at [at], and beside it, when given,
/// the same drawing painted itself, [apart] to its right.
Widget onGround(
  Widget kept, {
  required Offset at,
  CustomPainter? itself,
  double apart = 0,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: ColoredBox(
    color: const Color(0xFFF4F1EA),
    child: Stack(
      children: [
        Positioned(left: at.dx, top: at.dy, width: 30, height: 30, child: kept),
        if (itself != null)
          Positioned(
            left: at.dx + apart,
            top: at.dy,
            width: 30,
            height: 30,
            child: CustomPaint(painter: itself),
          ),
      ],
    ),
  ),
);

/// A light ground under the window's zoom, [zoom], from its top left, with
/// [kept] in a float grown to [grown] from its top left at [at], over a
/// repaint boundary that keeps what it painted as the float grows, as the @
/// list's faces stand (A428's second round); and beside it, [apart] to its
/// right, [itself], the same drawing painted itself at the float's rest.
Widget inGrowingFloat(
  Widget kept, {
  required double zoom,
  required double grown,
  required Offset at,
  required CustomPainter itself,
  required double apart,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: ColoredBox(
    color: const Color(0xFFF4F1EA),
    child: Transform.scale(
      scale: zoom,
      alignment: Alignment.topLeft,
      child: Stack(
        children: [
          Positioned(
            left: at.dx,
            top: at.dy,
            width: 30,
            height: 30,
            child: Transform.scale(
              scale: grown,
              alignment: Alignment.topLeft,
              child: RepaintBoundary(child: kept),
            ),
          ),
          Positioned(
            left: at.dx + apart,
            top: at.dy,
            width: 30,
            height: 30,
            child: CustomPaint(painter: itself),
          ),
        ],
      ),
    ),
  ),
);

/// How far an image's pixels can stand from what its drawing paints
/// itself, in levels of 255: an image keeps each pixel's colour times its
/// cover, rounded, where a drawing painted itself blends them at once.
const rounding = 1;

/// The calls the kept drawing's box makes as a frame paints it.
List<Invocation> paintedBy(WidgetTester tester) {
  final canvas = TestRecordingCanvas();
  tester
      .renderObject<RenderBox>(find.byType(KeptPaint))
      .paint(TestRecordingPaintingContext(canvas), Offset.zero);
  return [for (final call in canvas.invocations) call.invocation];
}

/// The image the kept drawing's box draws as a frame paints it.
ui.Image imageOf(WidgetTester tester) =>
    paintedBy(tester)
            .singleWhere((call) => call.memberName == #drawImageRect)
            .positionalArguments
            .first
        as ui.Image;

void main() {
  group('Given a drawing cut by its circle in a layer of its own, kept,', () {
    late ValueNotifier<(Color, Color)> colours;

    setUp(() {
      colours = ValueNotifier((
        const Color(0xFF2F6FCF),
        const Color(0xFFF0A35E),
      ));
      addTearDown(colours.dispose);
    });

    testWidgets('when a frame paints it, '
        'then it draws one image and no layer.', (tester) async {
      await tester.pumpWidget(
        onGround(KeptPaint(painter: CutSquares(colours)), at: Offset.zero),
      );

      final calls = paintedBy(tester).map((call) => call.memberName);

      expect(
        (
          images: calls.where((call) => call == #drawImageRect).length,
          layers: calls.where((call) => call == #saveLayer).length,
        ),
        (images: 1, layers: 0),
      );
    });

    testWidgets('when another frame paints it with nothing changed, '
        'then it draws the same image.', (tester) async {
      await tester.pumpWidget(
        onGround(KeptPaint(painter: CutSquares(colours)), at: Offset.zero),
      );
      final first = imageOf(tester);

      await tester.pump();

      expect(identical(imageOf(tester), first), isTrue);
    });

    testWidgets('when its colours change, '
        'then it draws another image.', (tester) async {
      await tester.pumpWidget(
        onGround(KeptPaint(painter: CutSquares(colours)), at: Offset.zero),
      );
      final first = imageOf(tester);

      colours.value = (const Color(0xFF3D8A5A), const Color(0xFFE06C75));
      await tester.pump();

      expect(identical(imageOf(tester), first), isFalse);
    });

    testWidgets('when it rises a fraction of a pixel, '
        'then it draws another image.', (tester) async {
      final painter = CutSquares(colours);
      await tester.pumpWidget(
        onGround(KeptPaint(painter: painter), at: const Offset(10, 10)),
      );
      final first = imageOf(tester);

      await tester.pumpWidget(
        onGround(KeptPaint(painter: painter), at: const Offset(10, 9.7)),
      );

      expect(identical(imageOf(tester), first), isFalse);
    });
  });

  group('Given a drawing cut by its circle in a layer of its own, moving,', () {
    late ValueNotifier<(Color, Color)> colours;

    setUp(() {
      colours = ValueNotifier((
        const Color(0xFF2F6FCF),
        const Color(0xFFF0A35E),
      ));
      addTearDown(colours.dispose);
    });

    testWidgets(
      'when a frame paints it on the desktop, '
      'then it draws itself, with no image made for that frame alone (A623).',
      (tester) async {
        await tester.pumpWidget(
          onGround(
            KeptPaint(painter: CutSquares(colours), moving: true),
            at: Offset.zero,
          ),
        );

        final calls = paintedBy(tester).map((call) => call.memberName);

        expect(
          (
            images: calls.where((call) => call == #drawImageRect).length,
            layers: calls.where((call) => call == #saveLayer).length,
          ),
          (images: 0, layers: 1),
        );
      },
      variant: TargetPlatformVariant.desktop(),
    );

    testWidgets(
      'when a frame paints it on the phone, '
      'then it draws one image and no layer (A428, A623).',
      (tester) async {
        await tester.pumpWidget(
          onGround(
            KeptPaint(painter: CutSquares(colours), moving: true),
            at: Offset.zero,
          ),
        );

        final calls = paintedBy(tester).map((call) => call.memberName);

        expect(
          (
            images: calls.where((call) => call == #drawImageRect).length,
            layers: calls.where((call) => call == #saveLayer).length,
          ),
          (images: 1, layers: 0),
        );
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );

    testWidgets('when it stops on the desktop, '
        'then it draws one image and no layer (A623).', (tester) async {
      final painter = CutSquares(colours);
      await tester.pumpWidget(
        onGround(KeptPaint(painter: painter, moving: true), at: Offset.zero),
      );

      await tester.pumpWidget(
        onGround(KeptPaint(painter: painter), at: Offset.zero),
      );
      final calls = paintedBy(tester).map((call) => call.memberName);

      expect(
        (
          images: calls.where((call) => call == #drawImageRect).length,
          layers: calls.where((call) => call == #saveLayer).length,
        ),
        (images: 1, layers: 0),
      );
    }, variant: TargetPlatformVariant.desktop());
  });

  testWidgets(
    'Given a drawing cut by its circle in blue and orange, kept, a fraction of a pixel off whole ones, '
    'and the same drawing in green and red painted itself 80 points to its right, '
    'when the kept one is given a painter of it in green and red, and the window painted at 2.625 pixels a point, '
    "then the kept one's pixels are the other's, but for the level of 255 its image's rounding leaves.",
    (tester) async {
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.resetDevicePixelRatio);
      const blueOrange = (Color(0xFF2F6FCF), Color(0xFFF0A35E));
      const greenRed = (Color(0xFF3D8A5A), Color(0xFFE06C75));
      await tester.pumpWidget(
        onGround(
          const KeptPaint(painter: GivenSquares(blueOrange)),
          at: const Offset(10.3, 10.6),
          itself: const GivenSquares(greenRed),
          apart: 80,
        ),
      );

      await tester.pumpWidget(
        onGround(
          const KeptPaint(painter: GivenSquares(greenRed)),
          at: const Offset(10.3, 10.6),
          itself: const GivenSquares(greenRed),
          apart: 80,
        ),
      );
      final window = await paintWindow(tester);

      expect(
        pixelsApart(
          window.within(const Rect.fromLTWH(9.3, 9.6, 32, 32)),
          window.within(const Rect.fromLTWH(89.3, 9.6, 32, 32)),
        ),
        lessThanOrEqualTo(rounding),
      );
    },
  );

  group('Given a drawing cut by its circle in a layer of its own, kept, a fraction of a pixel off whole ones, '
      'and the same drawing painted itself 80 points to its right,', () {
    late ValueNotifier<(Color, Color)> colours;

    setUp(() {
      colours = ValueNotifier((
        const Color(0xFF2F6FCF),
        const Color(0xFFF0A35E),
      ));
      addTearDown(colours.dispose);
    });

    testWidgets(
      'when the window is painted at one pixel a point, '
      "then the kept one's pixels are the other's, but for the level of 255 its image's rounding leaves.",
      (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          onGround(
            KeptPaint(painter: CutSquares(colours)),
            at: const Offset(10.3, 10.6),
            itself: CutSquares(colours),
            apart: 80,
          ),
        );

        final window = await paintWindow(tester);

        expect(
          pixelsApart(
            window.within(const Rect.fromLTWH(9.3, 9.6, 32, 32)),
            window.within(const Rect.fromLTWH(89.3, 9.6, 32, 32)),
          ),
          lessThanOrEqualTo(rounding),
        );
      },
    );

    testWidgets(
      'when the window is painted at 2.625 pixels a point, '
      "then the kept one's pixels are the other's, but for the level of 255 its image's rounding leaves.",
      (tester) async {
        tester.view.devicePixelRatio = 2.625;
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          onGround(
            KeptPaint(painter: CutSquares(colours)),
            at: const Offset(10.3, 10.6),
            itself: CutSquares(colours),
            apart: 80,
          ),
        );

        final window = await paintWindow(tester);

        expect(
          pixelsApart(
            window.within(const Rect.fromLTWH(9.3, 9.6, 32, 32)),
            window.within(const Rect.fromLTWH(89.3, 9.6, 32, 32)),
          ),
          lessThanOrEqualTo(rounding),
        );
      },
    );
  });

  testWidgets(
    'Given a drawing cut by its circle in a layer of its own, kept in a float grown to 0.17 from its top left, over a repaint boundary, a fraction of a pixel off whole ones, under a zoom of 1.1, '
    'and the same drawing painted itself 80 points to its right under the same zoom, '
    'when the float grows whole over three frames, and the window, at 1.5 pixels a point, is read as they left it, '
    "then the kept one's pixels are the other's, but for the level of 255 its image's rounding leaves.",
    (tester) async {
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.resetDevicePixelRatio);
      const blueOrange = (Color(0xFF2F6FCF), Color(0xFFF0A35E));
      Widget grownTo(double grown) => inGrowingFloat(
        const KeptPaint(painter: GivenSquares(blueOrange)),
        zoom: 1.1,
        grown: grown,
        at: const Offset(10.3, 10.6),
        itself: const GivenSquares(blueOrange),
        apart: 80,
      );
      await tester.pumpWidget(grownTo(.17));

      await tester.pumpWidget(grownTo(.5));
      await tester.pumpWidget(grownTo(.8));
      await tester.pumpWidget(grownTo(1));
      await tester.pump();
      final window = await windowAsItStands(tester);

      expect(
        pixelsApart(
          window.within(const Rect.fromLTWH(10.33, 10.66, 35, 35)),
          window.within(const Rect.fromLTWH(98.33, 10.66, 35, 35)),
        ),
        lessThanOrEqualTo(rounding),
      );
    },
  );
}
