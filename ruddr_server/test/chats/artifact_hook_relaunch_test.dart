import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// Pages on their chat reach the agents already running (SPEC §8.6;
/// L227): launch 28 changed Claude's plugin and settings alone, the ruddr
/// skill's Pages section and the hook on Artifact, so a Claude launched
/// under 27 is relaunched with them at its next rest, with no call of
/// yours. Codex takes the skill's lines through its taught copy (S45), by
/// its hash, with no relaunch and no tool to hook.
void main() {
  withServerpod(
    'Pages on their chat reach running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 27 by a server with its hooks in /srv/ruddr/hooks, reporting session "s227-old", its turn ended (L227),',
        () {
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(
              builder,
              hooksDirectory: '/srv/ruddr/hooks',
            );
            old = await claudeIn(before, session: 's227-old', state: 'done');
            asLaunchedUnder(before, old, 27);
            await before.close();
          });

          group('when the server starts with the launch now,', () {
            late List<String> resumed;

            setUpAll(() async {
              final after = await PauseWorld.start(
                builder,
                hooksDirectory: '/srv/ruddr/hooks',
                core: before.core,
                terminals: before.terminals,
                relaunching: true,
              );
              await until(
                () =>
                    after.resumedAgentOf(old) != null &&
                    after.stateOf(old.chatId).hcAddress ==
                        after.resumedAgentOf(old)!.id,
              );
              resumed = after.runsOf(old.chatId).last;
            });

            test(
              'then its agent comes back on its session, with the settings that hook Artifact and the plugin with the skill\'s Pages.',
              () {
                expect(
                  resumed,
                  containsAllInOrder([
                    '--settings',
                    '/srv/ruddr/hooks/claude-settings.json',
                    '--plugin-dir',
                    '/srv/ruddr/hooks/plugin',
                    '--resume',
                    's227-old',
                  ]),
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
