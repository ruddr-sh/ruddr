import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The quiet skill reaches the agents already running (SPEC §8.6;
/// quiet.md, Every chat's own agent runs quiet): it came with launch 3, so a
/// chat's own Claude launched under 2 is relaunched with it, with no call of
/// yours.
void main() {
  withServerpod(
    'The quiet skill reaches running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 2 by a server with its hooks in /srv/ruddr/hooks, reporting session "s44-old", its turn ended,',
        () {
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(
              builder,
              hooksDirectory: '/srv/ruddr/hooks',
            );
            old = await claudeIn(before, session: 's44-old', state: 'done');
            asLaunchedUnder(before, old, 2);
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
              'then its agent comes back on its session with the CLI\'s plugin and the quiet skill\'s.',
              () {
                expect(
                  resumed,
                  containsAllInOrder([
                    '--plugin-dir',
                    '/srv/ruddr/hooks/plugin',
                    '--plugin-dir',
                    '/srv/ruddr/hooks/quiet',
                    '--resume',
                    's44-old',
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
