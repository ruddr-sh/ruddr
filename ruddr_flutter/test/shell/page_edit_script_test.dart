import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../support/chromium.dart';

// A Markdown page edited where you read it, as the app's script does it in
// the page (docs.md, *Read, Edit, Markdown*; design page 73's #doc-b;
// A268), run in headless Chromium, as WebView2 runs it: a click in a block
// tells the app its lines, the app opens it as its Markdown, styled as the
// composer styles it, Esc closes it with your words, and the app draws it
// again from the page's Markdown.

/// A Markdown page as the server draws it (S408), its blocks naming their
/// lines in its file: a heading on line 1, a paragraph on lines 3 and 4,
/// and a list on lines 6 to 8, its second item holding a list of its own
/// on line 8.
const page = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Decisions</title>
<style>:root { --ink-4: rgb(1, 2, 3); }</style></head>
<body><main class="md">
<h1 data-lines="1-1">Decisions</h1>
<p data-lines="3-4">A decision opens from its <strong>chat's</strong> card,
or from its row.</p>
<ul data-lines="6-8">
<li data-lines="6-6">Needs you is what blocks.</li>
<li data-lines="7-8">One side panel.
<ul><li data-lines="8-8">Expand the panel.</li></ul></li>
</ul>
</main></body></html>
''';

/// The paragraph's Markdown, as the app opens it.
const paragraph =
    "A decision opens from its **chat's** card,\nor from its row.";

/// [paragraph] as the composer styles it: its marks muted, its word bold.
const paragraphMarks = [
  [26, 28, 'm'],
  [28, 34, 'b'],
  [34, 36, 'm'],
];

void main() {
  late Chromium chromium;

  setUpAll(() async {
    chromium = await Chromium.start(pixelRatio: 1);
  });

  tearDownAll(() => chromium.close());

  /// The page shown, its bridge ready, Edit on.
  Future<ChromiumPage> editing() async {
    final shown = await chromium.show(page, bridged: true);
    await shown.evaluate('__ruddr.edit(true, false)');
    return shown;
  }

  /// [shown]'s paragraph clicked, and opened as the app opens it.
  Future<ChromiumPage> paragraphOpen() async {
    final shown = await editing();
    final at = await shown.rectOf('p');
    await shown.click(at.center);
    await shown.evaluate(
      '__ruddr.open("3-4", ${jsonEncode(paragraph)}, '
      '${jsonEncode(paragraphMarks)})',
    );
    return shown;
  }

  test('Given a Markdown page with Edit on, '
      'when its paragraph is clicked, '
      'then the app is told its lines, 3 to 4, no list item.', () async {
    final shown = await editing();
    final at = await shown.rectOf('p');

    await shown.click(at.center);
    final told = await shown.sent('ruddrEdit');

    expect(told, [
      {'first': 3, 'last': 4, 'item': false},
    ]);
    await shown.close();
  });

  test('Given a Markdown page with Edit on, '
      "when its list's nested item is clicked, "
      'then the app is told its own lines, 8 to 8, a list item.', () async {
    final shown = await editing();
    final at = await shown.rectOf('li li');

    await shown.click(at.center);
    final told = await shown.sent('ruddrEdit');

    expect(told, [
      {'first': 8, 'last': 8, 'item': true},
    ]);
    await shown.close();
  });

  test('Given a Markdown page with Edit off, '
      'when its paragraph is clicked, '
      'then the app is told nothing.', () async {
    final shown = await chromium.show(page, bridged: true);
    final at = await shown.rectOf('p');

    await shown.click(at.center);
    final told = await shown.sent('ruddrEdit');

    expect(told, isEmpty);
    await shown.close();
  });

  test(
    "Given the paragraph open as its Markdown, its marks styled as the composer's, "
    'when its text is read, '
    'then its words are its Markdown, its marks muted and its word bold.',
    () async {
      final shown = await paragraphOpen();

      final drawn = await shown.evaluate('''(() => {
        const tx = document.querySelector('.ruddr-tx');
        return [tx.textContent, Array.from(tx.querySelectorAll('span')).map((s) =>
          [s.textContent, getComputedStyle(s).color, getComputedStyle(s).fontWeight])];
      })()''');

      expect(drawn, [
        paragraph,
        [
          ['**', 'rgb(1, 2, 3)', '400'],
          ["chat's", isNot('rgb(1, 2, 3)'), '600'],
          ['**', 'rgb(1, 2, 3)', '400'],
        ],
      ]);
      await shown.close();
    },
  );

  group('Given the paragraph open as its Markdown,', () {
    late ChromiumPage shown;

    setUp(() async {
      shown = await paragraphOpen();
    });

    tearDown(() => shown.close());

    test(
      'when a line is typed at its end and Esc pressed, '
      'then the app is told its words, as lines 3 to 4 were, and the blocks after it name their lines one on.',
      () async {
        await shown.type('\nAnd a third.');
        await shown.pressKey('Escape', code: 'Escape', keyCode: 27);

        final told = await shown.sent('ruddrEdited');
        final lines = await shown.evaluate(
          'Array.from(document.querySelectorAll("li")).map((e) => e.dataset.lines)',
        );

        expect(told, [
          {
            'id': 1,
            'lines': '3-4',
            'text': '$paragraph\nAnd a third.',
            'item': false,
          },
        ]);
        expect(lines, ['7-7', '8-9', '9-9']);
      },
    );

    test(
      'when words are typed, '
      'then the app is told each of its texts, as it styles it again.',
      () async {
        await shown.type('!!');

        final told = await shown.sent('ruddrTyped');

        expect(told, [
          {'text': '$paragraph!'},
          {'text': '$paragraph!!'},
        ]);
      },
    );

    test('when words are typed, then Ctrl+Z pressed, '
        'then its text is as it opened.', () async {
      await shown.type('!!');
      await shown.pressLetter('z', ctrl: true);

      final text = await shown.evaluate(
        'document.querySelector(".ruddr-tx").textContent',
      );

      expect(text, paragraph);
    });

    test(
      'when Esc is pressed with no change, '
      'then the paragraph stands as it was drawn, and the app is told nothing.',
      () async {
        await shown.pressKey('Escape', code: 'Escape', keyCode: 27);

        final told = await shown.sent('ruddrEdited');
        final drawn = await shown.evaluate(
          'document.querySelector("main p").outerHTML',
        );

        expect(told, isEmpty);
        expect(
          drawn,
          '<p data-lines="3-4">A decision opens from its <strong>chat\'s</strong> card,\nor from its row.</p>',
        );
      },
    );

    test('when Ctrl+S is pressed, '
        'then the app is told its words, then Save.', () async {
      await shown.type('!');
      await shown.pressLetter('s', ctrl: true);

      final told = await shown.evaluate(
        'window.__sent.filter(([n]) => n === "ruddrEdited" || n === "ruddrSave").map(([n]) => n)',
      );

      expect(told, ['ruddrEdited', 'ruddrSave']);
    });
  });

  group(
    'Given the paragraph closed with a line of yours after it, lines 3 to 5 now,',
    () {
      late ChromiumPage shown;

      setUp(() async {
        shown = await paragraphOpen();
        await shown.type('\nAnd a third.');
        await shown.pressKey('Escape', code: 'Escape', keyCode: 27);
      });

      tearDown(() => shown.close());

      test("when the app draws it again from the page's Markdown, "
          'then it stands in its place as drawn, named changed.', () async {
        await shown.evaluate(
          '__ruddr.draw(1, ${jsonEncode('<p data-lines="3-5">A decision, and a third.</p>')}, 3)',
        );

        final drawn = await shown.evaluate(
          'document.querySelector("h1").nextElementSibling.outerHTML',
        );

        expect(
          drawn,
          '<p data-lines="3-5" data-ruddr-changed="">A decision, and a third.</p>',
        );
      });

      test('when the app draws it again and it is clicked, '
          'then the app is told its lines, 3 to 5.', () async {
        await shown.evaluate(
          '__ruddr.draw(1, ${jsonEncode('<p data-lines="3-5">A decision, and a third.</p>')}, 3)',
        );
        final at = await shown.rectOf('h1 + p');

        await shown.click(at.center);
        final told = await shown.sent('ruddrEdit');

        expect(told.last, {'first': 3, 'last': 5, 'item': false});
      });
    },
  );

  test('Given the list item holding a nested list, changed and drawn again, '
      'when its nested item is clicked, '
      'then the app is told the whole changed item, 7 to 8.', () async {
    final shown = await editing();
    final item = await shown.rectOf('main > ul > li:nth-child(2)');
    await shown.click(item.topLeft + const Offset(4, 6));
    await shown.evaluate(
      '__ruddr.open("7-8", ${jsonEncode('- One side panel.\n  - Expand the panel.')}, [])',
    );
    await shown.type('!');
    await shown.pressKey('Escape', code: 'Escape', keyCode: 27);
    await shown.evaluate(
      '__ruddr.draw(1, ${jsonEncode('<li data-lines="7-8">One side panel.<ul><li data-lines="8-8">Expand the panel.!</li></ul></li>')}, 7)',
    );
    final nested = await shown.rectOf('li li');

    await shown.click(nested.center);
    final told = await shown.sent('ruddrEdit');

    expect(told.last, {'first': 7, 'last': 8, 'item': true});
    await shown.close();
  });
}
