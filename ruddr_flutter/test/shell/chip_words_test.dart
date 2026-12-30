import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart'
    show decisionWords, showDecision, writeInDecision;
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/mention_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'composer_images_test.dart' show attachImages, openSearch;
import 'mention_picker_test.dart' show press, showDesignPages, writeAndSettle;
import 'note_images_test.dart' show notesWithPicture, openNotes;
import 'notes_test.dart' show noteCard, textField;
import 'page_pane_test.dart' show pageWords, ruleClicked;

// A picture's chip, over the words, opens its picture while you write, the
// box keeping the keys (A343). Nor does the word a phone's keyboard reads
// around the caret ever hold a chip; what a chip's spaces are to the keys is
// chip_spaces_test.dart's.

/// The screenshot the clip picks, by its file's name.
final picked = YourImage(name: 'search-today.png', bytes: searchScreen());

/// Opens Search on the desktop, the clip picking [picked], writes [words]
/// in its composer and attaches [picked] after the first [after] in them,
/// as the caret stands there.
Future<void> attachInSearch(
  WidgetTester tester, {
  required String words,
  required String after,
}) async {
  await openSearch(
    tester,
    FakeBackend(chats: ChatState.atRest),
    GivenImages(files: [picked]),
    at: DateTime(2026, 11, 6, 14, 32),
  );
  await writeInComposer(tester, words);
  await tester.pump();
  await keyboardPutsCaretAfter(tester, composerField, after);
  await attachImages(tester);
  await tester.pump();
}

/// Lets the chips' row open in over the words, clicks the first picture's
/// chip, and lets the picture open whole.
Future<void> clickChip(WidgetTester tester) async {
  await settle(tester);
  await tester.tap(find.byType(ImageChip).first, kind: PointerDeviceKind.mouse);
  await settle(tester);
}

/// Clicks the first picture's chip, and once the picture opens whole,
/// presses Escape and lets it fold back.
Future<void> clickChipThenEscape(WidgetTester tester) async {
  await clickChip(tester);
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await settle(tester);
}

/// How many pictures show whole, and whether the field [field] finds has
/// the keys.
(int, bool) wholeAndKeys(WidgetTester tester, Finder field) =>
    (find.byType(WholeImage).evaluate().length, hasKeys(tester, field));

