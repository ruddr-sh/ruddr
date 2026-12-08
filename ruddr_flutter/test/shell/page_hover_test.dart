import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/shell/page_script.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/chromium.dart';
import '../support/motion.dart';

// The outline the app's script draws on an agent's page around what's
// under the pointer, with Note on (A49) or Ctrl held (L54), once the
// pointer rests there (A51), Ctrl+click to note, and on the phone a long
// press (L56), in headless Chromium, which runs the script as WebView2 and
// Android's web view do. The page's timers are held: time passes on them
// only as a test passes it.

/// A page with three of a design page's rules, apart and of different
/// sizes, each standing between device pixels at the app's zoom.
const threeRules = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Three rules</title>
<style>
body { margin: 0; font: 13px/1.45 sans-serif; }
ol { margin: 0; padding: 0; list-style: none; }
li { position: absolute; overflow: hidden; }
#first { left: 24.3px; top: 40.45px; width: 300.2px; height: 18.85px; }
#next { left: 60.6px; top: 90.7px; width: 420.4px; height: 37.7px; }
#last { left: 36.15px; top: 160.35px; width: 360.3px; height: 18.85px; }
</style></head>
<body><ol>
<li id="first">A decision opens from its chat's card.</li>
<li id="next">Try it opens that option in the App tab, at the bar's state, screen and theme.</li>
<li id="last">A settled decision shrinks to its question and Settled, staying a card.</li>
</ol></body></html>
''';

/// A page far taller than its window, with two rules of a design page's,
/// the same size, one 200 px under the other.
const twoRulesApart = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Two rules apart</title>
<style>
body { margin: 0; height: 3000px; font: 13px/1.45 sans-serif; }
ol { margin: 0; padding: 0; list-style: none; }
li { position: absolute; left: 24.3px; width: 300.2px; height: 60.85px; overflow: hidden; }
#first { top: 40.45px; }
#next { top: 240.45px; }
</style></head>
<body><ol>
<li id="first">A decision opens from its chat's card.</li>
<li id="next">A settled decision shrinks to its question and Settled, staying a card.</li>
</ol></body></html>
''';

/// The least time the page's timers tell apart.
const moment = Duration(milliseconds: 1);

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

/// Whether the page shows an outline around what's under the pointer.
Future<bool> outlineShows(ChromiumPage page) async =>
    await page.evaluate('''(() => {
      const layer = document.querySelector('ruddr-layer');
      const box = layer && layer.shadowRoot.querySelector('.hover');
      return !!box && getComputedStyle(box).display !== 'none';
    })()''')
        as bool;

/// Marks the outline the page has now, for [Outline.marked].
Future<void> markOutline(ChromiumPage page) => page.evaluate(
  "window.markedOutline = document.querySelector('ruddr-layer').shadowRoot.querySelector('.hover'); true",
);

/// Moves the pointer to [at], and keeps it there for [time] of the page's
/// held timers.
Future<void> restPointer(ChromiumPage page, Offset at, Duration time) async {
  await page.movePointer(at);
  await page.nextFrame();
  await page.elapse(time);
}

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

/// The colour of the line of the layer's box of [kind], `hover` for the
/// outline or `ring` for the ring, as the page draws it.
Future<Color> lineColourOf(ChromiumPage page, String kind) async => cssColour(
  await page.evaluate('''(() => {
        const box = document.querySelector('ruddr-layer').shadowRoot.querySelector('.$kind');
        return getComputedStyle(box).borderTopColor;
      })()''')
      as String,
);

/// [css], a colour as the browser computes it: `rgb()`, `rgba()` or
/// `color(srgb …)`.
Color cssColour(String css) {
  const number = r'([\d.e+-]+)';
  if (RegExp(
        '^color\\(srgb $number $number $number(?: / $number)?\\)\$',
      ).firstMatch(css)
      case final srgb?) {
    return Color.from(
      alpha: double.parse(srgb[4] ?? '1'),
      red: double.parse(srgb[1]!),
      green: double.parse(srgb[2]!),
      blue: double.parse(srgb[3]!),
    );
  }
  if (RegExp(
        '^rgba?\\($number, $number, $number(?:, $number)?\\)\$',
      ).firstMatch(css)
      case final rgb?) {
    return Color.from(
      alpha: double.parse(rgb[4] ?? '1'),
      red: double.parse(rgb[1]!) / 255,
      green: double.parse(rgb[2]!) / 255,
      blue: double.parse(rgb[3]!) / 255,
    );
  }
  throw ArgumentError.value(css, 'css', 'not a colour of the browser');
}

