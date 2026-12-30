import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decision_text.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart';
import 'package:ruddr_flutter/src/shell/option_picture.dart' show DecisionSight;

import '../shell/page_one_margin_test.dart' show marginWeb;
import '../support/motion.dart';
import '../support/option_pictures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';
import 'page_answers_test.dart' show openP9InItsSheet;
import 'page_notes_test.dart' show inSheet;

// On the phone an option's page shows its picture as it did before the
// desktop's options placed theirs (small-r11/p1 A): over its words, as large
// as fits, and nothing opens over it. A page's question in the sheet has its
// options as the page's margin does, and a tap on a picture opens that one
// alone.

void main() {
  readsSemantics();

  group("Given an option's page on the phone, with a square picture,", () {
    Future<void> show(WidgetTester tester) async {
      await showPhoneDecision(
        tester,
        picturedBackend([
          optionWith(square, title: 'On LinkedIn', words: 'The whole story.'),
          optionWith(wide, title: 'On the site', words: 'One sentence more.'),
        ]),
        pictured().id,
      );
      await swipeLeft(tester);
    }

    testWidgets('when it shows, '
        'then the picture stands over its words, as wide as they are.', (
      tester,
    ) async {
      await show(tester);

      final picture = tester.getRect(
        onDecision(find.byType(CaptureWell)).hitTestable(),
      );
      final words = tester.getRect(
        find.ancestor(
          of: wordsOnDecision('The whole story.').hitTestable(),
          matching: find.byType(DecisionText),
        ),
      );
      expect(picture.bottom, lessThan(words.top));
      expect(picture.left, moreOrLessEquals(words.left, epsilon: 1));
      expect(picture.right, moreOrLessEquals(words.right, epsilon: 1));
      expect(picture.height, moreOrLessEquals(picture.width, epsilon: 1));
    });

    testWidgets('when you tap the picture, '
        'then nothing opens over the page.', (tester) async {
      await show(tester);

      await tester.tap(onDecision(find.byType(CaptureWell)).hitTestable());
      await tester.pump();
      await settle(tester);

      expect(find.byType(WholeImage), findsNothing);
    });
  });

  group(
    "Given a page on the phone, its question's A with a phone's screen and B with a square picture,",
    () {
      Future<void> start(WidgetTester tester) => startPhoneWithPage(
        tester,
        picturedOnPage([
          optionWith(phoneScreen, title: 'On a phone', words: 'The same.'),
          optionWith(square, title: 'On LinkedIn', words: 'The whole story.'),
        ]),
        marginWeb(),
      );

      testWidgets(
        'when its question shows whole in its sheet, '
        "then A's picture is two thirds as tall as what you see at the most.",
        (tester) async {
          await start(tester);

          await openP9InItsSheet(tester);

          final picture = tester.getRect(inSheet(captureOf('A')));
          final seen = tester.getRect(inSheet(find.byType(DecisionSight)));
          expect(picture.height, lessThanOrEqualTo(seen.height * 2 / 3 + 1));
        },
      );

      testWidgets("when you tap A's picture in its sheet, "
          'then it opens alone over the screen, named by A, with no arrows.', (
        tester,
      ) async {
        await start(tester);
        await openP9InItsSheet(tester);
        final picture = inSheet(captureOf('A'));
        await tester.ensureVisible(picture);
        await settle(tester);

        await tester.tap(picture);
        await letPageSettle(tester);

        expect(openedAs('A · On a phone'), findsOneWidget);
        expect(
          [
            for (final arrow in ['The option before', 'The next option'])
              find.bySemanticsLabel(arrow).evaluate().length,
          ],
          [0, 0],
        );
      });
    },
  );
}
