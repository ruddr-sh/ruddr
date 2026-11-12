import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'on_its_way_test.dart' show Unwritten;
import 'your_turns_test.dart' show bubbleOf;

/// What Search's first message, yours, says.
const asked = 'Next: the empty state for Search. This is how it looks today.';

/// Opens Search in a desktop window the size of the page's drawing, its
/// first message carrying [screen], which the server keeps.
Future<void> openSearchWithShot(WidgetTester tester, Uint8List screen) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThreadWithShot},
      images: {(ChatState.search.id, ChatState.searchShotId): screen},
    ),
    frame: FakeFrame(),
  );
  await showChat(tester, ChatState.search.id);
}

/// The screenshot of Search's empty state today, which [withTwoShots]'s
/// message carries first.
final todayShot = searchScreen();

/// Starts the app in a desktop window on Search, its last message yours,
/// saying [text] and carrying two screenshots, today's ([todayShot]) and
/// the same in the dark theme, which the server keeps.
Future<void> withTwoShots(WidgetTester tester, String text) => pumpApp(
  tester,
  backend: FakeBackend(
    chats: ChatState.atRest,
    threads: {
      ChatState.search.id: [
        ...ChatState.searchThread,
        YourMessage(
          id: 'search-shots',
          at: DateTime(2026, 11, 6, 14, 30),
          text: text,
          images: const [
            '20261106T133000.000Z-search-today.png',
            '20261106T133000.001Z-search-dark.png',
          ],
        ),
      ],
    },
    images: {
      (ChatState.search.id, '20261106T133000.000Z-search-today.png'): todayShot,
      (ChatState.search.id, '20261106T133000.001Z-search-dark.png'):
          searchScreen(dark: true),
    },
  ),
  frame: FakeFrame(),
);

/// The image of [screen] in the open thread.
Finder shotOf(Uint8List screen) =>
    imageOf(screen, within: find.byType(ThreadView));

/// The image opened whole.
final opened = find.descendant(
  of: find.byType(WholeImage),
  matching: find.byType(Image),
);

