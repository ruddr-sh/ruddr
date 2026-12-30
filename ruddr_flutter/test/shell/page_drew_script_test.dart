import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import '../support/chromium.dart';
import 'page_places_script_test.dart'
    show atRest, forgetTold, putLayer, scrollFrames;

// What the app's script tells of a page's scroll in headless Chromium (A746):
// once it's at rest, how long each frame of your own scroll stood, and nothing
// of the app's or the page's own; and that it asks for no frame to know.

/// A page that scrolls 20 px down, [moves] times, one every [apart] of its
/// frames, as a finger first moves on it, its script held for [heldMs] after the
/// fifth; then, in the frame after the last, does [then].
String _movedByFinger({
  required int moves,
  int apart = 1,
  int heldMs = 0,
  String then = '',
}) =>
    """
<!doctype html>
<html><head><meta charset="utf-8"><title>A rule</title>
<style>
html { touch-action: none; }
body { margin: 0; }
#rule { height: 6000px; }
#end { margin: 0; height: 20px; }
</style></head>
<body><div id="rule"></div><p id="end">Ask us.</p><script>
addEventListener('touchmove', () => {
  let frame = 0;
  const step = () => {
    if (frame === ${(moves - 1) * apart + 1}) { $then; return; }
    if (frame === 4) setTimeout(() => {
      const from = performance.now();
      while (performance.now() - from < $heldMs);
    }, 0);
    if (frame++ % $apart === 0) scrollBy(0, 20);
    requestAnimationFrame(step);
  };
  requestAnimationFrame(step);
}, { once: true });
</script></body></html>
""";

/// Moves a finger up [page], and waits until it stands [down] at least.
Future<void> _byFinger(ChromiumPage page, {required int down}) async {
  await page.fingerDown(const Offset(400, 300));
  await page.fingerMoves(const Offset(400, 260));
  await page.until('scrollY >= $down', what: 'the finger to scroll it');
}

/// Has [page] draw 30 frames more, well past its rest.
Future<void> _wellAtRest(ChromiumPage page) => page.evaluate("""
new Promise((done) => {
  let left = 30;
  const step = () => (--left > 0 ? requestAnimationFrame(step) : done(true));
  requestAnimationFrame(step);
})""");

/// How many frames each of your scrolls had that [page] told, in their order.
Future<List<int>> _drew(ChromiumPage page) async => [
  for (final word in await page.sent('ruddrDrew'))
    if (word case {'stood': final Map<String, Object?> stood})
      stood.values.fold(0, (sum, frames) => sum + (frames! as num).toInt()),
];

/// The longest any of those frames stood, in milliseconds.
Future<int> _longest(ChromiumPage page) async => [
  for (final word in await page.sent('ruddrDrew'))
    if (word case {'stood': final Map<String, Object?> stood})
      for (final long in stood.keys) int.parse(long),
].reduce(math.max);

/// Has a page count, from here on, how many frames it's asked for.
const _countsFrames =
    'const asks = requestAnimationFrame; window.__asked = 0; '
    'window.requestAnimationFrame = (f) => { __asked++; return asks(f); }';

