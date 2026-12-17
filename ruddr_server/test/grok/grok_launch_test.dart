import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/left_out.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/pick_fixtures.dart' show listing;
import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/grok_kit.dart' show grokModelsHome;

/// Grok's launch and resume (S317; other-agents.md, Grok's column): a new
/// session names its model and effort, its role and Ruddr's skills as its
/// own instructions (`--rules`), the session the server picked for it
/// (`-s`), and `--trust` (grok/p1 B); a resume names its session alone,
/// and its model and effort only on a pick, as each launch that names them
/// writes them as your default.
void main() {
  group('Given Grok for chat 31,', () {
    test(
      'when its recipe is built for the new session c0ffee00-0000-4000-8000-000000000317 on gpt-6-luna at low, in the role "You review the change." with the skills "## ruddr: Run your team.", '
      'then argv runs grok on that model and effort, the role then the skills as its rules, in that session, trusted.',
      () {
        final recipe = LaunchRecipe.forAgent(
          kind: AgentKind.grok,
          chatId: 31,
          hooksDirectory: '/srv/ruddr/hooks',
          model: 'gpt-6-luna',
          effort: 'low',
          instructions: 'You review the change.',
          skillsText: '## ruddr: Run your team.',
          newSession: 'c0ffee00-0000-4000-8000-000000000317',
        );

        expect(recipe.argv.skip(3), [
          'grok',
          '-m',
          'gpt-6-luna',
          '--effort',
          'low',
          '--rules',
          'You review the change.\n\n## ruddr: Run your team.',
          '-s',
          'c0ffee00-0000-4000-8000-000000000317',
          '--trust',
        ]);
      },
    );

    test(
      'when its recipe is built for a new session the server picked none for yet, '
      'then argv names a new session of its own, which its program reads back from it as started.',
      () {
        final recipe = LaunchRecipe.forAgent(
          kind: AgentKind.grok,
          chatId: 31,
          hooksDirectory: '/srv/ruddr/hooks',
        );
        final named = recipe.argv[recipe.argv.indexOf('-s') + 1];

        expect(
          (
            RegExp(
              r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
            ).hasMatch(named),
            programOf(AgentKind.grok)!.sessionIn(recipe.argv),
          ),
          (true, (id: named, resumed: false)),
        );
      },
    );

    test(
      'when its recipe resumes session c0ffee00-0000-4000-8000-000000000317 as it ran, on gpt-6-luna at low, in the role "You review the change.", '
      'then argv runs grok resuming that session alone, trusted.',
      () {
        final recipe = LaunchRecipe.forAgent(
          kind: AgentKind.grok,
          chatId: 31,
          hooksDirectory: '/srv/ruddr/hooks',
          model: 'gpt-6-luna',
          effort: 'low',
          instructions: 'You review the change.',
          session: 'c0ffee00-0000-4000-8000-000000000317',
        );

        expect(recipe.argv.skip(3), [
          'grok',
          '--resume',
          'c0ffee00-0000-4000-8000-000000000317',
          '--trust',
        ]);
      },
    );

    test(
      'when its recipe resumes session c0ffee00-0000-4000-8000-000000000317 on your pick of gpt-6-luna at medium, '
      'then argv names the pick before the session it resumes.',
      () {
        final recipe = LaunchRecipe.forAgent(
          kind: AgentKind.grok,
          chatId: 31,
          hooksDirectory: '/srv/ruddr/hooks',
          model: 'gpt-6-luna',
          effort: 'medium',
          picked: true,
          session: 'c0ffee00-0000-4000-8000-000000000317',
        );

        expect(recipe.argv.skip(3), [
          'grok',
          '-m',
          'gpt-6-luna',
          '--effort',
          'medium',
          '--resume',
          'c0ffee00-0000-4000-8000-000000000317',
          '--trust',
        ]);
      },
    );

    test(
      'when its recipe resumes session c0ffee00-0000-4000-8000-000000000317 as it ran, in the permission mode "default", '
      'then argv names that mode, as a resume starts in Grok\'s own.',
      () {
        final recipe = LaunchRecipe.forAgent(
          kind: AgentKind.grok,
          chatId: 31,
          hooksDirectory: '/srv/ruddr/hooks',
          permissionMode: 'default',
          session: 'c0ffee00-0000-4000-8000-000000000317',
        );

        expect(recipe.argv.skip(3), [
          'grok',
          '--permission-mode',
          'default',
          '--resume',
          'c0ffee00-0000-4000-8000-000000000317',
          '--trust',
        ]);
      },
    );

    test(
      'when its recipe resumes session c0ffee00-0000-4000-8000-000000000317 as it ran, in a role leaving out run_terminal_cmd and web_search (S386), '
      'then argv removes both with --disallowed-tools before the session it resumes, as each launch\'s process takes them.',
      () {
        final recipe = LaunchRecipe.forAgent(
          kind: AgentKind.grok,
          chatId: 31,
          hooksDirectory: '/srv/ruddr/hooks',
          session: 'c0ffee00-0000-4000-8000-000000000317',
          leftOut: const LeftOut(tools: ['run_terminal_cmd', 'web_search']),
        );

        expect(recipe.argv.skip(3), [
          'grok',
          '--disallowed-tools',
          'run_terminal_cmd,web_search',
          '--resume',
          'c0ffee00-0000-4000-8000-000000000317',
          '--trust',
        ]);
      },
    );

    test(
      'when its recipe is built for a new session in a role leaving out the connectors (S386), '
      'then its environment turns its managed MCPs and their gateway\'s tools off.',
      () {
        final recipe = LaunchRecipe.forAgent(
          kind: AgentKind.grok,
          chatId: 31,
          hooksDirectory: '/srv/ruddr/hooks',
          leftOut: const LeftOut(connectors: true),
        );

        expect(recipe.env, {
          'RUDDR_AGENT': '1',
          'RUDDR_HOOKS': '/srv/ruddr/hooks',
          'GROK_MANAGED_MCPS_ENABLED': 'false',
          'GROK_MANAGED_MCP_GATEWAY_TOOLS_ENABLED': 'false',
        });
      },
    );
  });

  test(
    'Given the command line of a Grok that resumes session c0ffee00-0000-4000-8000-000000000317, '
    'when its program reads its session, '
    'then it is that session, resumed.',
    () {
      expect(
        programOf(AgentKind.grok)!.sessionIn([
          'grok',
          '--resume',
          'c0ffee00-0000-4000-8000-000000000317',
          '--trust',
        ]),
        (id: 'c0ffee00-0000-4000-8000-000000000317', resumed: true),
      );
    },
  );

  withServerpod(
    'A Grok chat\'s launch',
    (builder, _) {
      group('Given a server,', () {
        late ChatWorld world;

        setUp(() async {
          world = await ChatWorld.start(builder);
        });

        test(
          'when you start a Grok chat on gpt-6-luna at low, '
          'then hc runs grok on them in a new session the server named, trusted.',
          () async {
            final agent = await world.launch(
              kind: AgentKind.grok,
              model: 'gpt-6-luna',
              effort: 'low',
            );
            final argv = (runOf(world.core, agent.chatId)['argv']! as List)
                .cast<String>();
            final session = programOf(AgentKind.grok)!.sessionIn(argv)?.id;

            expect(argv.skip(3), [
              'grok',
              '-m',
              'gpt-6-luna',
              '--effort',
              'low',
              '-s',
              session,
              '--trust',
            ]);
          },
        );
      });

      group(
        'Given a server listing Grok\'s models as its kit recorded them, Grok 4.7 at 256k and at 500k, by the tabs 4.7 256k and 4.7 500k (S499),',
        () {
          late ChatWorld world;

          setUp(() async {
            final reads = ModelReads(
              programs: {
                AgentKind.grok: Player(
                  Kit.named('grok'),
                ).programTaking('models.jsonl'),
              },
              homes: {AgentKind.grok: await grokModelsHome()},
            );
            addTearDown(reads.close);
            await reads.read(AgentKind.grok);
            world = await ChatWorld.start(
              builder,
              models: await listing('''
grok:
  models:
    4.7 256k: grok-4.7[context=256k]
    4.7 500k: grok-4.7[context=500k]
  efforts: [low, medium, high]
''', reads: reads),
            );
          });

          test(
            'when you start a Grok chat on 4.7 500k at high, '
            'then hc runs grok on Grok 4.7 by its id with its 500k, as Grok takes it, at high.',
            () async {
              final agent = await world.launch(
                kind: AgentKind.grok,
                model: '4.7 500k',
                effort: 'high',
              );
              final argv = (runOf(world.core, agent.chatId)['argv']! as List)
                  .cast<String>();

              expect(argv.skip(3).take(5), [
                'grok',
                '-m',
                'grok-4.7[context=500k]',
                '--effort',
                'high',
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
