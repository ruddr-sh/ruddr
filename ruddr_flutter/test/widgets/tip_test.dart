import 'package:flutter/gestures.dart'
    show
        PointerDeviceKind,
        PointerScrollEvent,
        kLongPressTimeout,
        kPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart';
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart'
    show GlideScrollView, WheelGlideController;

import '../support/app.dart' show mouseIn;
import '../support/keys.dart' show shownTip;
import '../support/motion.dart' show eachFrame, motionLimit, settle;
import '../support/phone.dart' show setPhoneDrawingSize, setWindowSize;
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import 'control_test.dart' show placed;
import 'touch_target_test.dart' show pumpOnGround;

// One tip a window (A336): each Tip tells its window's layer as the pointer
// comes over it and leaves, and of its long press or tap, and the layer
// shows its tip, one at a time, with the timing and the fades Flutter's
// tooltip gave each.

/// The tip the window shows, if it reads [words].
Finder tipReads(String words) =>
    find.descendant(of: shownTip, matching: find.text(words));

/// How heavy the shown tip draws its words [part].
FontWeight? weightIn(WidgetTester tester, String part) {
  FontWeight? weight;
  tester
      .widget<RichText>(
        find.descendant(of: shownTip, matching: find.byType(RichText)),
      )
      .text
      .visitChildren((span) {
        if (span is TextSpan && span.text == part) {
          weight = span.style?.fontWeight;
        }
        return true;
      });
  return weight;
}

