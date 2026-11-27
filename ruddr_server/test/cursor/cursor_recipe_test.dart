import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// Cursor's launch recipe (S187; other-agents.md, What each agent offers):
/// its terminal runs Cursor's launch, `hooks/cursor/launch.sh`, through the
/// login shell, with its plugins for its session alone, its folder trusted,
/// its model at its effort as one slug, and the chat it resumes; its hooks
/// know it as Cursor's.
void main() {
  group(
    'Given Cursor for chat 31, the chat\'s own agent, with the hooks in /srv/ruddr/hooks, on Luna at low, resuming chat c0ffee00-0000-4000-8000-000000000003,',
    () {
      group('when its recipe is built,', () {
        late LaunchRecipe recipe;

        setUpAll(() {
          recipe = LaunchRecipe.forAgent(
            kind: AgentKind.cursor,
            chatId: 31,
            hooksDirectory: '/srv/ruddr/hooks',
            model: 'gpt-5.6-luna',
            effort: 'low',
            session: 'c0ffee00-0000-4000-8000-000000000003',
            quiet: true,
          );
        });

        test(
          'then argv runs its launch through a login shell, with its hooks\', Ruddr\'s and the quiet skill\'s plugins, its folder trusted, Luna\'s low slug and the chat it resumes.',
          () {
            expect(recipe.argv, [
              '/bin/bash',
              '-lic',
              r'exec "$0" "$@"',
              '/srv/ruddr/hooks/cursor/launch.sh',
              '--plugin-dir',
              '/srv/ruddr/hooks/cursor',
              '--plugin-dir',
              '/srv/ruddr/hooks/plugin',
              '--plugin-dir',
              '/srv/ruddr/hooks/quiet',
              '--trust',
              '--model',
              'gpt-5.6-luna-low',
              '--resume',
              'c0ffee00-0000-4000-8000-000000000003',
            ]);
          },
        );

        test(
          'then the environment marks the agent, names the hooks\' folder, and names it Cursor\'s for its hooks.',
          () {
            expect(recipe.env, {
              'RUDDR_AGENT': '1',
              'RUDDR_HOOKS': '/srv/ruddr/hooks',
              'RUDDR_AGENT_KIND': 'cursor',
            });
          },
        );

        test('then the labels scope it to the app, as Cursor, in chat 31.', () {
          expect(recipe.labels, {
            'app': 'ruddr',
            'ruddr.agent': 'cursor',
            'ruddr.chat': '31',
            'ruddr.launch': '${LaunchRecipe.version}',
          });
        });

        test(
          'then the choices its command line names read back as Luna at low.',
          () {
            expect(LaunchRecipe.choicesIn(AgentKind.cursor, recipe.argv), (
              model: 'gpt-5.6-luna',
              effort: 'low',
              permissionMode: null,
            ));
          },
        );
      });
    },
  );

  test(
    'Given Cursor for a member\'s new chat on no model of its own, '
    'when its recipe is built, '
    'then it runs on Cursor\'s own default, with no quiet skill and no chat to resume.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.cursor,
        chatId: 32,
        hooksDirectory: '/srv/ruddr/hooks',
      );

      expect(recipe.argv.skip(3), [
        '/srv/ruddr/hooks/cursor/launch.sh',
        '--plugin-dir',
        '/srv/ruddr/hooks/cursor',
        '--plugin-dir',
        '/srv/ruddr/hooks/plugin',
        '--trust',
      ]);
    },
  );
}
