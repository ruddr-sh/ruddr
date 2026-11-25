import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The agents' CLI's skill reaches the agents already running (SPEC §8.6,
/// §20): Claude's plugin came with launch 2, so a Claude agent launched
/// under 1 is relaunched with it, with no call of yours.
void main() {
  withServerpod(
    'The CLI\'s skill reaches running agents',
    (builder, _) {
      group(
        'Given Claude launched under launch 1 by a server with its hooks in /srv/ruddr/hooks, reporting session "s41-old", its turn ended,',
        () {
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            old = await claudeIn(before, session: 's41-old', state: 'done');
            asLaunchedUnder(before, old, 1);
            await before.close();
          });

          group('when the server starts with the launch now,', () {
            late List<String> resumed;

            setUpAll(() async {
              final after = await PauseWorld.start(
                builder,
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
              'then its agent comes back on its session with the hooks\' plugin, which holds the skill.',
              () {
                expect(
                  resumed,
                  containsAllInOrder([
                    '--plugin-dir',
                    '/srv/ruddr/hooks/plugin',
                    '--resume',
                    's41-old',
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
