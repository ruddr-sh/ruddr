import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/shell/page_script.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/chromium.dart';

// Captures of the outline the app's script draws on an agent's page around
// what's under the pointer, with Note on (A49), once the pointer rests there
// (A51), in the ring's grey at half strength (L54): at the app's zoom, in
// headless Chromium, which runs the script as WebView2 does.

/// A design page's rules, on its ground in the system's theme, light or
/// dark, as design pages follow it.
const rulesPage = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>How it behaves</title>
<style>
body { margin: 0; padding: 24.3px 30.45px; font: 13px/1.45 sans-serif; background: #FFFFFF; color: #494B54; }
h3 { margin: 0 0 8px; font-size: 14px; color: #191A1E; }
ol { display: grid; gap: 6.3px; width: 480px; margin: 0; padding-left: 18px; }
@media (prefers-color-scheme: dark) {
  body { background: #0C0D0F; color: #ADAEB7; }
  h3 { color: #F4F4F6; }
}
</style></head>
<body><h3>How it behaves</h3>
<ol id="rules">
<li>The strip keeps the agent's headline and how many things changed since you last read them.</li>
<li>What changed is marked where it stands: a dot on its row, whose line says what changed.</li>
<li>In progress holds the features first, each over two lines, then the fixes, one line each.</li>
</ol></body></html>
''';

/// What the captures hold of the page, in CSS pixels: its heading and its
/// rules.
const rulesClip = Rect.fromLTWH(0, 0, 600, 200);

/// Shows [rulesPage] on [chromium] in [brightness], the outline in the
/// app's colour for it as the app gives the page's layer its theme, with
/// Note on and the pointer resting on the second rule.
Future<ChromiumPage> showHovered(
  Chromium chromium,
  Brightness brightness,
) async {
  final page = await chromium.show(
    rulesPage,
    dark: brightness == Brightness.dark,
    holdTimers: true,
  );
  final ink3 = switch (brightness) {
    Brightness.light => Palette.light.ink3,
    Brightness.dark => Palette.dark.ink3,
  };
  final hex = (ink3.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
  await page.evaluate('__ruddr.theme(${jsonEncode({'ink3': '#$hex'})})');
  await page.evaluate('__ruddr.noting(true)');
  await page.movePointer(
    (await page.rectOf('#rules > li:nth-child(2)')).center,
  );
  await page.nextFrame();
  await page.elapse(hoverRest);
  return page;
}

void main() {
  test(
    "Given a page's rules in the light theme at the app's zoom, with Note on and the pointer over the second, "
    'when the rules are captured, '
    "then the capture is their part of the page at the zoom's pixels.",
    () async {
      final chromium = await Chromium.start(pixelRatio: Shell.zoom);
      addTearDown(chromium.close);
      final page = await showHovered(chromium, Brightness.light);

      final size = await capturePage(page, 'page-hover.light', rulesClip);

      expect(size, (rulesClip.size * Shell.zoom).round());
    },
  );

  test(
    "Given a page's rules in the dark theme at the app's zoom, with Note on and the pointer over the second, "
    'when the rules are captured, '
    "then the capture is their part of the page at the zoom's pixels.",
    () async {
      final chromium = await Chromium.start(pixelRatio: Shell.zoom);
      addTearDown(chromium.close);
      final page = await showHovered(chromium, Brightness.dark);

      final size = await capturePage(page, 'page-hover.dark', rulesClip);

      expect(size, (rulesClip.size * Shell.zoom).round());
    },
  );
}

extension on Size {
  /// To whole pixels, the nearest.
  Size round() => Size(width.roundToDouble(), height.roundToDouble());
}
