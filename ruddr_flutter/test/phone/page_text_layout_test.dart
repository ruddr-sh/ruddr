import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/text_size.dart';

import '../support/chromium.dart';
import '../support/page_words.dart';
import '../support/phone.dart' show phoneDrawing;

Future<void> _resizeWords(ChromiumPage page, double scale) async {
  await page.evaluate('__ruddr.textScale(location.href.split("#")[0], $scale)');
  await page.nextFrame();
}

void main() {
  late Chromium chromium;

  setUpAll(() async {
    chromium = await Chromium.start(pixelRatio: 1);
  });

  test('Given a written page at its normal size on a phone, '
      'when the phone text grows to the app’s limit, '
      'then the page’s words grow and wrap within its width (L674).', () async {
    final page = await chromium.show(
      markdownDependsOn,
      size: phoneDrawing,
      mobile: true,
    );
    addTearDown(page.close);
    await _resizeWords(page, 1);
    final before = await page.rectOf(cardRule);

    await _resizeWords(page, TextSize.most);
    final after = await page.rectOf(cardRule);

    expect(after.height, greaterThan(before.height));
    expect(after.right, lessThanOrEqualTo(phoneDrawing.width));
  });

  test(
    'Given a long written page scrolled to paragraph 40 in a browser that does not anchor scrolling, '
    'when the phone text grows to the app’s limit, '
    'then paragraph 40 stays at the top of the view (L674).',
    () async {
      final page = await chromium.show(
        markdownPage(
          [
            for (var paragraph = 1; paragraph <= 80; paragraph++)
              '<p id="paragraph-$paragraph">Paragraph $paragraph. '
                  'The ferry arrives at the harbor in time for the market. '
                  'The crew unloads its boxes while people wait on the pier.</p>',
          ].join(),
        ),
        size: phoneDrawing,
        mobile: true,
      );
      addTearDown(page.close);
      await _resizeWords(page, 1);
      await page.evaluate('''
        document.documentElement.style.overflowAnchor = 'none';
        document.querySelector('#paragraph-40').scrollIntoView({behavior: 'instant'});
      ''');
      await page.nextFrame();
      final before = await page.rectOf('#paragraph-40');

      await _resizeWords(page, TextSize.most);
      final after = await page.rectOf('#paragraph-40');

      expect(after.height, greaterThan(before.height));
      expect(after.top, closeTo(before.top, 1));
    },
  );

  test('Given a written page at its normal size on a phone, '
      'when the phone text shrinks, '
      'then the page’s words also get smaller (L674).', () async {
    const words = 'Arrival at Harbor';
    final page = await chromium.show(
      markdownPage('<p id="arrival">$words</p>'),
      size: phoneDrawing,
      mobile: true,
    );
    addTearDown(page.close);
    await _resizeWords(page, 1);
    final before = await page.rectOfWords('#arrival', words);

    await _resizeWords(page, 0.85);
    final after = await page.rectOfWords('#arrival', words);

    expect(after.width, lessThan(before.width));
  });

  test(
    'Given a written page with a note marking “opens from its chat’s card”, '
    'when the phone text grows to the app’s limit, '
    'then the mark stays with the same words where they reflow (L674).',
    () async {
      const words = "opens from its chat's card";
      final page = await chromium.show(
        markdownDependsOn,
        size: phoneDrawing,
        mobile: true,
        bridged: true,
      );
      addTearDown(page.close);
      await _resizeWords(page, 1);
      await putLayer(page, noteOnWords);
      await page.nextFrame();
      final before = (await notePlace(page, 'n1'))!;
      await capturePage(
        page,
        'written-page-text-default',
        Offset.zero & phoneDrawing,
      );

      await _resizeWords(page, TextSize.most);
      final at = await page.rectOfWords(cardRule, words);
      final mark = (await notePlace(page, 'n1'))!;
      final marked = await markedWords(page);
      await capturePage(
        page,
        'written-page-text-large',
        Offset.zero & phoneDrawing,
      );

      expect(mark, isNot(before));
      expect(mark.top, closeTo(at.top, 1));
      expect(mark.bottom, closeTo(at.bottom, 1));
      expect(marked?.words, words);
    },
  );

  test(
    'Given a written page with “two rules” selected and the Note chip showing, '
    'when the phone text grows, '
    'then the chip stays beside the reflowed selection (L674).',
    () async {
      const words = 'two rules';
      final page = await chromium.show(
        markdownPage('<p>Harbor</p><p id="rules">There are two rules.</p>'),
        size: phoneDrawing,
        mobile: true,
        reducedMotion: true,
      );
      addTearDown(page.close);
      await _resizeWords(page, 1);
      await selectByDrag(page, await page.rectOfWords('#rules', words));
      final before = (await chipRect(page))!;

      await _resizeWords(page, 1.4);
      final after = await chipRect(page);
      final selection = await page.rectOfWords('#rules', words);

      expect(after, isNot(before));
      expect(after, standsAbove(selection));
    },
  );
}
