import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/system.dart';
import 'decisions_test.dart' show decodeCaptures;
import 'phone_chat_test.dart' show rowOf;

/// Search's chat as the shell page's chat drawing draws it: its first
/// message, yours, showing the screen it carried, which the server keeps.
FakeBackend searchWithShot() => FakeBackend(
  chats: ChatState.chats,
  threads: {ChatState.search.id: ChatState.searchThreadWithShot},
  images: {(ChatState.search.id, ChatState.searchShotId): searchScreen()},
);

/// The drawing's run open, and what you are writing under the screen you
/// pasted at 14:32, the same in the dark theme, its marker where you pasted
/// it, after "Same screen", with the focus elsewhere; every image drawn once
/// its bytes are read.
Future<void> writeUnderPaste(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ThreadView),
      matching: find.text('Ask the reviewer to compare A and B'),
    ),
  );
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await writeInComposer(tester, 'Same screen in dark theme, for comparison.');
  waitInComposer(
    tester,
    ChatState.search.id,
    YourImage(name: 'pasted-1432.png', bytes: searchScreen(dark: true)),
    at: 'Same screen'.length,
  );
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await decodeCaptures(tester);
}

/// Search's chat as [searchWithShot]'s, and after its last reply your
/// message naming the two screens it carries where they stand in its words,
/// as markers, each screen showing its marker's number (A66).
FakeBackend searchWithMarkedShots() => FakeBackend(
  chats: ChatState.chats,
  threads: {
    ChatState.search.id: [
      ...ChatState.searchThreadWithShot,
      YourMessage(
        id: 'search-marked',
        at: DateTime(2026, 11, 6, 14, 31),
        text: 'Here it is today [image 1] and in the dark theme [image 2].',
        images: const [
          '20261106T143100.000Z-search-today.png',
          '20261106T143100.001Z-search-dark.png',
        ],
      ),
    ],
  },
  images: {
    (ChatState.search.id, ChatState.searchShotId): searchScreen(),
    (ChatState.search.id, '20261106T143100.000Z-search-today.png'):
        searchScreen(),
    (ChatState.search.id, '20261106T143100.001Z-search-dark.png'): searchScreen(
      dark: true,
    ),
  },
);

/// Opens the screen your message carried whole, as a click on it does, and
/// draws it once its bytes are read.
Future<void> openShotWhole(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ThreadView),
      matching: find.byType(MessageShot),
    ),
  );
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await decodeCaptures(tester);
}

void main() {
  testWidgets(
    'Given the chat drawing with its images, the screen your message carried and the one pasted under what you write, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: searchWithShot(), frame: FakeFrame());
      openChat(tester, ChatState.search.id);
      // Design pages' agent works and its avatar never comes to rest, so
      // the capture waits out the rest's motion instead.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await writeUnderPaste(tester);

      final size = await captureWindow(tester, 'chat-images.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the chat drawing with its images, the screen your message carried and the one pasted under what you write, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(tester, backend: searchWithShot(), frame: FakeFrame());
      openChat(tester, ChatState.search.id);
      // Design pages' agent works and its avatar never comes to rest, so
      // the capture waits out the rest's motion instead.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await writeUnderPaste(tester);

      final size = await captureWindow(tester, 'chat-images.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's chat pushed on the phone with its images, the screen your message carried and the one pasted under what you write, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: searchWithShot());
      await tester.tap(rowOf('Search · Larch'));
      // The working avatar loops; wait only for finite transitions.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await writeUnderPaste(tester);

      final size = await captureWindow(tester, 'phone-chat-images.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given Search's chat pushed on the phone with its images, the screen your message carried and the one pasted under what you write, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: searchWithShot());
      await tester.tap(rowOf('Search · Larch'));
      // The working avatar loops; wait only for finite transitions.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await writeUnderPaste(tester);

      final size = await captureWindow(tester, 'phone-chat-images.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given the chat drawing with the screen your message carried opened whole, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: searchWithShot(), frame: FakeFrame());
      openChat(tester, ChatState.search.id);
      // Design pages' agent works and its avatar never comes to rest, so
      // the capture waits out the rest's motion instead.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await decodeCaptures(tester);
      await openShotWhole(tester);

      final size = await captureWindow(tester, 'image-whole.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the chat drawing with the screen your message carried opened whole, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(tester, backend: searchWithShot(), frame: FakeFrame());
      openChat(tester, ChatState.search.id);
      // Design pages' agent works and its avatar never comes to rest, so
      // the capture waits out the rest's motion instead.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await decodeCaptures(tester);
      await openShotWhole(tester);

      final size = await captureWindow(tester, 'image-whole.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's chat pushed on the phone with the screen your message carried opened whole, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: searchWithShot());
      await tester.tap(rowOf('Search · Larch'));
      // The working avatar loops; wait only for finite transitions.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await decodeCaptures(tester);
      await openShotWhole(tester);

      final size = await captureWindow(tester, 'phone-image-whole.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given Search's chat pushed on the phone with the screen your message carried opened whole, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: searchWithShot());
      await tester.tap(rowOf('Search · Larch'));
      // The working avatar loops; wait only for finite transitions.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await decodeCaptures(tester);
      await openShotWhole(tester);

      final size = await captureWindow(tester, 'phone-image-whole.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given the chat drawing and your message after its last reply naming its two screens by their markers, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: searchWithMarkedShots(),
        frame: FakeFrame(),
      );
      openChat(tester, ChatState.search.id);
      // Design pages' agent works and its avatar never comes to rest, so
      // the capture waits out the rest's motion instead.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await decodeCaptures(tester);

      final size = await captureWindow(tester, 'chat-images-marked.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the chat drawing and your message after its last reply naming its two screens by their markers, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(
        tester,
        backend: searchWithMarkedShots(),
        frame: FakeFrame(),
      );
      openChat(tester, ChatState.search.id);
      // Design pages' agent works and its avatar never comes to rest, so
      // the capture waits out the rest's motion instead.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await decodeCaptures(tester);

      final size = await captureWindow(tester, 'chat-images-marked.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's chat pushed on the phone with your message after its last reply naming its two screens by their markers, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: searchWithMarkedShots());
      await tester.tap(rowOf('Search · Larch'));
      // The working avatar loops; wait only for finite transitions.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await decodeCaptures(tester);

      final size = await captureWindow(
        tester,
        'phone-chat-images-marked.light',
      );

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given Search's chat pushed on the phone with your message after its last reply naming its two screens by their markers, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: searchWithMarkedShots());
      await tester.tap(rowOf('Search · Larch'));
      // The working avatar loops; wait only for finite transitions.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await decodeCaptures(tester);

      final size = await captureWindow(tester, 'phone-chat-images-marked.dark');

      expect(size, phoneScreen);
    },
  );
}