void main() {
  readsSemantics();

  group(
    "Given Left and Right side by side, each under its own tip, Left's and Right's, on the desktop,",
    () {
      Widget sideBySide() => placed(
        const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Tip(tip: "Left's", child: Text('Left')),
            SizedBox(width: 40),
            Tip(tip: "Right's", child: Text('Right')),
          ],
        ),
      );

      testWidgets('when the pointer rests on Left, '
          "then Left's tip shows under it.", (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(tester, sideBySide());
        final mouse = await mouseIn(tester);

        await mouse.moveTo(tester.getCenter(find.text('Left')));
        await settle(tester);

        expect(
          tester.getRect(tipReads("Left's")).top,
          greaterThanOrEqualTo(tester.getRect(find.text('Left')).bottom),
        );
      });

      testWidgets(
        'when the pointer rests on Left, then moves on to Right, '
        "then from the next frame Right's tip alone shows, at each frame as it fades in.",
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          await pumpOnGround(tester, sideBySide());
          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(find.text('Left')));
          await settle(tester);

          await mouse.moveTo(tester.getCenter(find.text('Right')));
          final frames = await eachFrame(
            tester,
            motionLimit,
            () => (
              left: tipReads("Left's").evaluate().length,
              right: tipReads("Right's").evaluate().length,
            ),
          );

          expect(frames, everyElement((left: 0, right: 1)));
        },
      );

      testWidgets(
        'when the pointer rests on Left, then leaves for the page, '
        "then Left's tip, shown as it rested, shows no more once its fade has passed.",
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          await pumpOnGround(tester, sideBySide());
          final mouse = await mouseIn(tester);

          await mouse.moveTo(tester.getCenter(find.text('Left')));
          await settle(tester);
          final rested = tipReads("Left's").evaluate().length;
          await mouse.moveTo(Offset.zero);
          await settle(tester);

          expect(
            (rested: rested, after: shownTip.evaluate().length),
            (rested: 1, after: 0),
          );
        },
      );

      testWidgets(
        'when the pointer rests on Left, then clicks it, '
        "then Left's tip, shown as it rested, shows no more once its fade has passed.",
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          await pumpOnGround(tester, sideBySide());
          final mouse = await mouseIn(tester);

          await mouse.moveTo(tester.getCenter(find.text('Left')));
          await settle(tester);
          final rested = tipReads("Left's").evaluate().length;
          await mouse.down(tester.getCenter(find.text('Left')));
          await mouse.up();
          await settle(tester);

          expect(
            (rested: rested, after: shownTip.evaluate().length),
            (rested: 1, after: 0),
          );
        },
      );

      testWidgets('when a screen reader reads Left, '
          "then it finds Left with its tip, Left's.", (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final semantics = tester.ensureSemantics();
        await pumpOnGround(tester, sideBySide());

        final read = tester.getSemantics(find.text('Left'));
        semantics.dispose();

        expect(read, matchesSemantics(label: 'Left', tooltip: "Left's"));
      });
    },
  );

  testWidgets(
    "Given Left under its tip, Left's, on the desktop, under reduced motion, "
    'when the pointer comes onto Left, '
    "then at the next frame Left's tip stands whole, and no frame more is asked for (motion.md).",
    (tester) async {
      setReducedMotion(tester);
      setWindowSize(tester, const Size(1280, 800));
      await pumpOnGround(
        tester,
        placed(const Tip(tip: "Left's", child: Text('Left'))),
      );
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(find.text('Left')));
      await tester.pump();

      expect(
        (
          opacity: tester
              .widget<FadeTransition>(
                find.descendant(
                  of: shownTip,
                  matching: find.byType(FadeTransition),
                ),
              )
              .opacity
              .value,
          framesAsked: tester.binding.hasScheduledFrame,
        ),
        (opacity: 1.0, framesAsked: false),
      );
    },
  );

  testWidgets(
    "Given Search, 120 px tall, 20 px down a scrolling column on the desktop, its tip, Search now, showing under the resting pointer, "
    'when a notch of the wheel scrolls the column 20 px, '
    'then the tip stands where it stood against Search, which moved under it.',
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final scroll = WheelGlideController();
      addTearDown(scroll.dispose);
      await pumpOnGround(
        tester,
        placed(
          SizedBox(
            width: 360,
            height: 350,
            child: GlideScrollView(
              controller: scroll,
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: 20),
                  Tip(
                    tip: 'Search now',
                    child: SizedBox(
                      height: 120,
                      child: Center(child: Text('Search')),
                    ),
                  ),
                  SizedBox(height: 470),
                ],
              ),
            ),
          ),
        ),
      );
      final mouse = await mouseIn(tester);
      final rest = tester.getCenter(find.text('Search'));
      await mouse.moveTo(rest);
      await settle(tester);
      double apart() =>
          tester.getCenter(tipReads('Search now')).dy -
          tester.getCenter(find.text('Search')).dy;
      final before = (
        apart: apart(),
        at: tester.getCenter(find.text('Search')).dy,
      );

      await tester.sendEventToBinding(
        PointerScrollEvent(position: rest, scrollDelta: const Offset(0, 20)),
      );
      await settle(tester);

      expect(
        (
          moved: tester.getCenter(find.text('Search')).dy < before.at,
          apart: apart(),
        ),
        (moved: true, apart: before.apart),
      );
    },
  );

  testWidgets(
    'Given Search under its tip, Compacts in 12 min, on the desktop, its tip showing, '
    'when its tip comes to say Compacts in 11 min, '
    'then its tip says Compacts in 11 min once its frames pass.',
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final minutes = ValueNotifier(12);
      addTearDown(minutes.dispose);
      await pumpOnGround(
        tester,
        placed(
          ValueListenableBuilder(
            valueListenable: minutes,
            builder: (context, left, _) =>
                Tip(tip: 'Compacts in $left min', child: const Text('Search')),
          ),
        ),
      );
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(find.text('Search')));
      await settle(tester);

      minutes.value = 11;
      await settle(tester);

      expect(tipReads('Compacts in 11 min'), findsOneWidget);
    },
  );

  testWidgets("Given Left under its tip, Left's, drawn above, on the desktop, "
      'when the pointer rests on Left, '
      "then Left's tip shows over it.", (tester) async {
    setWindowSize(tester, const Size(1280, 800));
    await pumpOnGround(
      tester,
      placed(const Tip(tip: "Left's", above: true, child: Text('Left'))),
    );
    final mouse = await mouseIn(tester);

    await mouse.moveTo(tester.getCenter(find.text('Left')));
    await settle(tester);

    expect(
      tester.getRect(tipReads("Left's")).bottom,
      lessThanOrEqualTo(tester.getRect(find.text('Left')).top),
    );
  });

  testWidgets(
    "Given Left under its tip, Left's, which screen readers leave out, on the desktop, "
    'when a screen reader reads Left, '
    'then it finds Left alone, with no tip.',
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final semantics = tester.ensureSemantics();
      await pumpOnGround(
        tester,
        placed(
          const Tip(
            tip: "Left's",
            excludeFromSemantics: true,
            child: Text('Left'),
          ),
        ),
      );

      final read = tester.getSemantics(find.text('Left'));
      semantics.dispose();

      expect(read, matchesSemantics(label: 'Left'));
    },
  );

  group(
    'Given notes.md under a tip of its own styles, Design pages in bold, then · notes.md, on the desktop,',
    () {
      Widget styled() => placed(
        const Tip.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Design pages',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              TextSpan(text: ' · notes.md'),
            ],
          ),
          child: Text('notes.md'),
        ),
      );

      testWidgets('when the pointer rests on notes.md, '
          'then its tip reads Design pages · notes.md, Design pages in bold.', (
        tester,
      ) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(tester, styled());
        final mouse = await mouseIn(tester);

        await mouse.moveTo(tester.getCenter(find.text('notes.md')));
        await settle(tester);

        expect(
          (
            tip: tipReads('Design pages · notes.md').evaluate().length,
            bold: weightIn(tester, 'Design pages'),
          ),
          (tip: 1, bold: FontWeight.w700),
        );
      });

      testWidgets(
        'when the pointer rests on notes.md, then moves onto its tip, '
        'then its tip stays.',
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          await pumpOnGround(tester, styled());
          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(find.text('notes.md')));
          await settle(tester);

          await mouse.moveTo(
            tester.getCenter(tipReads('Design pages · notes.md')),
          );
          await settle(tester);

          expect(tipReads('Design pages · notes.md'), findsOneWidget);
        },
      );
    },
  );

  group(
    'Given Measure under its tip, Measure now, which a long press shows on the phone, on the phone,',
    () {
      Widget measure() => placed(
        const Tip(tip: 'Measure now', onPhone: true, child: Text('Measure')),
      );

      testWidgets('when Measure is pressed long, '
          'then its tip reads Measure now.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpOnGround(tester, measure());

        await tester.longPress(find.text('Measure'));
        await tester.pump();

        expect(tipReads('Measure now'), findsOneWidget);
      });

      testWidgets('when Measure is tapped, '
          'then no tip shows.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpOnGround(tester, measure());

        await tester.tap(find.text('Measure'));
        await settle(tester);

        expect(shownTip, findsNothing);
      });
    },
  );

  testWidgets(
    'Given v0.286 under its tip, Released at 14:00, which a tap shows on the phone, on the phone, '
    'when v0.286 is tapped, '
    'then its tip reads Released at 14:00.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpOnGround(
        tester,
        placed(
          const Tip(
            tip: 'Released at 14:00',
            onPhoneTap: true,
            child: Text('v0.286'),
          ),
        ),
      );

      await tester.tap(find.text('v0.286'));
      await tester.pump();

      expect(tipReads('Released at 14:00'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Left under its tip, Left's, which the phone doesn't show, on the phone, "
    'when Left is pressed long, '
    'then no tip shows.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpOnGround(
        tester,
        placed(const Tip(tip: "Left's", child: Text('Left'))),
      );

      await tester.longPress(find.text('Left'));
      await tester.pump();

      expect(shownTip, findsNothing);
    },
  );

  testWidgets("Given Left under its tip, Left's, on the desktop, "
      'when Left is pressed long with a finger, '
      "then Left's tip shows.", (tester) async {
    setWindowSize(tester, const Size(1280, 800));
    await pumpOnGround(
      tester,
      placed(const Tip(tip: "Left's", child: Text('Left'))),
    );

    final finger = await tester.startGesture(
      tester.getCenter(find.text('Left')),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(kLongPressTimeout + kPressTimeout);
    await finger.up();
    await tester.pump();

    expect(tipReads("Left's"), findsOneWidget);
  });
}
