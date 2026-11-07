import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/shell/window_frame.dart';
import 'package:command_flutter/src/widgets/line_box.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'queue_test.dart' as queue;

/// What you send Design pages' agent while it works, which waits queued.
const words = 'And the same in dark theme.';

/// Opens Design pages while its agent works, with your message queued after
/// a call of its, in the window's [frame] if one is given.
Future<void> openWithMessageQueued(
  WidgetTester tester, {
  WindowFrame? frame,
  String text = words,
}) async {
  final backend = FakeBackend(
    chats: ChatState.chats,
    threads: {
      ChatState.designPages.id: [
        queue.asked('Draw the Projects view.'),
        queue.bash('ls', 'cmdr agent ls'),
        queue.queued('live:q:1', text),
      ],
    },
  );
  await pumpApp(tester, backend: backend, frame: frame);
  await queue.showChat(tester, ChatState.designPages.id);
}

/// Where Queued and Interrupt and send are drawn.
Rect queuedLine(WidgetTester tester) =>
    tester.getRect(find.textContaining('Queued · '));

/// The queued line's CSS line box, which excludes its surrounding padding.
Rect queuedBox(WidgetTester tester) => tester.getRect(
  find.ancestor(
    of: find.textContaining('Queued · '),
    matching: find.byType(LineBox),
  ),
);

/// The queued line's visible height while it folds.
double queuedHeight(WidgetTester tester) => tester
    .getSize(
      find
          .ancestor(
            of: find.textContaining('Queued · '),
            matching: find.byType(SizeTransition),
          )
          .first,
    )
    .height;

/// Opens the shared thread in a phone frame, with [text] queued.
Future<void> openPhoneWithQueued(WidgetTester tester, String text) async {
  final backend = FakeBackend(
    chats: ChatState.chats,
    threads: {
      ChatState.designPages.id: [
        queue.asked('Draw the Projects view.'),
        queue.bash('ls', 'cmdr agent ls'),
        queue.queued('live:q:1', text),
      ],
    },
  );
  await pumpFrame(
    tester,
    PhoneChat(chat: ChatState.designPages.id),
    backend: backend,
  );
  await tester.pump(motionLimit);
  await tester.pump();
}

const wrappedWords =
    'Use the empty-state layout for the phone and the desktop, '
    'then check the long folder names and the dark theme before sending the captures.';

void main() {
  testWidgets(
    'Given your message queued in Design pages, '
    'when the chat opens, '
    'then Queued and Interrupt and send sit under its bubble, at its right edge.',
    (tester) async {
      await openWithMessageQueued(tester);

      final bubble = queue.bubbleRect(tester, words);
      final line = queuedLine(tester);
      final box = queuedBox(tester);

      expect(line.top, greaterThanOrEqualTo(bubble.bottom));
      expect(bubble.right - line.right, lessThan(line.left - bubble.left));
      expect(line.right, moreOrLessEquals(box.right));
    },
  );

  testWidgets('Given your message queued in Design pages, '
      'when the agent takes it, '
      'then Queued folds away at its bubble\'s right edge.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.chats,
      threads: {
        ChatState.designPages.id: [queue.asked('Draw the Projects view.')],
      },
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.designPages.id);
    backend.write(ChatState.designPages.id, [queue.queued('live:q:1', words)]);
    await deliver(tester);
    await tester.pump(motionLimit);
    final fullLine = queuedHeight(tester);

    backend.write(
      ChatState.designPages.id,
      [queue.taken('m:1', words)],
      gone: ['live:q:1'],
    );
    await deliver(tester);
    await tester.pump(midMotion);

    final bubble = queue.bubbleRect(tester, words);
    final line = queuedLine(tester);
    final box = queuedBox(tester);
    final foldingLine = queuedHeight(tester);
    final filling = queue.groundColour(tester, words).a;
    await tester.pump(motionLimit);
    await tester.pump();
    final filled = queue.groundColour(tester, words).a;

    expect(bubble.right - line.right, lessThan(line.left - bubble.left));
    expect(line.right, moreOrLessEquals(box.right));
    expect(foldingLine, inExclusiveRange(0, fullLine));
    expect(filling, inExclusiveRange(0, filled));
    expect(find.textContaining('Queued · '), findsNothing);
  });

  testWidgets(
    'Given a short queued message in a wide light-theme thread, '
    'when the chat opens, '
    'then its longer queue line ends at the padded right edge under the bubble.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);

      await openWithMessageQueued(tester, text: 'OK');
      final bubble = queue.bubbleRect(tester, 'OK');
      final line = queuedLine(tester);
      final box = queuedBox(tester);

      expect(line.width, greaterThan(bubble.width));
      expect(line.right, moreOrLessEquals(box.right));
      expect(line.right, lessThan(bubble.right));
      expect(box.top, greaterThan(bubble.bottom));
    },
  );

  testWidgets('Given a long queued message in a wide dark-theme thread, '
      'when the chat opens, '
      'then its queue line ends at the padded right edge under the bubble.', (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);

    await openWithMessageQueued(tester, text: wrappedWords);
    final bubble = queue.bubbleRect(tester, wrappedWords);
    final line = queuedLine(tester);
    final box = queuedBox(tester);

    expect(line.right, moreOrLessEquals(box.right));
    expect(line.right, lessThan(bubble.right));
    expect(box.top, greaterThan(bubble.bottom));
  });

  testWidgets('Given a queued message in a narrow light-theme phone thread, '
      'when the chat opens, '
      'then its queue line ends at the padded right edge under the bubble.', (
    tester,
  ) async {
    setWindowSize(tester, const Size(320, 640));
    setSystemBrightness(tester, Brightness.light);

    await openPhoneWithQueued(tester, words);
    final bubble = queue.bubbleRect(tester, words);
    final line = queuedLine(tester);
    final box = queuedBox(tester);

    expect(line.right, moreOrLessEquals(box.right));
    expect(line.right, lessThan(bubble.right));
    expect(box.top, greaterThan(bubble.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Given a wrapping queued message in a narrow dark-theme phone thread, '
    'when the chat opens, '
    'then its queue line ends at the padded right edge under the bubble.',
    (tester) async {
      setWindowSize(tester, const Size(320, 640));
      setSystemBrightness(tester, Brightness.dark);

      await openPhoneWithQueued(tester, wrappedWords);
      final bubble = queue.bubbleRect(tester, wrappedWords);
      final line = queuedLine(tester);
      final box = queuedBox(tester);

      expect(line.right, moreOrLessEquals(box.right));
      expect(line.right, lessThan(bubble.right));
      expect(box.top, greaterThan(bubble.bottom));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Given your message queued in Design pages, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await openWithMessageQueued(tester, frame: FakeFrame());

    final size = await captureWindow(tester, 'queued.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given your message queued in Design pages, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await openWithMessageQueued(tester, frame: FakeFrame());

    final size = await captureWindow(tester, 'queued.dark');

    expect(size, desktopDrawing);
  });
}
