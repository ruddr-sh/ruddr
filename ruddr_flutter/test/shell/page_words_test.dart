import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/page_kit.dart' show kitTemplate;
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/chromium.dart';
import '../support/page_words.dart';

// Words you select on a page take a note (docs.md, *A note on words*;
// design page 73, #words-b and #words-c): the Note chip beside them, a
// Ctrl-click inside them, the words marked while their note is open, and
// found again by the words first as the page changes. In headless
// Chromium, which runs the app's script as WebView2 does.

/// The words the tests note, in "The card opens the decision".
const words = "opens from its chat's card";

/// A page made from the kit, of two drawings, each at the first of its two tabs
/// as it opens: the template's own, #drawing, One and Two, and one like it,
/// #path, whose tabs are called Now and Later.
String get twoDrawings {
  final page = kitTemplate(title: 'Tides', eyebrow: 'Harbor · v1');
  final drawing = RegExp(
    '<section class="dp-sec" id="drawing".*?</section>',
    dotAll: true,
  ).stringMatch(page)!;
  final path = drawing
      .replaceFirst('id="drawing"', 'id="path"')
      .replaceFirst('>One</button>', '>Now</button>')
      .replaceFirst('>Two</button>', '>Later</button>');
  return page.replaceFirst(drawing, '$drawing\n$path');
}

