import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// Opens a new chat from Search with + and opens its role chip, as the page
/// draws the new state.
Future<void> openNewChatsRoles(
  WidgetTester tester, {
  required ChatId from,
  required String role,
}) async {
  openChat(tester, from);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(findGlyph(Glyphs.plus));
  await tester.pump();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.tap(find.widgetWithText(HeaderChip, role));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Opens Search on its long thread, scrolls it up by [by], and lets
/// [arriving] come in below, as the page draws the scrolled state.
Future<void> scrollSearchUp(
  WidgetTester tester,
  FakeBackend backend, {
  required double by,
  required ThreadItem arriving,
}) async {
  openChat(tester, ChatState.search.id);
  // Design pages' agent works and its avatar never comes to rest, so the
  // capture waits out the rest's motion instead.
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.drag(find.byType(ThreadView), Offset(0, by));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  backend.write(ChatState.search.id, [arriving]);
  await deliver(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Drags the mouse across [words] in the open chat's thread, selecting them,
/// and leaves it resting over them, as the page draws the hover state.
Future<void> selectWords(WidgetTester tester, String words) async {
  final range = find.textRange
      .ofSubstring(words, descendentOf: find.byType(ThreadView))
      .evaluate()
      .single;
  final paragraph = range.renderObject;
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(
      baseOffset: range.textRange.start,
      extentOffset: range.textRange.end,
    ),
  );
  final from = paragraph.localToGlobal(boxes.first.toRect().centerLeft);
  final to = paragraph.localToGlobal(boxes.last.toRect().centerRight);
  final mouse = await tester.startGesture(
    from + const Offset(1, 0),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump();
  await mouse.moveTo(to - const Offset(1, 0));
  await tester.pump();
  await mouse.up();
  await tester.pump();
}

void main() {
  testWidgets('Given the chat drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
      frame: FakeFrame(),
    );
    openChat(tester, ChatState.search.id);
    // Design pages' agent works and its avatar never comes to rest, so the
    // capture waits out the rest's motion instead.
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();
    // The page draws the run open.
    await tester.tap(find.text('Ask the reviewer to compare A and B'));
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();
    // And what you are writing, with the focus elsewhere.
    await writeInComposer(tester, 'Same screen in dark theme, for comparison.');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'chat.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the chat drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
      frame: FakeFrame(),
    );
    openChat(tester, ChatState.search.id);
    // Design pages' agent works and its avatar never comes to rest, so the
    // capture waits out the rest's motion instead.
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();
    // The page draws the run open.
    await tester.tap(find.text('Ask the reviewer to compare A and B'));
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();
    // And what you are writing, with the focus elsewhere.
    await writeInComposer(tester, 'Same screen in dark theme, for comparison.');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'chat.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the scrolled drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    final backend = FakeBackend(
      chats: ChatState.chats,
      threads: {ChatState.search.id: ChatState.searchLongThread},
    );
    await pumpApp(tester, backend: backend, frame: FakeFrame());
    await scrollSearchUp(
      tester,
      backend,
      // Short of the thread's top, your first questions above the view, as
      // the page draws both buttons.
      by: 160,
      arriving: AgentMessage(
        id: 'search-8',
        at: DateTime(2026, 11, 6, 14, 31),
        text: 'B is in, with the recent searches under the thumb.',
      ),
    );

    final size = await captureWindow(tester, 'scrolled.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the scrolled drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    final backend = FakeBackend(
      chats: ChatState.chats,
      threads: {ChatState.search.id: ChatState.searchLongThread},
    );
    await pumpApp(tester, backend: backend, frame: FakeFrame());
    await scrollSearchUp(
      tester,
      backend,
      // Short of the thread's top, your first questions above the view, as
      // the page draws both buttons.
      by: 160,
      arriving: AgentMessage(
        id: 'search-8',
        at: DateTime(2026, 11, 6, 14, 31),
        text: 'B is in, with the recent searches under the thumb.',
      ),
    );

    final size = await captureWindow(tester, 'scrolled.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given Search open at the end of its long thread, your first questions above the view, as the agent\'s message arrives, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: ChatState.searchLongThread},
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      openChat(tester, ChatState.search.id);
      // Design pages' agent works and its avatar never comes to rest, so the
      // capture waits out the rest's motion instead.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      backend.write(ChatState.search.id, [
        AgentMessage(
          id: 'search-8',
          at: DateTime(2026, 11, 6, 14, 31),
          text: 'B is in, with the recent searches under the thumb.',
        ),
      ]);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'long-end.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search open at the end of its long thread, your first questions above the view, as the agent\'s message arrives, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: ChatState.searchLongThread},
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      openChat(tester, ChatState.search.id);
      // Design pages' agent works and its avatar never comes to rest, so the
      // capture waits out the rest's motion instead.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      backend.write(ChatState.search.id, [
        AgentMessage(
          id: 'search-8',
          at: DateTime(2026, 11, 6, 14, 31),
          text: 'B is in, with the recent searches under the thumb.',
        ),
      ]);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'long-end.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given the formatted drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: FormattedState.thread},
      ),
      frame: FakeFrame(),
    );
    await showChat(tester, ChatState.search.id);
    // And what you are writing, its caret after it, as its focus comes.
    await writeInComposer(tester, FormattedState.writing);
    await tester.pump();
    await tester.pump(motionLimit);

    final size = await captureWindow(tester, 'formatted.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the formatted drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: FormattedState.thread},
      ),
      frame: FakeFrame(),
    );
    await showChat(tester, ChatState.search.id);
    // And what you are writing, its caret after it, as its focus comes.
    await writeInComposer(tester, FormattedState.writing);
    await tester.pump();
    await tester.pump(motionLimit);

    final size = await captureWindow(tester, 'formatted.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given code spans wider than their lines in Search\'s thread in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: LongCodeState.thread},
        ),
        frame: FakeFrame(),
      );
      await showChat(tester, ChatState.search.id);

      final size = await captureWindow(tester, 'long-code.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given code spans wider than their lines in Search\'s thread in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: LongCodeState.thread},
        ),
        frame: FakeFrame(),
      );
      await showChat(tester, ChatState.search.id);

      final size = await captureWindow(tester, 'long-code.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given the hover drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: FormattedState.thread},
      ),
      frame: FakeFrame(),
    );
    await showChat(tester, ChatState.search.id);
    // A few of the agent's words selected, the pointer resting over them.
    await selectWords(tester, 'stand in for recent searches.');
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'hover.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the hover drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: FormattedState.thread},
      ),
      frame: FakeFrame(),
    );
    await showChat(tester, ChatState.search.id);
    // A few of the agent's words selected, the pointer resting over them.
    await selectWords(tester, 'stand in for recent searches.');
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'hover.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the new-chat drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.chats, roleFiles: ChatState.roles),
      frame: FakeFrame(),
      seeds: () => 'as56',
    );
    await openNewChatsRoles(
      tester,
      from: ChatState.search.id,
      role: 'Coordinator',
    );

    final size = await captureWindow(tester, 'new.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the new-chat drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.chats, roleFiles: ChatState.roles),
      frame: FakeFrame(),
      seeds: () => 'as56',
    );
    await openNewChatsRoles(
      tester,
      from: ChatState.search.id,
      role: 'Coordinator',
    );

    final size = await captureWindow(tester, 'new.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given an empty window in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(tester, frame: FakeFrame());

    final size = await captureWindow(tester, 'empty.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given an empty window in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(tester, frame: FakeFrame());

    final size = await captureWindow(tester, 'empty.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the failed drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    var now = FailedState.askedAt;
    final backend = FakeBackend(
      chats: FailedState.chats(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(
      tester,
      backend: backend,
      frame: FakeFrame(),
      clock: Clock(() => now),
    );
    openChat(tester, ChatState.retryFix.id);
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();
    now = FailedState.drawnAt;
    backend.chats = FailedState.chats(FailedState.blocked);
    await deliver(tester);
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'failed.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the failed drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    var now = FailedState.askedAt;
    final backend = FakeBackend(
      chats: FailedState.chats(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(
      tester,
      backend: backend,
      frame: FakeFrame(),
      clock: Clock(() => now),
    );
    openChat(tester, ChatState.retryFix.id);
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();
    now = FailedState.drawnAt;
    backend.chats = FailedState.chats(FailedState.blocked);
    await deliver(tester);
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'failed.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the emergency drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    var now = FailedState.askedAt;
    final backend = FakeBackend(
      chats: FailedState.chats(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(
      tester,
      backend: backend,
      frame: FakeFrame(),
      clock: Clock(() => now),
    );
    openChat(tester, ChatState.retryFix.id);
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();
    now = FailedState.drawnAt;
    backend.chats = FailedState.chats(FailedState.blocked);
    await deliver(tester);
    await tester.pump(motionLimit);
    await tester.pump();
    await tester.tap(find.text('Open screen'));
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'emergency.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the emergency drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    var now = FailedState.askedAt;
    final backend = FakeBackend(
      chats: FailedState.chats(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(
      tester,
      backend: backend,
      frame: FakeFrame(),
      clock: Clock(() => now),
    );
    openChat(tester, ChatState.retryFix.id);
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();
    now = FailedState.drawnAt;
    backend.chats = FailedState.chats(FailedState.blocked);
    await deliver(tester);
    await tester.pump(motionLimit);
    await tester.pump();
    await tester.tap(find.text('Open screen'));
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();

    final size = await captureWindow(tester, 'emergency.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given the chat drawing with Search\'s history deleted in 12 days, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: ChatState.searchThread},
          expiries: {ChatState.search.id: ChatState.searchExpiresAt},
        ),
        frame: FakeFrame(),
      );
      openChat(tester, ChatState.search.id);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'retention.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the chat drawing with Search\'s history deleted in 12 days, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: ChatState.searchThread},
          expiries: {ChatState.search.id: ChatState.searchExpiresAt},
        ),
        frame: FakeFrame(),
      );
      openChat(tester, ChatState.search.id);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'retention.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search open in the light theme, with another build installed, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );
      openChat(tester, ChatState.search.id);
      // Design pages' agent works and its avatar never comes to rest, so the
      // capture waits out the rest's motion instead.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'reopen.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search open in the dark theme, with another build installed, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );
      openChat(tester, ChatState.search.id);
      // Design pages' agent works and its avatar never comes to rest, so the
      // capture waits out the rest's motion instead.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'reopen.dark');

      expect(size, desktopDrawing);
    },
  );
}
