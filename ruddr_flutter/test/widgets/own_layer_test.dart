import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/own_layer.dart';
import 'package:ruddr_flutter/src/widgets/whole_pixels.dart';

import '../support/builds.dart';
import '../support/captures.dart';

// A507: what paints alone in a layer of its own still lands on the screen's
// whole pixels, wherever what holds it moves it to.

/// What lands on whole pixels in the layer.
const face = ValueKey('face');

/// What stands beside the layer, and paints as [words] change.
const beside = ValueKey('beside');

/// A face in a layer of its own, [top] down the window and slid [slid]
/// further, in [colour], with [words] beside it.
Widget window({
  double top = 0,
  double slid = 0,
  Color colour = const Color(0xFF000000),
  String words = 'Beside',
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      Positioned(
        left: 0,
        top: top,
        width: 40,
        height: 40,
        child: Transform.translate(
          offset: Offset(0, slid),
          child: OwnLayer(
            child: WholePixelSquare(
              child: ColoredBox(key: face, color: colour),
            ),
          ),
        ),
      ),
      Positioned(left: 100, top: 0, child: Text(words, key: beside)),
    ],
  ),
);

void main() {
  testWidgets(
    'Given a face in a layer of its own, 10.2 pixels down a desktop window, '
    'when it stands half a pixel lower, '
    'then it draws on a whole pixel in that frame.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await tester.pumpWidget(window(top: 10.2));

      await tester.pumpWidget(window(top: 10.7));

      expect(tester.getTopLeft(find.byKey(face)).dy, 11);
    },
  );

  testWidgets(
    'Given a face in a layer of its own, 10.2 pixels down a desktop window, '
    'when what holds it slides it half a pixel lower, laying out nothing, '
    'then it draws on a whole pixel in that frame.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await tester.pumpWidget(window(top: 10.2));

      await tester.pumpWidget(window(top: 10.2, slid: .5));

      expect(tester.getTopLeft(find.byKey(face)).dy, 11);
    },
  );

  testWidgets(
    'Given a face in a layer of its own that slid half a pixel lower, at rest for a frame, '
    'when it takes another colour, '
    'then it paints, and what stands beside it paints nothing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await tester.pumpWidget(window(top: 10.2));
      await tester.pumpWidget(window(top: 10.2, slid: .5));
      await tester.pump();
      late final Work around;

      final own = await workUnder(find.byKey(face), () async {
        around = await workUnder(find.byKey(beside), () async {
          await tester.pumpWidget(
            window(top: 10.2, slid: .5, colour: const Color(0xFFFFFFFF)),
          );
        });
      });

      expect((own.painted > 0, around.painted), (true, 0));
    },
  );

  testWidgets(
    'Given a face in a layer of its own that slid half a pixel lower, at rest for a frame, '
    'when what stands beside it says something else, '
    'then the face paints nothing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await tester.pumpWidget(window(top: 10.2));
      await tester.pumpWidget(window(top: 10.2, slid: .5));
      await tester.pump();

      final work = await workUnder(find.byKey(face), () async {
        await tester.pumpWidget(window(top: 10.2, slid: .5, words: 'Else'));
      });

      expect((find.text('Else').evaluate().length, work.painted), (1, 0));
    },
  );

  testWidgets(
    'Given a face in a layer of its own that slid half a pixel lower, '
    'when it has stood there for a frame, '
    'then no other is asked for.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await tester.pumpWidget(window(top: 10.2));
      await tester.pumpWidget(window(top: 10.2, slid: .5));

      await tester.pump();

      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );

  testWidgets(
    'Given a face in a layer of its own that stands still in a desktop window, '
    'when its first frame is over, '
    'then no other is asked for.',
    (tester) async {
      setDesktopDrawingSize(tester);

      await tester.pumpWidget(window(top: 10.2));

      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );
}
