import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import '../shell/chat_threads_test.dart' show longReply;
import '../shell/thread_new_to_you_test.dart'
    show holding, itsReply, neverRead, yourQuestion;

// A chat's threads (A84), beside design page 11's v14, lane B, at its
// 1,280 by 800 and the phone's 412 by 915: the chat's lines; the panel's
// list of cards in its groups, one opened by a click, another left open
// over it (small-r3/p2 A), and the list given the window (design page 108's
// `threads`, a, open and wide); a thread
// whole in its card and given the whole panel; Reply in thread; a new thread; a
// resolved one; and on the phone the chat's lines, its threads' screen
// and a thread whole there. Sync v2's row says which of its threads has
// news for you, its dot beside it.

/// Design pages with its threads in [brightness], at the page's size.
Future<void> showThreaded(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startThreaded(tester, Threaded.backend());
}

/// Design pages with its threads on the phone in [brightness].
Future<void> showThreadedPhone(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await startThreadedPhone(tester, Threaded.backend());
}

/// Design pages in [brightness] with a thread you started from a message of
/// its agent's, answered since and never read, shown whole in its card
/// (L606).
Future<void> showAnswered(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startThreaded(
    tester,
    holding(
      neverRead(
        from: Threaded.answerContext,
        messages: [yourQuestion, itsReply],
        unread: true,
      ),
    ),
  );
  await tapThenSettle(tester, lineOf(Threaded.pause));
}

