import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/shell/image_marks.dart' show ImageMarker;
import 'package:ruddr_flutter/src/shell/message_images.dart';

import '../shell/notes_test.dart' show noteCard, textField;
import '../shell/page_one_margin_test.dart' show marginBackend;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart' show settle;
import '../support/phone_decision.dart' show onDecision, showPhoneDecision;
import '../support/phone_decision_fixtures.dart';
import 'images_test.dart' show pushSearch;
import 'note_images_test.dart' show larchNote, openNotesOnPhone;
import 'page_note_images_test.dart' show openN4;
import 'page_notes_test.dart' show inSheet;
import '../shell/note_images_test.dart' show openAtEnd;
import '../support/semantics.dart';

// Every message box on the phone keeps each chip a word of its own, so that
// its keyboard never reads one as a letter of the word you type, and a
// picture's chip opens its picture while you write, the box keeping the
// keys (A343). The keyboard reads the word around the caret, to the
// whitespace on each side of it.

/// The screenshot the clip picks, by its file's name.
final picked = YourImage(name: 'search-today.png', bytes: searchScreen());

/// Writes [words] in the open chat's composer on the phone and has the
/// keyboard insert a GIF after them.
Future<void> writeThenInsertGif(WidgetTester tester, String words) async {
  await tester.enterText(composerField, words);
  await tester.pump();
  await insertFromKeyboard(
    tester,
    mimeType: 'image/gif',
    bytes: gifDot,
    uri: 'content://com.google.android.inputmethod.latin/sticker.gif',
  );
}

/// Lets the chips' row open in over the words, taps the picture on the
/// first picture's chip under [within], and lets the picture open whole.
Future<void> tapChip(WidgetTester tester, Finder within) async {
  await settle(tester);
  await tester.tap(
    find
        .descendant(
          of: find.descendant(of: within, matching: find.byType(ImageChip)),
          matching: find.byType(Image),
        )
        .first,
  );
  await settle(tester);
}

/// Taps the picture open whole, which closes it, and lets it fold back.
Future<void> tapPictureWhole(WidgetTester tester) async {
  await tester.tap(find.byType(WholeImage));
  await settle(tester);
}

/// How many pictures show whole, and whether the field [field] finds has
/// the keys.
(int, bool) wholeAndKeys(WidgetTester tester, Finder field) =>
    (find.byType(WholeImage).evaluate().length, hasKeys(tester, field));

