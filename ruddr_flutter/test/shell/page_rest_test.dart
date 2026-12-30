import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../support/chromium.dart';

// A page you aren't touching stops drawing (A735): ten seconds after your last
// touch of it, what moves on it with no end stands still where it is, and your
// next touch has it go on from there. In headless Chromium, which runs the app's
// script as WebView2 and Android's web view do. The page's timers are held:
// time passes on them only as a test passes it; what moves, moves by the
// browser's own clock.

/// A page with a face that bobs for ever, a card that comes in once it's on, a
/// caret that blinks for ever once it's on, and a drawing whose own face bobs
/// only while the pointer is on it, as the kit's do; while it's scrolling, as
/// its script says, the face stands.
const bobbing = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>A face</title>
<style>
body { margin: 0; height: 3000px; }
div { width: 40px; height: 40px; }
@keyframes bob { from { transform: translateY(0); } to { transform: translateY(20px); } }
@keyframes blink { from { opacity: 0; } to { opacity: 1; } }
#face { animation: bob 1.4s ease-in-out infinite alternate; }
.scrolling #face { animation-play-state: paused; }
#card { opacity: 0; transition: opacity 300ms linear; }
#card.on { opacity: 1; }
#caret.on { animation: blink 900ms linear infinite; }
#drawing { width: 200px; height: 200px; }
#drawn { animation: bob 1.4s ease-in-out infinite alternate paused; }
#drawing:hover #drawn { animation-play-state: running; }
</style></head>
<body><div id="face"></div><div id="card"></div><div id="caret"></div>
<div id="drawing"><div id="drawn"></div></div></body></html>
''';

/// How long a page is left alone before it rests.
const tenSeconds = Duration(seconds: 10);

/// The least time the page's timers tell apart.
const moment = Duration(milliseconds: 1);

/// Whether what's at [selector] on [page] is drawn otherwise from one of the
/// next frames to another.
Future<bool> moves(ChromiumPage page, String selector) async {
  final drawn =
      await page.evaluate('''new Promise((done) => {
        const el = document.querySelector(${jsonEncode(selector)});
        const seen = [];
        const look = () => {
          const { transform, opacity } = getComputedStyle(el);
          seen.push(transform + ' ' + opacity);
          seen.length < 12 ? requestAnimationFrame(look) : done(seen);
        };
        requestAnimationFrame(look);
      })''')
          as List<Object?>;
  return drawn.toSet().length > 1;
}

/// How far the face's bob has gone, in milliseconds.
Future<double> goneOn(ChromiumPage page) async =>
    (await page.evaluate(
              "document.querySelector('#face').getAnimations()[0].currentTime",
            )
            as num)
        .toDouble();

/// Waits until nothing moves the card any more.
Future<void> cardStops(ChromiumPage page) => page.until(
  "document.querySelector('#card').getAnimations()"
  ".every((each) => each.playState !== 'running' || !each.playbackRate)",
  what: 'the card to stand',
);

/// How much of the card shows, 1 for all of it, as the page draws it.
Future<Object?> cardShows(ChromiumPage page) =>
    page.evaluate("getComputedStyle(document.querySelector('#card')).opacity");

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

  group('Given a page with a face that bobs for ever, just opened,', () {
    late ChromiumPage page;

    setUp(() async => page = await chromium.show(bobbing, holdTimers: true));

    tearDown(() => page.close());

    test('when ten seconds but a moment pass, '
        'then the face bobs.', () async {
      await page.elapse(tenSeconds - moment);

      expect(await moves(page, '#face'), isTrue);
    });

    test('when ten seconds pass with no touch of it, '
        'then the face stands still.', () async {
      await page.elapse(tenSeconds);

      expect(await moves(page, '#face'), isFalse);
    });

    test('when the pointer moves over it a moment before ten seconds pass, '
        'then the face still bobs once they have.', () async {
      await page.elapse(tenSeconds - moment);
      await page.movePointer(const Offset(300, 200));
      await page.elapse(moment);

      expect(await moves(page, '#face'), isTrue);
    });

    test('when a card begins to come in at nine seconds, and the tenth passes, '
        'then it comes in whole.', () async {
      await page.elapse(const Duration(seconds: 9));
      // In one turn of the page's script, so the card is on its way in, at its
      // very start by the browser's clock, as the tenth passes.
      await page.evaluate('''(() => {
        const card = document.querySelector('#card');
        card.className = 'on';
        card.getAnimations();
        return __elapseHeldTimers(1000);
      })()''');
      await cardStops(page);

      expect(await cardShows(page), '1');
    });
  });

  group('Given a page with a face that bobs for ever, at rest,', () {
    late ChromiumPage page;

    setUp(() async {
      page = await chromium.show(bobbing, holdTimers: true);
      await page.elapse(tenSeconds);
    });

    tearDown(() => page.close());

    test('when the pointer moves over it, '
        'then the face goes on from where it stood.', () async {
      final stood = await goneOn(page);
      await page.evaluate('''(() => {
        const face = document.querySelector('#face');
        addEventListener('pointermove', () => {
          window.wentOnFrom = face.getAnimations()[0].currentTime;
        }, { once: true, capture: true });
        return true;
      })()''');

      await page.movePointer(const Offset(300, 200));
      await page.nextFrame();

      expect(await page.evaluate('wentOnFrom'), closeTo(stood, 1));
    });

    test('when the pointer moves over it, '
        'then the face bobs again.', () async {
      await page.movePointer(const Offset(300, 200));
      await page.nextFrame();

      expect(await moves(page, '#face'), isTrue);
    });

    test('when the wheel turns over it, '
        'then the face bobs again.', () async {
      await page.turnWheel(const Offset(300, 200), 40);
      await page.nextFrame();

      expect(await moves(page, '#face'), isTrue);
    });

    test('when a key is pressed in it, '
        'then the face bobs again.', () async {
      await page.pressLetter('a');
      await page.nextFrame();

      expect(await moves(page, '#face'), isTrue);
    });

    test('when a finger comes down on it, '
        'then the face bobs again.', () async {
      await page.fingerDown(const Offset(300, 200));
      await page.nextFrame();

      expect(await moves(page, '#face'), isTrue);
    });

    test("when the wheel turns over the app's margin beside it, "
        'then the face bobs again.', () async {
      await page.evaluate('__ruddr.scrollDown(40, false)');
      await page.nextFrame();

      expect(await moves(page, '#face'), isTrue);
    });

    test('when the pointer moves over it, and ten seconds pass again, '
        'then the face stands still again.', () async {
      await page.movePointer(const Offset(300, 200));
      await page.elapse(tenSeconds);

      expect(await moves(page, '#face'), isFalse);
    });

    test('when a caret that blinks for ever comes, '
        'then the caret stands still.', () async {
      await page.evaluate("document.querySelector('#caret').className = 'on'");
      await page.nextFrame();

      expect(await moves(page, '#caret'), isFalse);
    });

    test('when its script animates the caret with no end, and a second passes, '
        'then the caret stands still.', () async {
      await page.evaluate('''(() => {
        document.querySelector('#caret').animate(
          [{ transform: 'none' }, { transform: 'translateX(50px)' }],
          { duration: 900, iterations: Infinity },
        );
        return true;
      })()''');
      await page.elapse(const Duration(seconds: 1));

      expect(await moves(page, '#caret'), isFalse);
    });

    test(
      'when its script plays an animation of its own on the caret with no end, and a second passes, '
      'then the caret stands still.',
      () async {
        await page.evaluate('''(() => {
          new Animation(
            new KeyframeEffect(
              document.querySelector('#caret'),
              [{ transform: 'none' }, { transform: 'translateX(50px)' }],
              { duration: 900, iterations: Infinity },
            ),
            document.timeline,
          ).play();
          return true;
        })()''');
        await page.elapse(const Duration(seconds: 1));

        expect(await moves(page, '#caret'), isFalse);
      },
    );

    test('when its script makes a turn of the wheel and a key, '
        'then the face stands still.', () async {
      await page.evaluate('''(() => {
        document.body.dispatchEvent(new WheelEvent('wheel', { bubbles: true }));
        document.body.dispatchEvent(new KeyboardEvent('keydown', { key: 'a', bubbles: true }));
        return true;
      })()''');
      await page.nextFrame();

      expect(await moves(page, '#face'), isFalse);
    });

    test('when a card comes in, '
        'then it comes in whole.', () async {
      await page.evaluate("document.querySelector('#card').className = 'on'");
      await cardStops(page);

      expect(await cardShows(page), '1');
    });
  });

  group(
    'Given a page with a face that bobs for ever, but stands while the page is scrolling, which it still was as it came to rest,',
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(bobbing, holdTimers: true);
        await page.evaluate("document.body.className = 'scrolling'");
        await page.elapse(tenSeconds);
      });

      tearDown(() => page.close());

      test('when its script says the scroll is over, '
          'then the face stands still.', () async {
        await page.evaluate("document.body.className = ''");
        await page.nextFrame();

        expect(await moves(page, '#face'), isFalse);
      });

      test(
        'when its script says the scroll is over, and the pointer moves over the page, '
        'then the face bobs again.',
        () async {
          await page.evaluate("document.body.className = ''");
          await page.movePointer(const Offset(300, 200));
          await page.nextFrame();

          expect(await moves(page, '#face'), isTrue);
        },
      );
    },
  );

  group(
    'Given a page whose drawing has a face that bobs while the pointer is on the drawing alone, the pointer on it, at rest,',
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(bobbing, holdTimers: true);
        await page.movePointer((await page.rectOf('#drawing')).center);
        await page.elapse(tenSeconds);
      });

      tearDown(() => page.close());

      test('when the pointer moves on the drawing, '
          'then its face bobs again.', () async {
        final drawing = await page.rectOf('#drawing');

        await page.movePointer(drawing.center + const Offset(10, 0));
        await page.nextFrame();

        expect(await moves(page, '#drawn'), isTrue);
      });

      test('when the pointer leaves the drawing for the page beside it, '
          'then its face stands still, as the page has it.', () async {
        final drawing = await page.rectOf('#drawing');

        await page.movePointer(drawing.centerRight + const Offset(100, 0));
        await page.nextFrame();

        expect(await moves(page, '#drawn'), isFalse);
      });
    },
  );

  group('Given two pages with a face that bobs for ever, both at rest,', () {
    late ChromiumPage page;
    late ChromiumPage other;

    setUp(() async {
      // Each in a browser of its own, as a tab behind another draws no frame.
      final beside = await Chromium.start(pixelRatio: 1);
      page = await chromium.show(bobbing, holdTimers: true);
      other = await beside.show(bobbing, holdTimers: true);
      await page.elapse(tenSeconds);
      await other.elapse(tenSeconds);
    });

    tearDown(() => page.close());

    test('when the pointer moves over one, '
        'then its face alone bobs again.', () async {
      await page.movePointer(const Offset(300, 200));
      await page.nextFrame();

      expect(
        (one: await moves(page, '#face'), other: await moves(other, '#face')),
        (one: true, other: false),
      );
    });
  });
}
