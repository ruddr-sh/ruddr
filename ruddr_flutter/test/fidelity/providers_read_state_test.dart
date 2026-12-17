import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';

import '../shell/providers_read_state_test.dart' show antigravityFailed, readAt;
import '../support/app.dart' show openChat;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/keys.dart' show tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/threads.dart' show restOn;

// Captures of how each agent's usage stands (A198), for the coordinator to
// hold to design page 28's `#usage` (design/other-agents): Antigravity not
// reported, its why in its head's tip and in its figure's on the status
// bar; and Claude's account read failed with its 5 h and week read since,
// Fable's week, read before, gone.

/// Design page 28's machine with Antigravity's last read failed 2 minutes
/// before, its pools read 4 minutes before, and Claude's account read
/// failed 3 minutes before, its 5 h and week read since, Fable's week 5
/// minutes before.
final failedReads = () {
  final antigravity = antigravityFailed(
    why: "Antigravity's usage answered in a form Ruddr doesn't read",
    at: UsageDrawn.now.subtract(const Duration(minutes: 2)),
    pools: [UsageDrawn.antigravityAuto, UsageDrawn.antigravityApi],
  );
  return antigravity.copyWith(
    remaining: [
      for (final window in antigravity.remaining)
        if (window.vendor == AgentKind.claude && window.name == 'Fable')
          readAt(window, UsageDrawn.now.subtract(const Duration(minutes: 5)))
        else
          window,
    ],
    providers: [
      for (final reading in antigravity.providers)
        if (reading.vendor == AgentKind.claude)
          ProviderReading(
            vendor: AgentKind.claude,
            readAt: reading.readAt,
            state: ProviderReadState.failed,
            failure: "Claude's usage didn't answer within 30 s",
            failedAt: UsageDrawn.now.subtract(const Duration(minutes: 3)),
          )
        else
          reading,
    ],
  );
}();

/// Starts the app as a desktop drawing on [failedReads], on the shell
/// page's chats, and opens Search.
Future<void> showSearchWithFailedReads(WidgetTester tester) async {
  await showDesktop(
    tester,
    FakeBackend(
      chats: ChatState.chats,
      threads: {ChatState.search.id: ChatState.searchThread},
      machine: failedReads,
      described: FakeAgents.withAntigravity,
    ),
  );
  openChat(tester, ChatState.search.id);
  // Design pages' agent works and its avatar never comes to rest, so the
  // capture waits out the rest's motion instead.
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets(
    "Given Search's chat with Antigravity's read failed and Claude's account read failed, its 5 h and week read since, in the light theme, "
    'when Providers opens from Shift+click on Claude, the pointer rests on Antigravity\'s "not reported", and the window is captured, '
    "then the capture shows Claude's 5 h and Week without Fable · week, and Antigravity's why in its tip.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithFailedReads(tester);

      await shiftClickProviders(tester, claudeMark);
      await restOn(tester, inProvidersPanel(find.text('not reported')));
      await captureWindow(tester, 'read-failed.light');

      expect(
        tipSays(
          inProvidersPanel(find.text('not reported')),
          "Antigravity's usage answered in a form Ruddr doesn't read",
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Search's chat with Antigravity's read failed and Claude's account read failed, its 5 h and week read since, in the dark theme, "
    'when Providers opens from Shift+click on Claude and the window is captured, '
    'then the capture shows Antigravity not reported.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithFailedReads(tester);

      await shiftClickProviders(tester, claudeMark);
      await captureWindow(tester, 'read-failed.dark');

      expect(inProvidersPanel(find.text('not reported')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's chat with Antigravity's read failed, in the light theme, "
    "when the pointer rests on Antigravity's figure on the status bar and the window is captured, "
    'then the capture shows its – and its tip saying it is not reported, and why, then what Shift+click does.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithFailedReads(tester);

      await restOn(tester, barFigure(antigravityMark));
      await captureWindow(tester, 'read-failed-bar.light');

      expect(
        find.text(
          "Antigravity: not reported · Antigravity's usage answered in a form Ruddr doesn't read · Shift+click: all providers",
        ),
        findsOneWidget,
      );
    },
  );
}
