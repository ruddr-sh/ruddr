import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/image_marks.dart' show ImageMarker;

import '../shell/mention_picker_test.dart' show showDesignPages, writeAndSettle;
import '../shell/note_images_test.dart' show openAtEnd;
import '../shell/notes_test.dart' show noteCard, textField;
import '../shell/page_one_margin_test.dart' show marginBackend;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/mention_fixtures.dart';
import '../support/mentions.dart' show mentionList;
import '../support/motion.dart' show settle;
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/phone_decision.dart' show onDecision, showPhoneDecision;
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart' show ShortcutsPage, showCoordinator;
import 'box_chips_test.dart' show picked, writeThenInsertGif;
import 'images_test.dart' show pushSearch;
import 'note_images_test.dart' show larchNote, openNotesOnPhone;
import 'page_note_images_test.dart' show openN4;
import 'page_notes_test.dart' show inSheet;

// On the phone too, the space after a chip is a space like any other, and with
// the caret right against the chip its keyboard still reads none of it as the
// word you type (A698; L173, A343).

/// What the keyboard reads as the word around the caret in the field [field]
/// finds, and the field's words and caret.
(String, String) readAtCaret(WidgetTester tester, Finder field) {
  final value = fieldValueOf(tester, field);
  return (wordAtCaret(value), withCaret(value));
}

void main() {
  readsSemantics();

  group(
    "Given Search pushed on the phone, 'Like this ' written in its box and a GIF inserted after it by the keyboard,",
    () {
      Future<void> insertIt(WidgetTester tester) async {
        await pushSearch(
          tester,
          FakeBackend(chats: ChatState.atRest),
          at: DateTime(2026, 11, 6, 14, 32),
        );
        await writeThenInsertGif(tester, 'Like this ');
      }

      testWidgets(
        'when the keyboard deletes once, '
        'then the space goes alone, and the keyboard reads no word at the caret, right against the chip.',
        (tester) async {
          await insertIt(tester);

          await keyboardDeletes(tester, composerField);

          expect(readAtCaret(tester, composerField), ('', 'Like this <1>|'));
        },
      );

      testWidgets(
        "when the keyboard deletes once and writes '?', "
        "then the keyboard reads '?' alone as the word at the caret, right against the chip.",
        (tester) async {
          await insertIt(tester);

          await keyboardDeletes(tester, composerField);
          await typeInComposer(tester, '?');

          expect(readAtCaret(tester, composerField), ('?', 'Like this <1>?|'));
        },
      );

      testWidgets('when the keyboard deletes twice, '
          'then the chip goes whole.', (tester) async {
        await insertIt(tester);

        await keyboardDeletes(tester, composerField);
        await keyboardDeletes(tester, composerField);

        expect(readAtCaret(tester, composerField), ('', 'Like this |'));
      });

      testWidgets(
        "when the chip's start is tapped, "
        'then the keyboard reads no word at the caret, right before the chip.',
        (tester) async {
          await insertIt(tester);
          await settle(tester);

          final marker = tester.getRect(
            find.descendant(
              of: composerField,
              matching: find.byType(ImageMarker),
            ),
          );
          await tester.tapAt(marker.centerLeft + const Offset(1, 0));
          await tester.pump(kDoubleTapTimeout);

          expect(readAtCaret(tester, composerField), ('', 'Like this |<1> '));
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open on the phone and app-reviewer picked for 'Ask @app-r', "
    "when the keyboard deletes once and writes 's', "
    "then the keyboard reads 's' alone as the word at the caret, right against the chip.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await showDesignPages(tester, MentionsPage.backend());
      await writeAndSettle(tester, 'Ask @app-r');
      await tester.tap(
        find.descendant(of: mentionList, matching: find.text('app-reviewer')),
      );
      await settle(tester);

      await keyboardDeletes(tester, composerField);
      await typeInComposer(tester, 's');

      expect(readAtCaret(tester, composerField), ('s', 'Ask <@>s|'));
    },
  );

  testWidgets(
    r"Given Ruddr Coordinator open on the phone, 'Use ' written in its box, simplify picked after it and the space after its chip deleted, "
    "when the keyboard writes 'x', the first letter of a word it composes, "
    "then a space comes between them, and the keyboard goes on composing 'x' after it.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await showCoordinator(tester, ShortcutsPage.backend());
      await writeAndSettle(tester, r'Use $simp');
      await tester.tap(find.text('simplify').last);
      await settle(tester);
      await keyboardDeletes(tester, composerField);

      final before = fieldValueOf(tester, composerField);
      final caret = before.selection.baseOffset;
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: before.text.replaceRange(caret, caret, 'x'),
          selection: TextSelection.collapsed(offset: caret + 1),
          composing: TextRange(start: caret, end: caret + 1),
        ),
      );
      await tester.pump();

      final value = fieldValueOf(tester, composerField);
      expect(
        (withCaret(value), value.composing.textInside(value.text)),
        ('Use <@> x|', 'x'),
      );
    },
  );

  testWidgets(
    "Given your open note n4 in the decisions page's sheet, 'Like this ' written in its reply's box and a screenshot attached after it, "
    'when the keyboard deletes once, '
    'then the space goes alone, and the keyboard reads no word at the caret, right against the chip.',
    (tester) async {
      await openN4(tester, marginBackend(), picked: picked);
      final field = inSheet(find.byType(EditableText));
      final clip = inSheet(find.bySemanticsLabel('Attach an image'));
      await writeThenAttach(tester, field, clip, 'Like this ');

      await keyboardDeletes(tester, field);

      expect(readAtCaret(tester, field), ('', 'Like this <1>|'));
    },
  );

  testWidgets(
    "Given P13 on its own screen, 'Like this ' written in its note field and a screenshot attached after it, "
    'when the keyboard deletes once, '
    'then the space goes alone, and the keyboard reads no word at the caret, right against the chip.',
    (tester) async {
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(decisions: PhoneDecisionPage.p13Alone),
        PhoneDecisionPage.p13.id,
        overrides: [
          GivenImages(files: [picked]).override,
        ],
      );
      final field = onDecision(find.byType(EditableText));
      final clip = onDecision(find.bySemanticsLabel('Attach an image'));
      await writeThenAttach(tester, field, clip, 'Like this ');

      await keyboardDeletes(tester, field);

      expect(readAtCaret(tester, field), ('', 'Like this <1>|'));
    },
  );

  testWidgets(
    "Given a note open in Larch's Notes, its words made 'Like this ' and a screenshot attached after them, "
    'when the keyboard deletes once, '
    'then the space goes alone, and the keyboard reads no word at the caret, right against the chip.',
    (tester) async {
      final card = noteCard("Search's empty state");
      final field = textField(card);
      final clip = find.descendant(
        of: card,
        matching: find.bySemanticsLabel('Attach an image'),
      );
      await openNotesOnPhone(tester, larchNote(), picked: [picked]);
      await openAtEnd(tester, card);
      await writeThenAttach(tester, field, clip, 'Like this ');

      await keyboardDeletes(tester, field);

      expect(readAtCaret(tester, field), ('', 'Like this <1>|'));
    },
  );
}
