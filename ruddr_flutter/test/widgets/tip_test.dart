import 'package:flutter/gestures.dart'
    show
        PointerDeviceKind,
        PointerScrollEvent,
        kLongPressTimeout,
        kPressTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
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

  group(
    'Given Find under its tip, Find a chat, in whose place Close opens under its own, Close Find, as Find is clicked, '
    'and the pointer resting on Find, on the desktop,',
    () {
      Future<TestGesture> onFind(WidgetTester tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final finding = ValueNotifier(false);
        addTearDown(finding.dispose);
        await pumpOnGround(
          tester,
          placed(
            ValueListenableBuilder(
              valueListenable: finding,
              builder: (context, open, _) => open
                  ? const Tip(
                      key: ValueKey('close'),
                      tip: 'Close Find',
                      child: Text('Close'),
                    )
                  : Tip(
                      key: const ValueKey('find'),
                      tip: 'Find a chat',
                      child: GestureDetector(
                        onTap: () => finding.value = true,
                        child: const Text('Find'),
                      ),
                    ),
            ),
          ),
        );
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(find.text('Find')));
        await settle(tester);
        return mouse;
      }

      testWidgets('when Find is clicked and the mouse kept still, '
          'then no tip shows (L653).', (tester) async {
        final mouse = await onFind(tester);

        await mouse.down(tester.getCenter(find.text('Find')));
        await mouse.up();
        await settle(tester);

        expect(
          (
            close: find.text('Close').evaluate().length,
            tips: shownTip.evaluate().length,
          ),
          (close: 1, tips: 0),
        );
      });

      testWidgets('when Find is clicked, then the mouse moves by a pixel, '
          'then the tip reads Close Find (L653).', (tester) async {
        final mouse = await onFind(tester);

        await mouse.down(tester.getCenter(find.text('Find')));
        await mouse.up();
        await settle(tester);
        await mouse.moveBy(const Offset(1, 0));
        await settle(tester);

        expect(tipReads('Close Find'), findsOneWidget);
      });

      testWidgets(
        'when Find is clicked, then Close is, the mouse kept still, then it moves by a pixel, '
        'then no tip shows, as over any control just clicked (L653).',
        (tester) async {
          final mouse = await onFind(tester);
          final rest = tester.getCenter(find.text('Find'));

          await mouse.down(rest);
          await mouse.up();
          await settle(tester);
          await mouse.down(rest);
          await mouse.up();
          await settle(tester);
          await mouse.moveBy(const Offset(1, 0));
          await settle(tester);

          expect(shownTip, findsNothing);
        },
      );
    },
  );

  group(
    "Given First over Second in a scrolling list, 40 px tall each, each under its own tip, First's and Second's, "
    "and the pointer resting on First, its tip showing, on the desktop,",
    () {
      Future<TestGesture> onFirst(WidgetTester tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final scroll = WheelGlideController();
        addTearDown(scroll.dispose);
        await pumpOnGround(
          tester,
          placed(
            SizedBox(
              width: 360,
              height: 200,
              child: GlideScrollView(
                controller: scroll,
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Tip(
                      tip: "First's",
                      child: SizedBox(height: 40, child: Text('First')),
                    ),
                    Tip(
                      tip: "Second's",
                      child: SizedBox(height: 40, child: Text('Second')),
                    ),
                    SizedBox(height: 400),
                  ],
                ),
              ),
            ),
          ),
        );
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(find.text('First')));
        await settle(tester);
        return mouse;
      }

      testWidgets(
        'when the wheel scrolls Second under the pointer, the mouse kept still, '
        'then no tip shows (L653).',
        (tester) async {
          await onFirst(tester);
          final rested = tipReads("First's").evaluate().length;

          await tester.sendEventToBinding(
            PointerScrollEvent(
              position: tester.getCenter(find.text('First')),
              scrollDelta: const Offset(0, 40),
            ),
          );
          await settle(tester);

          expect(
            (rested: rested, after: shownTip.evaluate().length),
            (rested: 1, after: 0),
          );
        },
      );

      testWidgets(
        'when the wheel scrolls Second under the pointer, then the mouse moves by a pixel, '
        "then the tip reads Second's (L653).",
        (tester) async {
          final mouse = await onFirst(tester);

          await tester.sendEventToBinding(
            PointerScrollEvent(
              position: tester.getCenter(find.text('First')),
              scrollDelta: const Offset(0, 40),
            ),
          );
          await settle(tester);
          await mouse.moveBy(const Offset(1, 0));
          await settle(tester);

          expect(tipReads("Second's"), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given Search under its tip, Search's, and the pointer resting on the page 200 px under it, on the desktop,",
    () {
      Future<({TestGesture mouse, ValueNotifier<double> top})> underSearch(
        WidgetTester tester,
      ) async {
        setWindowSize(tester, const Size(1280, 800));
        final top = ValueNotifier<double>(0);
        addTearDown(top.dispose);
        await pumpOnGround(
          tester,
          placed(
            SizedBox(
              width: 360,
              height: 400,
              child: Stack(
                children: [
                  ValueListenableBuilder(
                    valueListenable: top,
                    builder: (context, top, _) => AnimatedPositioned(
                      duration: motionLimit ~/ 4,
                      top: top,
                      child: const Tip(tip: "Search's", child: Text('Search')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        final mouse = await mouseIn(tester);
        await mouse.moveTo(
          tester.getCenter(find.text('Search')).translate(0, 200),
        );
        await settle(tester);
        return (mouse: mouse, top: top);
      }

      testWidgets('when Search glides under it, the mouse kept still, '
          'then no tip shows (L653).', (tester) async {
        final (mouse: _, :top) = await underSearch(tester);

        top.value = 200;
        await settle(tester);

        expect(shownTip, findsNothing);
      });

      testWidgets(
        'when Search glides under it, then the mouse moves by a pixel, '
        "then the tip reads Search's (L653).",
        (tester) async {
          final (:mouse, :top) = await underSearch(tester);

          top.value = 200;
          await settle(tester);
          await mouse.moveBy(const Offset(1, 0));
          await settle(tester);

          expect(tipReads("Search's"), findsOneWidget);
        },
      );

      testWidgets(
        'when Search glides under it and on past it, then the mouse moves by a pixel, '
        'then no tip shows (L653).',
        (tester) async {
          final (:mouse, :top) = await underSearch(tester);

          top.value = 200;
          await settle(tester);
          top.value = 300;
          await settle(tester);
          await mouse.moveBy(const Offset(1, 0));
          await settle(tester);

          expect(shownTip, findsNothing);
        },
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

  group(
    "Given Reset, off, under its tip, Nothing to reset, on a page headed Codex, on the desktop,",
    () {
      Widget under(String tip) => placed(
        Semantics(
          container: true,
          child: Column(
            children: [
              const Text('Codex'),
              Tip(
                tip: tip,
                child: const Button(label: 'Reset', onPressed: null),
              ),
            ],
          ),
        ),
      );

      testWidgets(
        'when it shows, '
        'then a screen reader hears Reset, off, with Nothing to reset (A629).',
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));

          await pumpOnGround(tester, under('Nothing to reset'));

          expect(heardOf(tester, find.text('Reset')), (
            name: 'Reset',
            tip: 'Nothing to reset',
            off: true,
          ));
        },
      );

      testWidgets('when its tip comes to say Resetting, '
          'then a screen reader hears Reset, off, with Resetting (A629).', (
        tester,
      ) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(tester, under('Nothing to reset'));

        await pumpOnGround(tester, under('Resetting'));

        expect(heardOf(tester, find.text('Reset')), (
          name: 'Reset',
          tip: 'Resetting',
          off: true,
        ));
      });
    },
  );

  group('Given Reset, off, under its tip, Nothing to reset, on a page,', () {
    late GlobalKey reset;

    setUp(() => reset = GlobalKey());

    /// Reset, the one button wherever it's put, under [tip].
    Widget under(String tip) => Tip(
      tip: tip,
      child: Button(key: reset, label: 'Reset', onPressed: null),
    );

    testWidgets(
      'when that button moves on the desktop to a card, under the tip Resetting, '
      'then a screen reader hears Reset, off, with Resetting (A629).',
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(tester, placed(under('Nothing to reset')));

        await pumpOnGround(tester, placed(Card(child: under('Resetting'))));

        expect(heardOf(tester, find.text('Reset')), (
          name: 'Reset',
          tip: 'Resetting',
          off: true,
        ));
      },
    );

    testWidgets(
      'when that button moves on the phone to a card, under the tip Resetting, '
      'then a screen reader hears Reset, off, with Resetting (A629).',
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpOnGround(tester, placed(under('Nothing to reset')));

        await pumpOnGround(tester, placed(Card(child: under('Resetting'))));

        expect(heardOf(tester, find.text('Reset')), (
          name: 'Reset',
          tip: 'Resetting',
          off: true,
        ));
      },
    );
  });

  group('Given Keep and Drop side by side under one tip, Both notes,', () {
    /// What a screen reader hears of each thing it reaches, by its name,
    /// the row's by none.
    Map<String, String> tipsByName() => {
      for (final node in screenReaderNodes())
        if (node.getSemanticsData() case final data
            when data.label.isNotEmpty || data.tooltip.isNotEmpty)
          data.label: data.tooltip,
    };

    Widget keepAndDrop() => placed(
      Semantics(
        container: true,
        child: Tip(
          tip: 'Both notes',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Button(label: 'Keep', onPressed: () {}),
              const SizedBox(width: 60),
              Button(label: 'Drop', onPressed: () {}),
            ],
          ),
        ),
      ),
    );

    testWidgets('when they show on the desktop, '
        'then a screen reader hears Both notes of the row, and of neither.', (
      tester,
    ) async {
      setWindowSize(tester, const Size(1280, 800));

      await pumpOnGround(tester, keepAndDrop());

      expect(tipsByName(), {'': 'Both notes', 'Keep': '', 'Drop': ''});
    });

    testWidgets('when they show on the phone, '
        'then a screen reader hears Both notes of the row, and of neither.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);

      await pumpOnGround(tester, keepAndDrop());

      expect(tipsByName(), {'': 'Both notes', 'Keep': '', 'Drop': ''});
    });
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