void main() {
  readsSemantics();

  group('Given Search pushed on the phone,', () {
    Future<void> pushIt(WidgetTester tester) => pushSearch(
      tester,
      FakeBackend(chats: ChatState.atRest),
      at: DateTime(2026, 11, 6, 14, 32),
    );

    testWidgets(
      "when 'that is terrible ' is written in its composer, the keyboard inserts a GIF after it and writes '.' in place of the space after its chip, "
      "then the keyboard reads '.' as the word around the caret, the chip a word of its own before it.",
      (tester) async {
        await pushIt(tester);

        await writeThenInsertGif(tester, 'that is terrible ');
        await keyboardWritesAfterChip(tester, composerField, '.');

        final value = fieldValueOf(tester, composerField);
        expect(
          (wordAtCaret(value), withCaret(value)),
          ('.', 'that is terrible <1> .|'),
        );
      },
    );

    testWidgets(
      "when 'Compare this' and a new line are written in its composer, the keyboard inserts a GIF after them and puts the caret at the end of the first line, "
      "then the keyboard reads 'this' as the word around the caret, the chip on the next line.",
      (tester) async {
        await pushIt(tester);

        await writeThenInsertGif(tester, 'Compare this\n');
        await keyboardPutsCaretAtEndOfLine(tester, composerField, 0);

        final value = fieldValueOf(tester, composerField);
        expect(
          (wordAtCaret(value), withCaret(value)),
          ('this', 'Compare this|\n <1> '),
        );
      },
    );

    testWidgets(
      "when 'Compare this' and a new line are written in its composer, the keyboard inserts a GIF after them, puts the caret at the end of the first line and takes that line's end, "
      "then the keyboard reads 'this' as the word around the caret, the chip a word of its own after it.",
      (tester) async {
        await pushIt(tester);

        await writeThenInsertGif(tester, 'Compare this\n');
        await keyboardPutsCaretAtEndOfLine(tester, composerField, 0);
        await keyboardJoinsNextLine(tester, composerField);

        final value = fieldValueOf(tester, composerField);
        expect(
          (wordAtCaret(value), withCaret(value)),
          ('this', 'Compare this| <1> '),
        );
      },
    );

    testWidgets(
      "when 'Compare this ' is written in its composer, the keyboard inserts a GIF after it, and the end of the GIF's chip is tapped, "
      'then the caret stays after the chip.',
      (tester) async {
        await pushIt(tester);

        await writeThenInsertGif(tester, 'Compare this ');
        await settle(tester);
        final marker = tester.getRect(
          find.descendant(
            of: composerField,
            matching: find.byType(ImageMarker),
          ),
        );
        await tester.tapAt(marker.centerRight + const Offset(1, 0));
        await tester.pump(kDoubleTapTimeout);

        expect(
          withCaret(fieldValueOf(tester, composerField)),
          'Compare this <1> |',
        );
      },
    );

    testWidgets(
      "when 'Compare this ' is written in its composer, the keyboard inserts a GIF after it, and the number on the GIF's chip is tapped, "
      'then the GIF opens whole, its chip still waiting.',
      (tester) async {
        await pushIt(tester);

        await writeThenInsertGif(tester, 'Compare this ');
        await settle(tester);
        await tester.tap(
          find.descendant(of: find.byType(ImageChip), matching: find.text('1')),
        );
        await settle(tester);

        expect(
          (
            find.byType(WholeImage).evaluate().length,
            find.byType(ImageChip).evaluate().length,
          ),
          (1, 1),
        );
      },
    );

    testWidgets(
      "when 'Compare this ' is written in its composer, the keyboard inserts a GIF after it and puts the caret after 'Compare', and the GIF's chip is tapped, "
      'then the GIF opens whole, the composer keeping the keys.',
      (tester) async {
        await pushIt(tester);

        await writeThenInsertGif(tester, 'Compare this ');
        await keyboardPutsCaretAfter(tester, composerField, 'Compare');
        await tapChip(tester, find.byType(ImageChips));

        expect(wholeAndKeys(tester, composerField), (1, true));
      },
    );

    testWidgets(
      "when 'Compare this ' is written in its composer, the keyboard inserts a GIF after it and puts the caret after 'Compare', and its chip is tapped, and the GIF it opens whole tapped in turn, "
      "then the composer keeps the keys, its words and the caret after 'Compare'.",
      (tester) async {
        await pushIt(tester);

        await writeThenInsertGif(tester, 'Compare this ');
        await keyboardPutsCaretAfter(tester, composerField, 'Compare');
        await tapChip(tester, find.byType(ImageChips));
        await tapPictureWhole(tester);

        expect(
          (
            hasKeys(tester, composerField),
            withCaret(fieldValueOf(tester, composerField)),
          ),
          (true, 'Compare| this <1> '),
        );
      },
    );
  });

  group(
    "Given Design pages open on the phone, the decisions page with your open note n4 in its sheet, the clip picking a screenshot,",
    () {
      // Its sheet is found by its label, which a test reads as it runs.
      Finder field() => inSheet(find.byType(EditableText));
      Finder clip() => inSheet(find.bySemanticsLabel('Attach an image'));

      Future<void> openIt(WidgetTester tester) =>
          openN4(tester, marginBackend(), picked: picked);

      testWidgets(
        "when 'that is terrible ' is written in its reply's box, the screenshot attached after it, and the keyboard writes '.' in place of the space after its chip, "
        "then the keyboard reads '.' as the word around the caret, the chip a word of its own before it.",
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'that is terrible ');
          await keyboardWritesAfterChip(tester, field(), '.');

          final value = fieldValueOf(tester, field());
          expect(
            (wordAtCaret(value), withCaret(value)),
            ('.', 'that is terrible <1> .|'),
          );
        },
      );

      testWidgets(
        "when 'Compare this' and a new line are written in its reply's box, the screenshot attached after them, and the keyboard puts the caret at the end of the first line, "
        "then the keyboard reads 'this' as the word around the caret, the chip on the next line.",
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'Compare this\n');
          await keyboardPutsCaretAtEndOfLine(tester, field(), 0);

          final value = fieldValueOf(tester, field());
          expect(
            (wordAtCaret(value), withCaret(value)),
            ('this', 'Compare this|\n <1> '),
          );
        },
      );

      testWidgets(
        "when 'Compare this' and a new line are written in its reply's box, the screenshot attached after them, and the keyboard puts the caret at the end of the first line and takes that line's end, "
        "then the keyboard reads 'this' as the word around the caret, the chip a word of its own after it.",
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'Compare this\n');
          await keyboardPutsCaretAtEndOfLine(tester, field(), 0);
          await keyboardJoinsNextLine(tester, field());

          final value = fieldValueOf(tester, field());
          expect(
            (wordAtCaret(value), withCaret(value)),
            ('this', 'Compare this| <1> '),
          );
        },
      );

      testWidgets(
        "when 'Compare this ' is written in its reply's box, the screenshot attached after it, the keyboard puts the caret after 'Compare', and the screenshot's chip is tapped, "
        'then the screenshot opens whole, the box keeping the keys.',
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'Compare this ');
          await keyboardPutsCaretAfter(tester, field(), 'Compare');
          await tapChip(tester, inSheet(find.byType(ImageChips)));

          expect(wholeAndKeys(tester, field()), (1, true));
        },
      );

      testWidgets(
        "when 'Compare this ' is written in its reply's box, the screenshot attached after it, the keyboard puts the caret after 'Compare', and its chip is tapped, and the screenshot it opens whole tapped in turn, "
        "then the box keeps the keys, its words and the caret after 'Compare'.",
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'Compare this ');
          await keyboardPutsCaretAfter(tester, field(), 'Compare');
          await tapChip(tester, inSheet(find.byType(ImageChips)));
          await tapPictureWhole(tester);

          expect(
            (
              hasKeys(tester, field()),
              withCaret(fieldValueOf(tester, field())),
            ),
            (true, 'Compare| this <1> '),
          );
        },
      );
    },
  );

  group(
    'Given P13 the one decision waiting on you, open on its own screen, the clip picking a screenshot,',
    () {
      Finder field() => onDecision(find.byType(EditableText));
      Finder clip() => onDecision(find.bySemanticsLabel('Attach an image'));

      Future<void> openIt(WidgetTester tester) => showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(decisions: PhoneDecisionPage.p13Alone),
        PhoneDecisionPage.p13.id,
        overrides: [
          GivenImages(files: [picked]).override,
        ],
      );

      testWidgets(
        "when 'that is terrible ' is written in its note field, the screenshot attached after it, and the keyboard writes '.' in place of the space after its chip, "
        "then the keyboard reads '.' as the word around the caret, the chip a word of its own before it.",
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'that is terrible ');
          await keyboardWritesAfterChip(tester, field(), '.');

          final value = fieldValueOf(tester, field());
          expect(
            (wordAtCaret(value), withCaret(value)),
            ('.', 'that is terrible <1> .|'),
          );
        },
      );

      testWidgets(
        "when 'Compare this' and a new line are written in its note field, the screenshot attached after them, and the keyboard puts the caret at the end of the first line, "
        "then the keyboard reads 'this' as the word around the caret, the chip on the next line.",
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'Compare this\n');
          await keyboardPutsCaretAtEndOfLine(tester, field(), 0);

          final value = fieldValueOf(tester, field());
          expect(
            (wordAtCaret(value), withCaret(value)),
            ('this', 'Compare this|\n <1> '),
          );
        },
      );

      testWidgets(
        "when 'Compare this' and a new line are written in its note field, the screenshot attached after them, and the keyboard puts the caret at the end of the first line and takes that line's end, "
        "then the keyboard reads 'this' as the word around the caret, the chip a word of its own after it.",
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'Compare this\n');
          await keyboardPutsCaretAtEndOfLine(tester, field(), 0);
          await keyboardJoinsNextLine(tester, field());

          final value = fieldValueOf(tester, field());
          expect(
            (wordAtCaret(value), withCaret(value)),
            ('this', 'Compare this| <1> '),
          );
        },
      );

      testWidgets(
        "when 'Compare this ' is written in its note field, the screenshot attached after it, the keyboard puts the caret after 'Compare', and the screenshot's chip is tapped, "
        'then the screenshot opens whole, the field keeping the keys.',
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'Compare this ');
          await keyboardPutsCaretAfter(tester, field(), 'Compare');
          await tapChip(tester, onDecision(find.byType(ImageChips)));

          expect(wholeAndKeys(tester, field()), (1, true));
        },
      );

      testWidgets(
        "when 'Compare this ' is written in its note field, the screenshot attached after it, the keyboard puts the caret after 'Compare', and its chip is tapped, and the screenshot it opens whole tapped in turn, "
        "then the field keeps the keys, its words and the caret after 'Compare'.",
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'Compare this ');
          await keyboardPutsCaretAfter(tester, field(), 'Compare');
          await tapChip(tester, onDecision(find.byType(ImageChips)));
          await tapPictureWhole(tester);

          expect(
            (
              hasKeys(tester, field()),
              withCaret(fieldValueOf(tester, field())),
            ),
            (true, 'Compare| this <1> '),
          );
        },
      );
    },
  );

  group(
    "Given Larch's Notes open on the phone, its note on Search's empty state open, the clip picking a screenshot,",
    () {
      final card = noteCard("Search's empty state");
      Finder field() => textField(card);
      Finder clip() => find.descendant(
        of: card,
        matching: find.bySemanticsLabel('Attach an image'),
      );

      Future<void> openIt(WidgetTester tester) async {
        await openNotesOnPhone(tester, larchNote(), picked: [picked]);
        await openAtEnd(tester, card);
      }

      testWidgets(
        "when its words are made 'that is terrible ', the screenshot attached after them, and the keyboard writes '.' in place of the space after its chip, "
        "then the keyboard reads '.' as the word around the caret, the chip a word of its own before it.",
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'that is terrible ');
          await keyboardWritesAfterChip(tester, field(), '.');

          final value = fieldValueOf(tester, field());
          expect(
            (wordAtCaret(value), withCaret(value)),
            ('.', 'that is terrible <1> .|'),
          );
        },
      );

      testWidgets(
        "when its words are made 'Compare this' and a new line, the screenshot attached after them, and the keyboard puts the caret at the end of the first line, "
        "then the keyboard reads 'this' as the word around the caret, the chip on the next line.",
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'Compare this\n');
          await keyboardPutsCaretAtEndOfLine(tester, field(), 0);

          final value = fieldValueOf(tester, field());
          expect(
            (wordAtCaret(value), withCaret(value)),
            ('this', 'Compare this|\n <1> '),
          );
        },
      );

      testWidgets(
        "when its words are made 'Compare this' and a new line, the screenshot attached after them, and the keyboard puts the caret at the end of the first line and takes that line's end, "
        "then the keyboard reads 'this' as the word around the caret, the chip a word of its own after it.",
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'Compare this\n');
          await keyboardPutsCaretAtEndOfLine(tester, field(), 0);
          await keyboardJoinsNextLine(tester, field());

          final value = fieldValueOf(tester, field());
          expect(
            (wordAtCaret(value), withCaret(value)),
            ('this', 'Compare this| <1> '),
          );
        },
      );

      testWidgets(
        "when its words are made 'Compare this ', the screenshot attached after them, the keyboard puts the caret after 'Compare', and the screenshot's chip is tapped, "
        'then the screenshot opens whole, the box keeping the keys.',
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'Compare this ');
          await keyboardPutsCaretAfter(tester, field(), 'Compare');
          await tapChip(tester, card);

          expect(wholeAndKeys(tester, field()), (1, true));
        },
      );

      testWidgets(
        "when its words are made 'Compare this ', the screenshot attached after them, the keyboard puts the caret after 'Compare', and its chip is tapped, and the screenshot it opens whole tapped in turn, "
        "then the note stays open, its box keeping the keys, its words and the caret after 'Compare'.",
        (tester) async {
          await openIt(tester);

          await writeThenAttach(tester, field(), clip(), 'Compare this ');
          await keyboardPutsCaretAfter(tester, field(), 'Compare');
          await tapChip(tester, card);
          await tapPictureWhole(tester);

          expect(
            (
              hasKeys(tester, field()),
              withCaret(fieldValueOf(tester, field())),
            ),
            (true, 'Compare| this <1> '),
          );
        },
      );
    },
  );
}
