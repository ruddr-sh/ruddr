import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The reviewer's findings and pass reach the agents already running (SPEC
/// §8.6; S310): launch 33 changed the ruddr skill's lines on them, a
/// blocker's `meets:` or `regression:` from round 2 and a pass's nits and
/// flags, which Cursor reads from its plugin as it starts, so a Cursor
/// launched under 32, where a page's file goes (S305), is relaunched with
/// it at its next rest, with no call of yours. A running Claude loads the
/// skill's new text at its next idle moment (S289), and Codex takes it
/// through its taught copy (S45), by its hash: neither is relaunched.
void main() {
  withServerpod(
    'The reviewer\'s findings and pass reach running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Cursor on Luna · low launched under launch 32 by a server with its hooks in /srv/ruddr/hooks, reporting chat c0ffee00-0000-4000-8000-000000000310, its turn ended,',
        () {
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(
              builder,
              hooksDirectory: '/srv/ruddr/hooks',
            );
            old = await cursorIn(
              before,
              session: 'c0ffee00-0000-4000-8000-000000000310',
              model: 'gpt-5.6-luna',
              effort: 'low',
              state: 'done',
            );
            asLaunchedUnder(before, old, 32);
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
              'then its agent comes back on its own chat, on Luna\'s low slug.',
              () {
                expect(
                  resumed.skipWhile((word) => word != '--model').toList(),
                  [
                    '--model',
                    'gpt-5.6-luna-low',
                    '--resume',
                    'c0ffee00-0000-4000-8000-000000000310',
                  ],
                );
              },
            );

            test(
              'then its agent comes back with the plugin whose skill says how a blocker holds from round 2.',
              () {
                expect(
                  resumed,
                  containsAllInOrder([
                    '--plugin-dir',
                    '/srv/ruddr/hooks/plugin',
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
