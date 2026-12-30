import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_script.dart' show hoverRest;

import '../support/chromium.dart';
import '../support/page_outline.dart';
import '../support/page_words.dart';
import 'page_hover_test.dart' show standsAround;
import 'page_ring_test.dart' show ringOf;

// Notes on a file's lines, as the app's script takes them on a Markdown
// file Files reads (A301; docs.md, *A Markdown file in Files*), run in
// headless Chromium, as WebView2 runs it: a note is on the block it's on,
// by its lines (S408); the Note chip notes the lines of each block the
// words you selected touch, and a Ctrl-click inside them its own block;
// the layer finds each note by its lines; and the app takes the page to a
// block by them, and rings it, or, for lines no block holds any more, the
// nearest block before them, above the phone's sheet too, which the page
// keeps room for under its end while it stands (A340).

/// threads.md as the server draws it, its blocks naming their lines: a
/// heading on line 1; paragraphs on lines 3 to 4 and on line 6; a list on
/// lines 8 to 10, whose second item, lines 9 to 10, holds an item of its
/// own on line 10; and a table on lines 12 to 14.
final threadsPage = markdownPage('''
<h2 data-lines="1-1">A chat's threads</h2>
<p data-lines="3-4">A thread starts from a message,
or from nothing.</p>
<p data-lines="6-6">The chat shows its line alone.</p>
<ul data-lines="8-10">
<li data-lines="8-8">One side panel.</li>
<li data-lines="9-10">The answer lands in the thread.
<ul><li data-lines="10-10">Its chip sits under the message.</li></ul></li>
</ul>
<table data-lines="12-14"><thead><tr><th>Door</th><th>Counts</th></tr></thead>
<tbody><tr><td>Threads</td><td>Waiting</td></tr></tbody></table>
''');

/// [threadsPage] with [paragraphs] paragraphs of no lines of its own
/// before its heading and as many after its table, so that its blocks
/// stand screens down, with screens below them.
String threadsPageAmid(int paragraphs) {
  final around = [
    for (var at = 0; at < paragraphs; at++) '<p>Around.</p>',
  ].join();
  return threadsPage
      .replaceFirst('<h2 ', '$around<h2 ')
      .replaceFirst('</table>', '</table>$around');
}

/// [threadsPage] with [paragraphs] paragraphs of no lines of its own
/// before its heading, so that its table, on lines 12 to 14, ends it
/// screens down.
String threadsPageAfter(int paragraphs) => threadsPage.replaceFirst(
  '<h2 ',
  '${[for (var at = 0; at < paragraphs; at++) '<p>Around.</p>'].join()}<h2 ',
);

/// [html], one of [threadsPage]'s, with its table, on lines 12 to 14,
/// deleted, as the file changed under a note on them.
String withoutTable(String html) =>
    html.replaceFirst(RegExp('<table.*</table>', dotAll: true), '');

/// The selectors of [threadsPage]'s first and second paragraphs, its
/// list's second item and the item that holds, and its table's first cell.
const firstParagraph = 'main > p:nth-of-type(1)';
const secondParagraph = 'main > p:nth-of-type(2)';
const secondItem = 'main > ul > li:nth-child(2)';
const nestedItem = 'li li';
const firstCell = 'td';

/// Each note the app was told of, as its lines and the tag of what it's
/// on, `12-14 table`, and whether it keeps words.
Future<List<String>> notesTold(ChromiumPage page) async => [
  for (final note in (await page.sent(
    'ruddrNote',
  )).cast<Map<String, Object?>>())
    '${note['lines']} ${note['tag']}${note['words'] == null ? '' : ' words'}',
];

/// Where the page last told the app each note of its layer is, by its id,
/// in CSS pixels, to a tenth.
Future<Map<String, Rect?>> placesTold(ChromiumPage page) async {
  final told = (await page.sent('ruddrPlaces')).last! as Map<String, Object?>;
  return {
    for (final MapEntry(:key, :value)
        in (told['notes']! as Map<String, Object?>).entries)
      key: switch (value) {
        [final num left, final num top, final num width, final num height] =>
          Rect.fromLTWH(
            left.toDouble(),
            top.toDouble(),
            width.toDouble(),
            height.toDouble(),
          ),
        _ => null,
      },
  };
}

/// [rect] to a tenth, as the page tells places: its left, top, width and
/// height.
Rect tenths(Rect rect) => Rect.fromLTWH(
  (rect.left * 10).round() / 10,
  (rect.top * 10).round() / 10,
  (rect.width * 10).round() / 10,
  (rect.height * 10).round() / 10,
);

/// Puts a layer on [page] holding a note on each of [notes]' lines, by
/// its id, as Files puts its threads, their cards beside it.
Future<void> putNotesOnLines(
  ChromiumPage page,
  Map<String, List<int>> notes,
) async {
  final spec = {
    'notes': [
      for (final MapEntry(:key, :value) in notes.entries)
        {'id': key, 'path': '', 'text': '', 'lines': value},
    ],
    'follows': true,
  };
  await page.evaluate('__ruddr.layer(${jsonEncode(spec)})');
  await page.nextFrame();
}

