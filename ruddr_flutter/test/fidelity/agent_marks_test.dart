import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../shell/agent_card_test.dart' show openAgents;
import '../shell/new_chat_face_test.dart' show openNewChat;
import '../support/agents.dart' show grok, withGrok;
import '../support/app.dart' show findGlyph;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';

// Captures of the four agents' marks side by side (L774), for the
// coordinator: the status bar with Providers open over it, wide enough that
// no agent folds; Providers' sheet on the phone; and the agents of New chat's
// card.

/// Grok's mark, as the registry describes it.
final grokMark = agentMarkOf(grok);

/// How many of Claude's, Codex's, Antigravity's and Grok's marks [on] finds,
/// in that order.
List<int> marksOn(Finder Function(GlyphData mark) on) => [
  for (final mark in [claudeMark, codexMark, antigravityMark, grokMark])
    on(mark).evaluate().length,
];

/// The shell page's chats at rest, with the windows of all four agents.
FakeBackend fourAgents() => FakeBackend(
  chats: ChatState.atRest,
  machine: UsageDrawn.withGrok,
  described: withGrok,
);

void main() {
  testWidgets(
    'Given the windows of Claude, Codex, Antigravity and Grok, in a window 1920 by 1080, in the light theme, '
    'when Providers opens with every agent and the window is captured, '
    "then the capture shows each agent's own mark on the status bar and in Providers.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(tester, fourAgents(), window: const Size(1920, 1080));
      await settle(tester);

      await shiftClickProviders(tester, claudeMark);
      await captureWindow(tester, 'agent-marks.light');

      expect(
        (
          marksOn(barFigure),
          marksOn((mark) => inProvidersPanel(findGlyph(mark))),
        ).toString(),
        '([1, 1, 1, 1], [1, 1, 1, 1])',
      );
    },
  );

  testWidgets(
    'Given the windows of Claude, Codex, Antigravity and Grok, in a window 1920 by 1080, in the dark theme, '
    'when Providers opens with every agent and the window is captured, '
    "then the capture shows each agent's own mark on the status bar and in Providers.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(tester, fourAgents(), window: const Size(1920, 1080));
      await settle(tester);

      await shiftClickProviders(tester, claudeMark);
      await captureWindow(tester, 'agent-marks.dark');

      expect(
        (
          marksOn(barFigure),
          marksOn((mark) => inProvidersPanel(findGlyph(mark))),
        ).toString(),
        '([1, 1, 1, 1], [1, 1, 1, 1])',
      );
    },
  );

  testWidgets(
    'Given the windows of Claude, Codex, Antigravity and Grok on the phone, in the light theme, '
    "when Providers' sheet opens and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(tester, fourAgents());

      await openProvidersSheet(tester);
      final size = await captureWindow(tester, 'agent-marks-sheet.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the windows of Claude, Codex, Antigravity and Grok on the phone, in the dark theme, '
    "when Providers' sheet opens and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhone(tester, fourAgents());

      await openProvidersSheet(tester);
      final size = await captureWindow(tester, 'agent-marks-sheet.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a new chat on a server with Claude, Codex, Antigravity and Grok, in the light theme, '
    "when its card's agents open and the window is captured, "
    "then the capture shows each agent's own mark beside its name.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await openNewChat(tester, fourAgents(), seeds: ['a7kq']);

      await openAgents(tester);
      await captureWindow(tester, 'agent-marks-new-chat.light');

      expect(
        marksOn(
          (mark) => find.descendant(
            of: find.byType(MenuItem),
            matching: findGlyph(mark),
          ),
        ),
        [1, 1, 1, 1],
      );
    },
  );

  testWidgets(
    'Given a new chat on a server with Claude, Codex, Antigravity and Grok, in the dark theme, '
    "when its card's agents open and the window is captured, "
    "then the capture shows each agent's own mark beside its name.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setDesktopDrawingSize(tester);
      await openNewChat(tester, fourAgents(), seeds: ['a7kq']);

      await openAgents(tester);
      await captureWindow(tester, 'agent-marks-new-chat.dark');

      expect(
        marksOn(
          (mark) => find.descendant(
            of: find.byType(MenuItem),
            matching: findGlyph(mark),
          ),
        ),
        [1, 1, 1, 1],
      );
    },
  );
}
