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
}
