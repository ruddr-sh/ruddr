import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/system.dart';
import 'live_line_test.dart' show chatsWith;
import 'live_step_test.dart' show ask;

// Captures of a line naming a command left running by its description
// (S426), for the coordinator to hold to the owner's report of 2026-12-10:
// Design pages at rest, the Bash call it left running named by Claude's
// description, words as its adapter marks them, which the line sets in
// Geist, as its run does.

/// Design pages open, its agent at rest since its turn ended, the Bash
/// call it left running since 14:29:48 named by [command], whose adapter
/// marks it code or not, [code].
Future<void> showLeftRunning(
  WidgetTester tester, {
  required String command,
  required bool code,
}) async {
  final backend = FakeBackend(
    chats: chatsWith(
      ChatState.designPages.copyWith(
        state: AgentState.idle,
        word: 'done',
        machineAtWork: false,
        running: true,
        command: command,
        commandSince: DateTime(2026, 11, 6, 14, 29, 48),
        commandCode: code,
      ),
    ),
    threads: {
      ChatState.designPages.id: [ask],
    },
  );
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await showChat(tester, ChatState.designPages.id);
}

void main() {
  testWidgets(
    'Given Design pages open, its agent at rest with its Bash call Start the follow loop that waits for a fold to land left running, words as its adapter marks them, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showLeftRunning(
        tester,
        command: 'Start the follow loop that waits for a fold to land',
        code: false,
      );

      final size = await captureWindow(tester, 'live-left-words.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages open, its agent at rest with its Bash call Start the follow loop that waits for a fold to land left running, words as its adapter marks them, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showLeftRunning(
        tester,
        command: 'Start the follow loop that waits for a fold to land',
        code: false,
      );

      final size = await captureWindow(tester, 'live-left-words.dark');

      expect(size, desktopDrawing);
    },
  );
}
