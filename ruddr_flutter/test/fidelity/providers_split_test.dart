import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/machine.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'providers_any_agent_test.dart' show showSearchWithUsage;

// Captures of a panel per provider (providers-split/p1 A), for the
// coordinator to hold to page 75's `#bar` (design/subscriptions/split.html,
// v3): Search's chat with design page 28's four agents, Providers opened
// from Claude's figure with Claude alone, swapped to Codex's by its figure,
// and opened with every agent by Shift+click, Gemini's under Agent, the
// name of one the registry doesn't describe, each in both themes.

/// The agents' names Providers shows, from its top.
String agentsShown(WidgetTester tester) => [
  for (final name in ['Claude', 'Codex', 'Antigravity', 'Agent'])
    if (inProvidersPanel(find.text(name)).evaluate().isNotEmpty) name,
].join(', ');

void main() {
  testWidgets(
    "Given Search's chat with design page 28's four agents, in the light theme, "
    "when Claude's figure is clicked and the window is captured, "
    "then the capture shows Providers with Claude's rows alone (page 75's #bar-claude).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithUsage(tester);

      await openProvidersPanel(tester, claudeMark);
      final size = await captureWindow(tester, 'providers-split-claude.light');

      expect(
        (size: size, agents: agentsShown(tester)),
        (size: desktopDrawing, agents: 'Claude'),
      );
    },
  );

  testWidgets(
    "Given Search's chat with design page 28's four agents, in the dark theme, "
    "when Claude's figure is clicked and the window is captured, "
    "then the capture shows Providers with Claude's rows alone (page 75's #bar-claude).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithUsage(tester);

      await openProvidersPanel(tester, claudeMark);
      final size = await captureWindow(tester, 'providers-split-claude.dark');

      expect(
        (size: size, agents: agentsShown(tester)),
        (size: desktopDrawing, agents: 'Claude'),
      );
    },
  );

  testWidgets(
    "Given Search's chat with design page 28's four agents, Claude's Providers open, in the light theme, "
    "when Codex's figure is clicked, its glide ends, and the window is captured, "
    "then the capture shows Providers swapped to Codex's rows alone (page 75's #bar-codex).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithUsage(tester);
      await openProvidersPanel(tester, claudeMark);

      await openProvidersPanel(tester, codexMark);
      await settle(tester);
      final size = await captureWindow(tester, 'providers-split-codex.light');

      expect(
        (size: size, agents: agentsShown(tester)),
        (size: desktopDrawing, agents: 'Codex'),
      );
    },
  );

  testWidgets(
    "Given Search's chat with design page 28's four agents, Claude's Providers open, in the dark theme, "
    "when Codex's figure is clicked, its glide ends, and the window is captured, "
    "then the capture shows Providers swapped to Codex's rows alone (page 75's #bar-codex).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithUsage(tester);
      await openProvidersPanel(tester, claudeMark);

      await openProvidersPanel(tester, codexMark);
      await settle(tester);
      final size = await captureWindow(tester, 'providers-split-codex.dark');

      expect(
        (size: size, agents: agentsShown(tester)),
        (size: desktopDrawing, agents: 'Codex'),
      );
    },
  );

  testWidgets(
    "Given Search's chat with design page 28's four agents, in the light theme, "
    "when Claude's figure is Shift+clicked and the window is captured, "
    "then the capture shows Providers with every agent stacked, every figure lit as one ground (page 75's #bar-all).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithUsage(tester);

      await shiftClickProviders(tester, claudeMark);
      final size = await captureWindow(tester, 'providers-split-all.light');

      expect(
        (size: size, agents: agentsShown(tester)),
        (size: desktopDrawing, agents: 'Claude, Codex, Antigravity, Agent'),
      );
    },
  );

  testWidgets(
    "Given Search's chat with design page 28's four agents, in the dark theme, "
    "when Claude's figure is Shift+clicked and the window is captured, "
    "then the capture shows Providers with every agent stacked, every figure lit as one ground (page 75's #bar-all).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithUsage(tester);

      await shiftClickProviders(tester, claudeMark);
      final size = await captureWindow(tester, 'providers-split-all.dark');

      expect(
        (size: size, agents: agentsShown(tester)),
        (size: desktopDrawing, agents: 'Claude, Codex, Antigravity, Agent'),
      );
    },
  );
}
