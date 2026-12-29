import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/view_swap.dart';

import '../support/captures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';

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
  readsSemantics();

  testWidgets('Given a swap showing Earlier, '
      'when Current replaces it and both are still visible during the fade, '
      'then only Current is read.', (tester) async {
    await tester.pumpWidget(
      swapOf(
        const Text('Earlier', key: ValueKey('Earlier')),
        rise: 0,
        atOnce: false,
      ),
    );

    await tester.pumpWidget(
      swapOf(
        const Text('Current', key: ValueKey('Current')),
        rise: 0,
        atOnce: false,
      ),
    );
    await tester.pump(midMotion);
    final visibleEarlier = find.text('Earlier').evaluate().isNotEmpty;
    final labels = screenReaderLabels();

    expect(visibleEarlier, isTrue);
    expect(labels, readsScreen('Current', hiding: ['Earlier']));
  });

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

  testWidgets(
    "Given a swap that isn't expanded, standing a view 200 high, "
    'when one 40 high comes in its place, '
    'then midway the view that goes shows below 40, as far as the room that glides to it.',
    (tester) async {
      await tester.pumpWidget(
        swapOf(
          const ColoredBox(
            key: ValueKey('tall'),
            color: Color(0xFF000000),
            child: SizedBox(width: double.infinity, height: 200),
          ),
          rise: 0,
          atOnce: false,
        ),
      );

      await tester.pumpWidget(
        swapOf(
          const SizedBox(key: ValueKey('low'), height: 40),
          rise: 0,
          atOnce: false,
        ),
      );
      await tester.pump();
      await tester.pump(midMotion);
      final painted = await paintWindow(tester);

      final swap = tester.getRect(find.byType(ViewSwap));
      expect(swap.height, inExclusiveRange(40, 200));
      expect(
        (
          within:
              painted.at(
                Offset(swap.center.dx, (swap.top + 40 + swap.bottom) / 2),
              ) !=
              blank,
          past: painted.at(Offset(swap.center.dx, swap.bottom + 2)),
        ),
        (within: true, past: blank),
      );
    },
  );

  testWidgets(
    'Given a swap that glides across, standing a view 120 wide, '
    'when one 60 wide comes in its place, '
    'then midway the room is between them, its end and the end of each view where they were.',
    (tester) async {
      Widget across(double width) => Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Align(
            alignment: Alignment.topRight,
            child: ViewSwap(
              rise: 0,
              expand: false,
              axis: Axis.horizontal,
              child: SizedBox(key: ValueKey(width), width: width, height: 28),
            ),
          ),
        ),
      );
      await tester.pumpWidget(across(120));
      final stood = tester.getRect(find.byType(ViewSwap));

      await tester.pumpWidget(across(60));
      await tester.pump();
      await tester.pump(midMotion);

      final room = tester.getRect(find.byType(ViewSwap));
      final goes = tester.getRect(find.byKey(const ValueKey(120.0)));
      final comes = tester.getRect(find.byKey(const ValueKey(60.0)));
      expect(room.width, inExclusiveRange(60, 120));
      expect((goes.width, comes.width), (120, 60));
      expect([room.right, goes.right, comes.right], everyElement(stood.right));
    },
  );

  testWidgets('Given a swap standing a view that takes taps, '
      'when another view comes in its place and the one that goes is tapped as it fades, '
      'then it takes nothing.', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      swapOf(
        GestureDetector(
          key: const ValueKey('taps'),
          behavior: HitTestBehavior.opaque,
          onTap: () => taps++,
          child: const SizedBox(width: double.infinity, height: 40),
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
    await tester.pump();
    await tester.pump(midMotion);
    await tester.tapAt(tester.getCenter(find.byType(ViewSwap)));
    await tester.pumpAndSettle();

    expect(taps, 0);
  });
}
