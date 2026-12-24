import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:ruddr_server/src/units/landing.dart';
import 'package:test/test.dart';

import 'support/login_homes.dart';

/// Agents and lands launch through your own login shell (S267; platform.md,
/// What every machine needs): bash, zsh and fish, each in its own form, as
/// an interactive login shell, so what your profile puts on PATH is there.
/// An agent's launch is given the server's address and the full paths of
/// the CLI and hc, and finds either by its name where your profile left it
/// off PATH, its folder at PATH's end, never at its front. Each shell runs
/// where this machine has it, and is skipped, by its name, where it hasn't.
/// Every home is a scratch one: your own profile is never read.
void main() {
  final bash = installedShell('bash');
  final zsh = installedShell('zsh');
  final fish = installedShell('fish');

  /// Claude's launch for chat 7 through [home]'s shell, given [server] and
  /// [home]'s CLI and other hc: on opus at max, with instructions a shell
  /// would change if it read them again, on [credential] when given
  /// (mechanics only).
  LaunchRecipe claudeThrough(
    LoginHome home, {
    required String server,
    ({int subscription, String file})? credential,
  }) => LaunchRecipe.forAgent(
    kind: AgentKind.claude,
    chatId: 7,
    hooksDirectory: '${home.root}/hooks',
    model: 'opus',
    effort: 'max',
    instructions: 'Say "hi" to \$HOME & \'you\', then `stop`.',
    token: 'token-s267',
    credential: credential,
    paths: LaunchPaths(
      shell: LoginShell.of(home.shell),
      server: server,
      cli: home.cli,
      hc: home.givenHc,
    ),
  );

  group(
    'Given bash as your login shell, its profile in a scratch home printing that it ran, then putting a folder holding claude and an hc of its own at PATH\'s front, '
    'and a CLI and another hc in folders of their own,',
    () {
      late LoginHome home;

      setUpAll(() async {
        home = await LoginHome.create(
          bash!,
          onPath: ['hc'],
          variables: [LaunchRecipe.credentialVariable],
        );
      });

      group(
        'when Claude\'s launch, given the server at http://localhost:8741/ and the full paths of the CLI and the other hc, runs through it,',
        () {
          late LaunchRecipe recipe;
          late Launched launched;

          setUpAll(() async {
            recipe = claudeThrough(home, server: 'http://localhost:8741/');
            launched = await home.run(recipe.argv, recipe.env);
          });

          test('then its profile ran, as an interactive login shell\'s.', () {
            expect(launched.profile, [
              'profile: login',
              'profile: interactive',
            ]);
          });

          test('then Claude gets its arguments as the launch gave them.', () {
            expect(
              launched.args,
              recipe.argv.sublist(recipe.argv.indexOf('claude') + 1),
            );
          });

          test(
            'then Claude is given the server\'s address, and the CLI\'s and the other hc\'s full paths.',
            () {
              expect(
                {
                  for (final variable in LoginHome.ruddrVariables)
                    variable: launched.variables[variable],
                },
                {
                  'RUDDR_SERVER': 'http://localhost:8741/',
                  'RUDDR_CLI': home.cli,
                  'RUDDR_HC': home.givenHc,
                },
              );
            },
          );

          test('then ruddr is the CLI, its folder at PATH\'s end.', () {
            expect(
              (launched.found['ruddr'], launched.path.split(':').last),
              (home.cli, File(home.cli).parent.path),
            );
          });

          test(
            'then hc stays the profile\'s own, the other hc\'s folder left off PATH.',
            () {
              expect(
                (
                  launched.found['hc'],
                  launched.path
                      .split(':')
                      .contains(
                        File(home.givenHc).parent.path,
                      ),
                ),
                (home.own('hc'), false),
              );
            },
          );
        },
      );

      test(
        'when Claude\'s launch on Second runs through it, its token in a file of its own, '
        'then Claude has the token in its own environment, and the file is gone.',
        () async {
          final token = await File(
            '${home.root}/second-token',
          ).writeAsString('sk-ant-oat01-s267-made-up');
          final recipe = claudeThrough(
            home,
            server: 'http://localhost:8741/',
            credential: (subscription: 2, file: token.path),
          );

          final launched = await home.run(recipe.argv, recipe.env);

          expect(
            (
              launched.variables[LaunchRecipe.credentialVariable],
              token.existsSync(),
            ),
            ('sk-ant-oat01-s267-made-up', false),
          );
        },
      );

      test(
        'when a land\'s script asking for claude runs through it, '
        'then the script finds the profile\'s claude, its output without the profile\'s lines.',
        () async {
          final ran = await Landing(
            shell: LoginShell.of(home.shell),
            environment: home.bare,
          ).run(home.root, 'command -v claude', []);

          expect((ran.exit, ran.tail), (0, home.agent));
        },
      );
    },
    skip: bash == null ? 'bash isn\'t installed here' : false,
  );

  group(
    'Given bash as your login shell, its profile in a scratch home putting a folder holding claude and a ruddr of its own at PATH\'s front, and an alias named hc for /nowhere/hc, '
    'and a CLI and an hc in folders of their own,',
    () {
      late LoginHome home;
      late Launched launched;

      setUpAll(() async {
        home = await LoginHome.create(
          bash!,
          onPath: ['ruddr'],
          aliases: {'hc': '/nowhere/hc'},
        );
      });

      group(
        'when Claude\'s launch, given the server at http://localhost:8741/ and the full paths of the CLI and the hc, runs through it,',
        () {
          setUpAll(() async {
            final recipe = claudeThrough(
              home,
              server: 'http://localhost:8741/',
            );
            launched = await home.run(recipe.argv, recipe.env);
          });

          test(
            'then ruddr stays the profile\'s own, the CLI\'s folder left off PATH.',
            () {
              expect(
                (
                  launched.found['ruddr'],
                  launched.path.split(':').contains(File(home.cli).parent.path),
                ),
                (home.own('ruddr'), false),
              );
            },
          );

          test(
            'then hc is the one given, its folder at PATH\'s end, the profile\'s alias aside.',
            () {
              expect(
                (launched.found['hc'], launched.path.split(':').last),
                (home.givenHc, File(home.givenHc).parent.path),
              );
            },
          );
        },
      );
    },
    skip: bash == null ? 'bash isn\'t installed here' : false,
  );

  group(
    'Given zsh as your login shell, its profile in a scratch home printing that it ran, then putting a folder holding claude and an hc of its own at PATH\'s front, '
    'and a CLI and another hc in folders of their own,',
    () {
      late LoginHome home;

      setUpAll(() async {
        home = await LoginHome.create(
          zsh!,
          onPath: ['hc'],
          variables: [LaunchRecipe.credentialVariable],
        );
      });

      group(
        'when Claude\'s launch, given the server at http://localhost:8741/ and the full paths of the CLI and the other hc, runs through it,',
        () {
          late LaunchRecipe recipe;
          late Launched launched;

          setUpAll(() async {
            recipe = claudeThrough(home, server: 'http://localhost:8741/');
            launched = await home.run(recipe.argv, recipe.env);
          });

          test('then its profile ran, as an interactive login shell\'s.', () {
            expect(launched.profile, [
              'profile: login',
              'profile: interactive',
            ]);
          });

          test('then Claude gets its arguments as the launch gave them.', () {
            expect(
              launched.args,
              recipe.argv.sublist(recipe.argv.indexOf('claude') + 1),
            );
          });

          test(
            'then Claude is given the server\'s address, and the CLI\'s and the other hc\'s full paths.',
            () {
              expect(
                {
                  for (final variable in LoginHome.ruddrVariables)
                    variable: launched.variables[variable],
                },
                {
                  'RUDDR_SERVER': 'http://localhost:8741/',
                  'RUDDR_CLI': home.cli,
                  'RUDDR_HC': home.givenHc,
                },
              );
            },
          );

          test('then ruddr is the CLI, its folder at PATH\'s end.', () {
            expect(
              (launched.found['ruddr'], launched.path.split(':').last),
              (home.cli, File(home.cli).parent.path),
            );
          });

          test(
            'then hc stays the profile\'s own, the other hc\'s folder left off PATH.',
            () {
              expect(
                (
                  launched.found['hc'],
                  launched.path
                      .split(':')
                      .contains(
                        File(home.givenHc).parent.path,
                      ),
                ),
                (home.own('hc'), false),
              );
            },
          );
        },
      );

      test(
        'when Claude\'s launch on Second runs through it, its token in a file of its own, '
        'then Claude has the token in its own environment, and the file is gone.',
        () async {
          final token = await File(
            '${home.root}/second-token',
          ).writeAsString('sk-ant-oat01-s267-made-up');
          final recipe = claudeThrough(
            home,
            server: 'http://localhost:8741/',
            credential: (subscription: 2, file: token.path),
          );

          final launched = await home.run(recipe.argv, recipe.env);

          expect(
            (
              launched.variables[LaunchRecipe.credentialVariable],
              token.existsSync(),
            ),
            ('sk-ant-oat01-s267-made-up', false),
          );
        },
      );

      test(
        'when a land\'s script asking for claude runs through it, '
        'then the script finds the profile\'s claude, its output without the profile\'s lines.',
        () async {
          final ran = await Landing(
            shell: LoginShell.of(home.shell),
            environment: home.bare,
          ).run(home.root, 'command -v claude', []);

          expect((ran.exit, ran.tail), (0, home.agent));
        },
      );
    },
    skip: zsh == null ? 'zsh isn\'t installed here' : false,
  );

  group(
    'Given zsh as your login shell, its profile in a scratch home putting a folder holding claude and a ruddr of its own at PATH\'s front, and an alias named hc for /nowhere/hc, '
    'and a CLI and an hc in folders of their own,',
    () {
      late LoginHome home;
      late Launched launched;

      setUpAll(() async {
        home = await LoginHome.create(
          zsh!,
          onPath: ['ruddr'],
          aliases: {'hc': '/nowhere/hc'},
        );
      });

      group(
        'when Claude\'s launch, given the server at http://localhost:8741/ and the full paths of the CLI and the hc, runs through it,',
        () {
          setUpAll(() async {
            final recipe = claudeThrough(
              home,
              server: 'http://localhost:8741/',
            );
            launched = await home.run(recipe.argv, recipe.env);
          });

          test(
            'then ruddr stays the profile\'s own, the CLI\'s folder left off PATH.',
            () {
              expect(
                (
                  launched.found['ruddr'],
                  launched.path.split(':').contains(File(home.cli).parent.path),
                ),
                (home.own('ruddr'), false),
              );
            },
          );

          test(
            'then hc is the one given, its folder at PATH\'s end, the profile\'s alias aside.',
            () {
              expect(
                (launched.found['hc'], launched.path.split(':').last),
                (home.givenHc, File(home.givenHc).parent.path),
              );
            },
          );
        },
      );
    },
    skip: zsh == null ? 'zsh isn\'t installed here' : false,
  );

  group(
    'Given fish as your login shell, its profile in a scratch home printing that it ran, then putting a folder holding claude and an hc of its own at PATH\'s front, '
    'and a CLI and another hc in folders of their own,',
    () {
      late LoginHome home;

      setUpAll(() async {
        home = await LoginHome.create(
          fish!,
          onPath: ['hc'],
          variables: [LaunchRecipe.credentialVariable],
        );
      });

      group(
        'when Claude\'s launch, given the server at http://localhost:8741/ and the full paths of the CLI and the other hc, runs through it,',
        () {
          late LaunchRecipe recipe;
          late Launched launched;

          setUpAll(() async {
            recipe = claudeThrough(home, server: 'http://localhost:8741/');
            launched = await home.run(recipe.argv, recipe.env);
          });

          test('then its profile ran, as an interactive login shell\'s.', () {
            expect(launched.profile, [
              'profile: login',
              'profile: interactive',
            ]);
          });

          test('then Claude gets its arguments as the launch gave them.', () {
            expect(
              launched.args,
              recipe.argv.sublist(recipe.argv.indexOf('claude') + 1),
            );
          });

          test(
            'then Claude is given the server\'s address, and the CLI\'s and the other hc\'s full paths.',
            () {
              expect(
                {
                  for (final variable in LoginHome.ruddrVariables)
                    variable: launched.variables[variable],
                },
                {
                  'RUDDR_SERVER': 'http://localhost:8741/',
                  'RUDDR_CLI': home.cli,
                  'RUDDR_HC': home.givenHc,
                },
              );
            },
          );

          test('then ruddr is the CLI, its folder at PATH\'s end.', () {
            expect(
              (launched.found['ruddr'], launched.path.split(':').last),
              (home.cli, File(home.cli).parent.path),
            );
          });

          test(
            'then hc stays the profile\'s own, the other hc\'s folder left off PATH.',
            () {
              expect(
                (
                  launched.found['hc'],
                  launched.path
                      .split(':')
                      .contains(
                        File(home.givenHc).parent.path,
                      ),
                ),
                (home.own('hc'), false),
              );
            },
          );
        },
      );

      test(
        'when Claude\'s launch on Second runs through it, its token in a file of its own, '
        'then Claude has the token in its own environment, and the file is gone.',
        () async {
          final token = await File(
            '${home.root}/second-token',
          ).writeAsString('sk-ant-oat01-s267-made-up');
          final recipe = claudeThrough(
            home,
            server: 'http://localhost:8741/',
            credential: (subscription: 2, file: token.path),
          );

          final launched = await home.run(recipe.argv, recipe.env);

          expect(
            (
              launched.variables[LaunchRecipe.credentialVariable],
              token.existsSync(),
            ),
            ('sk-ant-oat01-s267-made-up', false),
          );
        },
      );

      test(
        'when a land\'s script asking for claude runs through it, '
        'then the script finds the profile\'s claude, its output without the profile\'s lines.',
        () async {
          final ran = await Landing(
            shell: LoginShell.of(home.shell),
            environment: home.bare,
          ).run(home.root, 'command -v claude', []);

          expect((ran.exit, ran.tail), (0, home.agent));
        },
      );
    },
    skip: fish == null ? 'fish isn\'t installed here' : false,
  );

  group(
    'Given fish as your login shell, its profile in a scratch home putting a folder holding claude and a ruddr of its own at PATH\'s front, and an alias named hc for /nowhere/hc, '
    'and a CLI and an hc in folders of their own,',
    () {
      late LoginHome home;
      late Launched launched;

      setUpAll(() async {
        home = await LoginHome.create(
          fish!,
          onPath: ['ruddr'],
          aliases: {'hc': '/nowhere/hc'},
        );
      });

      group(
        'when Claude\'s launch, given the server at http://localhost:8741/ and the full paths of the CLI and the hc, runs through it,',
        () {
          setUpAll(() async {
            final recipe = claudeThrough(
              home,
              server: 'http://localhost:8741/',
            );
            launched = await home.run(recipe.argv, recipe.env);
          });

          test(
            'then ruddr stays the profile\'s own, the CLI\'s folder left off PATH.',
            () {
              expect(
                (
                  launched.found['ruddr'],
                  launched.path.split(':').contains(File(home.cli).parent.path),
                ),
                (home.own('ruddr'), false),
              );
            },
          );

          test(
            'then hc is the one given, its folder at PATH\'s end, the profile\'s alias aside.',
            () {
              expect(
                (launched.found['hc'], launched.path.split(':').last),
                (home.givenHc, File(home.givenHc).parent.path),
              );
            },
          );
        },
      );
    },
    skip: fish == null ? 'fish isn\'t installed here' : false,
  );

  test(
    'Given bash as your login shell, its profile leaving the folder claude was installed in off PATH, as an installer may, '
    'when Claude\'s launch, given claude\'s full path as the machine found it, runs through it, '
    'then claude runs from there, with its arguments as the launch gave them, its folder at PATH\'s end.',
    () async {
      final home = await LoginHome.create(
        bash!,
        onPath: const [],
        agentOnPath: false,
      );
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.claude,
        chatId: 7,
        hooksDirectory: '${home.root}/hooks',
        model: 'opus',
        paths: LaunchPaths(
          shell: LoginShell.of(home.shell),
          agents: (kind) => kind == AgentKind.claude ? home.agent : null,
        ),
      );

      final launched = await home.run(recipe.argv, recipe.env);

      expect(
        [launched.args, launched.path.split(':').last],
        [
          recipe.argv.sublist(recipe.argv.indexOf('claude') + 1),
          File(home.agent).parent.path,
        ],
      );
    },
    skip: bash == null ? 'bash isn\'t installed here' : false,
  );
}
