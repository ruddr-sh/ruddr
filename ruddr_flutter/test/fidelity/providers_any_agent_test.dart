import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/bar_windows.dart';

import '../support/app.dart' show openChat;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';
import '../support/threads.dart' show restOn;

// Captures of Providers and the status bar for any agent (A192), for the
// coordinator to hold to design page 28's `#usage` (design/other-agents):
// four agents, Antigravity in Cursor's place (S316), and Gemini standing
// as one the registry doesn't describe;
// the pointer on Claude's Week, its eye open, and Fable's crossed; the
// status bar as every window starts on it; and the phone's sheet with the
// windows' longer names.

/// Design page 28's Claude, Codex, Antigravity and Gemini, on the shell
/// page's chats, with Antigravity in the registry.
FakeBackend usageBackend(Machine machine) => FakeBackend(
  chats: ChatState.chats,
  threads: {ChatState.search.id: ChatState.searchThread},
  machine: machine,
  described: FakeAgents.withAntigravity,
);

/// Starts the app as a desktop drawing on design page 28's windows, with
/// [overrides], as what this device kept, and opens Search.
Future<void> showSearchWithUsage(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  await showDesktop(
    tester,
    usageBackend(UsageDrawn.withGemini),
    overrides: overrides,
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
    "Given Search's chat with design page 28's four agents, Fable · week kept off the status bar, in the light theme, "
    "when Providers opens from Shift+click on Claude, the pointer rests on Claude's Week, and the window is captured, "
    "then the capture shows Claude's Week's eye open and Fable · week's crossed.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithUsage(
        tester,
        overrides: [
          barWindowsHiddenAtStartProvider.overrideWithValue({
            (AgentKind.claude, 'Fable · week'),
          }),
        ],
      );

      await shiftClickProviders(tester, claudeMark);
      await restOn(tester, windowName('Week', first: true));
      await captureWindow(tester, 'usage-four.light');

      expect(
        (
          drawnOpacityOf(
            tester,
            eyeOn(tester, windowName('Week', first: true)),
          ),
          drawnOpacityOf(tester, eyeOn(tester, windowName('Fable · week'))),
        ),
        (1.0, 1.0),
      );
    },
  );

  testWidgets(
    "Given Search's chat with design page 28's four agents, in the dark theme, "
    "when Providers opens from Shift+click on Claude, the pointer rests on Claude's Week, and the window is captured, "
    "then the capture shows Claude's Week's eye open.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithUsage(tester);

      await shiftClickProviders(tester, claudeMark);
      await restOn(tester, windowName('Week', first: true));
      await captureWindow(tester, 'usage-four.dark');

      expect(
        drawnOpacityOf(tester, eyeOn(tester, windowName('Week', first: true))),
        1.0,
      );
    },
  );

  testWidgets(
    "Given Search's chat with design page 28's four agents, every window kept on the status bar, in the light theme, "
    'when the window is captured, '
    "then the capture shows Claude's and Codex's windows on the bar, and Providers' button counting the 2 agents folded (L365).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithUsage(tester);

      await captureWindow(tester, 'usage-bar.light');

      expect(barText('2'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's chat with design page 28's four agents, every window kept on the status bar, in the dark theme, "
    'when the window is captured, '
    "then the capture shows Claude's and Codex's windows on the bar, and Providers' button counting the 2 agents folded (L365).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithUsage(tester);

      await captureWindow(tester, 'usage-bar.dark');

      expect(barText('2'), findsOneWidget);
    },
  );

  testWidgets(
    "Given design page 28's four agents, every window kept on the status bar, in a window 1920 by 1080, in the light theme, "
    'when the window is captured, '
    "then the capture shows the status bar with every window on it, each agent's week leading, or its first longest (L365).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        usageBackend(UsageDrawn.withGemini),
        window: const Size(1920, 1080),
      );
      await settle(tester);

      await captureWindow(tester, 'usage-bar-wide.light');

      expect(barText('API · month'), findsOneWidget);
    },
  );

  testWidgets(
    "Given design page 28's four agents, every window kept on the status bar, in a window 1920 by 1080, in the dark theme, "
    'when the window is captured, '
    "then the capture shows the status bar with every window on it, each agent's week leading, or its first longest (L365).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(
        tester,
        usageBackend(UsageDrawn.withGemini),
        window: const Size(1920, 1080),
      );
      await settle(tester);

      await captureWindow(tester, 'usage-bar-wide.dark');

      expect(barText('API · month'), findsOneWidget);
    },
  );

  testWidgets(
    "Given design page 28's four agents on the phone, in the light theme, "
    "when the vendors' half of Home's foot is tapped and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(tester, usageBackend(UsageDrawn.withGemini));

      await openProvidersSheet(tester);
      final size = await captureWindow(tester, 'usage-sheet.light');

      expect(size, phoneDrawing);
    },
  );
}
