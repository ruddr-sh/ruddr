import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell.dart';

import '../support/chromium.dart';
import '../support/motion.dart';

// The outline the app's script draws on an agent's page around what's
// under the pointer, with Note on (A49), in headless Chromium, which runs
// the script as WebView2 does.

/// A page with two of a design page's rules, apart and of different sizes,
/// each standing between device pixels at the app's zoom.
const twoRules = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Two rules</title>
<style>
body { margin: 0; font: 13px/1.45 sans-serif; }
ol { margin: 0; padding: 0; list-style: none; }
li { position: absolute; overflow: hidden; }
#first { left: 24.3px; top: 40.45px; width: 300.2px; height: 18.85px; }
#next { left: 60.6px; top: 90.7px; width: 420.4px; height: 37.7px; }
</style></head>
<body><ol>
<li id="first">A decision opens from its chat's card.</li>
<li id="next">Try it opens that option in the App tab, at the bar's state, screen and theme.</li>
</ol></body></html>
''';

/// The outline around what's under the pointer, as the page has it now:
/// how many the layer holds, whether it is the one [markOutline] marked,
/// where it is in CSS pixels, its line's style on each side, when each of
/// its moves under way ends, in milliseconds from its start, and the
/// page's device pixels a CSS pixel.
typedef Outline = ({
  int count,
  bool marked,
  Rect rect,
  List<String> sides,
  List<double> ends,
  double pixelRatio,
});

Future<Outline> outlineOf(ChromiumPage page) async {
  final read =
      await page.evaluate('''(() => {
        const boxes = Array.from(document.querySelector('ruddr-layer').shadowRoot.querySelectorAll('.hover'));
        const box = boxes[boxes.length - 1];
        const r = box.getBoundingClientRect();
        const s = getComputedStyle(box);
        return {
          count: boxes.length,
          marked: box === window.markedOutline,
          rect: [r.left, r.top, r.right, r.bottom],
          sides: [s.borderTopStyle, s.borderRightStyle, s.borderBottomStyle, s.borderLeftStyle],
          ends: box.getAnimations().filter((a) => a.playState === 'running')
            .map((a) => a.effect.getComputedTiming().endTime),
          pixelRatio: devicePixelRatio,
        };
      })()''')
          as Map<String, Object?>;
  final [left, top, right, bottom] = [
    for (final edge in read['rect']! as List<Object?>)
      (edge! as num).toDouble(),
  ];
  return (
    count: read['count']! as int,
    marked: read['marked']! as bool,
    rect: Rect.fromLTRB(left, top, right, bottom),
    sides: [
      for (final side in read['sides']! as List<Object?>) side! as String,
    ],
    ends: [
      for (final end in read['ends']! as List<Object?>)
        (end! as num).toDouble(),
    ],
    pixelRatio: (read['pixelRatio']! as num).toDouble(),
  );
}

/// Marks the outline the page has now, for [Outline.marked].
Future<void> markOutline(ChromiumPage page) => page.evaluate(
  "window.markedOutline = document.querySelector('ruddr-layer').shadowRoot.querySelector('.hover'); true",
);

/// Holds each of the outline's moves at [fraction] of its time.
Future<void> holdOutlineAt(ChromiumPage page, double fraction) =>
    page.evaluate('''(() => {
      const box = document.querySelector('ruddr-layer').shadowRoot.querySelector('.hover');
      for (const move of box.getAnimations()) {
        move.pause();
        move.currentTime = move.effect.getComputedTiming().activeDuration * $fraction;
      }
      return true;
    })()''');

/// Waits for each of the outline's moves to end.
Future<void> outlineSettles(ChromiumPage page) => page.evaluate('''(() => {
      const box = document.querySelector('ruddr-layer').shadowRoot.querySelector('.hover');
      return Promise.all(box.getAnimations().map((move) => move.finished)).then(() => true);
    })()''');

/// Holds [element] whole, and stays clear of [clearOf].
Matcher standsAround(Rect element, {required Rect clearOf}) => predicate<Rect>(
  (rect) =>
      rect.left <= element.left &&
      rect.top <= element.top &&
      rect.right >= element.right &&
      rect.bottom >= element.bottom &&
      !rect.overlaps(clearOf),
  'holds $element whole, clear of $clearOf',
);

/// Each edge on a whole device pixel at [pixelRatio] of them a CSS pixel,
/// to the 64th of a pixel Chromium lays boxes out in.
Matcher onWholeDevicePixels(double pixelRatio) => predicate<Rect>(
  (rect) => [rect.left, rect.top, rect.right, rect.bottom].every((edge) {
    final pixels = edge * pixelRatio;
    return (pixels - pixels.roundToDouble()).abs() <= 1 / 64;
  }),
  'each edge on a whole device pixel at $pixelRatio a CSS pixel',
);

/// Each edge strictly between where it is in [start] and in [end].
Matcher liesBetween(Rect start, Rect end) => predicate<Rect>((rect) {
  bool between(double edge, double from, double to) =>
      edge > min(from, to) && edge < max(from, to);
  return between(rect.left, start.left, end.left) &&
      between(rect.top, start.top, end.top) &&
      between(rect.right, start.right, end.right) &&
      between(rect.bottom, start.bottom, end.bottom);
}, 'each edge between $start and $end');

void main() {
  group(
    "Given a page with Note on at the app's zoom, the pointer over its first rule, outlined,",
    () {
      late Chromium chromium;
      late ChromiumPage page;
      late Rect first;
      late Rect next;
      late Outline before;

      setUpAll(
        () async => chromium = await Chromium.start(pixelRatio: Shell.zoom),
      );

      tearDownAll(() => chromium.close());

      setUp(() async {
        page = await chromium.show(twoRules);
        await page.evaluate('__ruddr.noting(true)');
        first = await page.rectOf('#first');
        next = await page.rectOf('#next');
        await page.movePointer(first.center);
        await page.nextFrame();
        await markOutline(page);
        before = await outlineOf(page);
      });

      tearDown(() => page.close());

      group('when the pointer moves over the next rule,', () {
        late Outline after;

        setUp(() async {
          await page.movePointer(next.center);
          await page.nextFrame();
          after = await outlineOf(page);
        });

        test('then the page has one outline, the one its first rule had.', () {
          expect((after.count, after.marked), (1, true));
        });

        test('then the outline is moving.', () {
          expect(after.ends, isNotEmpty);
        });
      });

      group(
        "when the pointer moves over the next rule, halfway through the outline's move,",
        () {
          late Outline halfway;
          late Outline end;

          setUp(() async {
            await page.movePointer(next.center);
            await page.nextFrame();
            await holdOutlineAt(page, 0.5);
            halfway = await outlineOf(page);
            await holdOutlineAt(page, 1);
            end = await outlineOf(page);
          });

          test(
            'then the outline lies between where it stood and where it ends.',
            () {
              expect(halfway.rect, liesBetween(before.rect, end.rect));
            },
          );
        },
      );

      group(
        "when the pointer moves over the next rule and the outline's move ends,",
        () {
          late Outline moving;
          late Outline settled;

          setUp(() async {
            await page.movePointer(next.center);
            await page.nextFrame();
            moving = await outlineOf(page);
            await outlineSettles(page);
            settled = await outlineOf(page);
          });

          test(
            'then the outline stands around the next rule, each edge on a whole device pixel.',
            () {
              expect(settled.rect, standsAround(next, clearOf: first));
              expect(settled.rect, onWholeDevicePixels(settled.pixelRatio));
            },
          );

          test("then its move ended within motion's limit.", () {
            expect(moving.ends, isNotEmpty);
            expect(
              moving.ends,
              everyElement(lessThanOrEqualTo(motionLimit.inMilliseconds)),
            );
          });
        },
      );
    },
  );

  group(
    "Given a page with Note on at the app's zoom, under reduced motion, the pointer over its first rule, outlined,",
    () {
      late Chromium chromium;
      late ChromiumPage page;
      late Rect first;
      late Rect next;

      setUpAll(
        () async => chromium = await Chromium.start(pixelRatio: Shell.zoom),
      );

      tearDownAll(() => chromium.close());

      setUp(() async {
        page = await chromium.show(twoRules, reducedMotion: true);
        await page.evaluate('__ruddr.noting(true)');
        first = await page.rectOf('#first');
        next = await page.rectOf('#next');
        await page.movePointer(first.center);
        await page.nextFrame();
      });

      tearDown(() => page.close());

      group('when the pointer moves over the next rule,', () {
        late Outline after;

        setUp(() async {
          await page.movePointer(next.center);
          await page.nextFrame();
          after = await outlineOf(page);
        });

        test(
          'then the outline already stands around the next rule, each edge on a whole device pixel.',
          () {
            expect(after.rect, standsAround(next, clearOf: first));
            expect(after.rect, onWholeDevicePixels(after.pixelRatio));
          },
        );

        test('then nothing moves.', () {
          expect(after.ends, isEmpty);
        });
      });
    },
  );

  group("Given a page with Note on at the app's zoom,", () {
    late Chromium chromium;
    late ChromiumPage page;

    setUpAll(
      () async => chromium = await Chromium.start(pixelRatio: Shell.zoom),
    );

    tearDownAll(() => chromium.close());

    setUp(() async {
      page = await chromium.show(twoRules);
      await page.evaluate('__ruddr.noting(true)');
    });

    tearDown(() => page.close());

    test('when the pointer moves over a rule, '
        'then its outline is a solid line on every side.', () async {
      await page.movePointer((await page.rectOf('#first')).center);
      await page.nextFrame();
      final outline = await outlineOf(page);

      expect(outline.sides, everyElement('solid'));
    });
  });
}
