import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// What each agent is on while none of its calls runs, as its screen or its
/// words to hc tell it (S699; AgentProgram.stepOn, AgentProgram.stepIn):
/// what a pause lets it finish, a message or a compaction, or ends at once.
/// Every line is one a probe session's agent drew or reported (S699's
/// probe: Claude Code 2.1.358, Codex 0.180.0, Grok 2.0.25).
void main() {
  test(
    'Given Claude waiting for its model, its working row "✽ Pouncing…", '
    'when its screen is read, '
    'then it is on no step.',
    () {
      const screen =
          '❯ Describe a small harbor in three paragraphs.\n'
          '\n'
          '✽ Pouncing…\n'
          '\n'
          '────────────────────\n'
          '❯ \n'
          '────────────────────\n'
          '  ⏵⏵ auto mode on (shift+tab to cycle) · esc to interrupt\n';
      final step = programOf(AgentKind.claude)!.stepOn(screen);

      expect(step, AgentStep.none);
    },
  );

  test(
    'Given Claude thinking, its working row counting its tokens, '
    'when its screen is read, '
    'then it is on no step.',
    () {
      const screen =
          '❯ Describe a small harbor in three paragraphs.\n'
          '\n'
          '✢ Pouncing… (3s · ↓ 45 tokens)\n'
          '\n'
          '────────────────────\n'
          '❯ \n';
      final step = programOf(AgentKind.claude)!.stepOn(screen);

      expect(step, AgentStep.none);
    },
  );

  test(
    'Given Claude writing a message, its working row gone, '
    'when its screen is read, '
    'then it is on that message.',
    () {
      const screen =
          '❯ Describe a small harbor in three paragraphs.\n'
          '\n'
          '● Harbors are places where water meets the land in a way that gives\n'
          '  ships shelter. This one lies behind a stone wall\n'
          '\n'
          '────────────────────\n'
          '❯ \n'
          '────────────────────\n'
          '  ⏵⏵ auto mode on (shift+tab to cycle) · esc to interrupt\n';
      final step = programOf(AgentKind.claude)!.stepOn(screen);

      expect(step, AgentStep.message);
    },
  );

  test(
    'Given Claude writing a message whose own line reads "  * Ships wait… and leave", '
    'when its screen is read, '
    'then it is on that message.',
    () {
      const screen =
          '❯ Describe a small harbor in a list.\n'
          '\n'
          '● The harbor:\n'
          '\n'
          '  * Ships wait… and leave\n'
          '\n'
          '────────────────────\n'
          '❯ \n';
      final step = programOf(AgentKind.claude)!.stepOn(screen);

      expect(step, AgentStep.message);
    },
  );

  test(
    'Given Claude running its Stop hooks, its last message whole on its screen but not in its transcript yet, '
    'when its screen is read, '
    'then it is on that message.',
    () {
      const screen =
          '● Harbors are places where water meets the land.\n'
          '\n'
          '✻ Transmuting… (running Stop hook · 6s · ↓ 312 tokens)\n'
          '\n'
          '────────────────────\n'
          '❯ \n';
      final step = programOf(AgentKind.claude)!.stepOn(screen);

      expect(step, AgentStep.message);
    },
  );

  test(
    'Given Claude compacting its conversation, '
    'when its screen is read, '
    'then it is on that compaction.',
    () {
      const screen =
          '✻ Worked for 6s · done 4:22 PM\n'
          '\n'
          '❯ /compact\n'
          '\n'
          '* Compacting conversation… (4s · ↓ 210 tokens)\n'
          '  ⎿  Tip: Use /plan to prepare for a complex request\n'
          '\n'
          '────────────────────\n'
          '❯ \n';
      final step = programOf(AgentKind.claude)!.stepOn(screen);

      expect(step, AgentStep.compaction);
    },
  );

  test(
    'Given Codex thinking, its working row counting its seconds, '
    'when its screen is read, '
    'then it is on no step.',
    () {
      const screen =
          '› Run sleep 4; echo one with your shell tool.\n'
          '\n'
          '• Weighing the ask (7s • esc to interrupt)\n'
          '\n'
          '› Ask Codex to do anything\n'
          '\n'
          '  GPT-6 Luna low fast · /tmp/work\n';
      final step = programOf(AgentKind.codex)!.stepOn(screen);

      expect(step, AgentStep.none);
    },
  );

  test(
    'Given Codex thinking beside a command it left running, its working row naming both, '
    'when its screen is read, '
    'then it is on no step.',
    () {
      const screen =
          '    ▸ Running sleep 4; echo one\n'
          '\n'
          '• Working (7s • esc to interrupt) · 1 background terminal running · /ps to view · /stop to close\n'
          '\n'
          '› Ask Codex to do anything\n';
      final step = programOf(AgentKind.codex)!.stepOn(screen);

      expect(step, AgentStep.none);
    },
  );

  test(
    'Given Codex writing a message, its working row gone, '
    'when its screen is read, '
    'then it is on that message.',
    () {
      const screen =
          '› Describe a small harbor in three paragraphs.\n'
          '\n'
          '• A small harbor sits behind a stone wall, its boats\n'
          '\n'
          '› Ask Codex to do anything\n'
          '\n'
          '  GPT-6 Luna low fast · /tmp/work\n';
      final step = programOf(AgentKind.codex)!.stepOn(screen);

      expect(step, AgentStep.message);
    },
  );

  test(
    'Given Codex compacting its context, '
    'when its screen is read, '
    'then it is on that compaction.',
    () {
      const screen =
          '› /compact\n'
          '\n'
          '• Compacting context (3s • esc to interrupt)\n'
          '\n'
          '› Ask Codex to do anything\n';
      final step = programOf(AgentKind.codex)!.stepOn(screen);

      expect(step, AgentStep.compaction);
    },
  );

  group('Given Grok, whose words to hc name each step,', () {
    AgentStep? stepIn(String? words) =>
        programOf(AgentKind.grok)!.stepIn(words);

    test(
      'when it says "Waiting for response…", '
      'then it is on no step.',
      () {
        final step = stepIn('Waiting for response…');

        expect(step, AgentStep.none);
      },
    );

    test(
      'when it says "Thinking", '
      'then it is on no step.',
      () {
        final step = stepIn('Thinking');

        expect(step, AgentStep.none);
      },
    );

    test(
      'when it says "Responding", '
      'then it is on that message.',
      () {
        final step = stepIn('Responding');

        expect(step, AgentStep.message);
      },
    );

    test(
      'when it says "Run sleep 40; echo late", '
      'then it is on that call.',
      () {
        final step = stepIn('Run sleep 40; echo late');

        expect(step, AgentStep.call);
      },
    );
  });
}
