import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../phone/agent_sheet_test.dart' show openSheet;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/handover_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/phone_screen.dart';
import '../support/system.dart';
import 'agent_card_test.dart' show openAgents, openCard;
import 'next_agent_test.dart' show closeCard, takeOverWith;

// Captures of design page 112's `#chat` (design/other-agents/handover.html;
// A458), for the coordinator: a running chat's card as built before S650,
// its agents dropped down, Codex picked with your message in its box, and
// that message sent under the line that parts the two; then the phone's
// sheet with Codex picked. Each at the page's time on its fixtures.

/// What the page's box holds, then sends.
const message =
    'Look at it once more with fresh eyes. What did we miss for people who '
    'upgrade?';

/// Starts the app as a desktop drawing in [brightness], Design pages on
/// Claude Code 2.1.356 running Opus · high on Main, Second with no week
/// left until Sun 01:00, its server's registry [agents], Codex's own sol ·
/// high, and opens its card.
Future<void> drawCard(
  WidgetTester tester,
  Brightness brightness, {
  required Agents agents,
}) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: HandoverPage.backend(
      HandoverPage.designPagesOn(
        AgentKind.claude,
        version: '2.1.356',
        runsOn: const RunsOn('Opus', 'high'),
        subscription: 'Main',
      ),
      agents: agents,
      subscriptions: [HandoverPage.main, HandoverPage.secondOut],
      codexOwn: const RunsOn('sol', 'high'),
    ),
    frame: FakeFrame(),
    clock: drawingClock(HandoverPage.now),
    seeds: () => 'as56',
  );
  await showChat(tester, HandoverPage.chat);
  await openCard(tester);
}

/// Codex picked on the card, your message in its box.
Future<void> drawPicked(WidgetTester tester, Brightness brightness) async {
  await drawCard(
    tester,
    brightness,
    agents: HandoverPage.takingOver(FakeAgents.all),
  );
  await takeOverWith(tester, 'Codex');
  await writeInComposer(tester, message);
  await settle(tester);
}

/// Your message sent, the card closed.
Future<void> drawSent(WidgetTester tester, Brightness brightness) async {
  await drawCard(
    tester,
    brightness,
    agents: HandoverPage.takingOver(FakeAgents.all),
  );
  await takeOverWith(tester, 'Codex');
  await closeCard(tester);
  await sendFromComposer(tester, message);
  await deliver(tester);
  await settle(tester);
}

/// The phone's sheet, Codex picked, in [brightness].
Future<void> drawPhonePicked(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  setWindowSize(tester, phoneScreen);
  await pumpApp(
    tester,
    backend: HandoverPage.backend(
      HandoverPage.designPagesOn(
        AgentKind.claude,
        version: '2.1.356',
        runsOn: const RunsOn('Opus', 'high'),
        subscription: 'Main',
      ),
      agents: HandoverPage.takingOver(FakeAgents.all),
      subscriptions: [HandoverPage.main, HandoverPage.secondOut],
      codexOwn: const RunsOn('sol', 'high'),
    ),
    clock: drawingClock(HandoverPage.now),
  );
  await tester.tap(find.text('Design pages · kestrel'));
  await settle(tester);
  await openSheet(tester);
  await takeOverWith(tester, 'Codex');
  await settle(tester);
}

void main() {
  testWidgets(
    "Given Design pages open at rest on Claude Code 2.1.356, kestrel's coordinator, on a server whose agents take no chat over, in the light theme, "
    'when its card opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawCard(tester, Brightness.light, agents: FakeAgents.all);

      final size = await captureWindow(tester, 'handover.now.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages open at rest on Claude Code 2.1.356, kestrel's coordinator, on a server whose agents take no chat over, in the dark theme, "
    'when its card opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawCard(tester, Brightness.dark, agents: FakeAgents.all);

      final size = await captureWindow(tester, 'handover.now.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages open at rest on Claude Code 2.1.356, kestrel's coordinator, on a server whose Claude and Codex take a chat over, in the light theme, "
    'when its card opens, its Agent row is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawCard(
        tester,
        Brightness.light,
        agents: HandoverPage.takingOver(FakeAgents.all),
      );
      await openAgents(tester);

      final size = await captureWindow(tester, 'handover.agents.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages open at rest on Claude Code 2.1.356, kestrel's coordinator, on a server whose Claude and Codex take a chat over, in the dark theme, "
    'when its card opens, its Agent row is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawCard(
        tester,
        Brightness.dark,
        agents: HandoverPage.takingOver(FakeAgents.all),
      );
      await openAgents(tester);

      final size = await captureWindow(tester, 'handover.agents.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages open at rest on Claude Code 2.1.356, kestrel's coordinator, on a server whose Claude and Codex take a chat over, in the light theme, "
    'when Codex is picked on its card, a message written in its box and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawPicked(tester, Brightness.light);

      final size = await captureWindow(tester, 'handover.picked.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages open at rest on Claude Code 2.1.356, kestrel's coordinator, on a server whose Claude and Codex take a chat over, in the dark theme, "
    'when Codex is picked on its card, a message written in its box and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawPicked(tester, Brightness.dark);

      final size = await captureWindow(tester, 'handover.picked.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages open at rest on Claude Code 2.1.356, kestrel's coordinator, on a server whose Claude and Codex take a chat over, in the light theme, "
    'when Codex is picked on its card, a message sent and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSent(tester, Brightness.light);

      final size = await captureWindow(tester, 'handover.sent.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages open at rest on Claude Code 2.1.356, kestrel's coordinator, on a server whose Claude and Codex take a chat over, in the dark theme, "
    'when Codex is picked on its card, a message sent and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSent(tester, Brightness.dark);

      final size = await captureWindow(tester, 'handover.sent.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages on the phone at rest on Claude Code 2.1.356, kestrel's coordinator, on a server whose Claude and Codex take a chat over, in the light theme, "
    "when the app bar's avatar is tapped, Codex picked on its sheet and the window is captured, "
    "then the capture is the size of the phone's screen.",
    (tester) async {
      await drawPhonePicked(tester, Brightness.light);

      final size = await captureWindow(tester, 'handover.phone-picked.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given Design pages on the phone at rest on Claude Code 2.1.356, kestrel's coordinator, on a server whose Claude and Codex take a chat over, in the dark theme, "
    "when the app bar's avatar is tapped, Codex picked on its sheet and the window is captured, "
    "then the capture is the size of the phone's screen.",
    (tester) async {
      await drawPhonePicked(tester, Brightness.dark);

      final size = await captureWindow(tester, 'handover.phone-picked.dark');

      expect(size, phoneScreen);
    },
  );
}
