import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../shell/page_ring_test.dart' show ringOn, ringSettles;
import '../support/chromium.dart';
import 'page_hover_test.dart' show rulesClip, rulesPage;

// Captures of a moment's ring, as a pick takes a page to an option's state
// and the app's script rings what it changes (asks/p1 n3): 2 px in the
// accent, as design page 29 draws it (L361), at the app's zoom, in
// headless Chromium, which runs the script as WebView2 does.

/// Shows [rulesPage] on [chromium] in [brightness], the layer in the app's
/// accent for it, the app's moment 1 ringing the second rule, faded in.
Future<ChromiumPage> showMoment(
  Chromium chromium,
  Brightness brightness,
) async {
  final page = await chromium.show(
    rulesPage,
    dark: brightness == Brightness.dark,
  );
  final accent = switch (brightness) {
    Brightness.light => Palette.light.accent,
    Brightness.dark => Palette.dark.accent,
  };
  final hex = (accent.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
  await page.evaluate('__ruddr.theme(${jsonEncode({'accent': '#$hex'})})');
  await ringOn(page, '#rules > li:nth-child(2)', moment: 1);
  await ringSettles(page);
  return page;
}

void main() {
  test(
    "Given a page's rules in the light theme at the app's zoom, the app's moment 1 ringing the second, faded in, "
    'when the rules are captured, '
    "then the capture is their part of the page at the zoom's pixels.",
    () async {
      final chromium = await Chromium.start(pixelRatio: Shell.zoom);
      addTearDown(chromium.close);
      final page = await showMoment(chromium, Brightness.light);

      final size = await capturePage(page, 'l361/ring-moment.light', rulesClip);

      expect(size, (rulesClip.size * Shell.zoom).round());
    },
  );

  test(
    "Given a page's rules in the dark theme at the app's zoom, the app's moment 1 ringing the second, faded in, "
    'when the rules are captured, '
    "then the capture is their part of the page at the zoom's pixels.",
    () async {
      final chromium = await Chromium.start(pixelRatio: Shell.zoom);
      addTearDown(chromium.close);
      final page = await showMoment(chromium, Brightness.dark);

      final size = await capturePage(page, 'l361/ring-moment.dark', rulesClip);

      expect(size, (rulesClip.size * Shell.zoom).round());
    },
  );
}

extension on Size {
  /// To whole pixels, the nearest.
  Size round() => Size(width.roundToDouble(), height.roundToDouble());
}
