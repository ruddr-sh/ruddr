import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:test/test.dart';

import 'support/login_homes.dart';

/// Claude's suggestion of your next message, which it drafts in a request
/// of its own after each turn and draws grey in its terminal's box, where
/// Ruddr's box never shows it (S680): every Claude launch turns it off with
/// `CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION=false`, a new chat's and a resume
/// alike, unless your own settings choose it in words, or your login shell's
/// profile sets the variable itself. Another agent's launch takes nothing of
/// it.
void main() {
  const variable = 'CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION';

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

  /// [kind]'s launch for chat 12 on its home [home], resuming [session]
  /// when given (mechanics only).
  LaunchRecipe launchOf(AgentKind kind, String home, {String? session}) =>
      LaunchRecipe.forAgent(
        kind: kind,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        session: session,
        mainHome: home,
      );

  test('Given Claude\'s home with no settings file, '
      'when a new chat\'s Claude launch is built, '
      'then its environment turns the suggestions off.', () async {
    final home = await claudeHome();

    final recipe = launchOf(AgentKind.claude, home);

    expect(recipe.env[variable], 'false');
  });

  test(
    'Given Claude\'s home whose settings name only the model opus, '
    'when Claude\'s launch resuming session "s680-resumed" is built, '
    'then its environment turns the suggestions off too.',
    () async {
      final home = await claudeHome(settings: '{"model": "opus"}');

      final recipe = launchOf(
        AgentKind.claude,
        home,
        session: 's680-resumed',
      );

      expect(recipe.env[variable], 'false');
    },
  );

  test(
    'Given Claude\'s home whose settings set promptSuggestionEnabled true, '
    'when Claude\'s launch is built, '
    'then its environment adds nothing for the suggestions, which you chose.',
    () async {
      final home = await claudeHome(
        settings: '{"promptSuggestionEnabled": true}',
      );

      final recipe = launchOf(AgentKind.claude, home);

      expect(recipe.env.containsKey(variable), isFalse);
    },
  );

  test(
    'Given Claude\'s home whose settings set promptSuggestionEnabled false, '
    'when Claude\'s launch is built, '
    'then its environment turns the suggestions off.',
    () async {
      final home = await claudeHome(
        settings: '{"promptSuggestionEnabled": false}',
      );

      final recipe = launchOf(AgentKind.claude, home);

      expect(recipe.env[variable], 'false');
    },
  );

  test(
    'Given Claude\'s home whose settings hold nothing, as /config leaves them with Prompt suggestions turned on, '
    'when Claude\'s launch is built, '
    'then its environment turns the suggestions off, as for one who never chose.',
    () async {
      final home = await claudeHome(settings: '{}');

      final recipe = launchOf(AgentKind.claude, home);

      expect(recipe.env[variable], 'false');
    },
  );

  test(
    'Given Claude\'s home whose settings set CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION to true in their env, '
    'when Claude\'s launch is built, '
    'then its environment adds nothing for the suggestions, the variable being yours.',
    () async {
      final home = await claudeHome(
        settings: '{"env": {"CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION": "true"}}',
      );

      final recipe = launchOf(AgentKind.claude, home);

      expect(recipe.env.containsKey(variable), isFalse);
    },
  );

  test(
    'Given Claude\'s home whose settings file is not JSON, '
    'when Claude\'s launch is built, '
    'then its environment turns the suggestions off, as Claude skips such a file.',
    () async {
      final home = await claudeHome(settings: '{"promptSuggestionEnabled": tr');

      final recipe = launchOf(AgentKind.claude, home);

      expect(recipe.env[variable], 'false');
    },
  );

  test('Given Codex\'s home, '
      'when a Codex launch is built, '
      'then its environment holds nothing of Claude\'s suggestions.', () async {
    final home = await claudeHome();

    final recipe = launchOf(AgentKind.codex, home);

    expect(recipe.env.containsKey(variable), isFalse);
  });

  final bash = installedShell('bash');

  group(
    'Given bash as your login shell, its profile in a scratch home exporting CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION=true, and Claude\'s home with no settings file,',
    () {
      late LoginHome login;
      late String home;

      setUp(() async {
        login = await LoginHome.create(
          bash!,
          onPath: const [],
          exports: {variable: 'true'},
          variables: [variable],
        );
        home = await claudeHome();
      });

      test('when Claude\'s launch runs through it, '
          'then Claude sees your profile\'s true.', () async {
        final recipe = LaunchRecipe.forAgent(
          kind: AgentKind.claude,
          chatId: 12,
          hooksDirectory: '${login.root}/hooks',
          mainHome: home,
          paths: LaunchPaths(shell: LoginShell.of(login.shell)),
        );

        final launched = await login.run(recipe.argv, recipe.env);

        expect(launched.variables[variable], 'true');
      });
    },
    skip: bash == null ? 'bash isn\'t installed here' : false,
  );

  group(
    'Given bash as your login shell, its profile in a scratch home exporting nothing of the suggestions, and Claude\'s home with no settings file,',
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
          'then Claude sees false.', () async {
        final recipe = LaunchRecipe.forAgent(
          kind: AgentKind.claude,
          chatId: 12,
          hooksDirectory: '${login.root}/hooks',
          mainHome: home,
          paths: LaunchPaths(shell: LoginShell.of(login.shell)),
        );

        final launched = await login.run(recipe.argv, recipe.env);

        expect(launched.variables[variable], 'false');
      });
    },
    skip: bash == null ? 'bash isn\'t installed here' : false,
  );
}
