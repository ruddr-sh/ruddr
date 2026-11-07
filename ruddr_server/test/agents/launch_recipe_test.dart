import 'package:command_server/src/agents/launch_recipe.dart';
import 'package:command_server/src/generated/protocol.dart';
import 'package:test/test.dart';

void main() {
  group('Given Claude for chat 12 with the hooks in /srv/command/hooks, '
      'when its recipe is built with a model,', () {
    late LaunchRecipe recipe;

    setUpAll(() {
      recipe = LaunchRecipe.forAgent(
        kind: AgentKind.claude,
        chatId: 12,
        hooksDirectory: '/srv/command/hooks',
        model: 'haiku',
      );
    });

    test(
      'then argv runs claude through a login shell with its settings and model, and no task.',
      () {
        expect(recipe.argv, [
          '/bin/bash',
          '-lic',
          r'exec "$0" "$@"',
          'claude',
          '--settings',
          '/srv/command/hooks/claude-settings.json',
          '--model',
          'haiku',
        ]);
      },
    );

    test(
      'then the environment marks the agent and names the hooks\' folder.',
      () {
        expect(recipe.env, {
          'COMMAND_AGENT': '1',
          'COMMAND_HOOKS': '/srv/command/hooks',
        });
      },
    );

    test(
      'then the labels scope it to the app, as Claude, in chat 12.',
      () {
        expect(recipe.labels, {
          'app': 'command',
          'command.agent': 'claude',
          'command.chat': '12',
        });
      },
    );
  });

  test(
    'Given Codex for chat 3 with no model, '
    'when its recipe is built, '
    'then argv runs codex through a login shell without the daemon or the update check.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.codex,
        chatId: 3,
        hooksDirectory: '/srv/command/hooks',
      );

      expect(recipe.argv, [
        '/bin/bash',
        '-lic',
        r'exec "$0" "$@"',
        'codex',
        '--no-daemon',
        '-c',
        'check_for_update_on_startup=false',
      ]);
    },
  );

  test(
    'Given Codex with the model gpt-6-luna, '
    'when its recipe is built, '
    'then argv ends with the model.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.codex,
        chatId: 3,
        hooksDirectory: '/srv/command/hooks',
        model: 'gpt-6-luna',
      );

      expect(recipe.argv.sublist(7), ['-m', 'gpt-6-luna']);
    },
  );

  test(
    'Given an unknown agent kind, '
    'when its recipe is built, '
    'then it is refused.',
    () {
      expect(
        () => LaunchRecipe.forAgent(
          kind: AgentKind.unknown,
          chatId: 3,
          hooksDirectory: '/srv/command/hooks',
        ),
        throwsArgumentError,
      );
    },
  );
}
