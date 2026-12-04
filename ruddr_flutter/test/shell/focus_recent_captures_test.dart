import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Captures of Focus keeping the chats you wrote in within three hours under
// Working and new (A217; design page 51, *Focus*), for the coordinator to
// hold to the page: Retry fix's Allow?, Design pages working, Contagens
// with news, then Triage and Search, which you wrote in at 13:31 and 12:40.

/// A time on the page's day, 6 November 2026.
DateTime _at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// The shell page's chats at rest, as the captures draw them.
FakeBackend _recent() => FakeBackend(
  chats: [
    for (final chat in ChatState.atRest)
      if (chat.id == ChatState.designPages.id)
        chat.copyWith(state: AgentState.working, machineAtWork: true)
      else if (chat.id == ChatState.contagens.id)
        chat.copyWith(
          machineAtWork: false,
          forYouAt: _at(14, 5),
          seenAt: _at(13, 0),
        )
      else if (chat.id == ChatState.triage.id)
        chat.copyWith(
          machineAtWork: false,
          wroteAt: _at(13, 31),
          newsAt: _at(13, 52),
          seenAt: _at(14, 30),
        )
      else if (chat.id == ChatState.search.id)
        chat.copyWith(
          machineAtWork: false,
          wroteAt: _at(12, 40),
          seenAt: _at(14, 30),
        )
      else
        chat,
  ],
  projects: Projects.all,
);

/// Starts the desktop at the drawing's size in [brightness], on [_recent].
Future<void> _showDesktop(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: _recent(), frame: FakeFrame());
  await tester.pump(motionLimit);
}

void main() {
  testWidgets(
    'Given Triage and Search you wrote in at 13:31 and 12:40, Design pages working and Contagens with news, in the light theme, '
    'when the desktop lists Focus and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showDesktop(tester, Brightness.light);
      await lookThrough(tester, 'Focus');

      final size = await captureWindow(tester, 'focus-recent.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Triage and Search you wrote in at 13:31 and 12:40, Design pages working and Contagens with news, in the dark theme, '
    'when the desktop lists Focus and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showDesktop(tester, Brightness.dark);
      await lookThrough(tester, 'Focus');

      final size = await captureWindow(tester, 'focus-recent.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Triage and Search you wrote in at 13:31 and 12:40, Design pages working and Contagens with news, in the light theme, '
    "when the phone's Home lists Focus and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: _recent());
      await settle(tester);
      await lookThrough(tester, 'Focus');

      final size = await captureWindow(tester, 'phone-focus-recent.light');

      expect(size, phoneDrawing);
    },
  );
}