void main() {
  late Chromium chromium;

  setUpAll(() async {
    chromium = await Chromium.start(pixelRatio: 1);
  });

  /// [html] shown, its bridge ready, its notes on lines as Files has them;
  /// its timers held until a test lets them run, where it [holdTimers].
  Future<ChromiumPage> showOnLines(
    String html, {
    bool holdTimers = false,
  }) async {
    final page = await chromium.show(
      html,
      bridged: true,
      holdTimers: holdTimers,
    );
    await page.evaluate('__ruddr.onLines(true)');
    return page;
  }

  group("Given threads.md drawn, its notes on its lines, as Files' are,", () {
    late ChromiumPage page;

    setUp(() async {
      page = await showOnLines(threadsPage);
    });

    tearDown(() => page.close());

    test(
      'when a cell of its table is Ctrl-clicked, '
      'then the app is told a note on the table, its lines 12 to 14 (A301).',
      () async {
        final cell = await page.rectOf(firstCell);

        await page.click(cell.center, ctrl: true);
        await page.nextFrame();

        expect(await notesTold(page), ['12-14 table']);
      },
    );

    test(
      "when the item its list's second item holds is Ctrl-clicked, "
      'then the app is told a note on that item, its line 10 (A301).',
      () async {
        final item = await page.rectOfWords(nestedItem, 'Its chip');

        await page.click(item.center, ctrl: true);
        await page.nextFrame();

        expect(await notesTold(page), ['10-10 li']);
      },
    );

    test(
      'when words from its first paragraph to its second are selected and the Note chip is pressed, '
      'then the app is told a note on both paragraphs\' lines, 3 to 6, keeping no words (A301\'s answer 1).',
      () async {
        final from = await page.rectOfWords(firstParagraph, 'from a message');
        final to = await page.rectOfWords(secondParagraph, 'shows its line');
        await page.drag(from.centerLeft, to.centerRight);
        await page.nextFrame();

        await page.click((await chipRect(page))!.center);
        await page.nextFrame();

        expect(await notesTold(page), ['3-6 p']);
      },
    );

    test(
      'when words from its first paragraph to its second are selected and the second is Ctrl-clicked inside them, '
      "then the app is told a note on the second paragraph's own line, 6 (A301's answer 1).",
      () async {
        final from = await page.rectOfWords(firstParagraph, 'from a message');
        final to = await page.rectOfWords(secondParagraph, 'shows its line');
        await page.drag(from.centerLeft, to.centerRight);
        await page.nextFrame();

        await page.click(to.center, ctrl: true);
        await page.nextFrame();

        expect(await notesTold(page), ['6-6 p']);
      },
    );

    test(
      'when the layer is put with a note on line 9 and one on line 10, '
      "then the page tells each at its item: line 9's at the list's second item, line 10's at the item it holds (A301).",
      () async {
        final item = tenths(await page.rectOf(secondItem));
        final nested = tenths(await page.rectOf(nestedItem));

        await putNotesOnLines(page, {
          'thread:1': [9, 9],
          'thread:2': [10, 10],
        });

        expect(await placesTold(page), {'thread:1': item, 'thread:2': nested});
      },
    );

    test(
      'when the layer is put with a note on lines 2 to 3, its first line blank, '
      'then the page tells it at the first paragraph, which starts among them (A301).',
      () async {
        final paragraph = tenths(await page.rectOf(firstParagraph));

        await putNotesOnLines(page, {
          'thread:1': [2, 3],
        });

        expect(await placesTold(page), {'thread:1': paragraph});
      },
    );
  });

  test(
    "Given threads.md drawn, its notes on its lines, as Files' are, Ctrl held, "
    'when the pointer rests on a cell of its table, '
    'then the outline stands around the whole table (A301).',
    () async {
      final page = await showOnLines(threadsPage, holdTimers: true);
      addTearDown(page.close);
      final table = await page.rectOf('table');
      final cell = await page.rectOf(firstCell);
      await page.holdCtrl();

      await restPointer(page, cell.center, hoverRest);
      await page.nextFrame();

      final outline = (await outlineOf(page)).rect;
      expect(
        (
          outline.contains(table.topLeft),
          outline.contains(table.bottomRight - const Offset(1, 1)),
        ),
        (true, true),
      );
    },
  );

  test(
    "Given threads.md drawn with its notes on elements, as a page's are, "
    'when a cell of its table is Ctrl-clicked, '
    'then the app is told a note on the cell, with no lines (A301).',
    () async {
      final page = await chromium.show(threadsPage, bridged: true);
      addTearDown(page.close);
      final cell = await page.rectOf(firstCell);

      await page.click(cell.center, ctrl: true);
      await page.nextFrame();

      expect(await notesTold(page), ['null td']);
    },
  );

  test(
    "Given threads.md drawn among screens of paragraphs, its notes on its lines, as Files' are, "
    "when the app takes it to line 10's block, "
    'then the item on line 10 stands at the middle of the window (A301\'s answer 2).',
    () async {
      final page = await showOnLines(threadsPageAmid(80));
      addTearDown(page.close);

      await page.evaluate('__ruddr.go(null, "", "", 0, null, [10, 10])');
      await page.nextFrame();

      final item = await page.rectOf(nestedItem);
      final middle =
          ((await page.evaluate('innerHeight'))! as num).toDouble() / 2;
      expect((item.center.dy - middle).abs().round(), 0);
    },
  );

  test(
    "Given threads.md drawn among screens of paragraphs, its notes on its lines, as Files' are, its table on lines 12 to 14 deleted, "
    'when the app takes it to lines 12 to 14, '
    'then the item on line 10, the nearest block before them, stands at the middle of the window (A340).',
    () async {
      final page = await showOnLines(withoutTable(threadsPageAmid(80)));
      addTearDown(page.close);

      await page.evaluate('__ruddr.go(null, "", "", 0, null, [12, 14])');
      await page.nextFrame();

      final item = await page.rectOf(nestedItem);
      final middle =
          ((await page.evaluate('innerHeight'))! as num).toDouble() / 2;
      expect((item.center.dy - middle).abs().round(), 0);
    },
  );

  test(
    "Given threads.md drawn, its notes on its lines, as Files' are, its table on lines 12 to 14 deleted, "
    'when the layer rings lines 12 to 14, '
    'then the ring stands around the item on line 10, the nearest block before them (A340).',
    () async {
      final page = await showOnLines(withoutTable(threadsPage));
      addTearDown(page.close);
      final item = await page.rectOf(nestedItem);
      final paragraph = await page.rectOf(secondParagraph);

      await page.evaluate(
        '__ruddr.layer(${jsonEncode({
          'ring': {
            'path': '',
            'text': '',
            'lines': [12, 14],
          },
        })})',
      );
      await page.nextFrame();

      expect((await ringOf(page)).rect, standsAround(item, clearOf: paragraph));
    },
  );

  test(
    "Given threads.md drawn after screens of paragraphs, its table on lines 12 to 14 at its end, its notes on its lines, as Files' are, "
    "and the app's sheet standing over the lower half of the window, "
    'when the app takes it to lines 12 to 14 under that sheet, '
    "then the table stands whole in the room above the sheet (A340's round 1).",
    () async {
      final page = await showOnLines(threadsPageAfter(80));
      addTearDown(page.close);
      await page.evaluate('__ruddr.layer(${jsonEncode({'under': 0.5})})');

      await page.evaluate('__ruddr.go(null, "", "", 0.5, null, [12, 14])');
      await page.nextFrame();

      final table = await page.rectOf('table');
      final room =
          ((await page.evaluate('innerHeight'))! as num).toDouble() * 0.5;
      expect((table.top >= 0, table.bottom <= room), (true, true));
    },
  );

  test(
    "Given threads.md drawn after screens of paragraphs, its notes on its lines, as Files' are, taken to lines 12 to 14 at its end above the app's sheet over the lower half of the window, "
    'when the sheet goes, the layer put with none, '
    "then the page is as tall as before the sheet came, with no room under its end (A340's round 1).",
    () async {
      final page = await showOnLines(threadsPageAfter(80));
      addTearDown(page.close);
      const height = 'document.scrollingElement.scrollHeight';
      final before = await page.evaluate(height);
      await page.evaluate('__ruddr.layer(${jsonEncode({'under': 0.5})})');
      await page.evaluate('__ruddr.go(null, "", "", 0.5, null, [12, 14])');
      await page.nextFrame();

      await page.evaluate('__ruddr.layer({})');
      await page.nextFrame();

      expect(await page.evaluate(height), before);
    },
  );

  group(
    "Given threads.md's page scrolled until its second paragraph, on line 6, starts 10 px over its window's top,",
    () {
      late ChromiumPage page;
      const second = 'p[data-lines="6-6"]';

      setUp(() async {
        page = await showOnLines(threadsPageAmid(80));
        final stands = await page.rectOf(second);
        await page.evaluate('scrollTo(0, ${stands.top + 10})');
        await page.nextFrame();
      });

      tearDown(() => page.close());

      test(
        'when the app asks which block is read, '
        "then it's told that paragraph's lines, and that it stands 10 px over.",
        () async {
          final read = await page.evaluate('__ruddr.blockRead()');

          expect(read, {
            'lines': [6, 6],
            'at': closeTo(-10, 1),
          });
        },
      );

      test(
        "when the app stands the list's second item's own, on line 10, 40 px down, "
        'then it stands there.',
        () async {
          await page.evaluate('__ruddr.standBlock([10, 10], 40)');
          await page.nextFrame();

          expect((await page.rectOf('li li')).top, closeTo(40, 1));
        },
      );
    },
  );

  test("Given threads.md's page at its very top, "
      'when the app asks which block is read, '
      'then none is, as what comes first is read there.', () async {
    final page = await showOnLines(threadsPageAmid(80));

    final read = await page.evaluate('__ruddr.blockRead()');
    await page.close();

    expect(read, isNull);
  });
}
