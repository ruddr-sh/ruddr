import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// Opens Search as the pauseone state draws it: its run of team lines open
/// over the reviewer's pause and your message for it, and then its strip
/// open under its header, the reviewer paused in it, which a click in the
/// thread would close. Its prototyper works and its avatar never comes to
/// rest, so each step waits out the rest's motion.
Future<void> openPauseOne(WidgetTester tester) async {
  openChat(tester, PauseOneState.search.id);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(find.text('From reviewer'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(find.byType(TeamButton));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The pauseone drawing's chats and Search's thread, at the drawing's time.
FakeBackend pauseOneBackend() => FakeBackend(
  chats: PauseOneState.chats,
  threads: {PauseOneState.search.id: PauseOneState.searchThread},
  clock: drawingClock(PauseOneState.drawnAt),
);

void main() {
  testWidgets('Given the pauseone drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: pauseOneBackend(),
      frame: FakeFrame(),
      clock: drawingClock(PauseOneState.drawnAt),
    );
    await openPauseOne(tester);

    final size = await captureWindow(tester, 'pauseone.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the pauseone drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: pauseOneBackend(),
      frame: FakeFrame(),
      clock: drawingClock(PauseOneState.drawnAt),
    );
    await openPauseOne(tester);

    final size = await captureWindow(tester, 'pauseone.dark');

    expect(size, desktopDrawing);
  });
}
