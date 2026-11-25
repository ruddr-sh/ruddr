import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The quiet skill's state written only where it changed, in one response,
/// reaches existing Claude sessions through launch 10 (S73, SPEC §8.6).
void main() {
  withServerpod(
    'The state written where it changed, in one response, reaches running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 9 by a server with its hooks in /srv/ruddr/hooks, reporting session "s73-old", its turn ended,',
        () {
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(
              builder,
              hooksDirectory: '/srv/ruddr/hooks',
            );
            old = await claudeIn(before, session: 's73-old', state: 'done');
            asLaunchedUnder(before, old, 9);
            await before.close();
          });

          group('when the server starts with launch 10 or a later one,', () {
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
              'then its agent comes back on its session with the settings and plugins that teach it to write the state only where it changed, in one response.',
              () {
                expect(int.parse(launch ?? ''), greaterThanOrEqualTo(10));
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
                    's73-old',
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