/// Where each thing the script [sent] says it stands: the address of its state,
/// and what that's called.
List<({String? address, String? name})> standingIn(List<Object?> sent) => [
  for (final each in sent.cast<Map<String, dynamic>>())
    (address: each['address'] as String?, name: each['name'] as String?),
];

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: Shell.zoom));

  group("Given an HTML page's two rules at the app's zoom,", () {
    late ChromiumPage page;

    setUp(() async => page = await chromium.show(dependsOn, bridged: true));

    tearDown(() => page.close());

    test(
      'when the app gives the layer its colours, its accent-soft rgba(10, 20, 30, 0.5), '
      "then the page's selection is grounded in the accent-soft.",
      () async {
        await page.evaluate(
          "__ruddr.theme({accentSoft: 'rgba(10, 20, 30, 0.5)'})",
        );

        expect(await selectionGround(page, '#card'), 'rgba(10, 20, 30, 0.5)');
      },
    );
  });

  group(
    "Given an HTML page's two rules at the app's zoom, which grounds its own selection in rgb(200, 0, 0),",
    () {
      late ChromiumPage page;

      setUp(
        () async => page = await chromium.show(
          dependsOn.replaceFirst(
            '</style>',
            '::selection { background-color: rgb(200, 0, 0); }</style>',
          ),
          bridged: true,
        ),
      );

      tearDown(() => page.close());

      test(
        'when the app gives the layer its colours, its accent-soft rgba(10, 20, 30, 0.5), '
        'then its selection keeps its own ground.',
        () async {
          await page.evaluate(
            "__ruddr.theme({accentSoft: 'rgba(10, 20, 30, 0.5)'})",
          );

          expect(await selectionGround(page, '#card'), 'rgb(200, 0, 0)');
        },
      );
    },
  );

  group("Given an HTML page's two rules at the app's zoom, with Note off,", () {
    late ChromiumPage page;

    setUp(() async => page = await chromium.show(dependsOn, bridged: true));

    tearDown(() => page.close());

    group('when a drag of the mouse selects "$words" in its first rule,', () {
      late Rect selected;

      setUp(() async {
        selected = await page.rectOfWords('#card', words);
        await selectByDrag(page, selected);
      });

      test(
        'then the Note chip stands above the words, in from their start.',
        () async {
          expect(await chipRect(page), standsAbove(selected));
        },
      );

      test('then the app hears no note yet.', () async {
        expect(await page.sent('ruddrNote'), isEmpty);
      });
    });

    group(
      'when "$words" in its first rule is selected and the Note chip clicked,',
      () {
        setUp(() async {
          await selectByDrag(page, await page.rectOfWords('#card', words));
          await page.click((await chipRect(page))!.center);
          await page.nextFrame();
        });

        test(
          'then the app hears a note on the rule, on the words, which start after "The card opens the decision: a decision ".',
          () async {
            expect(noteOf(await page.sent('ruddrNote')), (
              path: '#card',
              text:
                  "The card opens the decision: a decision opens from its chat's card.",
              words: words,
              start: 'The card opens the decision: a decision '.length,
            ));
          },
        );

        test('then the selection goes, and the chip with it.', () async {
          expect((await selectedText(page), await chipRect(page)), ('', null));
        });
      },
    );

    test('when "$words" in its first rule is selected, '
        'then the chip comes in over motion\'s short time.', () async {
      await selectByDrag(page, await page.rectOfWords('#card', words));

      expect(await chipMoves(page), [
        Motion.full.short.inMilliseconds.toDouble(),
      ]);
    });
  });

  group(
    "Given an HTML page's two rules at the app's zoom, with Note off and motion reduced,",
    () {
      late ChromiumPage page;

      setUp(
        () async => page = await chromium.show(
          dependsOn,
          bridged: true,
          reducedMotion: true,
        ),
      );

      tearDown(() => page.close());

      test('when "$words" in its first rule is selected, '
          'then the chip shows at once.', () async {
        await selectByDrag(page, await page.rectOfWords('#card', words));

        expect(await chipMoves(page), isEmpty);
      });
    },
  );

  group(
    'Given a Markdown page as the server draws it, at the app\'s zoom, with Note off, "$words" in its rule "The card opens the decision" selected,',
    () {
      late ChromiumPage page;
      late Rect selected;

      setUp(() async {
        page = await chromium.show(markdownDependsOn, bridged: true);
        selected = await page.rectOfWords(cardRule, words);
        await selectByDrag(page, selected);
        await page.holdCtrl();
      });

      tearDown(() => page.close());

      test(
        'when the words are clicked with Ctrl held, '
        'then the app hears a note on the rule, on the words, which start after "The card opens the decision: a decision ".',
        () async {
          await page.click(selected.center, ctrl: true);
          await page.nextFrame();

          expect(noteOf(await page.sent('ruddrNote')), (
            path: cardRulePath,
            text:
                "The card opens the decision: a decision opens from its chat's card.",
            words: words,
            start: 'The card opens the decision: a decision '.length,
          ));
        },
      );

      test('when the next rule is clicked with Ctrl held, '
          'then the app hears a note on the next rule, on no words.', () async {
        await page.click((await page.rectOf(needsRule)).center, ctrl: true);
        await page.nextFrame();

        expect(noteOf(await page.sent('ruddrNote')), (
          path: needsRulePath,
          text:
              'Needs you is what blocks: waiting decisions sit there, Not blocking ones apart.',
          words: null,
          start: null,
        ));
      });
    },
  );

  group(
    'Given a Markdown page as the server draws it, at the app\'s zoom, note n1 begun on "$words" in its rule "The card opens the decision",',
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(markdownDependsOn, bridged: true);
        await putLayer(page, {'notes': noteOnWords['notes']});
        await page.nextFrame();
      });

      tearDown(() => page.close());

      test(
        'when that rule and the next are selected and the Note chip clicked, '
        'then the app hears a note that takes in n1.',
        () async {
          final from = await page.rectOfWords(cardRule, 'The card opens');
          final to = await page.rectOfWords(needsRule, 'ones apart');
          await page.drag(
            from.centerLeft + const Offset(1, 0),
            to.centerRight - const Offset(1, 0),
          );
          await page.nextFrame();
          await page.click((await chipRect(page))!.center);
          await page.nextFrame();

          expect(takenInBy(await page.sent('ruddrNote')), ['n1']);
        },
      );

      test('when that rule is clicked with Ctrl held, '
          'then the app hears a note that takes in n1.', () async {
        await page.click((await page.rectOf(cardRule)).center, ctrl: true);
        await page.nextFrame();

        expect(takenInBy(await page.sent('ruddrNote')), ['n1']);
      });

      test(
        'when "its chat" alone, inside its words, is selected and the Note chip clicked, '
        'then the app hears a note that takes in none.',
        () async {
          await selectByDrag(
            page,
            await page.rectOfWords(cardRule, 'its chat'),
          );
          await page.click((await chipRect(page))!.center);
          await page.nextFrame();

          expect(takenInBy(await page.sent('ruddrNote')), isEmpty);
        },
      );

      test('when the next rule is clicked with Ctrl held, '
          'then the app hears a note that takes in none.', () async {
        await page.click((await page.rectOf(needsRule)).center, ctrl: true);
        await page.nextFrame();

        expect(takenInBy(await page.sent('ruddrNote')), isEmpty);
      });
    },
  );

  group(
    'Given a Markdown page as the server draws it, at the app\'s zoom, its note n1 on "$words" in its rule "The card opens the decision" open,',
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(markdownDependsOn, bridged: true);
        await putLayer(page, noteOnWords);
        await page.nextFrame();
      });

      tearDown(() => page.close());

      test(
        'when nothing more happens, '
        'then the words are marked in the rule, and no ring stands around it.',
        () async {
          expect(
            (await markedWords(page), await ringShows(page)),
            (
              (
                words: words,
                inside:
                    "The card opens the decision: a decision opens from its chat's card.",
              ),
              false,
            ),
          );
        },
      );

      group(
        'when its next version comes, a rule before it and more words before them, '
        'and the layer is put on it,',
        () {
          setUp(() async {
            await page.close();
            page = await chromium.show(markdownMoved, bridged: true);
            await putLayer(page, noteOnWords);
            await page.nextFrame();
          });

          test('then the words are marked in the rule where it went.', () async {
            expect(await markedWords(page), (
              words: words,
              inside:
                  "The card opens the decision: as before, a decision opens from its chat's card.",
            ));
          });

          test('then the note stands where the words stand.', () async {
            final placed = await notePlace(page, 'n1');

            expect(
              placed,
              toTheTenth(await page.rectOfWords(movedCardRule, words)),
            );
          });
        },
      );
    },
  );

  group(
    "Given an HTML page whose rule says \"opens\" twice, at the app's zoom,",
    () {
      late ChromiumPage page;

      setUp(() async => page = await chromium.show(dependsOn, bridged: true));

      tearDown(() => page.close());

      test(
        'when the layer marks "opens" where it starts in the rule the second time, '
        'then the mark holds the second "opens".',
        () async {
          await putLayer(page, {
            'ring': {
              'path': '#card',
              'text':
                  "The card opens the decision: a decision opens from its chat's card.",
              'words': {
                'text': 'opens',
                'start': 'The card opens the decision: a decision '.length,
              },
            },
          });
          await page.nextFrame();

          expect(
            await markedStart(page),
            'The card opens the decision: a decision '.length,
          );
        },
      );
    },
  );

  test('Given a note on "release checklist" in bold on a Markdown page, '
      'when its next version takes the bold away and the layer is put on it, '
      'then the note still marks "release checklist", in its rule.', () async {
    final before = await chromium.show(
      markdownPage('<p>Read the <strong>release checklist</strong> first.</p>'),
      bridged: true,
    );
    addTearDown(before.close);
    await selectByDrag(
      before,
      await before.rectOfWords('strong', 'release checklist'),
    );
    await before.click((await chipRect(before))!.center);
    await before.nextFrame();
    final noted = (await before.sent('ruddrNote')).single as Map;
    final after = await chromium.show(
      markdownPage('<p>Read the release checklist first.</p>'),
      bridged: true,
    );
    addTearDown(after.close);
    await putLayer(after, {
      'ring': {
        'path': noted['path'],
        'text': noted['text'],
        'words': noted['words'],
      },
    });
    await after.nextFrame();

    expect(await markedWords(after), (
      words: 'release checklist',
      inside: 'Read the release checklist first.',
    ));
  });

  test(
    'Given a note on "release checklist" in a Markdown page\'s rule, '
    'when its next version puts another rule saying "release checklist" before it, '
    'and the layer is put on it, '
    'then the note marks the words in its own rule, where it went.',
    () async {
      final before = await chromium.show(
        markdownPage('<p>Check the release checklist before merging.</p>'),
        bridged: true,
      );
      addTearDown(before.close);
      await selectByDrag(
        before,
        await before.rectOfWords('p', 'release checklist'),
      );
      await before.click((await chipRect(before))!.center);
      await before.nextFrame();
      final noted = (await before.sent('ruddrNote')).single as Map;
      final after = await chromium.show(
        markdownPage(
          '<p>The release checklist now has an index.</p>'
          '<p>Check the release checklist before merging.</p>',
        ),
        bridged: true,
      );
      addTearDown(after.close);
      await putLayer(after, {
        'ring': {
          'path': noted['path'],
          'text': noted['text'],
          'words': noted['words'],
        },
      });
      await after.nextFrame();

      expect(await markedWords(after), (
        words: 'release checklist',
        inside: 'Check the release checklist before merging.',
      ));
    },
  );

  test(
    'Given an HTML page whose rule on "release checklist" stands out of sight in a region of its own that scrolls, '
    'when the app goes to the note on those words, '
    'then the region scrolls the words into its sight.',
    () async {
      final page = await chromium.show(
        '<div id="reader" style="overflow: auto; height: 180px">'
        '<p style="margin-top: 350px" id="rule">Read the release checklist.</p>'
        '</div>',
        bridged: true,
        reducedMotion: true,
      );
      addTearDown(page.close);
      await page.evaluate(
        "__ruddr.go('', '#rule', 'Read the release checklist.', 0, "
        "{text: 'release checklist', start: 9})",
      );
      final reader = await page.rectOf('#reader');
      final words = await page.rectOfWords('#rule', 'release checklist');

      expect(reader.contains(words.center), isTrue);
    },
  );

  test(
    'Given a note on "release checklist" in the second rule of a Markdown page whose first rule says them too, '
    'when its next version puts the words in bold in the second rule, and the layer is put on it, '
    'then the note marks the words in the second rule.',
    () async {
      const first = '<p>The release checklist now has an index.</p>';
      final before = await chromium.show(
        markdownPage(
          '$first<p>Check the release checklist before merging.</p>',
        ),
        bridged: true,
      );
      addTearDown(before.close);
      await selectByDrag(
        before,
        await before.rectOfWords('main > p:last-child', 'release checklist'),
      );
      await before.click((await chipRect(before))!.center);
      await before.nextFrame();
      final noted = (await before.sent('ruddrNote')).single as Map;
      final after = await chromium.show(
        markdownPage(
          '$first'
          '<p>Check the <strong>release checklist</strong> before merging.</p>',
        ),
        bridged: true,
      );
      addTearDown(after.close);
      await putLayer(after, {
        'ring': {
          'path': noted['path'],
          'text': noted['text'],
          'words': noted['words'],
        },
      });
      await after.nextFrame();

      expect(
        ((await markedWords(after))?.words, await markedWithin(after, 'p')),
        ('release checklist', 'Check the release checklist before merging.'),
      );
    },
  );

  test(
    'Given an HTML table wider than the region that scrolls it across, a note on "release checklist" in its last cell, the region scrolled back to its first cell, '
    'when the app goes to the note on those words, '
    'then the region scrolls the words into its sight.',
    () async {
      final page = await chromium.show(
        '<div id="reader" style="width:240px; overflow-x:auto">'
        '<table style="width:max-content"><tr>'
        '<td style="min-width:560px">Item</td>'
        '<td id="review">Read the release checklist.</td>'
        '</tr></table></div>',
        bridged: true,
        reducedMotion: true,
      );
      addTearDown(page.close);
      await page.evaluate("document.querySelector('#reader').scrollLeft = 0");
      await page.evaluate(
        "__ruddr.go('', '#review', 'Read the release checklist.', 0, "
        "{text: 'release checklist', start: 9})",
      );
      final reader = await page.rectOf('#reader');
      final words = await page.rectOfWords('#review', 'release checklist');

      expect(reader.contains(words.center), isTrue);
    },
  );

  test(
    'Given a note on "release checklist" across the two top-level paragraphs of an HTML page, '
    'when the layer is put on the page, '
    'then the note marks the words across both paragraphs.',
    () async {
      const html =
          '<p id="first">The package includes release</p>\n'
          '<p id="second">checklist for today.</p>';
      final before = await chromium.show(html, bridged: true);
      addTearDown(before.close);
      await before.drag(
        (await before.rectOfWords('#first', 'release')).centerLeft +
            const Offset(1, 0),
        (await before.rectOfWords('#second', 'checklist')).centerRight -
            const Offset(1, 0),
      );
      await before.nextFrame();
      await before.click((await chipRect(before))!.center);
      await before.nextFrame();
      final noted = (await before.sent('ruddrNote')).single as Map;
      final after = await chromium.show(html, bridged: true);
      addTearDown(after.close);

      await putLayer(after, {
        'ring': {
          'path': noted['path'],
          'text': noted['text'],
          'words': noted['words'],
        },
      });
      await after.nextFrame();

      expect((await markedWords(after))?.words, 'release checklist');
    },
  );

  test(
    'Given an HTML table wider than the window, a note on "release checklist" in its last cell, the window scrolled back to its first cell, '
    'when the app goes to the note on those words, '
    'then the window scrolls the words into its sight.',
    () async {
      final page = await chromium.show(
        '<table style="width:max-content"><tr>'
        '<td style="min-width:1100px">Item</td>'
        '<td id="review">Read the release checklist.</td>'
        '</tr></table>',
        bridged: true,
        reducedMotion: true,
      );
      addTearDown(page.close);
      await page.evaluate('window.scrollTo(0, 0)');

      await page.evaluate(
        "__ruddr.go('', '#review', 'Read the release checklist.', 0, "
        "{text: 'release checklist', start: 9})",
      );
      final window = Rect.fromLTWH(
        0,
        0,
        (await page.evaluate('innerWidth') as num).toDouble(),
        (await page.evaluate('innerHeight') as num).toDouble(),
      );
      final words = await page.rectOfWords('#review', 'release checklist');

      expect(window.contains(words.center), isTrue);
    },
  );

  test(
    'Given a rule holding a draft its style keeps invisible, in its room, between Alpha and Omega, '
    'when the words are selected across it and the Note chip clicked, '
    'then the app hears a note on the words a reader sees, "Alpha Omega", from the rule\'s start.',
    () async {
      final page = await chromium.show(
        '<p id="rule">Alpha <span style="visibility: hidden">Earlier draft</span> Omega</p>',
        bridged: true,
      );
      addTearDown(page.close);
      await page.drag(
        (await page.rectOfWords('#rule', 'Alpha')).centerLeft +
            const Offset(1, 0),
        (await page.rectOfWords('#rule', 'Omega')).centerRight -
            const Offset(1, 0),
      );
      await page.nextFrame();
      await page.click((await chipRect(page))!.center);
      await page.nextFrame();

      expect(noteOf(await page.sent('ruddrNote')), (
        path: '#rule',
        text: 'Alpha Earlier draft Omega',
        words: 'Alpha Omega',
        start: 0,
      ));
    },
  );

  test(
    'Given a rule holding a draft that is not displayed between Alpha and Omega, '
    'when the words are selected across it and the Note chip clicked, '
    'then the app hears a note on the words a reader sees, "Alpha Omega", from the rule\'s start.',
    () async {
      final page = await chromium.show(
        '<p id="rule">Alpha <span hidden>Earlier draft</span> Omega</p>',
        bridged: true,
      );
      addTearDown(page.close);
      await page.drag(
        (await page.rectOfWords('#rule', 'Alpha')).centerLeft +
            const Offset(1, 0),
        (await page.rectOfWords('#rule', 'Omega')).centerRight -
            const Offset(1, 0),
      );
      await page.nextFrame();
      await page.click((await chipRect(page))!.center);
      await page.nextFrame();

      expect(noteOf(await page.sent('ruddrNote')), (
        path: '#rule',
        text: 'Alpha Earlier draft Omega',
        words: 'Alpha Omega',
        start: 0,
      ));
    },
  );

  test(
    'Given a rule holding a word faded out to nothing, "faded", between Alpha and Omega, '
    'when the words are selected across it and the Note chip clicked, '
    'then the app hears a note on all three, "Alpha faded Omega", as a fade leaves words seen.',
    () async {
      final page = await chromium.show(
        '<p id="rule">Alpha <span style="opacity: 0">faded</span> Omega</p>',
        bridged: true,
      );
      addTearDown(page.close);
      await page.drag(
        (await page.rectOfWords('#rule', 'Alpha')).centerLeft +
            const Offset(1, 0),
        (await page.rectOfWords('#rule', 'Omega')).centerRight -
            const Offset(1, 0),
      );
      await page.nextFrame();
      await page.click((await chipRect(page))!.center);
      await page.nextFrame();

      expect(noteOf(await page.sent('ruddrNote')), (
        path: '#rule',
        text: 'Alpha faded Omega',
        words: 'Alpha faded Omega',
        start: 0,
      ));
    },
  );

  test(
    'Given a next version holding "Keep these words" first in a hidden part, then in a shown rule #new, its note\'s rule changed, '
    'when the layer is put on it with the note on those words, '
    'then the note stands where the words stand in #new.',
    () async {
      final page = await chromium.show(
        '<main>'
        '<section hidden><p id="copy">Keep these words</p></section>'
        '<p id="old">The original rule changed</p>'
        '<p id="new">The next rule says: Keep these words</p>'
        '</main>',
        bridged: true,
      );
      addTearDown(page.close);

      await putLayer(page, {
        'notes': [
          {
            'id': 'n1',
            'path': '#old',
            'text': 'The original rule said: Keep these words',
            'words': {'text': 'Keep these words', 'start': 24},
          },
        ],
        'follows': true,
      });
      await page.nextFrame();

      expect(
        await notePlace(page, 'n1'),
        toTheTenth(await page.rectOfWords('#new', 'Keep these words')),
      );
    },
  );

  test(
    'Given a next version keeping its note\'s rule, still saying "Keep these words", invisible, and saying them again in a shown rule #new, '
    'when the layer is put on it with the note on those words, '
    'then the note stands where the words stand in #new.',
    () async {
      final page = await chromium.show(
        '<main>'
        '<p id="old" style="visibility: hidden">Original words: Keep these words</p>'
        '<p id="new">Revised words: Keep these words</p>'
        '</main>',
        bridged: true,
      );
      addTearDown(page.close);

      await putLayer(page, {
        'notes': [
          {
            'id': 'n1',
            'path': '#old',
            'text': 'Original words: Keep these words',
            'words': {'text': 'Keep these words', 'start': 16},
          },
        ],
        'follows': true,
      });
      await page.nextFrame();

      expect(
        await notePlace(page, 'n1'),
        toTheTenth(await page.rectOfWords('#new', 'Keep these words')),
      );
    },
  );

  test(
    'Given an HTML page that scrolls in its body, a table wider and taller than the window, a note on "release checklist" in its far-right column at its foot, the body scrolled to its top left, '
    'when the app goes to the note on those words, '
    'then the words stand in the window.',
    () async {
      final page = await chromium.show(
        '<style>html { height: 100%; overflow: hidden }'
        ' body { margin: 0; height: 100%; overflow: auto }</style>'
        '<table style="width:max-content"><tr>'
        '<td style="min-width:1100px; height:1400px">Item</td>'
        '<td id="review" style="vertical-align: bottom">Read the release checklist.</td>'
        '</tr></table>',
        bridged: true,
        reducedMotion: true,
      );
      addTearDown(page.close);
      await page.evaluate('document.body.scrollTo(0, 0)');

      await page.evaluate(
        "__ruddr.go('', '#review', 'Read the release checklist.', 0, "
        "{text: 'release checklist', start: 9})",
      );
      final window = Rect.fromLTWH(
        0,
        0,
        (await page.evaluate('innerWidth') as num).toDouble(),
        (await page.evaluate('innerHeight') as num).toDouble(),
      );
      final words = await page.rectOfWords('#review', 'release checklist');

      expect(window.contains(words.center), isTrue);
    },
  );

  test("Given an HTML page's two rules at the app's zoom, with Edit on, "
      'when a drag of the mouse selects "$words" in its first rule, '
      'then no Note chip shows.', () async {
    final page = await chromium.show(dependsOn, bridged: true);
    addTearDown(page.close);
    await page.evaluate('__ruddr.edit(true, false)');

    await selectByDrag(page, await page.rectOfWords('#card', words));

    expect((await selectedText(page), await chipRect(page)), (words, null));
  });

  group(
    'Given a page made from the kit, of two drawings, #drawing at One and #path at Now as it opens, their states one and two,',
    () {
      late ChromiumPage page;

      setUp(
        () async => page = await chromium.show(
          twoDrawings,
          size: const Size(1200, 2400),
          bridged: true,
        ),
      );

      tearDown(() => page.close());

      Future<void> pick(String tab) async {
        await page.click((await page.rectOf(tab)).center);
        await page.nextFrame();
      }

      Future<void> note(String element) async {
        await page.click((await page.rectOf(element)).center, ctrl: true);
        await page.nextFrame();
      }

      test(
        "when #drawing's tab Two is clicked, "
        'then the app hears that the page stands at #drawing-two, Two.',
        () async {
          await pick('#drawing [data-go=two]');

          expect(standingIn(await page.sent('ruddrAddress')), [
            (address: '#drawing-two', name: 'Two'),
          ]);
        },
      );

      test('when a rule of #drawing is clicked with Ctrl held, '
          'then the app hears a note at #drawing-one, One.', () async {
        await note('#drawing .dp-rules li');

        expect(standingIn(await page.sent('ruddrNote')), [
          (address: '#drawing-one', name: 'One'),
        ]);
      });

      test(
        "when #drawing's tab Two is clicked, then #path's Later and its Now, and a rule of #drawing with Ctrl held, "
        'then the app hears a note at #drawing-two, Two.',
        () async {
          await pick('#drawing [data-go=two]');
          await pick('#path [data-go=two]');
          await pick('#path [data-go=one]');

          await note('#drawing .dp-rules li');

          expect(standingIn(await page.sent('ruddrNote')), [
            (address: '#drawing-two', name: 'Two'),
          ]);
        },
      );

      test(
        "when #drawing's tab Two is clicked, and the page's heading, in neither, with Ctrl held, "
        'then the app hears a note at no address, of no name.',
        () async {
          await pick('#drawing [data-go=two]');

          await note('h1');

          expect(standingIn(await page.sent('ruddrNote')), [
            (address: '', name: null),
          ]);
        },
      );

      test(
        "when a note's layer is put on a rule of #drawing, #drawing's tab Two is clicked and then #path's Later, "
        'then the app hears that the note stands at #drawing-two.',
        () async {
          await note('#drawing .dp-rules li');
          final on =
              (await page.sent('ruddrNote')).last! as Map<String, dynamic>;
          await putLayer(page, {
            'notes': [
              {'id': 'n1', 'path': on['path'], 'text': on['text']},
            ],
            'follows': true,
          });

          await pick('#drawing [data-go=two]');
          await pick('#path [data-go=two]');

          final places = await page.sent('ruddrPlaces');
          expect((places.last! as Map<String, dynamic>)['states'], {
            'n1': '#drawing-two',
          });
        },
      );

      test(
        "when #drawing's tab Two is clicked, and the names of #drawing-one and #path-one are asked, "
        'then they are One and Now.',
        () async {
          await pick('#drawing [data-go=two]');

          expect(
            await page.evaluate("__ruddr.names(['#drawing-one', '#path-one'])"),
            {'#drawing-one': 'One', '#path-one': 'Now'},
          );
        },
      );
    },
  );
}
