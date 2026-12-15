import 'dart:ui';

import 'chromium.dart';

// The outline the app's script draws on a page around what's under the
// pointer (decisions.md, *Hovering to note*), as headless Chromium has it.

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

/// Moves the pointer to [at], and keeps it there for [time] of the page's
/// held timers.
Future<void> restPointer(ChromiumPage page, Offset at, Duration time) async {
  await page.movePointer(at);
  await page.nextFrame();
  await page.elapse(time);
}
