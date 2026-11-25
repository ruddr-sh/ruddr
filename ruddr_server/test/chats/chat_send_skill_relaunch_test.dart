import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A send to any chat by its number reaches existing Claude sessions
/// through launch 8 (S68, SPEC §8.6).
void main() {
  withServerpod(
    'A send to any chat reaches running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 7 by a server with its hooks in /srv/ruddr/hooks, reporting session "s68-old", its turn ended,',
        () {
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(
              builder,
              hooksDirectory: '/srv/ruddr/hooks',
            );
            old = await claudeIn(before, session: 's68-old', state: 'done');
            asLaunchedUnder(before, old, 7);
            await before.close();
          });

          group('when the server starts with launch 8 or a later one,', () {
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
              'then its agent comes back on its session with the settings and plugins that teach a send to any chat.',
              () {
                expect(int.parse(launch ?? ''), greaterThanOrEqualTo(8));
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
                    's68-old',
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
