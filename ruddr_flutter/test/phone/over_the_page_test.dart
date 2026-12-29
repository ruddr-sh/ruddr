import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart' show ImageChips;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/message_images.dart' show WholeImage;

import '../support/app.dart' show messageOf;
import '../support/ask_once.dart';
import '../support/boxes_on_phone.dart';
import '../support/chat_menu.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/pages.dart' show goThrough;
import '../support/phone.dart';
import '../support/selection.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import 'box_chips_test.dart' show tapChip, tapPictureWhole;
import 'threads_test.dart' show pressBack;

// What a field or the words you read show over the page, their handles and
// their menu, goes as anything opens over it, and is back with the cursor
// (L678).

const android = TargetPlatformVariant({TargetPlatform.android});
const mobile = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

/// Where each handle of a cursor or a selection stands on the screen.
List<Rect> handlesOf(WidgetTester tester) {
  final handles = find.descendant(
    of: find.byType(CompositedTransformFollower),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is RawGestureDetector &&
          widget.gestures.containsKey(PanGestureRecognizer),
    ),
  );
  return [
    for (var i = 0; i < handles.evaluate().length; i++)
      tester.getRect(handles.at(i)),
  ];
}

/// Whether handles show, and whether the menu of the words held does.
({bool handles, bool menu}) shown(WidgetTester tester) => (
  handles: handlesOf(tester).isNotEmpty,
  menu: find.byType(AdaptiveTextSelectionToolbar).evaluate().isNotEmpty,
);

/// Writes [words] in [box] over a keyboard, and taps the word [at] in them.
Future<void> writeThenTap(
  WidgetTester tester,
  PhoneBox box,
  String words, {
  required String at,
}) async {
  await writeOverKeyboard(
    tester,
    box,
    size: phoneDrawing,
    keyboard: 300,
    words: words,
  );
  await tester.tapAt(wordIn(tester, box.field, at));
  await settle(tester);
}

/// Opens the chat's ⋮, and lets its sheet rise.
Future<void> openMore(WidgetTester tester) async {
  await tester.tap(headerMenu);
  await settle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given 'Compare the sketch' in a phone chat's box, the cursor put in 'sketch' and its handle under it, "
    'when you open ⋮, '
    'then no handle stands over the sheet.',
    (tester) async {
      final box = await openChatBox(tester);
      await writeThenTap(tester, box, 'Compare the sketch', at: 'sketch');
      final before = handlesOf(tester).length;

      await openMore(tester);

      expect(
        (before, handlesOf(tester).length, chatMenu.evaluate().length),
        (1, 0, 1),
      );
    },
    variant: android,
  );

  testWidgets(
    "Given 'Compare the sketch' in a phone chat's box, the cursor put in 'sketch' and its handle under it, "
    'when you open ⋮ and go back, '
    'then the handle stands where it stood, and the box has the keys.',
    (tester) async {
      final box = await openChatBox(tester);
      await writeThenTap(tester, box, 'Compare the sketch', at: 'sketch');
      final before = handlesOf(tester).single;

      await openMore(tester);
      await pressBack(tester);

      expect(handlesOf(tester).single, before);
      expect(hasKeys(tester, box.field), isTrue);
    },
    variant: android,
  );

  testWidgets(
    "Given 'Compare the sketch' in a phone chat's box, the cursor put in 'sketch' and its handle under it, "
    'when you open ⋮ and choose Delete…, '
    'then no handle stands over its question.',
    (tester) async {
      final box = await openChatBox(tester);
      await writeThenTap(tester, box, 'Compare the sketch', at: 'sketch');
      final before = handlesOf(tester).length;

      await chooseInChatMenu(tester, 'Delete…');

      expect(
        (before, handlesOf(tester).length, question.evaluate().length),
        (1, 0, 1),
      );
    },
    variant: android,
  );

  testWidgets(
    "Given 'Compare the sketch' in a phone chat's box, the cursor put in 'sketch' and its handle under it, "
    "when you open the chat's Threads, "
    'then no handle stands over their screen.',
    (tester) async {
      final box = await openChatBox(tester);
      await writeThenTap(tester, box, 'Compare the sketch', at: 'sketch');
      final before = handlesOf(tester).length;

      await goThrough(tester, PanelKind.threads);

      expect((before, handlesOf(tester).length), (1, 0));
    },
    variant: android,
  );

  group(
    "Given a picture and 'Compare the sketch' in a phone chat's box, the cursor put in 'sketch' and its handle under it,",
    () {
      Future<PhoneBox> writeWithPicture(WidgetTester tester) async {
        final box = await openChatBox(tester);
        await tester.showKeyboard(box.field);
        await insertFromKeyboard(
          tester,
          mimeType: 'image/gif',
          bytes: gifDot,
          uri: 'content://keyboard/sticker.gif',
        );
        await settle(tester);
        final written = tester.widget<EditableText>(box.field).controller.text;
        await writeThenTap(
          tester,
          box,
          '${written}Compare the sketch',
          at: 'sketch',
        );
        return box;
      }

      testWidgets('when you open the picture whole, '
          'then no handle stands over it.', (tester) async {
        await writeWithPicture(tester);
        final before = handlesOf(tester).length;

        await tapChip(tester, find.byType(ImageChips));

        expect(
          (
            before,
            handlesOf(tester).length,
            find.byType(WholeImage).evaluate().length,
          ),
          (1, 0, 1),
        );
      }, variant: android);

      testWidgets('when you open the picture whole and tap it closed, '
          'then the handle stands where it stood.', (tester) async {
        await writeWithPicture(tester);
        final before = handlesOf(tester).single;

        await tapChip(tester, find.byType(ImageChips));
        await tapPictureWhole(tester);
        // A second tap would bring it closer: it closes once none comes.
        await tester.pump(kDoubleTapTimeout);
        await settle(tester);

        expect(handlesOf(tester).single, before);
      }, variant: android);
    },
  );

  testWidgets(
    "Given 'sketch' held in a phone chat's box, its handles and its menu of Copy shown, "
    'when you open ⋮, '
    'then neither stands over the sheet.',
    (tester) async {
      final box = await openChatBox(tester);
      await writeThenTap(tester, box, 'Compare the sketch', at: 'Compare');
      await longPressWordIn(tester, box.field, 'sketch');
      final before = shown(tester);

      await openMore(tester);

      expect(
        (before, shown(tester)),
        ((handles: true, menu: true), (handles: false, menu: false)),
      );
    },
    variant: mobile,
  );

  testWidgets(
    "Given a word of a message held in a phone chat's thread, its handles and its menu of Copy shown, "
    'when you open ⋮, '
    'then neither stands over the sheet.',
    (tester) async {
      await openChatBox(tester);
      final touch = await longPressAt(
        tester,
        wordsRectIn(tester, messageOf(Threaded.onIt.text), 'On it').center,
      );
      await touch.up();
      await settle(tester);
      final before = shown(tester);

      await openMore(tester);

      expect(
        (before, shown(tester)),
        ((handles: true, menu: true), (handles: false, menu: false)),
      );
    },
    variant: mobile,
  );

  testWidgets('Given Ask an agent open over the pull requests, '
      "when you write 'Check the tides' in its box and put the cursor in 'tides', "
      "then the cursor's handle shows in the sheet.", (tester) async {
    final box = await openAsk(tester);

    await writeThenTap(tester, box, 'Check the tides', at: 'tides');

    expect(handlesOf(tester), hasLength(1));
  }, variant: android);
}
