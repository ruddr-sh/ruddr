import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/system.dart';
import 'live_line_test.dart' show chatsWith;
import 'live_step_test.dart' show ask, codexAtWork;
import 'live_poll_code_test.dart' show pollOf, waited;

// Captures of a polling line (L377), for the coordinator to hold to design
// page 60's cases-live P: Design pages' Codex agent at work for 22 s, its
// note, then its poll of sleep 10; echo waited, which its line draws as
// code, as its exec call marks it (S426).

/// Design pages open, its Codex agent at work since 22 seconds before the
/// drawing, its note and its poll in its thread, its row's step the poll.
Future<void> showPolling(WidgetTester tester) async {
  final since = ChatState.drawnAt.subtract(const Duration(seconds: 22));
  final backend = FakeBackend(
    chats: chatsWith(
      codexAtWork(since: since, step: const StepWaits(waited, code: true)),
    ),
    threads: {
      ChatState.designPages.id: [
        ask,
        AgentMessage(
          id: 'note',
          at: since.add(const Duration(seconds: 2)),
          text: "I'll call the probe server's echo tool with `hello`.",
          progress: true,
        ),
        pollOf(waitsOn: waited, waitsOnCode: true),
      ],
    },
  );
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await showChat(tester, ChatState.designPages.id);
}

void main() {
  testWidgets(
    "Given Design pages open, its Codex agent's line polling sleep 10; echo waited after its note, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPolling(tester);

      final size = await captureWindow(tester, 'live-poll.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages open, its Codex agent's line polling sleep 10; echo waited after its note, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPolling(tester);

      final size = await captureWindow(tester, 'live-poll.dark');

      expect(size, desktopDrawing);
    },
  );
}
