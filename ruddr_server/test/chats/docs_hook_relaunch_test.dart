import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A claude.ai doc turned back once, as an artifact is (L376; pages.md,
/// *Ruddr pages first*): launch 39 changed Claude's settings and plugin
/// alone, the hook's entry on the claude.ai Docs connector and the skill's
/// line naming the doc, so a Claude launched under 38 is relaunched with
/// them at its next rest (SPEC §8.6), with no call of yours. Codex has no
/// such connector and takes the skill's line through its taught copy
/// (S45), by its hash, with no relaunch.
void main() {
  withServerpod(
    'The Docs hook reaches running Claude agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 38 by a server with its hooks in /srv/ruddr/hooks, reporting session "l376-claude", its turn ended, and a Codex launched under Codex\'s latest launch, its turn ended,',
        () {
          late PauseWorld before;
          late AgentView claude;
          late AgentView codex;

          setUpAll(() async {
            before = await PauseWorld.start(
              builder,
              hooksDirectory: '/srv/ruddr/hooks',
            );
            claude = await claudeIn(
              before,
              session: 'l376-claude',
              state: 'done',
            );
            codex = await codexIn(
              before,
              session: 'l376-codex',
              model: 'gpt-6-astra',
              effort: 'xhigh',
              state: 'idle',
            );
            asLaunchedUnder(before, claude, 38);
            asLaunchedUnder(
              before,
              codex,
              LaunchRecipe.latestFor(AgentKind.codex),
            );
            await before.close();
          });

          group('when the server starts with launch 39 or a later one,', () {
            late PauseWorld after;
            late List<String> resumed;
            late String? launch;

            setUpAll(() async {
              after = await PauseWorld.start(
                builder,
                hooksDirectory: '/srv/ruddr/hooks',
                core: before.core,
                terminals: before.terminals,
                relaunching: true,
              );
              await until(
                () =>
                    after.resumedAgentOf(claude) != null &&
                    after.stateOf(claude.chatId).hcAddress ==
                        after.resumedAgentOf(claude)!.id,
              );
              resumed = after.runsOf(claude.chatId).last;
              launch = after
                  .agents
                  .gateway
                  .terminals[after.resumedAgentOf(claude)!.id]
                  ?.labels['ruddr.launch'];
            });

            test(
              'then its Claude comes back on its session, with the settings that hook the Docs connector and the plugin with the skill\'s line.',
              () {
                expect(
                  resumed,
                  containsAllInOrder([
                    '--settings',
                    '/srv/ruddr/hooks/claude-settings.json',
                    '--plugin-dir',
                    '/srv/ruddr/hooks/plugin',
                    '--resume',
                    'l376-claude',
                  ]),
                );
              },
            );

            test('then its terminal is labelled launch 39 or later.', () {
              expect(int.parse(launch ?? ''), greaterThanOrEqualTo(39));
            });

            test('then the Codex runs on, untouched.', () {
              expect(
                (
                  after.callsTo(codex.id).contains('terminal.kill'),
                  after.runsOf(codex.chatId).length,
                ),
                (false, 1),
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
