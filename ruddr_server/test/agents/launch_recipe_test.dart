import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

void main() {
  group('Given Claude for chat 12 with the hooks in /srv/ruddr/hooks, '
      'when its recipe is built with a model,', () {
    late LaunchRecipe recipe;

    setUpAll(() {
      recipe = LaunchRecipe.forAgent(
        kind: AgentKind.claude,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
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
          '/srv/ruddr/hooks/claude-settings.json',
          '--model',
          'haiku',
        ]);
      },
    );

    test(
      'then the environment marks the agent and names the hooks\' folder.',
      () {
        expect(recipe.env, {
          'RUDDR_AGENT': '1',
          'RUDDR_HOOKS': '/srv/ruddr/hooks',
        });
      },
    );

    test(
      'then the labels scope it to the app, as Claude, in chat 12, under launch 1.',
      () {
        expect(recipe.labels, {
          'app': 'ruddr',
          'ruddr.agent': 'claude',
          'ruddr.chat': '12',
          'ruddr.launch': '1',
        });
      },
    );
  });

  test(
    'Given launch 1, '
    'when its recipes are built for Claude and Codex with all they take, '
    'then their variables, flags and Claude\'s settings file are launch 1\'s, '
    'so a change to them bumps the version.',
    () {
      LaunchRecipe recipeOf(AgentKind kind) => LaunchRecipe.forAgent(
        kind: kind,
        chatId: 12,
        hooksDirectory: '${Directory.current.path}/hooks',
        model: 'm',
        effort: 'e',
        permissionMode: 'p',
        session: 's',
        instructions: 'i',
        token: 't',
      );
      final claude = recipeOf(AgentKind.claude);
      final codex = recipeOf(AgentKind.codex);
      final settings = File('hooks/claude-settings.json').readAsBytesSync();

      expect(
        [
          LaunchRecipe.version,
          claude.env.keys.toList(),
          [
            for (final arg in claude.argv.skip(3))
              if (arg.startsWith('-')) arg,
          ],
          [
            for (final arg in codex.argv.skip(3))
              if (arg.startsWith('-') || arg.contains('='))
                arg.split('=').first,
          ],
          sha256.convert(settings).toString(),
        ],
        [
          1,
          ['RUDDR_AGENT', 'RUDDR_HOOKS', 'RUDDR_TOKEN'],
          [
            '--settings',
            '--model',
            '--effort',
            '--permission-mode',
            '--append-system-prompt',
            '--resume',
          ],
          [
            '--no-daemon',
            '-c',
            'check_for_update_on_startup',
            '-m',
            '-c',
            'model_reasoning_effort',
            '-a',
            '-c',
            'developer_instructions',
          ],
          '77e0db93ff823028476de15c9abcc46d75916891e65eed9323908e1441fe7b33',
        ],
      );
    },
  );

  test(
    'Given Claude in the permission mode plan, '
    'when its recipe is built, '
    'then argv names the mode after the model.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.claude,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        model: 'haiku',
        permissionMode: 'plan',
      );

      expect(recipe.argv.sublist(6), [
        '--model',
        'haiku',
        '--permission-mode',
        'plan',
      ]);
    },
  );

  test(
    'Given Codex with the approval policy never, '
    'when its recipe is built, '
    'then argv names it with -a.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.codex,
        chatId: 3,
        hooksDirectory: '/srv/ruddr/hooks',
        permissionMode: 'never',
      );

      expect(recipe.argv.sublist(7), ['-a', 'never']);
    },
  );

  test(
    'Given the command line hc kept of Claude launched with --model opus --effort max, '
    'when its choices are read, '
    'then they are the model opus and the effort max, and no permission mode.',
    () {
      final choices = LaunchRecipe.choicesIn(AgentKind.claude, [
        '/bin/bash',
        '-lic',
        r'exec "$0" "$@"',
        'claude',
        '--settings',
        '/srv/ruddr/hooks/claude-settings.json',
        '--model',
        'opus',
        '--effort',
        'max',
        '--append-system-prompt',
        'You coordinate.',
      ]);

      expect(
        (choices.model, choices.effort, choices.permissionMode),
        ('opus', 'max', null),
      );
    },
  );

  test(
    'Given the command line hc kept of Codex launched with gpt-6-luna, effort high and approval never, '
    'when its choices are read, '
    'then they are those three.',
    () {
      final choices = LaunchRecipe.choicesIn(AgentKind.codex, [
        '/bin/bash',
        '-lic',
        r'exec "$0" "$@"',
        'codex',
        '--no-daemon',
        '-c',
        'check_for_update_on_startup=false',
        '-m',
        'gpt-6-luna',
        '-c',
        'model_reasoning_effort=high',
        '-a',
        'never',
      ]);

      expect(
        (choices.model, choices.effort, choices.permissionMode),
        ('gpt-6-luna', 'high', 'never'),
      );
    },
  );

  test(
    'Given the command line hc kept of Claude launched with no model or effort, '
    'when its choices are read, '
    'then it names none.',
    () {
      final choices = LaunchRecipe.choicesIn(AgentKind.claude, [
        '/bin/bash',
        '-lic',
        r'exec "$0" "$@"',
        'claude',
        '--settings',
        '/srv/ruddr/hooks/claude-settings.json',
      ]);

      expect(
        (choices.model, choices.effort, choices.permissionMode),
        (null, null, null),
      );
    },
  );

  test(
    'Given a terminal labelled with launch 1, '
    'when its version is read, '
    'then it is 1, token or not.',
    () {
      expect(
        LaunchRecipe.versionOf({'ruddr.launch': '1'}, hasToken: false),
        1,
      );
    },
  );

  test(
    'Given a terminal from before the version label, whose launch gave a token, '
    'when its version is read, '
    'then it is 1, the token\'s.',
    () {
      expect(LaunchRecipe.versionOf({'app': 'ruddr'}, hasToken: true), 1);
    },
  );

  test(
    'Given a terminal from before the version label and the token, '
    'when its version is read, '
    'then it is 0.',
    () {
      expect(LaunchRecipe.versionOf({'app': 'ruddr'}, hasToken: false), 0);
    },
  );

  test(
    'Given Codex for chat 3 with no model, '
    'when its recipe is built, '
    'then argv runs codex through a login shell without the daemon or the update check.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.codex,
        chatId: 3,
        hooksDirectory: '/srv/ruddr/hooks',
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
        hooksDirectory: '/srv/ruddr/hooks',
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
          hooksDirectory: '/srv/ruddr/hooks',
        ),
        throwsArgumentError,
      );
    },
  );
}
