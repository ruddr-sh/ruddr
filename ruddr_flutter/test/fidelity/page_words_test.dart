import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show pageLayerColors;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/chromium.dart';
import '../support/page_words.dart';

// Captures of the page's half of a note on words (design page 73, #words-b
// and #words-c): the words selected, the Note chip above them; and the
// words marked while their note is open. At the app's zoom, in headless
// Chromium, which runs the app's script as WebView2 does, the layer in the
// app's colours for the theme, the page as wide as page 73's beside its
// margin.

/// The words the captures select and mark, in "The card opens the
/// decision".
const words = "opens from its chat's card";

/// The page beside the margin, as page 73 draws it: as wide, and as tall
/// as the window under the page's bar.
const pageSize = Size(904, 724);

/// The part of the page the words' rules stand in, from its top.
const rulesClip = Rect.fromLTWH(0, 0, 904, 240);

/// Shows [markdownDependsOn] on [chromium] in [brightness], as wide as
/// page 73's, the layer in the app's colours for the theme, its motion
/// reduced, so that what comes in stands at once.
Future<ChromiumPage> showRules(Chromium chromium, Brightness brightness) async {
  final page = await chromium.show(
    markdownDependsOn,
    dark: brightness == Brightness.dark,
    size: pageSize,
    reducedMotion: true,
    bridged: true,
  );
  final palette = switch (brightness) {
    Brightness.light => Palette.light,
    Brightness.dark => Palette.dark,
  };
  await page.evaluate('__ruddr.theme(${jsonEncode(pageLayerColors(palette))})');
  return page;
}

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: Shell.zoom));

  tearDownAll(() => chromium.close());

  test(
    'Given a Markdown page\'s rules in the light theme at the app\'s zoom, "$words" selected in the first, '
    'when the rules are captured, '
    "then the capture is their part of the page at the zoom's pixels.",
    () async {
      final page = await showRules(chromium, Brightness.light);
      addTearDown(page.close);
      await selectByDrag(page, await page.rectOfWords(cardRule, words));

      final size = await capturePage(page, 'a270/words-b.light', rulesClip);

      expect(size, (rulesClip.size * Shell.zoom).round());
    },
  );

  test(
    'Given a Markdown page\'s rules in the dark theme at the app\'s zoom, "$words" selected in the first, '
    'when the rules are captured, '
    "then the capture is their part of the page at the zoom's pixels.",
    () async {
      final page = await showRules(chromium, Brightness.dark);
      addTearDown(page.close);
      await selectByDrag(page, await page.rectOfWords(cardRule, words));

      final size = await capturePage(page, 'a270/words-b.dark', rulesClip);

      expect(size, (rulesClip.size * Shell.zoom).round());
    },
  );

  test(
    'Given a Markdown page\'s rules in the light theme at the app\'s zoom, its note n1 on "$words" open, '
    'when the rules are captured, '
    "then the capture is their part of the page at the zoom's pixels.",
    () async {
      final page = await showRules(chromium, Brightness.light);
      addTearDown(page.close);
      await putLayer(page, noteOnWords);

      final size = await capturePage(page, 'a270/words-c.light', rulesClip);

      expect(size, (rulesClip.size * Shell.zoom).round());
    },
  );

  test(
    'Given a Markdown page\'s rules in the dark theme at the app\'s zoom, its note n1 on "$words" open, '
    'when the rules are captured, '
    "then the capture is their part of the page at the zoom's pixels.",
    () async {
      final page = await showRules(chromium, Brightness.dark);
      addTearDown(page.close);
      await putLayer(page, noteOnWords);

      final size = await capturePage(page, 'a270/words-c.dark', rulesClip);

      expect(size, (rulesClip.size * Shell.zoom).round());
    },
  );
}

extension on Size {
  /// To whole pixels, the nearest.
  Size round() => Size(width.roundToDouble(), height.roundToDouble());
}
