import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/photos.dart';

/// Pushes Search on the phone, the size of the page's phone drawing, on
/// [backend] at [at], with [images] as the clipboard's and the picker's.
Future<void> pushSearch(
  WidgetTester tester,
  FakeBackend backend, {
  required DateTime at,
  GivenImages? images,
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(at),
    overrides: [?images?.override],
  );
  await tester.tap(find.widgetWithText(ChatRow, 'Search · Larch'));
  await settle(tester);
}

void main() {
  testWidgets(
    "Given Search pushed on the phone at 14:32, its composer's field taking the keyboard, "
    'when the keyboard inserts a GIF, '
    'then the GIF waits in the composer as a chip named pasted-1432.gif.',
    (tester) async {
      await pushSearch(
        tester,
        FakeBackend(chats: ChatState.atRest),
        at: DateTime(2026, 11, 6, 14, 32),
      );
      await tester.showKeyboard(composerField);
      await tester.pump();

      await insertFromKeyboard(
        tester,
        mimeType: 'image/gif',
        bytes: gifDot,
        uri: 'content://com.google.android.inputmethod.latin/sticker.gif',
      );

      expect(chipOf('pasted-1432.gif'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search pushed on the phone at 14:32, its composer's field taking the keyboard, "
    'when the keyboard inserts a photo that holds its place, '
    'then it waits as pasted-1432.jpg, its picture alone, without the place.',
    (tester) async {
      final picture = jpegOf(photographed(64, 48));
      await pushSearch(
        tester,
        FakeBackend(chats: ChatState.atRest),
        at: DateTime(2026, 11, 6, 14, 32),
      );
      await tester.showKeyboard(composerField);
      await tester.pump();

      await insertFromKeyboard(
        tester,
        mimeType: 'image/jpeg',
        bytes: keptByPhone(
          picture,
          says: [exif(camera: 'Kestrel 9', latitude: 12, orientation: 1)],
        ),
        uri: 'content://com.google.android.inputmethod.latin/photo.jpg',
      );

      final [image] = imagesHeld(tester);
      expect(image.name, 'pasted-1432.jpg');
      expect(image.bytes, picture);
    },
  );

  testWidgets(
    'Given your bubble in Search on the phone showing a screenshot of 640 by 400 pixels, on a screen 412 wide, '
    'when you tap the screenshot, '
    'then it opens whole as wide as the screen.',
    (tester) async {
      final screen = searchScreen(width: 640, height: 400);
      await pushSearch(
        tester,
        FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThreadWithShot},
          images: {(ChatState.search.id, ChatState.searchShotId): screen},
        ),
        at: DateTime(2026, 11, 6, 14, 32),
      );

      await tester.tap(imageOf(screen, within: find.byType(ThreadView)));
      await tester.pump();
      await tester.pump(motionLimit);

      final whole = tester.getRect(
        find.descendant(
          of: find.byType(WholeImage),
          matching: find.byType(Image),
        ),
      );
      expect((whole.left, whole.width), (0, 412));
    },
  );

  testWidgets(
    'Given a screenshot of your bubble in Search opened whole on the phone, '
    'when you press Back, '
    'then it closes, and Search stays open under it.',
    (tester) async {
      final screen = searchScreen(width: 640, height: 400);
      await pushSearch(
        tester,
        FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThreadWithShot},
          images: {(ChatState.search.id, ChatState.searchShotId): screen},
        ),
        at: DateTime(2026, 11, 6, 14, 32),
      );
      await tester.tap(imageOf(screen, within: find.byType(ThreadView)));
      await tester.pump();
      await tester.pump(motionLimit);

      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(find.byType(WholeImage), findsNothing);
      expect(imageOf(screen, within: find.byType(ThreadView)), findsOneWidget);
    },
  );

  group(
    "Given Search pushed on the phone at 14:32 with 'Before After' written in its composer and a GIF the keyboard inserted after 'Before',",
    () {
      /// Pushes Search with its composer as the group's Given has it, on a
      /// clipboard of its own, and selects all it holds.
      Future<FakeClipboard> pushInsertedAndSelect(WidgetTester tester) async {
        final clipboard = fakeClipboard(tester);
        await pushSearch(
          tester,
          FakeBackend(chats: ChatState.atRest),
          at: DateTime(2026, 11, 6, 14, 32),
        );
        await tester.showKeyboard(composerField);
        await writeInComposer(tester, 'Before After');
        tester.widget<EditableText>(composerField).controller.selection =
            TextSelection.collapsed(offset: 'Before'.length);
        await insertFromKeyboard(
          tester,
          mimeType: 'image/gif',
          bytes: gifDot,
          uri: 'content://com.google.android.inputmethod.latin/sticker.gif',
        );
        tester
            .widget<EditableText>(composerField)
            .controller
            .selection = TextSelection(
          baseOffset: 0,
          extentOffset: 'Before  After'.length + 1,
        );
        await tester.pump();
        return clipboard;
      }

      /// Taps [button] on the field's selection menu.
      Future<void> tapOnMenu(WidgetTester tester, String button) async {
        tester.state<EditableTextState>(composerField).showToolbar();
        await tester.pump();
        // The menu draws once the phone said whether a picture was copied.
        await tester.pump();
        await tester.tap(find.text(button));
        await tester.pump();
        await tester.pump();
      }

      testWidgets(
        'when you tap Copy on the selection menu over all of it, '
        "then the clipboard holds its words with the GIF's token where its marker stands.",
        (tester) async {
          final clipboard = await pushInsertedAndSelect(tester);

          await tapOnMenu(tester, 'Copy');

          expect(clipboard.text, 'Before [image 1] After');
        },
      );

      testWidgets(
        'when you tap Copy on the selection menu over all of it, and then Paste over it, '
        'then the field draws its words with the marker where it stood.',
        (tester) async {
          await pushInsertedAndSelect(tester);

          await tapOnMenu(tester, 'Copy');
          tester
              .widget<EditableText>(composerField)
              .controller
              .selection = TextSelection(
            baseOffset: 0,
            extentOffset: 'Before  After'.length + 1,
          );
          await tapOnMenu(tester, 'Paste');

          expect(drawnInComposer(tester), 'Before <1> After');
        },
      );
    },
  );
}
