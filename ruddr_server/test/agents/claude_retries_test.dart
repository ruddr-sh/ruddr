import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:test/test.dart';

import 'support/login_homes.dart';

/// How many times Claude tries a request that fails before its turn stops
/// (S716; agents.md, *Auto resume*): every Claude launch names 10 with
/// `CLAUDE_CODE_MAX_RETRIES`, as Claude 2.1.358 with none named tries a
/// lost connection for an hour, its chat reading as at work. One your own
/// settings name in their `env`, or your login shell's profile exports,
/// stays yours. Another agent's launch takes nothing of it.
void main() {
  const variable = 'CLAUDE_CODE_MAX_RETRIES';

  /// A scratch home of Claude's holding [settings] as its `settings.json`,
  /// or none (mechanics only), gone after its test.
  Future<String> claudeHome({String? settings}) async {
    final home = (await Directory.systemTemp.createTemp('claude-home.')).path;
    addTearDown(() => Directory(home).delete(recursive: true));
    if (settings != null) {
      await File('$home/settings.json').writeAsString(settings);
    }
    return home;
  }

  /// [kind]'s launch for chat 12 on its home [home], through [shell]
  /// (mechanics only).
  LaunchRecipe launchOf(
    AgentKind kind,
    String home, {
    LoginShell shell = LoginShell.bash,
  }) => LaunchRecipe.forAgent(
    kind: kind,
    chatId: 12,
    hooksDirectory: '/srv/ruddr/hooks',
    mainHome: home,
    paths: LaunchPaths(shell: shell),
  );

  test('Given Claude\'s home with no settings file, '
      'when Claude\'s launch is built, '
      'then its environment names 10 tries.', () async {
    final home = await claudeHome();

    final recipe = launchOf(AgentKind.claude, home);

    expect(recipe.env[variable], '10');
  });

  test(
    'Given Claude\'s home whose settings name only another variable in their env, '
    'when Claude\'s launch is built, '
    'then its environment names 10 tries.',
    () async {
      final home = await claudeHome(settings: '{"env": {"EDITOR": "vim"}}');

      final recipe = launchOf(AgentKind.claude, home);

      expect(recipe.env[variable], '10');
    },
  );

  test(
    'Given Claude\'s home whose settings name 3 tries in their env, '
    'when Claude\'s launch is built, '
    'then its environment names none, your 3 being Claude\'s.',
    () async {
      final home = await claudeHome(
        settings: '{"env": {"CLAUDE_CODE_MAX_RETRIES": "3"}}',
      );

      final recipe = launchOf(AgentKind.claude, home);

      expect(recipe.env.containsKey(variable), isFalse);
    },
  );

  test('Given Codex\'s home, '
      'when a Codex launch is built, '
      'then its environment names no tries of Claude\'s.', () async {
    final home = await claudeHome();

    final recipe = launchOf(AgentKind.codex, home);

    expect(recipe.env.containsKey(variable), isFalse);
  });

  final bash = installedShell('bash');

  group(
    'Given bash as your login shell, its profile in a scratch home exporting CLAUDE_CODE_MAX_RETRIES=3, and Claude\'s home with no settings file,',
    () {
      late LoginHome login;
      late String home;

      setUp(() async {
        login = await LoginHome.create(
          bash!,
          onPath: const [],
          exports: {variable: '3'},
          variables: [variable],
        );
        home = await claudeHome();
      });

      test('when Claude\'s launch runs through it, '
          'then Claude sees your 3.', () async {
        final recipe = launchOf(
          AgentKind.claude,
          home,
          shell: LoginShell.of(login.shell),
        );

        final launched = await login.run(recipe.argv, recipe.env);

        expect(launched.variables[variable], '3');
      });
    },
    skip: bash == null ? 'bash isn\'t installed here' : false,
  );

  group(
    'Given bash as your login shell, its profile in a scratch home exporting no tries, and Claude\'s home with no settings file,',
    () {
      late LoginHome login;
      late String home;

      setUp(() async {
        login = await LoginHome.create(
          bash!,
          onPath: const [],
          variables: [variable],
        );
        home = await claudeHome();
      });

      test('when Claude\'s launch runs through it, '
          'then Claude sees 10.', () async {
        final recipe = launchOf(
          AgentKind.claude,
          home,
          shell: LoginShell.of(login.shell),
        );

        final launched = await login.run(recipe.argv, recipe.env);

        expect(launched.variables[variable], '10');
      });
    },
    skip: bash == null ? 'bash isn\'t installed here' : false,
  );
}
