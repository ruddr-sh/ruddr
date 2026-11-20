import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/image_marks.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import 'images_test.dart' show pushSearch;

// An image's marker stands as a word of its own in the composer (L173):
// the phone's keyboard reads the word before the caret, and took the
// marker, a character of Unicode's private use area, for part of it,
// suggesting an emoji of Japan's carriers from it.

/// The composer's field's editing value.
TextEditingValue fieldValue(WidgetTester tester) =>
    tester.widget<EditableText>(composerField).controller.value;

/// The word the keyboard reads before the caret: what stands between the
/// caret and the space or line before it.
String wordBeforeCaret(WidgetTester tester) {
  final value = fieldValue(tester);
  final before = value.text.substring(0, value.selection.baseOffset);
  return before.split(RegExp(r'\s')).last;
}

/// Pushes Search on the phone at 14:32 on [backend], writes 'Compare this
/// with B.' in its composer, puts the caret [at] that offset, and has the
/// keyboard insert a GIF there.
Future<void> insertGifAt(
  WidgetTester tester,
  FakeBackend backend, {
  required int at,
}) async {
  await pushSearch(tester, backend, at: DateTime(2026, 11, 6, 14, 32));
  await tester.showKeyboard(composerField);
  await writeInComposer(tester, 'Compare this with B.');
  tester.widget<EditableText>(composerField).controller.selection =
      TextSelection.collapsed(offset: at);
  await insertFromKeyboard(
    tester,
    mimeType: 'image/gif',
    bytes: gifDot,
    uri: 'content://com.google.android.inputmethod.latin/sticker.gif',
  );
}

void main() {
  group(
    "Given Search pushed on the phone with 'Compare this with B.' written in its composer, "
    "the caret mid-word, after 'Comp',",
    () {
      testWidgets('when the keyboard inserts a GIF, '
          'then its marker stands with a space on each side.', (tester) async {
        await insertGifAt(
          tester,
          FakeBackend(chats: ChatState.atRest),
          at: 'Comp'.length,
        );

        expect(drawnInComposer(tester), 'Comp <1> are this with B.');
      });

      testWidgets('when the keyboard inserts a GIF, '
          'then the word before the caret holds no marker.', (tester) async {
        await insertGifAt(
          tester,
          FakeBackend(chats: ChatState.atRest),
          at: 'Comp'.length,
        );

        expect(wordBeforeCaret(tester).codeUnits.any(isImageMark), isFalse);
      });

      testWidgets('when the keyboard inserts a GIF, '
          'then the composing region holds no marker.', (tester) async {
        await insertGifAt(
          tester,
          FakeBackend(chats: ChatState.atRest),
          at: 'Comp'.length,
        );
        final value = fieldValue(tester);

        expect(
          value.composing.isValid &&
              value.composing.textInside(value.text).codeUnits.any(isImageMark),
          isFalse,
        );
      });

      testWidgets('when the keyboard inserts a GIF and Send is tapped, '
          "then the agent gets 'Comp [image 1] are this with B.'.", (
        tester,
      ) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await insertGifAt(tester, backend, at: 'Comp'.length);

        await tester.tap(find.byType(SendButton));
        await tester.pump();

        expect(backend.sent, [
          (ChatState.search.id, 'Comp [image 1] are this with B.'),
        ]);
      });
    },
  );

  group(
    "Given Search pushed on the phone with 'Compare this with B.' written in its composer, "
    "the caret at a word's end, after 'Compare this',",
    () {
      testWidgets('when the keyboard inserts a GIF, '
          'then its marker stands with a space on each side.', (tester) async {
        await insertGifAt(
          tester,
          FakeBackend(chats: ChatState.atRest),
          at: 'Compare this'.length,
        );

        expect(drawnInComposer(tester), 'Compare this <1> with B.');
      });

      testWidgets('when the keyboard inserts a GIF, '
          'then the word before the caret holds no marker.', (tester) async {
        await insertGifAt(
          tester,
          FakeBackend(chats: ChatState.atRest),
          at: 'Compare this'.length,
        );

        expect(wordBeforeCaret(tester).codeUnits.any(isImageMark), isFalse);
      });

      testWidgets('when the keyboard inserts a GIF, '
          'then the composing region holds no marker.', (tester) async {
        await insertGifAt(
          tester,
          FakeBackend(chats: ChatState.atRest),
          at: 'Compare this'.length,
        );
        final value = fieldValue(tester);

        expect(
          value.composing.isValid &&
              value.composing.textInside(value.text).codeUnits.any(isImageMark),
          isFalse,
        );
      });

      testWidgets('when the keyboard inserts a GIF and Send is tapped, '
          "then the agent gets 'Compare this [image 1] with B.'.", (
        tester,
      ) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await insertGifAt(tester, backend, at: 'Compare this'.length);

        await tester.tap(find.byType(SendButton));
        await tester.pump();

        expect(backend.sent, [
          (ChatState.search.id, 'Compare this [image 1] with B.'),
        ]);
      });
    },
  );

  group(
    "Given Search pushed on the phone with 'Compare this' written in its composer, "
    'the caret at its end,',
    () {
      testWidgets(
        'when the keyboard inserts a GIF, '
        'then its marker stands after a space, a space after it, and the caret past that space, three after the word.',
        (tester) async {
          await pushSearch(
            tester,
            FakeBackend(chats: ChatState.atRest),
            at: DateTime(2026, 11, 6, 14, 32),
          );
          await tester.showKeyboard(composerField);
          await writeInComposer(tester, 'Compare this');

          await insertFromKeyboard(
            tester,
            mimeType: 'image/gif',
            bytes: gifDot,
            uri: 'content://com.google.android.inputmethod.latin/sticker.gif',
          );

          expect(
            (
              drawn: drawnInComposer(tester),
              caret: fieldValue(tester).selection.baseOffset,
            ),
            (drawn: 'Compare this <1> ', caret: 'Compare this'.length + 3),
          );
        },
      );
    },
  );
}
