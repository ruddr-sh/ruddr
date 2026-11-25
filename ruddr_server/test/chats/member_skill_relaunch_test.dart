import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// Member asks reach existing Claude sessions through launch 6 (S55, SPEC §8.6).
void main() {
  withServerpod(
    'Member asks reach running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 5 by a server with its hooks in /srv/ruddr/hooks, reporting session "s55-old", its turn ended,',
        () {
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(
              builder,
              hooksDirectory: '/srv/ruddr/hooks',
            );
            old = await claudeIn(before, session: 's55-old', state: 'done');
            asLaunchedUnder(before, old, 5);
            await before.close();
          });

          group('when the server starts with launch 6 or a later one,', () {
            late List<String> resumed;
            late String? launch;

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
              launch = after
                  .agents
                  .gateway
                  .terminals[after.resumedAgentOf(old)!.id]
                  ?.labels['ruddr.launch'];
            });

            test(
              'then its agent comes back on its session with the settings and plugins that teach member asks.',
              () {
                expect(int.parse(launch ?? ''), greaterThanOrEqualTo(6));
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
                    's55-old',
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
