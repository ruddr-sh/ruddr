import 'package:ruddr_server/src/agents/agent_versions.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/codex_update_probe.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/installed_programs.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';
import 'support/version_moves.dart';

/// Codex updates itself as Claude Code does (S436; other-agents.md, *Its
/// updates*): the server runs `codex update` as it starts, reads the
/// version again at once, and an agent on the old one moves onto the new
/// at its next rest, as for any version found (S147).
void main() {
  withServerpod(
    'An agent moves onto the Codex its update installed',
    (builder, _) {
      group(
        'Given Codex on gpt-6-astra, reporting thread "s436-rest", resting on Codex 0.169.0, and codex update installing 0.177.3, printing what S436\'s probe\'s did,',
        () {
          late AgentVersions versions;
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final programs = InstalledPrograms(
              claude: '2.1.330 (Claude Code)',
              codex: 'codex-cli 0.169.0',
            );
            programs.updates['codex'] = (
              exitCode: 0,
              stdout: CodexUpdateProbe.updated,
              stderr: '',
              installs: 'codex-cli 0.177.3',
            );
            versions = await versionsOf(programs);
            world = await PauseWorld.start(
              builder,
              relaunching: true,
              versions: versions,
            );
            agent = await codexIn(
              world,
              session: 's436-rest',
              model: 'gpt-6-astra',
              state: 'idle',
            );
          });

          group(
            'when the server starts its versions, the agent\'s next turn ends, and you send it "And now?",',
            () {
              late DateTime ended;
              late AgentView back;
              late List<VersionMove> moves;

              setUpAll(() async {
                await versions.start();
                await until(
                  () => versions.installed(AgentKind.codex) == '0.177.3',
                  what: 'Codex 0.177.3 to be found',
                );
                ended = await codexTurnEnds(world, agent);
                await workFor(world, agent, words: 'And now?');
                back = await world.readyResumed(agent);
                moves = await VersionMove.db.find(
                  builder.build(),
                  where: (t) => t.chatId.equals(agent.chatId),
                );
              });

              test(
                'then it moved once onto 0.177.3, for your message (S436).',
                () {
                  expect(
                    [
                      for (final move in moves)
                        (move.version, !move.startedAt.isBefore(ended)),
                    ],
                    [('0.177.3', true)],
                  );
                },
              );

              test(
                'then its new terminal is labelled with 0.177.3 (S436).',
                () {
                  expect(
                    world.agents.gateway.terminals[back.id]!.labels[LaunchRecipe
                        .cliLabel],
                    '0.177.3',
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
