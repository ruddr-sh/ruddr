import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page_changes.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/chromium.dart';

// Captures of the outlines of what changed since you last looked, never one
// inside another (L54): a drawing whose list of states changed, a rule in
// it rewritten, compared as the app compares two versions, and outlined at
// the app's zoom, in headless Chromium, which runs the script as WebView2
// does.

/// A design page's drawing with its states and its rules, on its ground in
/// the system's theme, light or dark, as design pages follow it: in v1, or
/// in v2, a state added to its list and its second rule rewritten.
String drawingPage({required String states, required String secondRule}) =>
    '''
<!doctype html>
<html><head><meta charset="utf-8"><title>How it behaves</title>
<style>
body { margin: 0; padding: 24.3px 30.45px; font: 13px/1.45 sans-serif; background: #FFFFFF; color: #494B54; }
h3 { margin: 0 0 8px; font-size: 14px; color: #191A1E; }
section { width: 520px; }
ol { display: grid; gap: 6.3px; margin: 0; padding-left: 18px; }
@media (prefers-color-scheme: dark) {
  body { background: #0C0D0F; color: #ADAEB7; }
  h3 { color: #F4F4F6; }
}
</style></head>
<body><section id="drawing" data-states="$states"><h3>How it behaves</h3>
<ol>
<li>The strip keeps the agent's headline and how many things changed since you last read them.</li>
<li>$secondRule</li>
<li>In progress holds the features first, each over two lines, then the fixes, one line each.</li>
</ol></section></body></html>
''';

final v1 = drawingPage(
  states: 'rest focus',
  secondRule:
      'What changed is marked where it stands: a dot on its row, whose line '
      'says what changed.',
);

final v2 = drawingPage(
  states: 'rest focus hover',
  secondRule:
      'What changed is marked where it stands, outlined once, never inside '
      'another.',
);

/// What the captures hold of the page, in CSS pixels: its heading and its
/// rules.
const drawingClip = Rect.fromLTWH(0, 0, 600, 200);

/// [html] as the app's script renders it, for comparing versions.
Future<List<RenderedElement>> renderedOn(
  Chromium chromium,
  String html, {
  required bool dark,
}) async {
  final page = await chromium.show(html, dark: dark);
  final rendered = await page.evaluate('__ruddr.rendered()') as List<Object?>;
  await page.close();
  return [
    for (final element in rendered)
      RenderedElement.fromJson(element! as List<dynamic>),
  ];
}

/// Shows [v2] on [chromium] in [brightness], what changed since [v1]
/// outlined in the app's colour for it, as the app gives the page's layer
/// its theme.
Future<ChromiumPage> showChanged(
  Chromium chromium,
  Brightness brightness,
) async {
  final dark = brightness == Brightness.dark;
  final changes = changesOf(
    await renderedOn(chromium, v1, dark: dark),
    await renderedOn(chromium, v2, dark: dark),
  )!;
  final page = await chromium.show(v2, dark: dark);
  final accent = switch (brightness) {
    Brightness.light => Palette.light.accent,
    Brightness.dark => Palette.dark.accent,
  };
  final hex = (accent.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
  await page.evaluate('__ruddr.theme(${jsonEncode({'accent': '#$hex'})})');
  await page.evaluate(
    '__ruddr.layer(${jsonEncode({'changes': changes.outline})})',
  );
  await page.nextFrame();
  return page;
}

void main() {
  test(
    "Given a drawing in the light theme at the app's zoom, its list of states changed and a rule in it rewritten, "
    'when it is captured, '
    "then the capture is its part of the page at the zoom's pixels.",
    () async {
      final chromium = await Chromium.start(pixelRatio: Shell.zoom);
      addTearDown(chromium.close);
      final page = await showChanged(chromium, Brightness.light);

      final size = await capturePage(page, 'page-changes.light', drawingClip);

      expect(size, (drawingClip.size * Shell.zoom).round());
    },
  );

  test(
    "Given a drawing in the dark theme at the app's zoom, its list of states changed and a rule in it rewritten, "
    'when it is captured, '
    "then the capture is its part of the page at the zoom's pixels.",
    () async {
      final chromium = await Chromium.start(pixelRatio: Shell.zoom);
      addTearDown(chromium.close);
      final page = await showChanged(chromium, Brightness.dark);

      final size = await capturePage(page, 'page-changes.dark', drawingClip);

      expect(size, (drawingClip.size * Shell.zoom).round());
    },
  );
}

extension on Size {
  /// To whole pixels, the nearest.
  Size round() => Size(width.roundToDouble(), height.roundToDouble());
}
