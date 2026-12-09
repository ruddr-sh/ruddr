import 'dart:convert';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/left_out.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// Antigravity's launch recipe (S259; L314): agy through the login shell,
/// with settings for its session alone, which agy never saves: its status
/// line, and the folder it runs in trusted, since agy 1.5.22 trusts only the very folder you trusted and
/// asks of any folder inside it; and its chat's folder of rules, added to
/// its session and trusted too (S337).
void main() {
  group(
    'Given Antigravity for chat 31 in /srv/projects/app/web, a folder inside the one you trusted, with the hooks in /srv/ruddr/hooks, on Gemini 4 Hydrogen at low,',
    () {
      group('when its recipe is built for a new conversation,', () {
        late LaunchRecipe recipe;

        setUpAll(() {
          recipe = LaunchRecipe.forAgent(
            kind: AgentKind.antigravity,
            chatId: 31,
            hooksDirectory: '/srv/ruddr/hooks',
            model: 'gemini-4-hydrogen',
            effort: 'low',
            cwd: '/srv/projects/app/web',
          );
        });

        test(
          'then its session\'s settings trust /srv/projects/app/web, beside its status line.',
          () {
            final at = recipe.argv.indexOf('--settings');

            expect(jsonDecode(recipe.argv[at + 1]), {
              'statusLine': {
                'type': 'command',
                'command': "'/srv/ruddr/hooks/antigravity/statusline.sh'",
              },
              'trustedWorkspaces': ['/srv/projects/app/web'],
            });
          },
        );

        test(
          'then argv runs agy through a login shell, with those settings and Hydrogen\'s low slug.',
          () {
            expect(recipe.argv, [
              '/bin/bash',
              '-lic',
              r'exec "$0" "$@"',
              'agy',
              '--settings',
              '{"statusLine":{"type":"command","command":"\'/srv/ruddr/hooks/antigravity/statusline.sh\'"},'
                  '"trustedWorkspaces":["/srv/projects/app/web"]}',
              '--model',
              'gemini-4-hydrogen-low',
            ]);
          },
        );
      });

      group(
        'when its recipe is built for a new conversation, its rules in /srv/ruddr/rules/31,',
        () {
          late LaunchRecipe recipe;

          setUpAll(() {
            recipe = LaunchRecipe.forAgent(
              kind: AgentKind.antigravity,
              chatId: 31,
              hooksDirectory: '/srv/ruddr/hooks',
              model: 'gemini-4-hydrogen',
              effort: 'low',
              cwd: '/srv/projects/app/web',
              rulesFolder: '/srv/ruddr/rules/31',
            );
          });

          test(
            'then its session\'s settings trust /srv/projects/app/web and its rules\' folder.',
            () {
              final at = recipe.argv.indexOf('--settings');

              expect(
                (jsonDecode(recipe.argv[at + 1]) as Map)['trustedWorkspaces'],
                ['/srv/projects/app/web', '/srv/ruddr/rules/31'],
              );
            },
          );

          test(
            'then argv adds its rules\' folder to its session, ahead of Hydrogen\'s low slug.',
            () {
              expect(recipe.argv.skip(6), [
                '--add-dir',
                '/srv/ruddr/rules/31',
                '--model',
                'gemini-4-hydrogen-low',
              ]);
            },
          );
        },
      );

      group(
        'when its recipe is built resuming conversation c0ffee00-0000-4000-8000-000000000314,',
        () {
          late LaunchRecipe recipe;

          setUpAll(() {
            recipe = LaunchRecipe.forAgent(
              kind: AgentKind.antigravity,
              chatId: 31,
              hooksDirectory: '/srv/ruddr/hooks',
              model: 'gemini-4-hydrogen',
              effort: 'low',
              session: 'c0ffee00-0000-4000-8000-000000000314',
              cwd: '/srv/projects/app/web',
            );
          });

          test(
            'then its session\'s settings trust /srv/projects/app/web, beside its status line given the conversation.',
            () {
              final at = recipe.argv.indexOf('--settings');

              expect(jsonDecode(recipe.argv[at + 1]), {
                'statusLine': {
                  'type': 'command',
                  'command':
                      "'/srv/ruddr/hooks/antigravity/statusline.sh' "
                      'c0ffee00-0000-4000-8000-000000000314',
                },
                'trustedWorkspaces': ['/srv/projects/app/web'],
              });
            },
          );
        },
      );
    },
  );

  group(
    'Given Antigravity for chat 31 in /srv/projects/app/web, with the hooks in /srv/ruddr/hooks, in a role leaving out mcp(github/*) and write_file(.env), '
    'and your settings allowing command(git status) and denying write_file(.env) (S386),',
    () {
      const leftOut = LeftOut(tools: ['mcp(github/*)', 'write_file(.env)']);
      const yours = {
        'model': 'Gemini 4 Hydrogen (Low)',
        'permissions': {
          'allow': ['command(git status)'],
          'deny': ['write_file(.env)'],
        },
      };

      group(
        'when its recipe is built resuming conversation c0ffee00-0000-4000-8000-000000000314,',
        () {
          late Map<Object?, Object?> settings;

          setUpAll(() {
            final recipe = LaunchRecipe.forAgent(
              kind: AgentKind.antigravity,
              chatId: 31,
              hooksDirectory: '/srv/ruddr/hooks',
              session: 'c0ffee00-0000-4000-8000-000000000314',
              cwd: '/srv/projects/app/web',
              leftOut: leftOut,
              settings: yours,
            );
            final at = recipe.argv.indexOf('--settings');
            settings = jsonDecode(recipe.argv[at + 1]) as Map;
          });

          test(
            'then its session\'s settings keep your allow rule, and deny write_file(.env), then mcp(github/*), each once.',
            () {
              expect(settings['permissions'], {
                'allow': ['command(git status)'],
                'deny': ['write_file(.env)', 'mcp(github/*)'],
              });
            },
          );

          test(
            'then its session\'s settings take nothing else of yours, beside its status line and the folder it trusts.',
            () {
              expect(settings.keys, [
                'statusLine',
                'trustedWorkspaces',
                'permissions',
              ]);
            },
          );
        },
      );
    },
  );

  test(
    'Given Antigravity for chat 31 in /srv/projects/app/web, with the hooks in /srv/ruddr/hooks, in a role leaving out mcp(github/*), with no settings of yours (S386), '
    'when its recipe is built for a new conversation, '
    'then its session\'s settings deny mcp(github/*) alone.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.antigravity,
        chatId: 31,
        hooksDirectory: '/srv/ruddr/hooks',
        cwd: '/srv/projects/app/web',
        leftOut: const LeftOut(tools: ['mcp(github/*)']),
        settings: const {},
      );
      final at = recipe.argv.indexOf('--settings');

      expect((jsonDecode(recipe.argv[at + 1]) as Map)['permissions'], {
        'deny': ['mcp(github/*)'],
      });
    },
  );
}
