import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/page_kit.dart' show kitTokens;
import 'package:ruddr_flutter/src/model/page_changes.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/chromium.dart';

// Captures of a Markdown page's body as you edit it where you read it
// (A268), for the coordinator to hold beside design page 73's #doc-b and
// #doc-d with page-edit.doc-b and doc-d, whose stand-in page draws no body:
// its list's first item open as its Markdown, its marks muted, and v2 saved
// with that item outlined, as the page's own script draws them in headless
// Chromium, which runs it as WebView2 does, at 100%, as a page is shown
// (pages.md, *Always at 100%*).

/// Design pages' Markdown page, docs/features/decisions.md, as the server
/// draws it (S408), its blocks naming their lines, in the kit's tokens and
/// the look the server gives a Markdown page's heading, paragraph and list
/// (markdown_page.dart's `markdownPageStyle`), its list's first item's
/// words after its bold ones [firstItem].
String decisionsPage({required String firstItem}) =>
    '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Decisions</title>
<style>
${kitTokens}html, body { margin: 0; background: var(--page); }
.md { box-sizing: border-box; max-width: 760px; margin: 0 auto; padding: 26px 28px 48px;
      font: 14.5px/1.6 var(--font-ui); color: var(--ink-2); overflow-wrap: break-word; }
.md h1 { margin: 0 0 14px; font-size: 24px; line-height: 1.25; font-weight: 600; letter-spacing: -.01em; color: var(--ink); }
.md :is(p, ul) { margin: 0 0 12px; }
.md ul { padding-left: 20px; list-style: disc; }
.md li::marker { color: var(--ink-3); }
.md li { margin: 0 0 8px; }
.md :is(strong, b) { font-weight: 600; color: var(--ink); pointer-events: none; }
</style></head>
<body><main class="md">
<h1 data-lines="1-1">Decisions</h1>
<p data-lines="3-3">A decision opens from its chat's card.</p>
<ul data-lines="5-6">
<li data-lines="5-5"><strong>The card opens the decision</strong>$firstItem</li>
<li data-lines="6-6"><strong>Needs you is what blocks</strong>: waiting decisions sit there.</li>
</ul>
</main></body></html>
''';

final v1 = decisionsPage(firstItem: ": a decision opens from its chat's card.");
final v2 = decisionsPage(
  firstItem:
      ": a decision opens from its chat's card, or from its row in Needs you.",
);

/// The list's first item's Markdown, as the app opens it, with your words.
const yourItem =
    "- **The card opens the decision**: a decision opens from its chat's "
    'card, or from its row in Needs you.';

/// [yourItem] as the composer styles it: its marks muted, its words bold.
const yourItemMarks = [
  [2, 4, 'm'],
  [4, 31, 'b'],
  [31, 33, 'm'],
];

/// The page as design page 73 shows it in the panel given the window, its
/// threads beside it, in CSS pixels.
const pageSize = Size(904, 723);

/// What the captures hold: the whole page.
final pageClip = Offset.zero & pageSize;

/// The app's colours for the page in [brightness], as the app gives its
/// layer its theme: its accent.
Map<String, String> colorsOf(Brightness brightness) {
  final accent = switch (brightness) {
    Brightness.light => Palette.light.accent,
    Brightness.dark => Palette.dark.accent,
  };
  final hex = (accent.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
  return {'accent': '#$hex'};
}

/// v1 shown on [chromium] in [brightness], in Edit, its list's first item
/// clicked and opened as its Markdown with your words, as the app opens
/// it; and where the item stood before it opened.
Future<(ChromiumPage, Rect)> showOpen(
  Chromium chromium,
  Brightness brightness,
) async {
  final page = await chromium.show(
    v1,
    dark: brightness == Brightness.dark,
    size: pageSize,
    bridged: true,
  );
  await page.evaluate('__ruddr.theme(${jsonEncode(colorsOf(brightness))})');
  await page.evaluate('__ruddr.edit(true, true)');
  final stood = await page.rectOf('li');
  await page.click(stood.center);
  await page.evaluate(
    '__ruddr.open("5-5", ${jsonEncode(yourItem)}, '
    '${jsonEncode(yourItemMarks)})',
  );
  await page.nextFrame();
  return (page, stood);
}

/// [html] as the app's script renders it, for comparing versions.
Future<List<RenderedElement>> renderedOn(
  Chromium chromium,
  String html, {
  required bool dark,
}) async {
  final page = await chromium.show(html, dark: dark, size: pageSize);
  final rendered = await page.evaluate('__ruddr.rendered()') as List<Object?>;
  await page.close();
  return [
    for (final element in rendered)
      RenderedElement.fromJson(element! as List<dynamic>),
  ];
}

/// v2, saved from v1, shown on [chromium] in [brightness], what changed
/// since v1 outlined as the app outlines it; and what it outlined.
Future<(ChromiumPage, List<String>)> showSaved(
  Chromium chromium,
  Brightness brightness,
) async {
  final dark = brightness == Brightness.dark;
  final changes = changesOf(
    await renderedOn(chromium, v1, dark: dark),
    await renderedOn(chromium, v2, dark: dark),
  )!;
  final page = await chromium.show(v2, dark: dark, size: pageSize);
  await page.evaluate('__ruddr.theme(${jsonEncode(colorsOf(brightness))})');
  await page.evaluate(
    '__ruddr.layer(${jsonEncode({'changes': changes.outline})})',
  );
  await page.nextFrame();
  return (page, changes.outline);
}

void main() {
  late Chromium chromium;

  setUpAll(() async {
    chromium = await Chromium.start(pixelRatio: 1);
  });

  tearDownAll(() => chromium.close());

  test("Given Design pages' Markdown page in Edit in the light theme, "
      "when its list's first item is opened as its Markdown with your words and captured, "
      'then its words stand where the item stood.', () async {
    final (page, stood) = await showOpen(chromium, Brightness.light);

    await capturePage(page, 'page-edit.doc-b.body.light', pageClip);
    final open = await page.rectOf('li.ruddr-ed .ruddr-tx');
    await page.close();

    expect(open.topLeft, stood.topLeft);
  });

  test("Given Design pages' Markdown page in Edit in the dark theme, "
      "when its list's first item is opened as its Markdown with your words and captured, "
      'then its words stand where the item stood.', () async {
    final (page, stood) = await showOpen(chromium, Brightness.dark);

    await capturePage(page, 'page-edit.doc-b.body.dark', pageClip);
    final open = await page.rectOf('li.ruddr-ed .ruddr-tx');
    await page.close();

    expect(open.topLeft, stood.topLeft);
  });

  test(
    "Given Design pages' Markdown page saved as v2 in the light theme, its list's first item changed, "
    'when it shows with what changed since v1 outlined and is captured, '
    'then the first item alone is outlined.',
    () async {
      final (page, outline) = await showSaved(chromium, Brightness.light);

      await capturePage(page, 'page-edit.doc-d.body.light', pageClip);
      await page.close();

      expect(outline, ['html>body:2>main:1>ul:3>li:1']);
    },
  );

  test(
    "Given Design pages' Markdown page saved as v2 in the dark theme, its list's first item changed, "
    'when it shows with what changed since v1 outlined and is captured, '
    'then the first item alone is outlined.',
    () async {
      final (page, outline) = await showSaved(chromium, Brightness.dark);

      await capturePage(page, 'page-edit.doc-d.body.dark', pageClip);
      await page.close();

      expect(outline, ['html>body:2>main:1>ul:3>li:1']);
    },
  );
}
