import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'builds.dart';

// L346: what `workUnder` counts as laid out under the widget it watches is
// that widget's own render objects, never another of the same type whose
// name matches: Flutter names a render object by its type and five hex
// digits of its hash, so in a window of hundreds two of them can share a
// name, once in a few hundred runs of a test that counts a kept pane's
// layouts.

/// The one box [workUnder] watches.
const _kept = Key('kept');

/// A box named `_RenderNamed#00346` however many there are, as two render
/// objects of the same type whose hashes share their last five hex digits
/// are named alike.
class _Named extends LeafRenderObjectWidget {
  const _Named({required this.extent});

  /// What it asks to be: it lays out again, on its own, when this changes.
  final double extent;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderNamed(extent);

  @override
  void updateRenderObject(BuildContext context, _RenderNamed renderObject) {
    renderObject.extent = extent;
  }
}

class _RenderNamed extends RenderBox {
  _RenderNamed(this._extent);

  double _extent;

  set extent(double value) {
    if (value == _extent) return;
    _extent = value;
    markNeedsLayout();
  }

  @override
  int get hashCode => 0x00346;

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  void performLayout() {
    size = constraints.constrain(Size.square(_extent));
  }
}

/// The box kept under [_kept], a [_Named] in a square of [keptSide], and
/// the box beside it, a [_Named] in a square of [besideSide], each of the
/// given extent.
Widget _boxes({
  required double keptSide,
  required double keptExtent,
  required double besideSide,
  required double besideExtent,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Column(
    children: [
      SizedBox.square(
        key: _kept,
        dimension: keptSide,
        child: _Named(extent: keptExtent),
      ),
      SizedBox.square(
        dimension: besideSide,
        child: _Named(extent: besideExtent),
      ),
    ],
  ),
);

/// The box [workUnder] leaves apart, under the one it watches.
const _apart = Key('apart');

/// The box kept under [_kept], and in it the box under [_apart], a
/// [_Named] of [extent] in a square of its own.
Widget _apartIn({required double extent}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(
    child: SizedBox.square(
      key: _kept,
      dimension: 40,
      child: Center(
        child: SizedBox.square(
          key: _apart,
          dimension: 20,
          child: _Named(extent: extent),
        ),
      ),
    ),
  ),
);

/// A word in [colour], as a label whose ink fades is at each frame.
Widget _word(Color colour) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(
    child: Text('Today', style: TextStyle(color: colour)),
  ),
);

/// The word [words] twice, one under the widget watched, [_kept], the other
/// beside it, each in [colour].
Widget _twice(String words, Color colour) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        KeyedSubtree(
          key: _kept,
          child: Text(words, style: TextStyle(color: colour)),
        ),
        Text(words, style: TextStyle(color: colour)),
      ],
    ),
  ),
);

void main() {
  group(
    'Given a box kept under the widget watched, and a box of the same type and name beside it,',
    () {
      testWidgets(
        'when the box beside it is laid out again by its square, widened, '
        'then the work under the widget watched counts no layout.',
        (tester) async {
          await tester.pumpWidget(
            _boxes(
              keptSide: 40,
              keptExtent: 10,
              besideSide: 40,
              besideExtent: 10,
            ),
          );

          final work = await workUnder(
            find.byKey(_kept),
            () => tester.pumpWidget(
              _boxes(
                keptSide: 40,
                keptExtent: 10,
                besideSide: 60,
                besideExtent: 10,
              ),
            ),
          );

          expect(work.laidOut, 0);
        },
      );

      testWidgets(
        'when the box beside it lays out again on its own, its extent changed, '
        'then the work under the widget watched counts no layout.',
        (tester) async {
          await tester.pumpWidget(
            _boxes(
              keptSide: 40,
              keptExtent: 10,
              besideSide: 40,
              besideExtent: 10,
            ),
          );

          final work = await workUnder(
            find.byKey(_kept),
            () => tester.pumpWidget(
              _boxes(
                keptSide: 40,
                keptExtent: 10,
                besideSide: 40,
                besideExtent: 20,
              ),
            ),
          );

          expect(work.laidOut, 0);
        },
      );

      testWidgets(
        'when the kept box is laid out again by its square, widened, '
        'then the work under the widget watched counts two layouts, the square and the box.',
        (tester) async {
          await tester.pumpWidget(
            _boxes(
              keptSide: 40,
              keptExtent: 10,
              besideSide: 40,
              besideExtent: 10,
            ),
          );

          final work = await workUnder(
            find.byKey(_kept),
            () => tester.pumpWidget(
              _boxes(
                keptSide: 60,
                keptExtent: 10,
                besideSide: 40,
                besideExtent: 10,
              ),
            ),
          );

          expect(work.laidOut, 2);
        },
      );

      testWidgets(
        'when the kept box lays out again on its own, its extent changed, '
        'then the work under the widget watched counts its one layout.',
        (tester) async {
          await tester.pumpWidget(
            _boxes(
              keptSide: 40,
              keptExtent: 10,
              besideSide: 40,
              besideExtent: 10,
            ),
          );

          final work = await workUnder(
            find.byKey(_kept),
            () => tester.pumpWidget(
              _boxes(
                keptSide: 40,
                keptExtent: 20,
                besideSide: 40,
                besideExtent: 10,
              ),
            ),
          );

          expect(work.laidOut, 1);
        },
      );
    },
  );

  // A244: a part that builds, lays out and paints on its own, such as a
  // lane's avatar, is left apart from what the widget watched counts.
  testWidgets('Given a box apart under the widget watched, '
      'when it lays out again on its own, its extent changed, '
      'then the work under the widget watched counts no layout.', (
    tester,
  ) async {
    await tester.pumpWidget(_apartIn(extent: 10));

    final work = await workUnder(
      find.byKey(_kept),
      apart: find.byKey(_apart),
      () => tester.pumpWidget(_apartIn(extent: 20)),
    );

    expect(work.laidOut, 0);
  });

  // A244: a paragraph whose colour changes sets its words out again as it
  // paints them, laying out nothing, and that counts as measured too.
  testWidgets('Given a word on the screen, '
      'when its colour changes, '
      'then the words measured are that word, once.', (tester) async {
    await tester.pumpWidget(_word(const Color(0xFF494B54)));

    final measured = await wordsMeasured(
      () => tester.pumpWidget(_word(const Color(0xFF191A1E))),
    );

    expect(measured, ['Today']);
  });

  // A267: the same words elsewhere, as Next's head beside the tab Next,
  // don't count for the widget watched.
  testWidgets('Given Next twice, once under the widget watched, '
      'when both change colour, '
      'then the words measured under the widget watched are its Next, once.', (
    tester,
  ) async {
    await tester.pumpWidget(_twice('Next', const Color(0xFF494B54)));

    final measured = await wordsMeasured(
      under: find.byKey(_kept),
      () => tester.pumpWidget(_twice('Next', const Color(0xFF191A1E))),
    );

    expect(measured, ['Next']);
  });
}
