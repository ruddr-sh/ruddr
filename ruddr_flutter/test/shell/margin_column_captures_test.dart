import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart' show mouseIn;
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'margin_column_test.dart' show elsewhereBackend, farRow, showElsewhere;
import 'page_margin_piles_test.dart' show elsewhereCard;

// Captures of a page's margin in one column (margin/p1 A), for the
// coordinator to hold to page 89's One column states, at the size page 89
// draws the margin: six threads opened (fit), a pile stepped a card (more),
// and a rest on the third of six (rest), in each theme. The pile is of
// fourteen: six all show in a margin that tall, as margin/p1 A has them.

/// The window whose page's margin stands as page 89 draws it, 376 by 743.
const _page89Window = Size(1280, 820);

void main() {
  readsSemantics();

  testWidgets(
    "Given v1 given the window page 89 draws the margin in, with six notes of yours on its Try it state, which the page doesn't show, in the light theme, "
    'when its threads open beside it and the margin is captured, '
    "then the capture is as wide as the margin.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showElsewhere(tester, elsewhereBackend(6), size: _page89Window);

      final size = await captureElement(
        tester,
        theMargin,
        'margin-column.fit.light',
      );

      expect(
        size.width,
        closeTo(
          tester.getRect(theMargin).width * tester.view.devicePixelRatio,
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given v1 given the window page 89 draws the margin in, with fourteen notes of yours on its Try it state, which the page doesn't show, in the light theme, "
    "when its threads open beside it, the pile's count is clicked once and the margin is captured, "
    "then the capture is as wide as the margin.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showElsewhere(tester, elsewhereBackend(14), size: _page89Window);
      await tester.tap(farRow);
      await settle(tester);

      final size = await captureElement(
        tester,
        theMargin,
        'margin-column.more.light',
      );

      expect(
        size.width,
        closeTo(
          tester.getRect(theMargin).width * tester.view.devicePixelRatio,
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given v1 given the window page 89 draws the margin in, with six notes of yours on its Try it state, which the page doesn't show, in the light theme, "
    'when its threads open beside it, the pointer rests on the third card and the margin is captured, '
    "then the capture is as wide as the margin.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showElsewhere(tester, elsewhereBackend(6), size: _page89Window);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(elsewhereCard(2)));
      await tester.pump(Motion.cardRest);
      await settle(tester);

      final size = await captureElement(
        tester,
        theMargin,
        'margin-column.rest.light',
      );

      expect(
        size.width,
        closeTo(
          tester.getRect(theMargin).width * tester.view.devicePixelRatio,
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given v1 given the window page 89 draws the margin in, with six notes of yours on its Try it state, which the page doesn't show, in the dark theme, "
    'when its threads open beside it and the margin is captured, '
    "then the capture is as wide as the margin.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showElsewhere(tester, elsewhereBackend(6), size: _page89Window);

      final size = await captureElement(
        tester,
        theMargin,
        'margin-column.fit.dark',
      );

      expect(
        size.width,
        closeTo(
          tester.getRect(theMargin).width * tester.view.devicePixelRatio,
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given v1 given the window page 89 draws the margin in, with fourteen notes of yours on its Try it state, which the page doesn't show, in the dark theme, "
    "when its threads open beside it, the pile's count is clicked once and the margin is captured, "
    "then the capture is as wide as the margin.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showElsewhere(tester, elsewhereBackend(14), size: _page89Window);
      await tester.tap(farRow);
      await settle(tester);

      final size = await captureElement(
        tester,
        theMargin,
        'margin-column.more.dark',
      );

      expect(
        size.width,
        closeTo(
          tester.getRect(theMargin).width * tester.view.devicePixelRatio,
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given v1 given the window page 89 draws the margin in, with six notes of yours on its Try it state, which the page doesn't show, in the dark theme, "
    'when its threads open beside it, the pointer rests on the third card and the margin is captured, '
    "then the capture is as wide as the margin.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showElsewhere(tester, elsewhereBackend(6), size: _page89Window);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(elsewhereCard(2)));
      await tester.pump(Motion.cardRest);
      await settle(tester);

      final size = await captureElement(
        tester,
        theMargin,
        'margin-column.rest.dark',
      );

      expect(
        size.width,
        closeTo(
          tester.getRect(theMargin).width * tester.view.devicePixelRatio,
          1,
        ),
      );
    },
  );
}
