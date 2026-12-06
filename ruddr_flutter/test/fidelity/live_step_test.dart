import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../support/captures.dart';
import '../support/motion.dart' show motionLimit;
import '../support/pages.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// A turn run in a side thread draws its live line in the thread's card, as
// the chat's view draws its own, while the chat's line says Working (S336,
// A227; chat.md, *One machine decides it*, 6), at design page 11's 1,280 by
// 800, in both themes.

/// Design pages with its Threads open in [brightness], its agent at work
/// since 15:45:54 on a turn run in A context with no window, its row's step
/// saying Renaming the files in that thread.
Future<void> showThreadTurn(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = Threaded.backend();
  backend.chats = [
    Threaded.chat.copyWith(
      state: AgentState.working,
      since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
      step: StepWords('Renaming the files', thread: Threaded.context.id),
    ),
    Threaded.syncV2,
  ];
  await startThreaded(tester, backend);
  await goThrough(tester, PanelKind.threads);
  // The cards open in as the margin does; its avatar moves as it works, so
  // its motion is waited out rather than settled.
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets(
    "Given Design pages with its Threads open, its agent at work on a turn run in A context with no window, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of page 11's drawing.",
    (tester) async {
      await showThreadTurn(tester, Brightness.light);

      final size = await captureWindow(tester, 'a227/thread-turn.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages with its Threads open, its agent at work on a turn run in A context with no window, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of page 11's drawing.",
    (tester) async {
      await showThreadTurn(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a227/thread-turn.dark');

      expect(size, desktopDrawing);
    },
  );
}