/// Clicks the image of [screen] in the open thread, and lets it open whole.
Future<void> openWhole(WidgetTester tester, Uint8List screen) async {
  await tester.tap(shotOf(screen));
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  testWidgets('Given Search whose first message, yours, carried a screenshot, '
      'when the chat opens, '
      'then your bubble shows the screenshot under its words.', (tester) async {
    final screen = searchScreen();

    await openSearchWithShot(tester, screen);

    expect(imageOf(screen, within: bubbleOf(asked)), findsOneWidget);
    expect(
      tester.getRect(shotOf(screen)).top,
      greaterThan(tester.getRect(find.text(asked)).bottom),
    );
  });

  testWidgets(
    'Given Search whose last message, yours, carried a screenshot alone, '
    'when the chat opens, '
    'then your bubble shows the screenshot with no words.',
    (tester) async {
      final screen = searchScreen();
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {
            ChatState.search.id: [
              ...ChatState.searchThread,
              YourMessage(
                id: 'search-shot',
                at: DateTime(2026, 11, 6, 14, 30),
                text: '',
                images: const ['20261106T133000.000Z-search-today.png'],
              ),
            ],
          },
          images: {
            (ChatState.search.id, '20261106T133000.000Z-search-today.png'):
                screen,
          },
        ),
        frame: FakeFrame(),
      );

      await showChat(tester, ChatState.search.id);

      expect(bubbleWithImage(screen), findsOneWidget);
      expect(
        find.descendant(
          of: bubbleWithImage(screen),
          matching: find.byType(MessageText),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    "Given Search whose last message, yours, carried two screenshots, its words naming them where they stood, 'Compare [image 1] with [image 2], and [image 3].', "
    'when the chat opens, '
    "then your bubble draws each screenshot's token as its numbered marker, and the third, which it didn't carry, as written.",
    (tester) async {
      await withTwoShots(
        tester,
        'Compare [image 1] with [image 2], and [image 3].',
      );

      await showChat(tester, ChatState.search.id);

      expect(
        drawnIn(
          tester,
          find.descendant(
            of: bubbleWithImage(todayShot),
            matching: find.byType(MessageText),
          ),
        ),
        ['Compare <1> with <2>, and [image 3].'],
      );
    },
  );

  testWidgets(
    "Given Search whose last message, yours, carried two screenshots, its words naming the second alone, 'Compare this with [image 2].', "
    'when the chat opens, '
    "then the second screenshot shows its marker's number, 2, and the first none.",
    (tester) async {
      await withTwoShots(tester, 'Compare this with [image 2].');

      await showChat(tester, ChatState.search.id);

      expect(numbersOnShots(tester, bubbleWithImage(todayShot)), [null, 2]);
    },
  );

  testWidgets(
    "Given Search in a window of 1280 by 800, whose last message, yours, carried two screenshots, its words narrower than the two side by side, 'Compare these.', "
    'when the chat opens, '
    'then the second screenshot stands beside the first, on its row, after it.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await withTwoShots(tester, 'Compare these.');

      await showChat(tester, ChatState.search.id);

      final [first, second] = tester
          .widgetList(
            find.descendant(
              of: bubbleWithImage(todayShot),
              matching: find.byType(MessageShot),
            ),
          )
          .map((shot) => tester.getRect(find.byWidget(shot)))
          .toList();
      expect(
        (top: second.top, after: second.left > first.right),
        (top: first.top, after: true),
      );
    },
  );

  testWidgets(
    'Given Search whose first message, yours, carried a screenshot, its words naming none, '
    'when the chat opens, '
    'then the screenshot shows no number.',
    (tester) async {
      final screen = searchScreen();

      await openSearchWithShot(tester, screen);

      expect(numbersOnShots(tester, bubbleWithImage(screen)), [null]);
    },
  );

  testWidgets(
    "Given Search open on a server whose transcript doesn't bring your messages back yet, with an image pasted into its composer, "
    'when you press Enter, '
    'then your bubble shows the image on its way.',
    (tester) async {
      final screen = searchScreen(dark: true);
      await pumpApp(
        tester,
        backend: Unwritten(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: [GivenImages(clipboard: screen).override],
      );
      await showChat(tester, ChatState.search.id);
      await tester.tap(composerField);
      await tester.pump();
      await pasteWithCtrlV(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(bubbleWithImage(screen), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search open on a server whose transcript doesn't bring your messages back yet, with an image pasted into its composer and words written after it, "
    'when you press Enter, '
    "then your bubble's screenshot on its way shows its marker's number, 1.",
    (tester) async {
      final screen = searchScreen(dark: true);
      await pumpApp(
        tester,
        backend: Unwritten(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: [GivenImages(clipboard: screen).override],
      );
      await showChat(tester, ChatState.search.id);
      await tester.tap(composerField);
      await tester.pump();
      await pasteWithCtrlV(tester);
      await typeInComposer(tester, 'Same screen in dark theme.');

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(numbersOnShots(tester, bubbleWithImage(screen)), [1]);
    },
  );

  testWidgets(
    'Given your bubble in Search showing a screenshot of 640 by 400 pixels, in a window of 1280 by 800, '
    'when you click the screenshot, '
    'then it opens whole at its own size in the middle of the window.',
    (tester) async {
      final screen = searchScreen(width: 640, height: 400);
      await openSearchWithShot(tester, screen);

      await openWhole(tester, screen);

      expect(
        tester.getRect(opened),
        Rect.fromCenter(
          center: const Offset(640, 400),
          width: 640,
          height: 400,
        ),
      );
    },
  );

  testWidgets(
    'Given your bubble in Search showing a screenshot of 2560 by 1600 pixels, in a window of 1280 by 800, '
    'when you click the screenshot, '
    'then it opens whole in the middle of the window, apart from its edges, as wide for its height as the screenshot.',
    (tester) async {
      final screen = searchScreen(width: 2560, height: 1600);
      await openSearchWithShot(tester, screen);

      await openWhole(tester, screen);

      final whole = tester.getRect(opened);
      expect(whole.center, offsetMoreOrLessEquals(const Offset(640, 400)));
      expect(whole.top, inExclusiveRange(0, 400));
      expect(whole.width / whole.height, moreOrLessEquals(2560 / 1600));
    },
  );

  testWidgets(
    'Given your bubble in Search showing a screenshot, '
    'when you click the screenshot, '
    'then it grows from its place in the bubble to its place whole within the motion limit.',
    (tester) async {
      final screen = searchScreen(width: 640, height: 400);
      await openSearchWithShot(tester, screen);
      final inBubble = tester.getRect(shotOf(screen));

      await tester.tap(shotOf(screen));
      await tester.pump();
      await tester.pump(midMotion);
      final growing = tester.getRect(opened);
      await tester.pump(motionLimit - midMotion);
      final atLimit = tester.getRect(opened);
      await tester.pump(motionLimit);
      final whole = tester.getRect(opened);

      expect(growing.width, inExclusiveRange(inBubble.width, whole.width));
      expect(growing.height, inExclusiveRange(inBubble.height, whole.height));
      expect(atLimit, whole);
    },
  );

  testWidgets(
    'Given reduced motion and your bubble in Search showing a screenshot of 640 by 400 pixels, in a window of 1280 by 800, '
    'when you click the screenshot, '
    'then it stands whole at once.',
    (tester) async {
      setReducedMotion(tester);
      final screen = searchScreen(width: 640, height: 400);
      await openSearchWithShot(tester, screen);

      await tester.tap(shotOf(screen));
      await tester.pump();

      expect(
        tester.getRect(opened),
        Rect.fromCenter(
          center: const Offset(640, 400),
          width: 640,
          height: 400,
        ),
      );
    },
  );

  testWidgets(
    'Given a screenshot of your bubble in Search opened whole, '
    'when you press Escape, '
    'then it folds back into its place in the bubble within the motion limit.',
    (tester) async {
      final screen = searchScreen(width: 640, height: 400);
      await openSearchWithShot(tester, screen);
      final inBubble = tester.getRect(shotOf(screen));
      await openWhole(tester, screen);
      final whole = tester.getRect(opened);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(midMotion);
      final folding = tester.getRect(opened);
      await tester.pump(motionLimit);

      expect(folding.width, inExclusiveRange(inBubble.width, whole.width));
      expect(find.byType(WholeImage), findsNothing);
    },
  );

  testWidgets('Given a screenshot of your bubble in Search opened whole, '
      'when you click it, '
      'then it closes.', (tester) async {
    final screen = searchScreen(width: 640, height: 400);
    await openSearchWithShot(tester, screen);
    await openWhole(tester, screen);

    await tester.tap(opened);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(find.byType(WholeImage), findsNothing);
  });

  testWidgets(
    'Given a screenshot of 640 by 400 pixels from your bubble in Search opened whole, in a window of 1280 by 800, '
    'when you click beside it, '
    'then it closes.',
    (tester) async {
      final screen = searchScreen(width: 640, height: 400);
      await openSearchWithShot(tester, screen);
      await openWhole(tester, screen);

      await tester.tapAt(const Offset(100, 400), kind: PointerDeviceKind.mouse);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(find.byType(WholeImage), findsNothing);
    },
  );
}
