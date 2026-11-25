import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The quiet skill's lone `·` reaches the agents already running (SPEC
/// §8.6; S53): it came with launch 4, which changed Claude's plugin alone,
/// so a chat's own Claude launched under 3 is relaunched with it, with no
/// call of yours. Codex's taught copy follows its hash (S45), so launch 4
/// left Codex out: a Codex agent launched under 3 is behind only by launch
/// 18, the members' rule, which Codex reads as it starts (S107).
void main() {
  withServerpod(
    'The quiet skill\'s lone dot reaches running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 3 by a server with its hooks in /srv/ruddr/hooks, reporting session "s53-old", its turn ended,',
        () {
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(
              builder,
              hooksDirectory: '/srv/ruddr/hooks',
            );
            old = await claudeIn(before, session: 's53-old', state: 'done');
            asLaunchedUnder(before, old, 3);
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
              'then its agent comes back on its session with the quiet skill\'s plugin.',
              () {
                expect(
                  resumed,
                  containsAllInOrder([
                    '--plugin-dir',
                    '/srv/ruddr/hooks/quiet',
                    '--resume',
                    's53-old',
                  ]),
                );
              },
            );
          });
        },
      );

      group(
        'Given a chat\'s own Codex launched under launch 3, its turn ended,',
        () {
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            old = await before.launch(kind: AgentKind.codex);
            await before.status(old.id, 'done');
            asLaunchedUnder(before, old, 3);
            await before.close();
          });

          group('when the server starts with the launch now,', () {
            late bool behind;

            setUpAll(() async {
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(() => after.agents.agents[old.id]?.live ?? false);
              behind = after.agents.behind(old.chatId);
            });

            test(
              'then its agent is behind the launch, by launch 18, the members\' rule, Codex\'s own.',
              () {
                expect(behind, isTrue);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