void main() {
  testWidgets('Given Design pages with its threads in the light theme, '
      'when the window is captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.light);

    await settle(tester);

    final size = await captureWindow(tester, 'threads-chat.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the dark theme, '
      'when the window is captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.dark);

    await settle(tester);

    final size = await captureWindow(tester, 'threads-chat.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the light theme, '
      'when its Threads is clicked and the window is captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.light);
    await goThrough(tester, PanelKind.threads);

    await settle(tester);

    final size = await captureWindow(tester, 'threads-a.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the dark theme, '
      'when its Threads is clicked and the window is captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.dark);
    await goThrough(tester, PanelKind.threads);

    await settle(tester);

    final size = await captureWindow(tester, 'threads-a.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the light theme, '
      'when its Threads is clicked, Pause beside the name clicked and the window captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.light);
    await goThrough(tester, PanelKind.threads);
    await tester.tap(cardOf(Threaded.pause));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-open.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the dark theme, '
      'when its Threads is clicked, Pause beside the name clicked and the window captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.dark);
    await goThrough(tester, PanelKind.threads);
    await tester.tap(cardOf(Threaded.pause));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-open.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the light theme, '
      'when its Threads is clicked, Done until Clear all and then Pause beside the name clicked and the window captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.light);
    await goThrough(tester, PanelKind.threads);
    await tapThenSettle(tester, cardOf(Threaded.done));
    await tester.tap(cardOf(Threaded.pause));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-two.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the dark theme, '
      'when its Threads is clicked, Done until Clear all and then Pause beside the name clicked and the window captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.dark);
    await goThrough(tester, PanelKind.threads);
    await tapThenSettle(tester, cardOf(Threaded.done));
    await tester.tap(cardOf(Threaded.pause));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-two.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the light theme, '
      'when its Threads is clicked and given the window, and the window captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.light);
    await goThrough(tester, PanelKind.threads);
    await tapThenSettle(tester, iconNamed('Expand'));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-wide.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the dark theme, '
      'when its Threads is clicked and given the window, and the window captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.dark);
    await goThrough(tester, PanelKind.threads);
    await tapThenSettle(tester, iconNamed('Expand'));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-wide.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the light theme, '
      "when A context with no window's line is clicked, a long reply of yours comes in it, its head rested on and the window captured, "
      "then the capture is the size of page 11's drawing.", (tester) async {
    final backend = Threaded.backend();
    setSystemBrightness(tester, Brightness.light);
    await startThreaded(tester, backend);
    await tapThenSettle(tester, lineOf(Threaded.context));
    backend.writeToThread(Threaded.context.id, [longReply]);
    await deliver(tester);
    await restOn(tester, headOfCard(Threaded.context));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-long.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the dark theme, '
      "when A context with no window's line is clicked, a long reply of yours comes in it, its head rested on and the window captured, "
      "then the capture is the size of page 11's drawing.", (tester) async {
    final backend = Threaded.backend();
    setSystemBrightness(tester, Brightness.dark);
    await startThreaded(tester, backend);
    await tapThenSettle(tester, lineOf(Threaded.context));
    backend.writeToThread(Threaded.context.id, [longReply]);
    await deliver(tester);
    await restOn(tester, headOfCard(Threaded.context));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-long.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the light theme, '
      "when A context with no window's line is clicked and the window captured, "
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.light);
    await tapThenSettle(tester, lineOf(Threaded.context));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-thread.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the dark theme, '
      "when A context with no window's line is clicked and the window captured, "
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.dark);
    await tapThenSettle(tester, lineOf(Threaded.context));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-thread.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the light theme, '
      "when A context with no window's line is clicked, Open in the panel and the window captured, "
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.light);
    await tapThenSettle(tester, lineOf(Threaded.context));
    await tapThenSettle(tester, iconNamed('Open in the panel'));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-panel.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the dark theme, '
      "when A context with no window's line is clicked, Open in the panel and the window captured, "
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.dark);
    await tapThenSettle(tester, lineOf(Threaded.context));
    await tapThenSettle(tester, iconNamed('Open in the panel'));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-panel.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the light theme, '
      'when your ask for the page is rested on, its Reply in thread clicked and the window captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.light);
    await restOn(
      tester,
      find.text(Threaded.askThreads.text, findRichText: true),
    );
    await tapThenSettle(tester, replyInThreadOn(Threaded.askThreads.text));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-reply.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the dark theme, '
      'when your ask for the page is rested on, its Reply in thread clicked and the window captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.dark);
    await restOn(
      tester,
      find.text(Threaded.askThreads.text, findRichText: true),
    );
    await tapThenSettle(tester, replyInThreadOn(Threaded.askThreads.text));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-reply.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the light theme, '
      'when its Threads is clicked, a title and a first message written in its box and the window captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.light);
    await goThrough(tester, PanelKind.threads);
    await writeNewThread(tester);

    await settle(tester);

    final size = await captureWindow(tester, 'threads-new.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the dark theme, '
      'when its Threads is clicked, a title and a first message written in its box and the window captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    await showThreaded(tester, Brightness.dark);
    await goThrough(tester, PanelKind.threads);
    await writeNewThread(tester);

    await settle(tester);

    final size = await captureWindow(tester, 'threads-new.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the light theme, '
      'when coordinator resolves A context with no window, its line is clicked and the window captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    final backend = Threaded.backend();
    await startThreaded(tester, backend);
    backend.tellThread(Threaded.contextResolved);
    await deliver(tester);
    await letPageSettle(tester);
    await tapThenSettle(tester, lineOf(Threaded.context));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-resolved.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages with its threads in the dark theme, '
      'when coordinator resolves A context with no window, its line is clicked and the window captured, '
      "then the capture is the size of page 11's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    final backend = Threaded.backend();
    await startThreaded(tester, backend);
    backend.tellThread(Threaded.contextResolved);
    await deliver(tester);
    await letPageSettle(tester);
    await tapThenSettle(tester, lineOf(Threaded.context));

    await settle(tester);

    final size = await captureWindow(tester, 'threads-resolved.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given Design pages with its threads on the phone in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showThreadedPhone(tester, Brightness.light);

      await settle(tester);

      final size = await captureWindow(tester, 'threads-phone-chat.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages with its threads on the phone in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showThreadedPhone(tester, Brightness.dark);

      await settle(tester);

      final size = await captureWindow(tester, 'threads-phone-chat.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages with its threads on the phone in the light theme, '
    'when its Threads is tapped and the screen captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showThreadedPhone(tester, Brightness.light);
      await goThrough(tester, PanelKind.threads);

      await settle(tester);

      final size = await captureWindow(tester, 'threads-phone-list.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages with its threads on the phone in the dark theme, '
    'when its Threads is tapped and the screen captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showThreadedPhone(tester, Brightness.dark);
      await goThrough(tester, PanelKind.threads);

      await settle(tester);

      final size = await captureWindow(tester, 'threads-phone-list.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages with its threads on the phone in the light theme, '
    'when its Threads and Pause beside the name are tapped and the screen captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showThreadedPhone(tester, Brightness.light);
      await goThrough(tester, PanelKind.threads);
      await tapThenSettle(tester, cardOf(Threaded.pause));

      await settle(tester);

      final size = await captureWindow(tester, 'threads-phone-thread.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages with its threads on the phone in the dark theme, '
    'when its Threads and Pause beside the name are tapped and the screen captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showThreadedPhone(tester, Brightness.dark);
      await goThrough(tester, PanelKind.threads);
      await tapThenSettle(tester, cardOf(Threaded.pause));

      await settle(tester);

      final size = await captureWindow(tester, 'threads-phone-thread.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a thread started from a message of its agent\'s and answered since, in the light theme, '
    'when its line is clicked and the window captured, '
    "then the capture is the size of page 11's drawing.",
    (tester) async {
      await showAnswered(tester, Brightness.light);

      final size = await captureWindow(tester, 'thread-answered.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a thread started from a message of its agent\'s and answered since, in the dark theme, '
    'when its line is clicked and the window captured, '
    "then the capture is the size of page 11's drawing.",
    (tester) async {
      await showAnswered(tester, Brightness.dark);

      final size = await captureWindow(tester, 'thread-answered.dark');

      expect(size, desktopDrawing);
    },
  );
}