/// [expected] to within one step of a channel's 255.
Matcher closeToColour(Color expected) => predicate<Color>(
  (colour) => [
    (colour.a, expected.a),
    (colour.r, expected.r),
    (colour.g, expected.g),
    (colour.b, expected.b),
  ].every((channel) => (channel.$1 - channel.$2).abs() <= 1 / 255),
  'within a step of $expected',
);

/// Takes the notes the page's script tells the app of, in place of the
/// app's handlers, for [notesHeard].
Future<void> hearAsApp(ChromiumPage page) => page.evaluate('''(() => {
      window.heardNotes = [];
      window.flutter_inappwebview = {
        callHandler: (name, data) => { if (name === 'ruddrNote') window.heardNotes.push(data.path); },
      };
      return true;
    })()''');

/// The paths of the elements the app heard notes on, in turn.
Future<List<String>> notesHeard(ChromiumPage page) async => [
  for (final path in await page.evaluate('window.heardNotes') as List<Object?>)
    path! as String,
];

/// Has the page's own script count the clicks on its element at
/// [selector], for [clicksCounted].
Future<void> countClicks(ChromiumPage page, String selector) =>
    page.evaluate('''(() => {
      window.pageClicks = 0;
      document.querySelector(${jsonEncode(selector)})
        .addEventListener('click', () => { window.pageClicks++; });
      return true;
    })()''');

/// How many clicks the page's own script heard.
Future<int> clicksCounted(ChromiumPage page) async =>
    await page.evaluate('window.pageClicks') as int;

/// Has the page's own script take the context menu of its element at
/// [selector] for itself, as a page with a menu of its own does, counting
/// each, for [menusTaken].
Future<void> takeMenus(ChromiumPage page, String selector) =>
    page.evaluate('''(() => {
      window.pageMenus = 0;
      document.querySelector(${jsonEncode(selector)})
        .addEventListener('contextmenu', (e) => { e.preventDefault(); window.pageMenus++; });
      return true;
    })()''');

