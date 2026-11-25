import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// Pages reach existing Claude sessions through launch 5 (S52, SPEC §8.6).
void main() {
  withServerpod(
    'Pages reach running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 4 by a server with its hooks in /srv/ruddr/hooks, reporting session "s52-old", its turn ended,',
        () {
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(
              builder,
              hooksDirectory: '/srv/ruddr/hooks',
            );
            old = await claudeIn(before, session: 's52-old', state: 'done');
            asLaunchedUnder(before, old, 4);
            await before.close();
          });

          group('when the server starts with launch 5,', () {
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
              'then its agent comes back on its session with the settings and plugins that teach pages.',
              () {
                expect(
                  resumed,
                  containsAllInOrder([
                    '--settings',
                    '/srv/ruddr/hooks/claude-settings.json',
                    '--plugin-dir',
                    '/srv/ruddr/hooks/plugin',
                    '--plugin-dir',
                    '/srv/ruddr/hooks/quiet',
                    '--resume',
                    's52-old',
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
