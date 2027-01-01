import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart';

import '../support/motion.dart';
import '../support/system.dart';

// The app's one scrollbar (scroll.md, *It shows while you scroll or point*;
// design page 18, 1 to 3): at rest the edge is empty; as you scroll, or
// point at what scrolls, a slim thumb fades in, and out a second after you
// stop; reaching for it widens it over a faint track, where a click pages
// there. On the phone (*The phone*), while it shows, a touch on it takes it
// over the list's own drag, and holding it widens and darkens it; at rest,
// the list takes the touch. Its sizes are the painter's own
// (`ScrollThumbPainter`), as page 18 draws them.

/// A list of a hundred 40 px rows on [controller], in the app's theme and
/// scroll behavior, as every list and panel of the app takes it, in the
/// [formFactor]'s frame; [tall], if given, at the window's top, the [room] at
/// its foot another's.
Future<void> showList(
  WidgetTester tester,
  ScrollController controller, {
  FormFactor formFactor = FormFactor.desktop,
  double? tall,
  double room = 0,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      scrollBehavior: const AppScrollBehavior(),
      home: FormFactorScope(
        formFactor: formFactor,
        child: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: tall ?? double.infinity,
              child: ThumbFoot(
                room: room,
                child: ListView(
                  controller: controller,
                  children: [
                    for (var row = 0; row < 100; row++)
                      SizedBox(height: 40, child: Text('Row $row')),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// A row 2,400 px wide and 160 tall on [controller], scrolling across, in
/// the app's theme and scroll behavior, on the desktop.
Future<void> showRow(WidgetTester tester, ScrollController controller) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      scrollBehavior: const AppScrollBehavior(),
      home: FormFactorScope(
        formFactor: FormFactor.desktop,
        child: Scaffold(
          body: SingleChildScrollView(
            controller: controller,
            scrollDirection: Axis.horizontal,
            child: const SizedBox(width: 2400, height: 160),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// The thumb's band at the edge of what scrolls, in [within] if given.
Finder bandOf([Finder? within]) {
  final band = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is ScrollThumbPainter,
  );
  return within == null ? band : find.descendant(of: within, matching: band);
}

/// The thumb's painter, which tells how it's drawn, in [within] if given.
ScrollThumbPainter thumbOf(WidgetTester tester, [Finder? within]) =>
    tester.widget<CustomPaint>(bandOf(within)).painter! as ScrollThumbPainter;

/// The thumb, where it's drawn on the screen, in [within] if given, as
/// the window draws it, bigger by the app's zoom.
Rect thumbRect(WidgetTester tester, [Finder? within]) {
  final band = tester.renderObject<RenderBox>(bandOf(within));
  return MatrixUtils.transformRect(
    band.getTransformTo(null),
    thumbOf(tester, within).thumbIn(band.size),
  );
}

/// A mouse resting where nothing is until it moves.
Future<TestGesture> aMouse(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  return mouse;
}

/// Scrolls the list a little with a drag, as you do.
Future<void> dragList(WidgetTester tester) async {
  await tester.drag(find.text('Row 2'), const Offset(0, -120));
  await tester.pump();
}

void main() {
  group('Given a list longer than its window,', () {
    testWidgets('when it opens, '
        'then its edge is empty.', (tester) async {
      await showList(tester, ScrollController());

      expect(thumbOf(tester).shown, 0);
    });

    testWidgets('when you scroll it, '
        'then midway the thumb is fading in, at its thinnest.', (tester) async {
      await showList(tester, ScrollController());

      await dragList(tester);
      await tester.pump(midMotion);

      expect(thumbOf(tester).shown, inExclusiveRange(0, 1));
      expect(thumbRect(tester).width, ScrollThumbPainter.thin);
    });

    testWidgets('when you scroll it, '
        "then by motion.md's limit the thumb is whole.", (tester) async {
      await showList(tester, ScrollController());

      await dragList(tester);
      await tester.pump(motionLimit);

      expect(thumbOf(tester).shown, 1);
    });

    testWidgets('when you scroll it and stop, '
        'then a second after, it is still there, fading out.', (tester) async {
      await showList(tester, ScrollController());
      await dragList(tester);
      await settle(tester);

      await tester.pump(QuietScrollbar.stays);
      await tester.pump(midMotion);

      expect(thumbOf(tester).shown, inExclusiveRange(0, 1));
    });

    testWidgets('when you scroll it and stop, '
        "then a second and motion.md's limit after, the edge is empty again.", (
      tester,
    ) async {
      await showList(tester, ScrollController());
      await dragList(tester);
      await settle(tester);

      await tester.pump(QuietScrollbar.stays);
      await tester.pump(motionLimit);

      expect(thumbOf(tester).shown, 0);
      expect(moving(tester), isFalse);
    });

    testWidgets('when the app scrolls it, as a landing does, '
        'then its edge stays empty.', (tester) async {
      final controller = ScrollController();
      await showList(tester, controller);

      controller.jumpTo(400);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(thumbOf(tester).shown, 0);
    });

    testWidgets('when you move the pointer over it, '
        'then the thumb fades in.', (tester) async {
      await showList(tester, ScrollController());
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text('Row 3')));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(thumbOf(tester).shown, 1);
    });

    testWidgets('when you reach for its edge, '
        'then midway the thumb is widening, over its track.', (tester) async {
      await showList(tester, ScrollController());
      final mouse = await aMouse(tester);
      await mouse.moveTo(tester.getCenter(find.text('Row 3')));
      await settle(tester);

      await mouse.moveTo(thumbRect(tester).center);
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        thumbRect(tester).width,
        inExclusiveRange(ScrollThumbPainter.thin, ScrollThumbPainter.reached),
      );
      expect(thumbOf(tester).wide, inExclusiveRange(0, 1));
    });

    testWidgets(
      'when you reach for its edge, '
      "then by motion.md's limit the thumb is as wide as reached for, nearer the edge.",
      (tester) async {
        await showList(tester, ScrollController());
        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(find.text('Row 3')));
        await settle(tester);

        await mouse.moveTo(thumbRect(tester).center);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(thumbRect(tester).width, ScrollThumbPainter.reached);
        expect(
          tester.getRect(bandOf()).right - thumbRect(tester).right,
          ScrollThumbPainter.reachedIn,
        );
      },
    );

    testWidgets('when you click its track below the thumb, '
        'then the list glides a page down, and by the limit stands there.', (
      tester,
    ) async {
      final controller = ScrollController();
      await showList(tester, controller);
      final mouse = await aMouse(tester);
      await mouse.moveTo(tester.getCenter(find.text('Row 3')));
      await settle(tester);
      final thumb = thumbRect(tester);
      await mouse.moveTo(Offset(thumb.center.dx, thumb.bottom + 100));
      await settle(tester);

      await mouse.down(Offset(thumb.center.dx, thumb.bottom + 100));
      await mouse.up();
      await tester.pump();
      await tester.pump(midMotion);
      final midway = controller.offset;
      await tester.pump(motionLimit);

      expect(midway, inExclusiveRange(0, controller.offset));
      expect(
        controller.offset,
        moreOrLessEquals(.8 * controller.position.viewportDimension),
      );
    });

    testWidgets('when you drag its thumb down, '
        'then the list scrolls with it.', (tester) async {
      final controller = ScrollController();
      await showList(tester, controller);
      final mouse = await aMouse(tester);
      await mouse.moveTo(tester.getCenter(find.text('Row 3')));
      await settle(tester);
      await mouse.moveTo(thumbRect(tester).center);
      await settle(tester);

      await mouse.down(thumbRect(tester).center);
      await mouse.moveBy(const Offset(0, 20));
      await tester.pump();
      await mouse.moveBy(const Offset(0, 80));
      await tester.pump();
      await mouse.up();
      await tester.pump();

      expect(controller.offset, greaterThan(0));
    });
  });

  testWidgets(
    'Given a list longer than its window, the system asking for no animations, '
    'when you scroll it, '
    'then one frame after, the thumb is whole, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await showList(tester, ScrollController());

      await dragList(tester);
      await tester.pump();

      expect(thumbOf(tester).shown, 1);
      expect(moving(tester), isFalse);
    },
  );

  testWidgets('Given a row wider than its window, on the desktop, '
      'when you click its track right of the thumb, '
      'then the row pages across, as the track of a list pages down.', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await showRow(tester, controller);
    final mouse = await aMouse(tester);
    await mouse.moveTo(tester.getCenter(bandOf()));
    await settle(tester);
    final thumb = thumbRect(tester);
    final track = Offset(
      (thumb.right + tester.getRect(bandOf()).right) / 2,
      thumb.center.dy,
    );
    await mouse.moveTo(track);
    await settle(tester);

    await mouse.down(track);
    await mouse.up();
    await settle(tester);

    expect(
      controller.offset,
      moreOrLessEquals(.8 * controller.position.viewportDimension),
    );
  });

  group(
    'Given a hundred rows in 132 px on the phone, the 96 px at their foot taken by buttons,',
    () {
      testWidgets('when you scroll them, '
          'then no thumb shows.', (tester) async {
        final controller = ScrollController();
        await showList(
          tester,
          controller,
          formFactor: FormFactor.phone,
          tall: 132,
          room: 96,
        );

        await dragList(tester);
        await settle(tester);

        expect(controller.offset, greaterThan(0));
        expect(tester.renderObject(bandOf()), paintsNothing);
      });

      testWidgets(
        'when you scroll them, then drag down at their edge, over the buttons, '
        'then they scroll the way your finger goes.',
        (tester) async {
          final controller = ScrollController();
          await showList(
            tester,
            controller,
            formFactor: FormFactor.phone,
            tall: 132,
            room: 96,
          );
          await dragList(tester);
          await settle(tester);
          final was = controller.offset;

          await tester.dragFrom(
            tester.getRect(find.byType(ListView)).topRight +
                const Offset(-3, 18),
            const Offset(0, 100),
          );
          await tester.pump();

          expect(controller.offset, lessThan(was));
        },
      );
    },
  );

  group(
    'Given a hundred rows in 180 px on the phone, the 96 px at their foot taken by buttons,',
    () {
      testWidgets('when you scroll them, '
          'then their thumb shows.', (tester) async {
        await showList(
          tester,
          ScrollController(),
          formFactor: FormFactor.phone,
          tall: 180,
          room: 96,
        );

        await dragList(tester);
        await settle(tester);

        expect(tester.renderObject(bandOf()), paints..rrect());
      });

      testWidgets('when you scroll them and drag their thumb down, '
          'then they go down with it, against your finger.', (tester) async {
        final controller = ScrollController();
        await showList(
          tester,
          controller,
          formFactor: FormFactor.phone,
          tall: 180,
          room: 96,
        );
        await dragList(tester);
        await settle(tester);
        final was = controller.offset;

        await tester.dragFrom(thumbRect(tester).center, const Offset(0, 20));
        await tester.pump();

        expect(controller.offset, greaterThan(was));
      });
    },
  );

  group("Given a list longer than the phone's screen,", () {
    testWidgets(
      'when you scroll it, '
      "then its thumb is the phone's thin one, as near the edge as reached for.",
      (tester) async {
        await showList(
          tester,
          ScrollController(),
          formFactor: FormFactor.phone,
        );

        await dragList(tester);
        await settle(tester);

        expect(thumbRect(tester).width, ScrollThumbPainter.phoneThin);
        expect(
          tester.getRect(bandOf()).right - thumbRect(tester).right,
          ScrollThumbPainter.reachedIn,
        );
      },
    );

    testWidgets(
      'when you scroll it and drag its thumb down, '
      'then the thumb takes the touch, the list going down with it, against your finger.',
      (tester) async {
        final controller = ScrollController();
        await showList(tester, controller, formFactor: FormFactor.phone);
        await dragList(tester);
        await settle(tester);
        final was = controller.offset;

        await tester.dragFrom(thumbRect(tester).center, const Offset(0, 100));
        await tester.pump();

        expect(controller.offset, greaterThan(was));
      },
    );

    testWidgets(
      'when you scroll it, let its thumb fade, and drag down where it was, '
      'then the list takes the touch and scrolls the way your finger goes.',
      (tester) async {
        final controller = ScrollController();
        await showList(tester, controller, formFactor: FormFactor.phone);
        await dragList(tester);
        await settle(tester);
        final where = thumbRect(tester).center;
        await tester.pump(QuietScrollbar.stays);
        await tester.pump(motionLimit);
        final was = controller.offset;

        await tester.dragFrom(where, const Offset(0, 100));
        await tester.pump();

        expect(controller.offset, lessThan(was));
      },
    );

    testWidgets('when you scroll it and hold its thumb, '
        'then midway the thumb is widening.', (tester) async {
      await showList(tester, ScrollController(), formFactor: FormFactor.phone);
      await dragList(tester);
      await settle(tester);

      final touch = await tester.startGesture(thumbRect(tester).center);
      await tester.pump();
      await tester.pump(midMotion);
      final width = thumbRect(tester).width;
      await touch.up();

      expect(
        width,
        inExclusiveRange(
          ScrollThumbPainter.phoneThin,
          ScrollThumbPainter.reached,
        ),
      );
    });

    testWidgets(
      'when you scroll it and hold its thumb, '
      "then by motion.md's limit the thumb is as wide as reached for, and darker than before.",
      (tester) async {
        await showList(
          tester,
          ScrollController(),
          formFactor: FormFactor.phone,
        );
        await dragList(tester);
        await settle(tester);
        final before = thumbOf(tester).darkness;

        final touch = await tester.startGesture(thumbRect(tester).center);
        await tester.pump();
        await tester.pump(motionLimit);
        final held = (
          width: thumbRect(tester).width,
          darker: thumbOf(tester).darkness > before,
        );
        await touch.up();

        expect(held, (width: ScrollThumbPainter.reached, darker: true));
      },
    );
  });

  testWidgets(
    "Given a list longer than the phone's screen, still gliding after a fling, "
    'when you take its thumb and hold it still, '
    'then the list stands where it was as you took it.',
    (tester) async {
      final controller = ScrollController();
      await showList(tester, controller, formFactor: FormFactor.phone);
      await tester.fling(find.text('Row 2'), const Offset(0, -200), 1500);
      await tester.pump();
      await tester.pump(midMotion);

      final touch = await tester.startGesture(thumbRect(tester).center);
      await tester.pump();
      final taken = controller.offset;
      await tester.pump(motionLimit);
      final held = controller.offset;
      await touch.up();

      expect(held, taken);
    },
  );

  testWidgets(
    "Given a list longer than the phone's screen, the system asking for no animations, "
    'when you scroll it and hold its thumb, '
    'then one frame after, the thumb is as wide as reached for, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await showList(tester, ScrollController(), formFactor: FormFactor.phone);
      await dragList(tester);
      await tester.pump();

      final touch = await tester.startGesture(thumbRect(tester).center);
      await tester.pump();
      final held = (width: thumbRect(tester).width, still: !moving(tester));
      await touch.up();

      expect(held, (width: ScrollThumbPainter.reached, still: true));
    },
  );
}
