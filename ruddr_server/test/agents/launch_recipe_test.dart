import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/left_out.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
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

  group(
    'Given Codex for chat 3 on gpt-6-luna at high effort with approval never, resuming thread t-124, in a role leaving out the skills dataviz and pdf, Workflow, the connectors, and the features plugins, image_generation and multi_agent, and the hooks\' settings,',
    () {
      group('when its recipe is built,', () {
        late LaunchRecipe recipe;

        setUpAll(() {
          recipe = LaunchRecipe.forAgent(
            kind: AgentKind.codex,
            chatId: 3,
            hooksDirectory: '/srv/ruddr/hooks',
            model: 'gpt-6-luna',
            effort: 'high',
            permissionMode: 'never',
            session: 't-124',
            leftOut: LeftOut.of(
              AgentRole(
                name: 'reviewer',
                agent: AgentKind.codex,
                skillsOff: ['dataviz', 'pdf'],
                toolsOff: ['Workflow'],
                connectorsOff: true,
                featuresOff: ['plugins', 'image_generation', 'multi_agent'],
              ),
              AgentKind.codex,
            ),
            hooksSettings: const {'statusLine': <String, Object?>{}},
          );
        });

        test(
          'then argv turns dataviz and pdf off in its skills config, then its apps and each feature off, before its resume.',
          () {
            expect(recipe.argv.skip(3), [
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
              '-c',
              'skills.config=[{name="dataviz",enabled=false},'
                  '{name="pdf",enabled=false}]',
              '-c',
              'features.apps=false',
              '-c',
              'features.plugins=false',
              '-c',
              'features.image_generation=false',
              '-c',
              'features.multi_agent=false',
              'resume',
              't-124',
            ]);
          },
        );

        test(
          'then its environment is any Codex chat\'s, the connectors\' variable Claude\'s alone.',
          () {
            expect(recipe.env, {
              'RUDDR_AGENT': '1',
              'RUDDR_HOOKS': '/srv/ruddr/hooks',
            });
          },
        );

        test(
          'then the model, effort and approval read from its argv are gpt-6-luna, high and never.',
          () {
            final choices = LaunchRecipe.choicesIn(
              AgentKind.codex,
              recipe.argv,
            );

            expect(
              (choices.model, choices.effort, choices.permissionMode),
              ('gpt-6-luna', 'high', 'never'),
            );
          },
        );
      });
    },
  );

  test('Given Codex for chat 3 leaving out the skill dataviz alone, '
      'when its recipe is built, '
      'then argv ends turning dataviz off in its skills config.', () {
    final recipe = LaunchRecipe.forAgent(
      kind: AgentKind.codex,
      chatId: 3,
      hooksDirectory: '/srv/ruddr/hooks',
      leftOut: const LeftOut(skills: ['dataviz']),
    );

    expect(recipe.argv.sublist(7), [
      '-c',
      'skills.config=[{name="dataviz",enabled=false}]',
    ]);
  });

  test('Given Codex for chat 3 leaving out the connectors alone, '
      'when its recipe is built, '
      'then argv ends turning its apps off.', () {
    final recipe = LaunchRecipe.forAgent(
      kind: AgentKind.codex,
      chatId: 3,
      hooksDirectory: '/srv/ruddr/hooks',
      leftOut: const LeftOut(connectors: true),
    );

    expect(recipe.argv.sublist(7), ['-c', 'features.apps=false']);
  });

  test('Given Codex for chat 3 leaving out the feature plugins alone, '
      'when its recipe is built, '
      'then argv ends turning plugins off.', () {
    final recipe = LaunchRecipe.forAgent(
      kind: AgentKind.codex,
      chatId: 3,
      hooksDirectory: '/srv/ruddr/hooks',
      leftOut: const LeftOut(features: ['plugins']),
    );

    expect(recipe.argv.sublist(7), ['-c', 'features.plugins=false']);
  });

  test('Given Codex for chat 3 leaving out a skill named my "best" skill, '
      'when its recipe is built, '
      'then its skills config names it as a TOML string.', () {
    final recipe = LaunchRecipe.forAgent(
      kind: AgentKind.codex,
      chatId: 3,
      hooksDirectory: '/srv/ruddr/hooks',
      leftOut: const LeftOut(skills: ['my "best" skill']),
    );

    expect(
      recipe.argv.last,
      r'skills.config=[{name="my \"best\" skill",enabled=false}]',
    );
  });

  test(
    'Given Codex for chat 3 on gpt-6-luna at high effort with approval never, resuming thread t-124, in a role that leaves out nothing, '
    'when its recipe is built, '
    'then argv is a Codex launch\'s as it was before a role could leave anything out.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.codex,
        chatId: 3,
        hooksDirectory: '/srv/ruddr/hooks',
        model: 'gpt-6-luna',
        effort: 'high',
        permissionMode: 'never',
        session: 't-124',
        leftOut: LeftOut.of(
          AgentRole(name: 'reviewer', agent: AgentKind.codex),
          AgentKind.codex,
        ),
      );

      expect(recipe.argv, [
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
        'resume',
        't-124',
      ]);
    },
  );

  test(
    'Given launch 33 (S310), '
    'when its recipes are built for Claude and Codex with all they take, '
    'then their variables, flags, Claude\'s settings file and its plugins\' files are launch 33\'s, so a change to them bumps the version.',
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
          33,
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
          '3401ccf622cc60b896b98e5e4ebb0bd872b91c71ecb759dddae5e2b4f25b8a3c',
          'e4346694bfd641dd3482bb50994d72bc6cc05acecef3c4374655813897c6c1d7',
          '2ebd1dcc026c05dffc817bf7d358bba27d69a50afa184c5a4b5d09127158650d',
          'd4e074bd37cd0a2f9a6fcdb00d3accb33722fe02150bf93ed97d4c02cebc0ba5',
          '02b42ccb561604827ca884c739ba8a5c67e665f2a675ccce0297f16099591150',
        ],
      );
    },
  );

  test('Given Claude in the permission mode plan, '
      'when its recipe is built, '
      'then argv names the mode after the model.', () {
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
  });

  test('Given Codex with the approval policy never, '
      'when its recipe is built, '
      'then argv names it with -a.', () {
    final recipe = LaunchRecipe.forAgent(
      kind: AgentKind.codex,
      chatId: 3,
      hooksDirectory: '/srv/ruddr/hooks',
      permissionMode: 'never',
    );

    expect(recipe.argv.sublist(7), ['-a', 'never']);
  });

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
    'Given the command line of Claude launched through fish on Second with --model opus --effort max --permission-mode plan, given the server\'s address and the CLI\'s and hc\'s full paths, '
    'when its choices are read, '
    'then they are opus, max and plan.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.claude,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        model: 'opus',
        effort: 'max',
        permissionMode: 'plan',
        credential: (subscription: 2, file: '/srv/ruddr/credentials/12'),
        paths: LaunchPaths(
          shell: LoginShell.of('/usr/bin/fish'),
          server: 'http://localhost:8741/',
          cli: '/home/you/.local/bin/ruddr',
          hc: '/home/you/.local/bin/hc',
        ),
      );

      final choices = LaunchRecipe.choicesIn(AgentKind.claude, recipe.argv);

      expect(
        (choices.model, choices.effort, choices.permissionMode),
        ('opus', 'max', 'plan'),
      );
    },
  );

  test(
    'Given Claude\'s launch for chat 12 resuming session "s314-claude" with its role\'s instructions, and its fresh launch, '
    'when the session each command line names is read, '
    'then the resume\'s is s314-claude, and the fresh one\'s none.',
    () {
      final resume = LaunchRecipe.forAgent(
        kind: AgentKind.claude,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        instructions: 'You implement the task.',
        session: 's314-claude',
      );
      final fresh = LaunchRecipe.forAgent(
        kind: AgentKind.claude,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        instructions: 'You implement the task.',
      );

      expect(
        [
          LaunchRecipe.resumedIn(AgentKind.claude, resume.argv),
          LaunchRecipe.resumedIn(AgentKind.claude, fresh.argv),
        ],
        ['s314-claude', null],
      );
    },
  );

  test(
    'Given Codex\'s launch for chat 12 resuming thread "s314-codex" in /work/app with its role\'s instructions, and its fresh launch, '
    'when the session each command line names is read, '
    'then the resume\'s is s314-codex, and the fresh one\'s none.',
    () {
      final resume = LaunchRecipe.forAgent(
        kind: AgentKind.codex,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        instructions: 'You implement the task.',
        session: 's314-codex',
        cwd: '/work/app',
      );
      final fresh = LaunchRecipe.forAgent(
        kind: AgentKind.codex,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        instructions: 'You implement the task.',
        cwd: '/work/app',
      );

      expect(
        [
          LaunchRecipe.resumedIn(AgentKind.codex, resume.argv),
          LaunchRecipe.resumedIn(AgentKind.codex, fresh.argv),
        ],
        ['s314-codex', null],
      );
    },
  );

  test(
    'Given Cursor\'s launch for chat 12 on gpt-5.6-luna at medium resuming chat "s314-cursor", and its fresh launch, '
    'when the session each command line names is read, '
    'then the resume\'s is s314-cursor, and the fresh one\'s none.',
    () {
      final resume = LaunchRecipe.forAgent(
        kind: AgentKind.cursor,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        model: 'gpt-5.6-luna',
        effort: 'medium',
        session: 's314-cursor',
      );
      final fresh = LaunchRecipe.forAgent(
        kind: AgentKind.cursor,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        model: 'gpt-5.6-luna',
        effort: 'medium',
      );

      expect(
        [
          LaunchRecipe.resumedIn(AgentKind.cursor, resume.argv),
          LaunchRecipe.resumedIn(AgentKind.cursor, fresh.argv),
        ],
        ['s314-cursor', null],
      );
    },
  );

  test(
    'Given Antigravity\'s launch for chat 12 on gemini-3.8-flash at medium resuming conversation "s314-agy", and its fresh launch, '
    'when the session each command line names is read, '
    'then the resume\'s is s314-agy, and the fresh one\'s none.',
    () {
      final resume = LaunchRecipe.forAgent(
        kind: AgentKind.antigravity,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        model: 'gemini-3.8-flash',
        effort: 'medium',
        session: 's314-agy',
      );
      final fresh = LaunchRecipe.forAgent(
        kind: AgentKind.antigravity,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        model: 'gemini-3.8-flash',
        effort: 'medium',
      );

      expect(
        [
          LaunchRecipe.resumedIn(AgentKind.antigravity, resume.argv),
          LaunchRecipe.resumedIn(AgentKind.antigravity, fresh.argv),
        ],
        ['s314-agy', null],
      );
    },
  );

  test(
    'Given the command line of Claude run with --resume and no session after it, which picks one in its own menu, '
    'when the session it names is read, '
    'then it names none.',
    () {
      expect(
        LaunchRecipe.resumedIn(AgentKind.claude, [
          '/bin/bash',
          '-lic',
          r'exec "$0" "$@"',
          'claude',
          '--resume',
        ]),
        isNull,
      );
    },
  );

  test(
    'Given tcsh as your login shell, '
    'when Claude\'s recipe for chat 12 is built, '
    'then argv runs claude through /bin/bash as an interactive login shell, as every launch went before.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.claude,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        paths: LaunchPaths(shell: LoginShell.of('/usr/bin/tcsh')),
      );

      expect(recipe.argv.take(4), [
        '/bin/bash',
        '-lic',
        r'exec "$0" "$@"',
        'claude',
      ]);
    },
  );

  test('Given a terminal labelled with launch 1, '
      'when its version is read, '
      'then it is 1, token or not.', () {
    expect(LaunchRecipe.versionOf({'ruddr.launch': '1'}, hasToken: false), 1);
  });

  test(
    'Given a terminal from before the version label, whose launch gave a token, '
    'when its version is read, '
    'then it is 1, the token\'s.',
    () {
      expect(LaunchRecipe.versionOf({'app': 'ruddr'}, hasToken: true), 1);
    },
  );

  test('Given a terminal from before the version label and the token, '
      'when its version is read, '
      'then it is 0.', () {
    expect(LaunchRecipe.versionOf({'app': 'ruddr'}, hasToken: false), 0);
  });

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

  test('Given Codex with the model gpt-6-luna, '
      'when its recipe is built, '
      'then argv ends with the model.', () {
    final recipe = LaunchRecipe.forAgent(
      kind: AgentKind.codex,
      chatId: 3,
      hooksDirectory: '/srv/ruddr/hooks',
      model: 'gpt-6-luna',
    );

    expect(recipe.argv.sublist(7), ['-m', 'gpt-6-luna']);
  });

  test('Given an unknown agent kind, '
      'when its recipe is built, '
      'then it is refused.', () {
    expect(
      () => LaunchRecipe.forAgent(
        kind: AgentKind.unknown,
        chatId: 3,
        hooksDirectory: '/srv/ruddr/hooks',
      ),
      throwsArgumentError,
    );
  });
}
