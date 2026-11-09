import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// Every launch passes the model and effort it's given, and a session
/// coming in resumes (SPEC §8.1, §8.2, §8.5).
void main() {
  const session = '0b0e5d9c-8888-4a1a-8a1a-000000000001';

  test(
    'Given Claude with a model, an effort and a session, '
    'when its recipe is built, '
    'then argv carries the hooks\' plugin, then ends with the model, the effort and the resume.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.claude,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        model: 'haiku',
        effort: 'low',
        session: session,
      );

      expect(recipe.argv.sublist(6), [
        '--plugin-dir',
        '/srv/ruddr/hooks/plugin',
        '--model',
        'haiku',
        '--effort',
        'low',
        '--resume',
        session,
      ]);
    },
  );

  test(
    'Given Codex with a model, an effort and a thread, '
    'when its recipe is built, '
    'then argv ends with the model, the effort and the resume of the thread.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.codex,
        chatId: 3,
        hooksDirectory: '/srv/ruddr/hooks',
        model: 'gpt-6-luna',
        effort: 'high',
        session: session,
      );

      expect(recipe.argv.sublist(7), [
        '-m',
        'gpt-6-luna',
        '-c',
        'model_reasoning_effort=high',
        'resume',
        session,
      ]);
    },
  );
}
