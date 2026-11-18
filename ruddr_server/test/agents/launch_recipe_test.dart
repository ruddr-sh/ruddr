import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/left_out.dart';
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
      'then argv runs claude through a login shell with its settings, the hooks\' plugin and its model, and no task.',
      () {
        expect(recipe.argv, [
          '/bin/bash',
          '-lic',
          r'exec "$0" "$@"',
          'claude',
          '--settings',
          '/srv/ruddr/hooks/claude-settings.json',
          '--plugin-dir',
          '/srv/ruddr/hooks/plugin',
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
      'then the labels scope it to the app, as Claude, in chat 12, under the launch now.',
      () {
        expect(recipe.labels, {
          'app': 'ruddr',
          'ruddr.agent': 'claude',
          'ruddr.chat': '12',
          'ruddr.launch': '${LaunchRecipe.version}',
        });
      },
    );
  });

  test(
    'Given Claude for chat 12, the agent you talk to in it, with the hooks in /srv/ruddr/hooks, '
    'when its recipe is built, '
    'then argv loads the quiet skill\'s plugin right after the CLI\'s.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.claude,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        quiet: true,
      );

      expect(recipe.argv.skip(3), [
        'claude',
        '--settings',
        '/srv/ruddr/hooks/claude-settings.json',
        '--plugin-dir',
        '/srv/ruddr/hooks/plugin',
        '--plugin-dir',
        '/srv/ruddr/hooks/quiet',
      ]);
    },
  );

  group(
    'Given Claude for chat 12, in a role leaving out dataviz, Workflow and the connectors, and the hooks\' settings read from /srv/ruddr/hooks,',
    () {
      const settings = {
        'statusLine': {'type': 'command', 'command': 'statusline.sh'},
      };

      group('when its recipe is built,', () {
        late LaunchRecipe recipe;

        setUpAll(() {
          recipe = LaunchRecipe.forAgent(
            kind: AgentKind.claude,
            chatId: 12,
            hooksDirectory: '/srv/ruddr/hooks',
            leftOut: const LeftOut(
              skills: ['dataviz'],
              tools: ['Workflow'],
              connectors: true,
            ),
            hooksSettings: settings,
          );
        });

        test(
          'then argv passes the hooks\' settings merged with it, as one JSON in their file\'s place.',
          () {
            expect(recipe.argv.sublist(3, 5), ['claude', '--settings']);
            expect(jsonDecode(recipe.argv[5]), {
              'statusLine': {'type': 'command', 'command': 'statusline.sh'},
              'permissions': {
                'deny': ['Workflow'],
              },
              'skillOverrides': {'dataviz': 'off'},
            });
          },
        );

        test(
          'then the environment also leaves out the claude.ai connectors.',
          () {
            expect(recipe.env, {
              'RUDDR_AGENT': '1',
              'RUDDR_HOOKS': '/srv/ruddr/hooks',
              'ENABLE_CLAUDEAI_MCP_SERVERS': 'false',
            });
          },
        );
      });
    },
  );

  test(
    'Given Claude for chat 12, in a role leaving out dataviz, and no hooks\' settings read, '
    'when its recipe is built, '
    'then argv names the hooks\' file as it is.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.claude,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        leftOut: const LeftOut(skills: ['dataviz']),
      );

      expect(recipe.argv.sublist(3, 6), [
        'claude',
        '--settings',
        '/srv/ruddr/hooks/claude-settings.json',
      ]);
    },
  );

  test(
    'Given Codex for chat 3, given what a role leaves out, and the hooks\' settings, '
    'when its recipe is built, '
    'then its argv and environment are any Codex chat\'s.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.codex,
        chatId: 3,
        hooksDirectory: '/srv/ruddr/hooks',
        leftOut: const LeftOut(
          skills: ['dataviz'],
          tools: ['Workflow'],
          connectors: true,
        ),
        hooksSettings: const {'statusLine': <String, Object?>{}},
      );

      expect(
        [recipe.argv.skip(3), recipe.env],
        [
          ['codex', '--no-daemon', '-c', 'check_for_update_on_startup=false'],
          {'RUDDR_AGENT': '1', 'RUDDR_HOOKS': '/srv/ruddr/hooks'},
        ],
      );
    },
  );

  test(
    'Given launch 23, '
    'when its recipes are built for Claude and Codex with all they take, '
    'then their variables, flags, Claude\'s settings file and its plugins\' files are launch 23\'s, '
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
        quiet: true,
      );
      final claude = recipeOf(AgentKind.claude);
      final codex = recipeOf(AgentKind.codex);
      String hashOf(String path) =>
          sha256.convert(File(path).readAsBytesSync()).toString();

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
          hashOf('hooks/claude-settings.json'),
          hashOf('hooks/plugin/.claude-plugin/plugin.json'),
          hashOf('hooks/plugin/skills/ruddr/SKILL.md'),
          hashOf('hooks/quiet/.claude-plugin/plugin.json'),
          hashOf('hooks/quiet/skills/quiet/SKILL.md'),
        ],
        [
          23,
          ['RUDDR_AGENT', 'RUDDR_HOOKS', 'RUDDR_TOKEN'],
          [
            '--settings',
            '--plugin-dir',
            '--plugin-dir',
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
          '83e6ad83ec6dd7913f256193ffa74c4c9887925801b4fd4045b58672430a99be',
          'e4346694bfd641dd3482bb50994d72bc6cc05acecef3c4374655813897c6c1d7',
          '89f42e2af6d1e48f92e24ef55dc824a70d9057c9471a34d4a4917b7a84c763a1',
          'd4e074bd37cd0a2f9a6fcdb00d3accb33722fe02150bf93ed97d4c02cebc0ba5',
          '0d31aa3f17ab1dfec1f5a132389f851b434f53e462f9f5245c4bd81dd5fc434b',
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

      expect(recipe.argv.sublist(8), [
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
