import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/chromium.dart';
import 'page_hover_test.dart'
    show
        closeToColour,
        cssColour,
        liesBetween,
        onWholeDevicePixels,
        standsAround,
        threeRules;

// The layer the app's script puts on an agent's page beside its margin
// (design page 9; L47), in headless Chromium, which runs the script as
// WebView2 does: the ring on what you have open, gliding from one element
// to the next as focus moves on, and a moment's ring, as an option's state
// takes it, fading in and out (asks/p1 n3); and no dot or marker on the
// page, but where each note's and question's element is, told to the app.

/// The ring on what you have open, as the page has it now: how many the
/// layer holds, whether it is the one [markRing] marked, where it is in CSS
/// pixels, its line's colour and width, when each of its moves under way, or
/// held, ends, in milliseconds from its start, and the page's device pixels a CSS
/// pixel.
typedef Ring = ({
  int count,
  bool marked,
  Rect rect,
  Color colour,
  double lineWidth,
  List<double> ends,
  double pixelRatio,
});

Future<Ring> ringOf(ChromiumPage page) async {
  final read =
      await page.evaluate('''(() => {
        const rings = Array.from(document.querySelector('ruddr-layer').shadowRoot.querySelectorAll('.ring'));
        const ring = rings[rings.length - 1];
        const r = ring.getBoundingClientRect();
        const s = getComputedStyle(ring);
        return {
          count: rings.length,
          marked: ring === window.markedRing,
          rect: [r.left, r.top, r.right, r.bottom],
          colour: s.borderTopColor,
          lineWidth: parseFloat(s.borderTopWidth),
          ends: ring.getAnimations().filter((a) => a.playState !== 'finished')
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
    colour: cssColour(read['colour']! as String),
    lineWidth: (read['lineWidth']! as num).toDouble(),
    ends: [
      for (final end in read['ends']! as List<Object?>)
        (end! as num).toDouble(),
    ],
    pixelRatio: (read['pixelRatio']! as num).toDouble(),
  );
}

/// The accent the app gives the page's layer, as the layer draws it.
Future<Color> layerAccent(ChromiumPage page) async => cssColour(
  await page.evaluate('''(() => {
        const layer = document.querySelector('ruddr-layer').shadowRoot;
        const probe = document.createElement('i');
        probe.style.color = 'var(--accent)';
        layer.appendChild(probe);
        const accent = getComputedStyle(probe).color;
        probe.remove();
        return accent;
      })()''')
      as String,
);

/// Puts the app's layer on the page with the ring on the element at
/// [selector], or none, a ring of the app's [moment] when given, and waits
/// for the frames that draw it. With [heldAt], its moves are held at that
/// fraction of their time as they begin, before any of it goes by: a move read
/// a call later can have ended on a busy PC.
Future<void> ringOn(
  ChromiumPage page,
  String? selector, {
  int? moment,
  double? heldAt,
}) async {
  final ring = selector == null
      ? null
      : {'path': selector, 'text': '', 'moment': moment};
  await page.evaluate(
    '__ruddr.layer(${jsonEncode({'ring': ring})}), ${heldAt == null ? true : _holdsRingAt(heldAt)}',
  );
  await page.nextFrame();
}

/// Whether the page shows the ring, faded out or not.
Future<bool> ringShows(ChromiumPage page) async =>
    await page.evaluate('''(() => {
      const ring = document.querySelector('ruddr-layer').shadowRoot.querySelector('.ring');
      return getComputedStyle(ring).display !== 'none';
    })()''')
        as bool;

/// How much of the ring shows now, from 0 to 1, as it fades.
Future<double> ringOpacity(ChromiumPage page) async => double.parse(
  await page.evaluate('''(() => {
        const ring = document.querySelector('ruddr-layer').shadowRoot.querySelector('.ring');
        return getComputedStyle(ring).opacity;
      })()''')
      as String,
);

/// Waits until the ring is gone from the page, as it does once a moment's
/// ring has faded out.
Future<void> ringGone(ChromiumPage page) => page.evaluate('''(() => {
      const ring = document.querySelector('ruddr-layer').shadowRoot.querySelector('.ring');
      const gone = () => getComputedStyle(ring).display === 'none';
      if (gone()) return true;
      return new Promise((done) => new MutationObserver((_, watch) => {
        if (!gone()) return;
        watch.disconnect();
        done(true);
      }).observe(ring, { attributes: true }));
    })()''');

/// Marks the ring the page has now, for [Ring.marked].
Future<void> markRing(ChromiumPage page) => page.evaluate(
  "window.markedRing = document.querySelector('ruddr-layer').shadowRoot.querySelector('.ring'); true",
);

/// Holds each of the ring's moves at [fraction] of its time.
Future<void> holdRingAt(ChromiumPage page, double fraction) =>
    page.evaluate(_holdsRingAt(fraction));

String _holdsRingAt(double fraction) =>
    '''(() => {
      const ring = document.querySelector('ruddr-layer').shadowRoot.querySelector('.ring');
      for (const move of ring.getAnimations()) {
        move.pause();
        move.currentTime = move.effect.getComputedTiming().activeDuration * $fraction;
      }
      return true;
    })()''';

/// Waits for each of the ring's moves to end.
Future<void> ringSettles(ChromiumPage page) => page.evaluate('''(() => {
      const ring = document.querySelector('ruddr-layer').shadowRoot.querySelector('.ring');
      return Promise.all(ring.getAnimations().map((move) => move.finished)).then(() => true);
    })()''');

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: Shell.zoom));

  group("Given a page at the app's zoom, its first rule ringed,", () {
    late ChromiumPage page;
    late Rect first;
    late Rect next;
    late Rect last;
    late Ring before;

    setUp(() async {
      page = await chromium.show(threeRules);
      first = await page.rectOf('#first');
      next = await page.rectOf('#next');
      last = await page.rectOf('#last');
      await ringOn(page, '#first');
      await markRing(page);
      before = await ringOf(page);
    });

    tearDown(() => page.close());

    group('when what you have open moves on to the next rule,', () {
      late Ring after;

      setUp(() async {
        await ringOn(page, '#next', heldAt: 0);
        after = await ringOf(page);
      });

      test('then the page has one ring, the one its first rule had.', () {
        expect((after.count, after.marked), (1, true));
      });

      test("then the ring's move takes motion's medium time.", () {
        expect(after.ends, isNotEmpty);
        expect(
          after.ends,
          everyElement(Motion.full.medium.inMilliseconds.toDouble()),
        );
      });
    });

    group(
      "when what you have open moves on to the next rule, halfway through the ring's move,",
      () {
        late Ring halfway;
        late Ring end;

        setUp(() async {
          await ringOn(page, '#next', heldAt: 0.5);
          halfway = await ringOf(page);
          await holdRingAt(page, 1);
          end = await ringOf(page);
        });

        test(
          'then the ring lies between where it stood and where it ends.',
          () {
            expect(halfway.rect, liesBetween(before.rect, end.rect));
          },
        );
      },
    );

    group(
      "when what you have open moves on to the next rule, and the ring's move ends,",
      () {
        late Ring settled;

        setUp(() async {
          await ringOn(page, '#next');
          await ringSettles(page);
          settled = await ringOf(page);
        });

        test(
          'then the ring stands around the next rule, each edge on a whole device pixel.',
          () {
            expect(settled.rect, standsAround(next, clearOf: first));
            expect(settled.rect, onWholeDevicePixels(settled.pixelRatio));
          },
        );
      },
    );

    group('when nothing is open, and then the last rule,', () {
      late Ring after;

      setUp(() async {
        await ringOn(page, null);
        await ringOn(page, '#last');
        after = await ringOf(page);
      });

      test('then the ring stands around the last rule at once.', () {
        expect(after.ends, isEmpty);
        expect(after.rect, standsAround(last, clearOf: next));
      });
    });

    test('when nothing is open, '
        'then the ring goes at once.', () async {
      await ringOn(page, null);

      expect(await ringShows(page), isFalse);
    });

    group(
      "when the app's moment 1 rings the first rule, as a pick takes the page to an option's state, and its fade in ends,",
      () {
        late Ring moment;
        late Color accent;

        setUp(() async {
          await ringOn(page, '#first', moment: 1);
          await ringSettles(page);
          moment = await ringOf(page);
          accent = await layerAccent(page);
        });

        test("then the ring's line is the layer's accent (asks/p1 n3).", () {
          expect(moment.colour, closeToColour(accent));
        });

        test(
          "then the ring's line is thicker than the ring on what you have open, still around the first rule (asks/p1 n3).",
          () {
            expect(moment.lineWidth, greaterThan(before.lineWidth));
            expect(moment.rect, standsAround(first, clearOf: next));
          },
        );
      },
    );

    test(
      "when the app's moment 1 rings the first rule, as a pick takes the page to an option's state, "
      "then the ring fades in anew, from nothing, over motion's short time.",
      () async {
        await ringOn(page, '#first', moment: 1, heldAt: 0);
        final ring = await ringOf(page);
        final opacity = await ringOpacity(page);

        expect(ring.ends, [Motion.full.short.inMilliseconds.toDouble()]);
        expect(opacity, lessThan(1));
      },
    );
  });

  group("Given a page at the app's zoom,", () {
    late ChromiumPage page;

    setUp(() async => page = await chromium.show(threeRules));

    tearDown(() => page.close());

    test("when the app's moment 1 rings its first rule, "
        "then the ring fades in over motion's short time.", () async {
      await ringOn(page, '#first', moment: 1, heldAt: 0);
      final ring = await ringOf(page);

      expect(ring.ends, [Motion.full.short.inMilliseconds.toDouble()]);
    });
  });

  group(
    "Given a page at the app's zoom, the app's moment 1 ringing its first rule, faded in,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(threeRules);
        await ringOn(page, '#first', moment: 1);
        await ringSettles(page);
      });

      tearDown(() => page.close());

      test(
        "when the app's moment 2 rings the first rule, "
        "then the ring fades in anew, from nothing, over motion's short time.",
        () async {
          await ringOn(page, '#first', moment: 2, heldAt: 0);
          final ring = await ringOf(page);
          final opacity = await ringOpacity(page);

          expect(ring.ends, [Motion.full.short.inMilliseconds.toDouble()]);
          expect(opacity, lessThan(1));
        },
      );

      test(
        'when the ring goes, '
        "then it fades out over motion's short time, still on the page meanwhile.",
        () async {
          await ringOn(page, null);
          final ring = await ringOf(page);
          final shows = await ringShows(page);

          expect(ring.ends, [Motion.full.short.inMilliseconds.toDouble()]);
          expect(shows, isTrue);
        },
      );

      test('when the ring goes and its fade out ends, '
          'then the page shows no ring.', () async {
        await ringOn(page, null);
        await ringGone(page);

        expect(await ringShows(page), isFalse);
      });
    },
  );

  test(
    "Given reduced motion, a page at the app's zoom, its first rule ringed, "
    "when the app's moment 1 rings the next rule, "
    'then the ring stands whole around it at once, with no glide or fade.',
    () async {
      final page = await chromium.show(threeRules, reducedMotion: true);
      addTearDown(page.close);
      await ringOn(page, '#first');

      await ringOn(page, '#next', moment: 1);
      final ring = await ringOf(page);
      final opacity = await ringOpacity(page);

      expect(ring.ends, isEmpty);
      expect(opacity, 1);
    },
  );

  group(
    "Given a page at the app's zoom, telling the app what it tells, your notes on its first rule and its last, and a question on the next,",
    () {
      late ChromiumPage page;
      late Rect first;
      late Rect next;
      late Rect last;

      setUp(() async {
        page = await chromium.show(threeRules);
        first = await page.rectOf('#first');
        next = await page.rectOf('#next');
        last = await page.rectOf('#last');
        await page.evaluate('''(() => {
          window.told = [];
          window.flutter_inappwebview = {
            callHandler: (name, data) => window.told.push([name, data]),
          };
          return true;
        })()''');
      });

      tearDown(() => page.close());

      group('when the layer is put on the page, their cards beside it,', () {
        late Map<String, Object?> found;
        late int boxes;
        late Map<String, Object?> places;

        setUp(() async {
          found =
              await page.evaluate(
                    '__ruddr.layer(${jsonEncode({
                      'notes': [
                        {'id': 'n1', 'path': '#first', 'text': ''},
                        {'id': 'n2', 'path': '#last', 'text': ''},
                      ],
                      'questions': [
                        {'id': '9', 'on': '#next'},
                      ],
                      'follows': true,
                    })})',
                  )
                  as Map<String, Object?>;
          await page.nextFrame();
          boxes =
              await page.evaluate(
                    "document.querySelector('ruddr-layer').shadowRoot.querySelectorAll('div').length",
                  )
                  as int;
          places =
              await page.evaluate('''(() => {
                const told = window.told.filter(([name]) => name === 'ruddrPlaces');
                return told[told.length - 1][1];
              })()''')
                  as Map<String, Object?>;
        });

        test('then the layer draws nothing on the page.', () {
          expect(boxes, 0);
        });

        test("then the page tells where each note's element and the "
            "question's is.", () {
          Rect rectOf(Object? json) {
            final [x, y, w, h] = [
              for (final value in json! as List<Object?>)
                (value! as num).toDouble(),
            ];
            return Rect.fromLTWH(x, y, w, h);
          }

          final notes = places['notes']! as Map<String, Object?>;
          final questions = places['questions']! as Map<String, Object?>;
          expect(
            [rectOf(notes['n1']), rectOf(notes['n2']), rectOf(questions['9'])],
            [rectsNear(first), rectsNear(last), rectsNear(next)],
          );
        });

        test("then it says what the question's element is called: its tag "
            'and its words.', () {
          final question =
              (found['questions']! as Map<String, Object?>)['9']!
                  as Map<String, Object?>;
          expect(
            (question['tag'], question['text']),
            (
              'li',
              "Try it opens that option in the App tab, at the bar's state, "
                  'screen and theme.',
            ),
          );
        });
      });
    },
  );

  group('Given a page far taller than its window, a rule halfway down it,', () {
    late ChromiumPage page;

    setUp(() async => page = await chromium.show(farRule));

    tearDown(() => page.close());

    test(
      'when the app takes it to the rule, the lower half of its window under '
      "the app's sheet, "
      'then the rule stands in the middle of the room above the sheet.',
      () async {
        await page.evaluate("__ruddr.go('', '#far', '', 0.5)");

        final rule = await page.rectOf('#far');
        final window = (await page.evaluate('innerHeight') as num).toDouble();
        expect(rule.center.dy, closeTo(window / 4, 1));
      },
    );

    test(
      'when it scrolls 300 px down, telling the app what it tells, '
      'then it tells the app how far down it stands, for the panel the chat area leaves to keep (A60).',
      () async {
        await page.evaluate('''(() => {
          window.told = [];
          window.flutter_inappwebview = {
            callHandler: (name, data) => window.told.push([name, data]),
          };
          scrollTo(0, 300);
          return true;
        })()''');
        await page.nextFrame();

        final stands = (await page.evaluate('scrollY') as num).toDouble();
        final told = await page.evaluate('''(() => {
          const told = window.told.filter(([name]) => name === 'ruddrDepth');
          return told.length ? told[told.length - 1][1].y : null;
        })()''');
        expect(stands, greaterThan(0));
        expect((told as num?)?.toDouble(), stands);
      },
    );

    test(
      'when it scrolls 300 px down beside the margin, telling the app what it tells, '
      "then it tells the app how tall it is, for the scrollbar beside the app's margin (L95).",
      () async {
        await page.evaluate('''(() => {
          __ruddr.layer({ follows: true });
          window.told = [];
          window.flutter_inappwebview = {
            callHandler: (name, data) => window.told.push([name, data]),
          };
          scrollTo(0, 300);
          return true;
        })()''');
        await page.nextFrame();

        final tall =
            (await page.evaluate('document.scrollingElement.scrollHeight')
                    as num)
                .toDouble();
        final told = await page.evaluate('''(() => {
          const told = window.told.filter(([name]) => name === 'ruddrPlaces');
          return told.length ? told[told.length - 1][1].height : null;
        })()''');
        expect(tall, greaterThan(0));
        expect((told as num?)?.toDouble(), tall);
      },
    );

    test(
      "when the app scrolls it 300 px down from its margin, as a touchpad's fingers move it, "
      'then it stands 300 px down at once.',
      () async {
        await page.evaluate('__ruddr.scrollDown(300, false)');

        expect((await page.evaluate('scrollY') as num).toDouble(), 300);
      },
    );

    test('when the app hides its scrollbar, '
        'then the page draws none.', () async {
      await page.evaluate('__ruddr.bar(false)');

      expect(
        await page.evaluate(
          'getComputedStyle(document.documentElement).scrollbarWidth',
        ),
        'none',
      );
    });

    test('when the app hides its scrollbar and shows it again, '
        'then the page draws its own as it did.', () async {
      final own = await page.evaluate(
        'getComputedStyle(document.documentElement).scrollbarWidth',
      );

      await page.evaluate('__ruddr.bar(false)');
      await page.evaluate('__ruddr.bar(true)');

      expect(
        await page.evaluate(
          'getComputedStyle(document.documentElement).scrollbarWidth',
        ),
        own,
      );
    });
  });
}

/// A page far taller than its window, with a rule halfway down it.
const farRule = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>A far rule</title>
<style>
body { margin: 0; font: 13px/1.45 sans-serif; }
.room { height: 2400px; }
#far { margin: 0; height: 20px; }
</style></head>
<body><div class="room"></div><p id="far">A settled decision shrinks to its question and Settled, staying a card.</p><div class="room"></div></body></html>
''';

/// Where [rect] is, to the tenth of a CSS pixel the script tells it in.
Matcher rectsNear(Rect rect) => predicate<Rect>(
  (told) => [
    (told.left, rect.left),
    (told.top, rect.top),
    (told.width, rect.width),
    (told.height, rect.height),
  ].every((pair) => (pair.$1 - pair.$2).abs() <= .05),
  'within a tenth of a pixel of $rect',
);
