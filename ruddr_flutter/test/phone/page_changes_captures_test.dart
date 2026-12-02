import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page_changes.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../fidelity/page_change_outline_test.dart' show renderedOn;
import '../fidelity/pages_test.dart' show decodeStill;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/chromium.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Captures of a page on the phone outlining what changed since you last
// looked, with Seen in its app bar (L262), for the coordinator to hold to
// the pages' drawings, light and dark. Where the web view goes, the
// decisions page's v2 as headless Chromium draws it at the phone's width
// with the app's script, which outlines what changed since v1, as the
// phone's web view runs it.

/// [html] laid out at the phone's width, its sheet as wide as the screen
/// lets it, as a page drawn for both devices is.
String atPhoneWidth(String html) =>
    html.replaceFirst('width: 640px', 'max-width: 640px');

/// The decisions page's v2 at the phone's width, what changed since v1
/// outlined in [brightness]'s accent, as Chromium draws it.
Future<Uint8List> outlinedStill(Brightness brightness) async {
  final chromium = await Chromium.start(pixelRatio: 1);
  try {
    final dark = brightness == Brightness.dark;
    final v1 = atPhoneWidth(PagesPage.v1Html);
    final v2 = atPhoneWidth(PagesPage.v2Html);
    final changes = changesOf(
      await renderedOn(chromium, v1, dark: dark),
      await renderedOn(chromium, v2, dark: dark),
    )!;
    final page = await chromium.show(v2, dark: dark, size: phoneDrawing);
    final accent = switch (brightness) {
      Brightness.light => Palette.light.accent,
      Brightness.dark => Palette.dark.accent,
    };
    final hex = (accent.toARGB32() & 0xFFFFFF)
        .toRadixString(16)
        .padLeft(6, '0');
    await page.evaluate('__ruddr.theme(${jsonEncode({'accent': '#$hex'})})');
    await page.evaluate(
      '__ruddr.layer(${jsonEncode({'changes': changes.outline})})',
    );
    await page.nextFrame();
    return await page.pixels(Offset.zero & phoneDrawing);
  } finally {
    await chromium.close();
  }
}

/// The page at v2 on the phone in [brightness], seen at v1, opened from
/// its card, its web view drawing what changed outlined
/// ([outlinedStill]).
Future<void> openChanged(WidgetTester tester, Brightness brightness) async {
  final still = (await tester.runAsync(() => outlinedStill(brightness)))!;
  setSystemBrightness(tester, brightness);
  await startPhoneWithPage(
    tester,
    PagesPage.backend(
      row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 1),
      view: PagesPage.v2,
    ),
    FakePageWeb()..still = still,
  );
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await decodeStill(tester);
}

void main() {
  testWidgets(
    'Given the page at v2 on the phone, seen at v1, its changes outlined, in the light theme, '
    'when it opens from its card and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await openChanged(tester, Brightness.light);

      final size = await captureWindow(tester, 'page-changes-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the page at v2 on the phone, seen at v1, its changes outlined, in the dark theme, '
    'when it opens from its card and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await openChanged(tester, Brightness.dark);

      final size = await captureWindow(tester, 'page-changes-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
