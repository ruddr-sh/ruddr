import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart' show AgentKind;
import 'package:test/test.dart';

/// Each agent's model, effort and mode are read from its command one way
/// (L721): the last of a flag passed twice.
void main() {
  test(
    'Given a Claude started on sonnet, then on opus, at high effort, asking before edits, '
    'when its command is read, '
    'then it runs opus at high effort, in that mode.',
    () {
      final choices = LaunchRecipe.choicesIn(AgentKind.claude, [
        'claude',
        '--model',
        'sonnet',
        '--effort',
        'high',
        '--permission-mode',
        'default',
        '--model',
        'opus',
      ]);

      expect(choices, (
        model: 'opus',
        effort: 'high',
        permissionMode: 'default',
      ));
    },
  );

  test(
    'Given a Codex started with a setting of yours and its effort by the same flag, '
    'when its command is read, '
    'then its effort is the one set, and your setting is no effort.',
    () {
      final choices = LaunchRecipe.choicesIn(AgentKind.codex, [
        'codex',
        '-m',
        'gpt-6-luna',
        '-c',
        'model_reasoning_effort=low',
        '-c',
        'hide_agent_reasoning=true',
      ]);

      expect(choices, (
        model: 'gpt-6-luna',
        effort: 'low',
        permissionMode: null,
      ));
    },
  );

  test(
    'Given a Grok started with its effort by its longer flag, '
    'when its command is read, '
    'then it has that effort.',
    () {
      final choices = LaunchRecipe.choicesIn(AgentKind.grok, [
        'grok',
        '--reasoning-effort',
        'high',
      ]);

      expect(choices, (model: null, effort: 'high', permissionMode: null));
    },
  );

  test(
    "Given an Antigravity started on gemini-3-pro at low effort, then at high, its effort part of its model's name, "
    'when its command is read, '
    'then it runs gemini-3-pro at high effort.',
    () {
      final choices = LaunchRecipe.choicesIn(AgentKind.antigravity, [
        'agy',
        '--model',
        'gemini-3-pro-low',
        '--model',
        'gemini-3-pro-high',
      ]);

      expect(choices, (
        model: 'gemini-3-pro',
        effort: 'high',
        permissionMode: null,
      ));
    },
  );
}
