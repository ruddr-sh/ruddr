import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/context_donut.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/system.dart';

/// Opens [chat] with its donut's popover open. The popover reads where its
/// donut is in each frame, so each step waits out its motion rather than
/// for the window to come to rest.
Future<void> openContextOf(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(find.byType(ContextDonut));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets('Given the compaction drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: CompactionState.chats,
        threads: {CompactionState.search.id: CompactionState.searchThread},
      ),
      frame: FakeFrame(),
      clock: drawingClock(CompactionState.drawnAt),
    );
    await openContextOf(tester, CompactionState.search.id);

    final size = await captureWindow(tester, 'compaction.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the compaction drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: CompactionState.chats,
        threads: {CompactionState.search.id: CompactionState.searchThread},
      ),
      frame: FakeFrame(),
      clock: drawingClock(CompactionState.drawnAt),
    );
    await openContextOf(tester, CompactionState.search.id);

    final size = await captureWindow(tester, 'compaction.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given the compaction drawing's chat pushed on the phone in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: CompactionState.chats,
          threads: {CompactionState.search.id: CompactionState.searchThread},
        ),
        clock: drawingClock(CompactionState.drawnAt),
      );
      await showChat(tester, CompactionState.search.id);

      final size = await captureWindow(tester, 'compaction.phone.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given the compaction drawing's chat pushed on the phone in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: CompactionState.chats,
          threads: {CompactionState.search.id: CompactionState.searchThread},
        ),
        clock: drawingClock(CompactionState.drawnAt),
      );
      await showChat(tester, CompactionState.search.id);

      final size = await captureWindow(tester, 'compaction.phone.dark');

      expect(size, phoneScreen);
    },
  );
}