/// Waits until [met], an expression of [page]'s, holds, by its timers:
/// [ChromiumPage.until] asks for frames.
Future<void> _untilByTimer(ChromiumPage page, String met) => page.evaluate(
  'new Promise((done) => { const look = () => { ($met) ? done(true) : setTimeout(look, 10); }; look(); })',
);

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

  /// Shows [html] with your note and a question on its rule, whose places the
  /// app [follows], or nothing does; its timers held with [holdTimers], until a
  /// test passes their time.
  Future<ChromiumPage> show(
    String html, {
    bool follows = false,
    bool holdTimers = false,
  }) async {
    final page = await chromium.show(
      html,
      bridged: true,
      holdTimers: holdTimers,
    );
    addTearDown(page.close);
    await putLayer(page, follows: follows);
    await atRest(page);
    await forgetTold(page);
    return page;
  }

  test('Given a page that a finger moves at each of ten frames, '
      'when it has come to rest, '
      'then it tells one scroll, of ten frames.', () async {
    final page = await show(_movedByFinger(moves: 10));

    await _byFinger(page, down: 200);
    await _wellAtRest(page);

    expect(await _drew(page), [10]);
  });

  test(
    'Given a page that a finger moves ten times, at one frame of every three, '
    'when it has come to rest, '
    'then it tells one scroll, of the ten frames that moved it.',
    () async {
      final page = await show(_movedByFinger(moves: 10, apart: 3));

      await _byFinger(page, down: 200);
      await _wellAtRest(page);

      expect(await _drew(page), [10]);
    },
  );

  test('Given a page that a finger moves once, in one frame, '
      'when it has come to rest, '
      'then it tells one scroll, of one frame.', () async {
    final page = await show(_movedByFinger(moves: 1));

    await _byFinger(page, down: 20);
    await _wellAtRest(page);

    expect(await _drew(page), [1]);
  });

  test(
    'Given a page that a finger moves at each of ten frames, and that the app takes to its end at the next, '
    'when it has come to rest there, '
    "then it tells one scroll, of the nine frames before the app's.",
    () async {
      final page = await show(
        _movedByFinger(moves: 10, then: "__ruddr.go('', '#end', '', 0)"),
      );

      await _byFinger(page, down: 1000);
      await _wellAtRest(page);

      expect(await _drew(page), [9]);
    },
  );

  test('Given a page at rest, '
      "when a touchpad's fingers over the app's margin move it at each of ten frames, and it comes to rest, "
      'then it tells one scroll, of ten frames.', () async {
    final page = await show(_movedByFinger(moves: 1));

    await page.evaluate("""new Promise((done) => {
        let left = 10;
        const step = () => {
          __ruddr.pan(400, 300, 0, 20);
          --left > 0 ? requestAnimationFrame(step) : done(true);
        };
        requestAnimationFrame(step);
      })""");
    await _wellAtRest(page);

    expect(await _drew(page), [10]);
  });

  test('Given a page that a finger scrolled and that came to rest, '
      'when it scrolls by itself over ten frames, '
      'then it tells no scroll.', () async {
    final page = await show(_movedByFinger(moves: 10));
    await _byFinger(page, down: 200);
    await _wellAtRest(page);
    await forgetTold(page);

    await scrollFrames(page, 10);
    await _wellAtRest(page);

    expect(await page.sent('ruddrDrew'), isEmpty);
  });

  test(
    'Given a page whose notes the app follows, that a finger moves at each of ten frames, '
    'when it has come to rest, '
    'then it tells one scroll, of ten frames.',
    () async {
      final page = await show(_movedByFinger(moves: 10), follows: true);

      await _byFinger(page, down: 200);
      await _wellAtRest(page);

      expect(await _drew(page), [10]);
    },
  );

  test(
    'Given a page that a finger moves at each of ten frames, its script held for 300 ms after the fifth, '
    'when it has come to rest, '
    'then it tells one scroll, of ten frames, one of which stood for long.',
    () async {
      final page = await show(_movedByFinger(moves: 10, heldMs: 300));

      await _byFinger(page, down: 200);
      await _wellAtRest(page);

      expect(await _drew(page), [10]);
      expect(await _longest(page), greaterThan(150));
    },
  );

  test(
    "Given a page that a touchpad's fingers over the app's margin moved once, its last frame drawn, not told yet, "
    'when they move it once more, and the time it waits for passes before the browser tells it that it scrolled, '
    'then it tells both scrolls, of one frame each.',
    () async {
      final page = await show(_movedByFinger(moves: 1), holdTimers: true);
      await page.evaluate('__ruddr.pan(400, 300, 0, 20), true');
      await _wellAtRest(page);

      await page.evaluate(
        '__ruddr.pan(400, 300, 0, 20), __elapseHeldTimers(150), true',
      );
      await _wellAtRest(page);
      await page.elapse(const Duration(milliseconds: 150));

      expect(await _drew(page), [1, 1]);
    },
  );

  test(
    'Given a page that a finger moved at each of ten frames, '
    'when it comes to rest and tells it, '
    'then it asked for one frame after the last, the one at which it rests.',
    () async {
      final page = await show(_movedByFinger(moves: 10, then: _countsFrames));

      await _byFinger(page, down: 200);
      await _untilByTimer(
        page,
        "__sent.some(([name]) => name === 'ruddrDrew')",
      );

      expect(await page.evaluate('__asked'), 1);
    },
  );

  test('Given a page at its top, '
      'when the wheel turns up over it, '
      'then it asks for no frame.', () async {
    final page = await show(_movedByFinger(moves: 1));
    await page.evaluate(
      "(() => { $_countsFrames; "
      "addEventListener('wheel', () => { window.__turned = true; }, { passive: true }); return true; })()",
    );

    await page.turnWheel(const Offset(400, 300), -100);
    await _untilByTimer(page, 'window.__turned');

    expect(await page.evaluate('__asked'), 0);
  });
}
