import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page_changes.dart';

import '../support/chromium.dart';

// A Markdown page's blocks name their lines in its file (S408; docs.md,
// Build notes), which say where a block sits, never what it says: two
// versions compared as the app compares them, the page's own script run in
// headless Chromium, as WebView2 runs it, outline no block for its lines
// alone (the coordinator's ruling on S408).

/// A Markdown page as the server draws it, its heading, a paragraph and a
/// list of two items, each naming the lines [lines] gives it, by its
/// place, or none where [lines] is null.
String markdownPage({required List<String>? lines}) {
  String named(int at) => lines == null ? '' : ' data-lines="${lines[at]}"';
  return '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Decisions</title></head>
<body><main class="md">
<h1${named(0)}>Decisions</h1>
<p${named(1)}>A decision opens from its chat's card.</p>
<ul${named(2)}>
<li${named(3)}>Needs you is what blocks.</li>
<li${named(4)}>One side panel.</li>
</ul>
</main></body></html>
''';
}

/// [html] as the app's script renders it, for comparing versions.
Future<List<RenderedElement>> renderedOn(Chromium chromium, String html) async {
  final page = await chromium.show(html, dark: false);
  final rendered = await page.evaluate('__ruddr.rendered()') as List<Object?>;
  await page.close();
  return [
    for (final element in rendered)
      RenderedElement.fromJson(element! as List<dynamic>),
  ];
}

void main() {
  late Chromium chromium;

  setUpAll(() async {
    chromium = await Chromium.start(pixelRatio: 1);
  });

  tearDownAll(() => chromium.close());

  test(
    'Given a Markdown page whose blocks name lines 1-1, 3-4, 6-7, 6-6 and 7-7, and its next version with the same words, a line added at its top, its blocks naming 2-2, 4-5, 7-8, 7-7 and 8-8, '
    'when the two versions are compared, '
    'then nothing is outlined.',
    () async {
      final older = await renderedOn(
        chromium,
        markdownPage(lines: ['1-1', '3-4', '6-7', '6-6', '7-7']),
      );
      final newer = await renderedOn(
        chromium,
        markdownPage(lines: ['2-2', '4-5', '7-8', '7-7', '8-8']),
      );

      final changes = changesOf(older, newer)!;

      expect(changes.outline, isEmpty);
    },
  );

  test(
    'Given a Markdown page drawn before its blocks named their lines, and its next version with the same words, its blocks naming 1-1, 3-4, 6-7, 6-6 and 7-7, '
    'when the two versions are compared, '
    'then nothing is outlined.',
    () async {
      final older = await renderedOn(chromium, markdownPage(lines: null));
      final newer = await renderedOn(
        chromium,
        markdownPage(lines: ['1-1', '3-4', '6-7', '6-6', '7-7']),
      );

      final changes = changesOf(older, newer)!;

      expect(changes.outline, isEmpty);
    },
  );
}
