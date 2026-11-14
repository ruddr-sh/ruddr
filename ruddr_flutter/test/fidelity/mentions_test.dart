import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/mention_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Mentions (A85), beside design page 16's v2, at its 1,280 by 800 and the
// phone's 412 by 915: typing @, the list over the box, app-implementer's
// chip already in your words and @app-r finding app-reviewer, Brief and
// Retry fix; your message sent with its two chips, and the reply naming
// them; and an agent's message naming two of its team.

/// Design pages open in [brightness], on the desktop or the phone, at the
/// page's time, its thread [thread] when given.
Future<void> showMentions(
  WidgetTester tester,
  Brightness brightness, {
  bool phone = false,
  List<ThreadItem>? thread,
}) async {
  setSystemBrightness(tester, brightness);
  phone ? setPhoneDrawingSize(tester) : setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: MentionsPage.backend(thread: thread),
    clock: drawingClock(MentionsPage.drawnAt),
  );
  await showChat(tester, MentionsPage.designPages.id);
}

/// Writes, as the page's typing state has it, words naming app-implementer
/// by its chip, then @app-r, as the list finds its three.
Future<void> typeAsThePage(WidgetTester tester, String words) async {
  await writeInComposer(tester, '$words @app-i');
  await settle(tester);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await settle(tester);
  final field = tester.widget<EditableText>(composerField).controller.text;
  await writeInComposer(tester, '${field.trimRight()}, and tell @app-r');
  await settle(tester);
}

void main() {
  testWidgets('Given Design pages in the light theme, '
      'when @app-r is typed after a chip and the window captured, '
      "then the capture is the size of page 16's drawing.", (tester) async {
    await showMentions(tester, Brightness.light);
    await typeAsThePage(tester, 'Rebase A77 on 929170b,');

    final size = await captureWindow(tester, 'mentions-type.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages in the dark theme, '
      'when @app-r is typed after a chip and the window captured, '
      "then the capture is the size of page 16's drawing.", (tester) async {
    await showMentions(tester, Brightness.dark);
    await typeAsThePage(tester, 'Rebase A77 on 929170b,');

    final size = await captureWindow(tester, 'mentions-type.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given Design pages in the light theme, your message with two mentions and its reply, '
    'when the window is captured, '
    "then the capture is the size of page 16's drawing.",
    (tester) async {
      await showMentions(
        tester,
        Brightness.light,
        thread: [MentionsPage.landed, MentionsPage.yours, MentionsPage.reply],
      );
      await settle(tester);

      final size = await captureWindow(tester, 'mentions-sent.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages in the dark theme, your message with two mentions and its reply, '
    'when the window is captured, '
    "then the capture is the size of page 16's drawing.",
    (tester) async {
      await showMentions(
        tester,
        Brightness.dark,
        thread: [MentionsPage.landed, MentionsPage.yours, MentionsPage.reply],
      );
      await settle(tester);

      final size = await captureWindow(tester, 'mentions-sent.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages in the light theme, its message naming two of its team, '
    'when the window is captured, '
    "then the capture is the size of page 16's drawing.",
    (tester) async {
      await showMentions(
        tester,
        Brightness.light,
        thread: [MentionsPage.landed, MentionsPage.naming],
      );
      await settle(tester);

      final size = await captureWindow(tester, 'mentions-agent.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages in the dark theme, its message naming two of its team, '
    'when the window is captured, '
    "then the capture is the size of page 16's drawing.",
    (tester) async {
      await showMentions(
        tester,
        Brightness.dark,
        thread: [MentionsPage.landed, MentionsPage.naming],
      );
      await settle(tester);

      final size = await captureWindow(tester, 'mentions-agent.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given Design pages on the phone in the light theme, '
      'when @app-r is typed after a chip and the screen captured, '
      "then the capture is the size of page 16's phone.", (tester) async {
    await showMentions(tester, Brightness.light, phone: true);
    await typeAsThePage(tester, 'Rebase A77,');

    final size = await captureWindow(tester, 'mentions-phone-type.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given Design pages on the phone in the dark theme, '
      'when @app-r is typed after a chip and the screen captured, '
      "then the capture is the size of page 16's phone.", (tester) async {
    await showMentions(tester, Brightness.dark, phone: true);
    await typeAsThePage(tester, 'Rebase A77,');

    final size = await captureWindow(tester, 'mentions-phone-type.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    'Given Design pages on the phone in the light theme, your message with two mentions, '
    'when the screen is captured, '
    "then the capture is the size of page 16's phone.",
    (tester) async {
      await showMentions(
        tester,
        Brightness.light,
        phone: true,
        thread: [MentionsPage.landed, MentionsPage.yours],
      );
      await settle(tester);

      final size = await captureWindow(tester, 'mentions-phone-sent.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages on the phone in the dark theme, your message with two mentions, '
    'when the screen is captured, '
    "then the capture is the size of page 16's phone.",
    (tester) async {
      await showMentions(
        tester,
        Brightness.dark,
        phone: true,
        thread: [MentionsPage.landed, MentionsPage.yours],
      );
      await settle(tester);

      final size = await captureWindow(tester, 'mentions-phone-sent.dark');

      expect(size, phoneDrawing);
    },
  );
}
