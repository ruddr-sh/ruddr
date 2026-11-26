import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The kit's page reaches the agents already running (SPEC §8.6; S208):
/// launch 29 changed Claude's plugin alone, the ruddr skill's line that
/// starts HTML from the kit with `ruddr page new`, so a Claude launched
/// under 28 is relaunched with it at its next rest, with no call of yours.
/// Codex takes the skill's lines through its taught copy (S45), by its
/// hash, with no relaunch.
void main() {
  withServerpod(
    'The kit\'s page reaches running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 28 by a server with its hooks in /srv/ruddr/hooks, reporting session "s208-old", its turn ended,',
        () {
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(
              builder,
              hooksDirectory: '/srv/ruddr/hooks',
            );
            old = await claudeIn(before, session: 's208-old', state: 'done');
            asLaunchedUnder(before, old, 28);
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
              'then its agent comes back on its session, with the plugin whose skill starts HTML from the kit.',
              () {
                expect(
                  resumed,
                  containsAllInOrder([
                    '--plugin-dir',
                    '/srv/ruddr/hooks/plugin',
                    '--resume',
                    's208-old',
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