/// How many context menus the page's own script took.
Future<int> menusTaken(ChromiumPage page) async =>
    await page.evaluate('window.pageMenus') as int;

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
      late Rect last;
      late Outline before;

      setUpAll(
        () async => chromium = await Chromium.start(pixelRatio: Shell.zoom),
      );

      tearDownAll(() => chromium.close());

      setUp(() async {
        page = await chromium.show(threeRules, holdTimers: true);
        await page.evaluate('__ruddr.noting(true)');
        first = await page.rectOf('#first');
        next = await page.rectOf('#next');
        last = await page.rectOf('#last');
        await restPointer(page, first.center, hoverRest);
        await markOutline(page);
        before = await outlineOf(page);
      });

      tearDown(() => page.close());

      group(
        'when the pointer crosses the next rule onto the last, a moment short of the rest on each,',
        () {
          late Outline after;

          setUp(() async {
            await restPointer(page, next.center, hoverRest - moment);
            await restPointer(page, last.center, hoverRest - moment);
            after = await outlineOf(page);
          });

          test('then the outline stands where it stood.', () {
            expect(after.rect, before.rect);
            expect(after.ends, isEmpty);
          });
        },
      );

      group('when the pointer moves over the next rule and rests there,', () {
        late Outline resting;
        late Outline after;

        setUp(() async {
          await restPointer(page, next.center, hoverRest - moment);
          resting = await outlineOf(page);
          await page.elapse(moment);
          after = await outlineOf(page);
        });

        test(
          'then the outline stands where it stood until the rest is over.',
          () {
            expect(resting.rect, before.rect);
            expect(resting.ends, isEmpty);
          },
        );

        test('then the page has one outline, the one its first rule had.', () {
          expect((after.count, after.marked), (1, true));
        });

        test('then the outline is moving.', () {
          expect(after.ends, isNotEmpty);
        });

        test("then the outline's move takes motion's medium time.", () {
          expect(after.ends, isNotEmpty);
          expect(
            after.ends,
            everyElement(Motion.full.medium.inMilliseconds.toDouble()),
          );
        });
      });

      group(
        "when the pointer moves over the next rule and rests there, halfway through the outline's move,",
        () {
          late Outline halfway;
          late Outline end;

          setUp(() async {
            await restPointer(page, next.center, hoverRest);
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
        "when the pointer moves over the next rule and rests there, and the outline's move ends,",
        () {
          late Outline moving;
          late Outline settled;

          setUp(() async {
            await restPointer(page, next.center, hoverRest);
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

      group(
        'when the pointer moves over the next rule and Note turns off before the rest is over,',
        () {
          late bool shows;

          setUp(() async {
            await restPointer(page, next.center, hoverRest - moment);
            await page.evaluate('__ruddr.noting(false)');
            await page.elapse(hoverRest);
            shows = await outlineShows(page);
          });

          test('then no outline shows once the rest has passed.', () {
            expect(shows, isFalse);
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
      late Outline before;

      setUpAll(
        () async => chromium = await Chromium.start(pixelRatio: Shell.zoom),
      );

      tearDownAll(() => chromium.close());

      setUp(() async {
        page = await chromium.show(
          threeRules,
          reducedMotion: true,
          holdTimers: true,
        );
        await page.evaluate('__ruddr.noting(true)');
        first = await page.rectOf('#first');
        next = await page.rectOf('#next');
        await restPointer(page, first.center, hoverRest);
        before = await outlineOf(page);
      });

      tearDown(() => page.close());

      group('when the pointer moves over the next rule and rests there,', () {
        late Outline resting;
        late Outline after;

        setUp(() async {
          await restPointer(page, next.center, hoverRest - moment);
          resting = await outlineOf(page);
          await page.elapse(moment);
          after = await outlineOf(page);
        });

        test(
          'then the outline stands where it stood until the rest is over.',
          () {
            expect(resting.rect, before.rect);
            expect(resting.ends, isEmpty);
          },
        );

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

  group(
    "Given a page with Note on at the app's zoom, far taller than its window, the pointer resting over its first rule, outlined,",
    () {
      late Chromium chromium;
      late ChromiumPage page;

      setUpAll(
        () async => chromium = await Chromium.start(pixelRatio: Shell.zoom),
      );

      tearDownAll(() => chromium.close());

      setUp(() async {
        page = await chromium.show(twoRulesApart, holdTimers: true);
        await page.evaluate('__ruddr.noting(true)');
        await restPointer(
          page,
          (await page.rectOf('#first')).center,
          hoverRest,
        );
      });

      tearDown(() => page.close());

      group(
        'when the page scrolls 200 px down under the still pointer, its next rule coming under it, and the pointer rests there,',
        () {
          late Rect first;
          late Rect next;
          late Outline after;

          setUp(() async {
            await page.evaluate('scrollBy(0, 200), true');
            await page.nextFrame();
            await page.elapse(hoverRest);
            await page.nextFrame();
            await outlineSettles(page);
            first = await page.rectOf('#first');
            next = await page.rectOf('#next');
            after = await outlineOf(page);
          });

          test('then the outline stands around the next rule.', () {
            expect(after.rect, standsAround(next, clearOf: first));
          });
        },
      );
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
      page = await chromium.show(threeRules, holdTimers: true);
      await page.evaluate('__ruddr.noting(true)');
    });

    tearDown(() => page.close());

    test('when the pointer comes over a rule and rests there, '
        'then its outline is a solid line on every side.', () async {
      await restPointer(page, (await page.rectOf('#first')).center, hoverRest);
      final outline = await outlineOf(page);

      expect(outline.sides, everyElement('solid'));
    });

    test('when the pointer comes over its first rule and rests there, '
        'then an outline shows only once the rest is over.', () async {
      final first = await page.rectOf('#first');
      await restPointer(page, first.center, hoverRest - moment);
      final resting = await outlineShows(page);
      await page.elapse(moment);
      final rested = await outlineShows(page);

      expect((resting, rested), (false, true));
    });

    test(
      'when its first rule is ringed and the pointer rests over the next, '
      "then the outline is the ring's grey at half its strength, lighter.",
      () async {
        await page.evaluate("__ruddr.layer({ ring: { path: '#first' } })");
        await restPointer(page, (await page.rectOf('#next')).center, hoverRest);
        final ring = await lineColourOf(page, 'ring');
        final outline = await lineColourOf(page, 'hover');

        expect(outline, closeToColour(ring.withValues(alpha: ring.a / 2)));
      },
    );
  });

  group(
    "Given a page at the app's zoom with Note off, the pointer resting over its first rule,",
    () {
      late Chromium chromium;
      late ChromiumPage page;
      late Rect first;

      setUpAll(
        () async => chromium = await Chromium.start(pixelRatio: Shell.zoom),
      );

      tearDownAll(() => chromium.close());

      setUp(() async {
        page = await chromium.show(threeRules, holdTimers: true);
        await page.evaluate('__ruddr.noting(false)');
        await hearAsApp(page);
        await countClicks(page, '#first');
        first = await page.rectOf('#first');
        await restPointer(page, first.center, hoverRest);
      });

      tearDown(() => page.close());

      test('when Ctrl is held, '
          'then the rule takes the outline once the rest is over.', () async {
        await page.holdCtrl();
        await page.nextFrame();
        final resting = await outlineShows(page);
        await page.elapse(hoverRest);
        final rested = await outlineShows(page);

        expect((resting, rested), (false, true));
      });

      test('when Ctrl is held, the rule outlined, and C is pressed with it, '
          'then the outline goes at once.', () async {
        await page.holdCtrl();
        await page.elapse(hoverRest);
        final held = await outlineShows(page);
        await page.pressLetter('c', ctrl: true);
        await page.nextFrame();
        final pressed = await outlineShows(page);

        expect((held, pressed), (true, false));
      });

      group('when the rule is clicked with Ctrl held,', () {
        setUp(() async {
          await page.holdCtrl();
          await page.click(first.center, ctrl: true);
          await page.nextFrame();
        });

        test('then the app hears a note on the rule.', () async {
          expect(await notesHeard(page), ['#first']);
        });

        test("then the page's own script hears no click.", () async {
          expect(await clicksCounted(page), 0);
        });
      });

      group('when the rule is clicked without Ctrl,', () {
        setUp(() async {
          await page.click(first.center);
          await page.nextFrame();
        });

        test("then the page's own script hears the click.", () async {
          expect(await clicksCounted(page), 1);
        });

        test('then the app hears no note.', () async {
          expect(await notesHeard(page), isEmpty);
        });
      });

      test('when the rule is clicked with Alt held, '
          "then the page's own script hears the click.", () async {
        await page.click(first.center, alt: true);
        await page.nextFrame();

        expect(await clicksCounted(page), 1);
      });

      test(
        'when Ctrl is held, C pressed with it, and the rule clicked with Ctrl still held, '
        "then the page's own script hears the click.",
        () async {
          await page.holdCtrl();
          await page.pressLetter('c', ctrl: true);
          await page.click(first.center, ctrl: true);
          await page.nextFrame();

          expect(await clicksCounted(page), 1);
        },
      );
    },
  );

  group('Given a page with Note off, on a touch screen,', () {
    late Chromium chromium;
    late ChromiumPage page;
    late Rect first;

    setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

    tearDownAll(() => chromium.close());

    setUp(() async {
      page = await chromium.show(threeRules, holdTimers: true);
      await page.evaluate('__ruddr.noting(false)');
      await hearAsApp(page);
      first = await page.rectOf('#first');
    });

    tearDown(() => page.close());

    test('when its first rule is long-pressed, '
        'then the app hears a note on the rule.', () async {
      await page.longPress(first.center);
      await page.nextFrame();

      expect(await notesHeard(page), ['#first']);
    });

    test('when its first rule is right-clicked with the mouse, '
        'then the app hears no note.', () async {
      await page.rightClick(first.center);
      await page.nextFrame();

      expect(await notesHeard(page), isEmpty);
    });
  });

  group('Given a page with Note off, on a touch screen, '
      "its own script taking its first rule's context menu for itself,", () {
    late Chromium chromium;
    late ChromiumPage page;
    late Rect first;

    setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

    tearDownAll(() => chromium.close());

    setUp(() async {
      page = await chromium.show(threeRules, holdTimers: true);
      await page.evaluate('__ruddr.noting(false)');
      await hearAsApp(page);
      await takeMenus(page, '#first');
      first = await page.rectOf('#first');
    });

    tearDown(() => page.close());

    group('when its first rule is long-pressed,', () {
      setUp(() async {
        await page.longPress(first.center);
        await page.nextFrame();
      });

      test(
        "then the page's own script takes the press's context menu.",
        () async {
          expect(await menusTaken(page), 1);
        },
      );

      test('then the app hears no note.', () async {
        expect(await notesHeard(page), isEmpty);
      });
    });
  });
}