void main() {
  group(
    "Given Search open on the desktop, 'Compare this ' written in its composer, a screenshot attached after it and the caret put after 'Compare',",
    () {
      Future<void> attachIt(WidgetTester tester) async {
        await attachInSearch(
          tester,
          words: 'Compare this ',
          after: 'Compare this ',
        );
        await keyboardPutsCaretAfter(tester, composerField, 'Compare');
      }

      testWidgets("when the screenshot's chip is clicked, "
          'then the screenshot opens whole, the composer keeping the keys.', (
        tester,
      ) async {
        await attachIt(tester);

        await clickChip(tester);

        expect(wholeAndKeys(tester, composerField), (1, true));
      });

      testWidgets(
        "when the screenshot's chip is clicked and Enter pressed once the screenshot opens whole, "
        "then the screenshot still shows whole, and the composer keeps its words and the caret after 'Compare', sending nothing.",
        (tester) async {
          await attachIt(tester);

          await clickChip(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await settle(tester);

          expect(
            (
              find.byType(WholeImage).evaluate().length,
              withCaret(fieldValueOf(tester, composerField)),
            ),
            (1, 'Compare| this <1> '),
          );
        },
      );

      testWidgets(
        "when the screenshot's chip is clicked and Escape pressed once the screenshot opens whole, "
        "then the composer keeps the keys, its words and the caret after 'Compare'.",
        (tester) async {
          await attachIt(tester);

          await clickChipThenEscape(tester);

          expect(
            (
              hasKeys(tester, composerField),
              withCaret(fieldValueOf(tester, composerField)),
            ),
            (true, 'Compare| this <1> '),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages open, its team app-implementer, app-reviewer and light-implementer, '
    "when 'Ask @app-r' is written in its composer, Enter pressed, which picks app-reviewer's chip, and the keyboard writes '.' in place of the space after the chip, "
    'then the word the keyboard reads around the caret holds no chip.',
    (tester) async {
      await showDesignPages(tester, MentionsPage.backend());

      await writeAndSettle(tester, 'Ask @app-r');
      await press(tester, LogicalKeyboardKey.enter);
      await keyboardWritesAfterChip(tester, composerField, '.');

      final value = fieldValueOf(tester, composerField);
      expect((wordAtCaret(value), withCaret(value)), ('.', 'Ask <@>.|'));
    },
  );

  group(
    "Given the decisions page's rule clicked to note on the desktop, 'Compare this ' written in the new note's box, a screenshot pasted after it and the caret put after 'Compare',",
    () {
      Future<void> pasteIt(WidgetTester tester) async {
        final web = FakePageWeb();
        await startWithPage(
          tester,
          PagesPage.backend(),
          web,
          overrides: [GivenImages(clipboard: searchScreen()).override],
        );
        await openPageIn(tester);
        web.shown.tell(ruleClicked());
        await letPageSettle(tester);
        await tester.enterText(pageWords, 'Compare this ');
        await tester.pump();
        await pasteWithCtrlV(tester);
        await keyboardPutsCaretAfter(tester, pageWords, 'Compare');
      }

      testWidgets("when the screenshot's chip is clicked, "
          'then the screenshot opens whole, the box keeping the keys.', (
        tester,
      ) async {
        await pasteIt(tester);

        await clickChip(tester);

        expect(wholeAndKeys(tester, pageWords), (1, true));
      });

      testWidgets(
        "when the screenshot's chip is clicked and Escape pressed once the screenshot opens whole, "
        "then the box keeps the keys, its words and the caret after 'Compare'.",
        (tester) async {
          await pasteIt(tester);

          await clickChipThenEscape(tester);

          expect(
            (
              hasKeys(tester, pageWords),
              withCaret(fieldValueOf(tester, pageWords)),
            ),
            (true, 'Compare| this <1> '),
          );
        },
      );
    },
  );

  group(
    "Given P8 in the side panel of a desktop window, 'Compare this ' written in its field, a screenshot pasted after it and the caret put after 'Compare',",
    () {
      Future<void> pasteIt(WidgetTester tester) async {
        await showDecision(
          tester,
          DecisionsPage.backend(),
          DecisionsPage.p8.id,
          frame: FakeFrame(),
          overrides: [GivenImages(clipboard: searchScreen()).override],
        );
        await writeInDecision(tester, 'Compare this ');
        await pasteWithCtrlV(tester);
        await keyboardPutsCaretAfter(tester, decisionWords, 'Compare');
      }

      testWidgets("when the screenshot's chip is clicked, "
          'then the screenshot opens whole, the field keeping the keys.', (
        tester,
      ) async {
        await pasteIt(tester);

        await clickChip(tester);

        expect(wholeAndKeys(tester, decisionWords), (1, true));
      });

      testWidgets(
        "when the screenshot's chip is clicked and Escape pressed once the screenshot opens whole, "
        "then the field keeps the keys, its words and the caret after 'Compare'.",
        (tester) async {
          await pasteIt(tester);

          await clickChipThenEscape(tester);

          expect(
            (
              hasKeys(tester, decisionWords),
              withCaret(fieldValueOf(tester, decisionWords)),
            ),
            (true, 'Compare| this <1> '),
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Notes open on the desktop, its note on Search's empty state carrying a picture, opened with the caret put after 'Its',",
    () {
      final card = noteCard("Search's empty state");

      Future<void> openIt(WidgetTester tester) async {
        await openNotes(tester, notesWithPicture());
        await tester.tap(textField(card));
        await settle(tester);
        await keyboardPutsCaretAfter(tester, textField(card), 'Its');
      }

      testWidgets("when the picture's chip is clicked, "
          'then the picture opens whole, the note keeping the keys.', (
        tester,
      ) async {
        await openIt(tester);

        await clickChip(tester);

        expect(wholeAndKeys(tester, textField(card)), (1, true));
      });

      testWidgets(
        "when the picture's chip is clicked and Escape pressed once the picture opens whole, "
        "then the note stays open, keeping the keys, its words and the caret after 'Its'.",
        (tester) async {
          await openIt(tester);

          await clickChipThenEscape(tester);

          expect(
            (
              hasKeys(tester, textField(card)),
              withCaret(fieldValueOf(tester, textField(card))),
            ),
            (true, 'Its| empty state <1> needs a hint.'),
          );
        },
      );
    },
  );
}
