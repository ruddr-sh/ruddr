import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/view_swap.dart';

import '../support/captures.dart';
import '../support/motion.dart';

/// What the swap's frame shows where nothing is drawn on it.
const blank = Color(0xFFFFFFFF);

/// A swap that isn't expanded, 200 wide, on a [blank] ground, standing
/// [view] in its place: a view that comes rises [rise] of its height as it
/// fades in, or stands whole from its first frame, [atOnce].
Widget swapOf(Widget view, {required double rise, required bool atOnce}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(),
        child: ColoredBox(
          color: blank,
          child: Center(
            child: SizedBox(
              width: 200,
              child: ViewSwap(
                rise: rise,
                expand: false,
                atOnce: atOnce,
                child: view,
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets(
    "Given a swap that isn't expanded, "
    'when a line whose ground reaches 6 px past its sides and 2 px above and below it stands in it, at rest, '
    "then the ground shows whole, past the swap's edges (A354).",
    (tester) async {
      await tester.pumpWidget(
        swapOf(
          KeyedSubtree(
            key: const ValueKey('line'),
            child: lineReaching(
              const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            ),
          ),
          rise: 0,
          atOnce: false,
        ),
      );
      final painted = await paintWindow(tester);

      expect(
        pastEdgesOf(
          painted,
          ground: tester.getRect(find.byKey(groundKey)),
          view: tester.getRect(find.byType(ViewSwap)),
        ),
        (
          start: lineGround,
          end: lineGround,
          top: lineGround,
          bottom: lineGround,
        ),
      );
    },
  );

  testWidgets(
    "Given a swap that isn't expanded, standing a line whose ground reaches 6 px past its sides and 2 px above and below it, "
    'when another view comes in its place, '
    'then while the line goes, its ground shows only within the swap.',
    (tester) async {
      await tester.pumpWidget(
        swapOf(
          KeyedSubtree(
            key: const ValueKey('line'),
            child: lineReaching(
              const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            ),
          ),
          rise: 0,
          atOnce: false,
        ),
      );

      await tester.pumpWidget(
        swapOf(
          const SizedBox(key: ValueKey('other'), height: 40),
          rise: 0,
          atOnce: false,
        ),
      );
      // The swap's first frame, then a moment past the glide of its size,
      // which cuts what it holds too, while the line still fades.
      await tester.pump();
      await tester.pump(
        Motion.full.short + (Motion.full.medium - Motion.full.short) ~/ 2,
      );
      final painted = await paintWindow(tester);

      final swap = tester.getRect(find.byType(ViewSwap));
      expect(
        (
          past: pastEdgesOf(
            painted,
            ground: tester.getRect(find.byKey(groundKey)),
            view: swap,
          ),
          within: painted.at(swap.center) != blank,
        ),
        (
          past: (start: blank, end: blank, top: blank, bottom: blank),
          within: true,
        ),
      );
    },
  );

  testWidgets(
    "Given a swap that isn't expanded and swaps at once, standing another view, "
    "when a line whose ground reaches 6 px past its sides comes in its place and the swap's size has glided to the line's, "
    "then the ground shows past the swap's sides, the view that went gone at once (providers-split/p1 A; A354).",
    (tester) async {
      await tester.pumpWidget(
        swapOf(
          const SizedBox(key: ValueKey('other'), height: 20),
          rise: 0,
          atOnce: true,
        ),
      );

      await tester.pumpWidget(
        swapOf(
          KeyedSubtree(
            key: const ValueKey('line'),
            child: lineReaching(const EdgeInsets.symmetric(horizontal: 6)),
          ),
          rise: 0,
          atOnce: true,
        ),
      );
      // The swap's first frame, then a moment past the glide of its size,
      // which cuts what it holds, inside the fade the swap skips.
      await tester.pump();
      await tester.pump(
        Motion.full.short + (Motion.full.medium - Motion.full.short) ~/ 2,
      );
      final painted = await paintWindow(tester);

      expect(
        pastEdgesOf(
          painted,
          ground: tester.getRect(find.byKey(groundKey)),
          view: tester.getRect(find.byType(ViewSwap)),
        ),
        (start: lineGround, end: lineGround, top: null, bottom: null),
      );
    },
  );

  testWidgets(
    "Given a swap that isn't expanded, whose views, all of one size, rise 0.6 of their height as they come, a second view half a short motion in over a first, "
    'when a third comes in their place and the short motion its size glides in has passed, '
    'then the first two gone, the third, still rising, shows only within the swap (A354).',
    (tester) async {
      await tester.pumpWidget(
        swapOf(
          const SizedBox(
            key: ValueKey('first'),
            width: double.infinity,
            height: 440,
          ),
          rise: .6,
          atOnce: false,
        ),
      );
      await tester.pumpWidget(
        swapOf(
          const SizedBox(
            key: ValueKey('second'),
            width: double.infinity,
            height: 440,
          ),
          rise: .6,
          atOnce: false,
        ),
      );
      await tester.pump();
      await tester.pump(Motion.full.short ~/ 2);

      await tester.pumpWidget(
        swapOf(
          const ColoredBox(
            key: ValueKey('third'),
            color: Color(0xFF000000),
            child: SizedBox(width: double.infinity, height: 440),
          ),
          rise: .6,
          atOnce: false,
        ),
      );
      // The swap's first frame, then a moment past the glide of its size,
      // which cuts what it holds too, while the third still rises.
      await tester.pump();
      await tester.pump(
        Motion.full.short + (Motion.full.medium - Motion.full.short) ~/ 2,
      );
      final painted = await paintWindow(tester);

      final swap = tester.getRect(find.byType(ViewSwap));
      final third = tester.getRect(find.byKey(const ValueKey('third')));
      expect(
        (
          first: tester.any(find.byKey(const ValueKey('first'))),
          second: tester.any(find.byKey(const ValueKey('second'))),
          rising: third.bottom > swap.bottom,
          within: painted.at(swap.center) != blank,
          past: painted.at(
            Offset(swap.center.dx, (third.bottom + swap.bottom) / 2),
          ),
        ),
        (first: false, second: false, rising: true, within: true, past: blank),
      );
    },
  );
}
