import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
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
    await tester.tap(find.text('cmdr agent send reviewer'));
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
    await tester.tap(find.text('cmdr agent send reviewer'));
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
}
