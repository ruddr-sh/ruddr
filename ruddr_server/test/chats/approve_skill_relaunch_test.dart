import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A check that asks leave to act, `ruddr decision open --check --answer
/// Approve`, reaches the Claude chats already running through launch 13
/// (S86, SPEC §8.6).
void main() {
  withServerpod(
    'A check\'s Approve reaches running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 12 by a server whose hooks are the real ones, reporting session "s86-old", its turn ended,',
        () {
          final hooks = '${Directory.current.path}/hooks';
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(builder, hooksDirectory: hooks);
            old = await claudeIn(before, session: 's86-old', state: 'done');
            asLaunchedUnder(before, old, 12);
            await before.close();
          });

          group('when the server starts with launch 13 or a later one,', () {
            late List<String> resumed;
            late String? launch;
            late String skill;

            setUpAll(() async {
              final after = await PauseWorld.start(
                builder,
                hooksDirectory: hooks,
                core: before.core,
                terminals: before.terminals,
                relaunching: true,
              );
              await until(
                () =>
                    after.resumedAgentOf(old) != null &&
                    after.chatOf(old.chatId).hcAddress ==
                        after.resumedAgentOf(old)!.id,
              );
              resumed = after.runsOf(old.chatId).last;
              launch = after
                  .agents
                  .gateway
                  .terminals[after.resumedAgentOf(old)!.id]
                  ?.labels['ruddr.launch'];
              final plugin = resumed[resumed.indexOf('--plugin-dir') + 1];
              skill = await File(
                '$plugin/skills/ruddr/SKILL.md',
              ).readAsString();
            });

            test(
              'then its agent comes back on its session with the settings and plugins of launch 13 or later.',
              () {
                expect(int.parse(launch ?? ''), greaterThanOrEqualTo(13));
                expect(
                  resumed,
                  containsAllInOrder([
                    '--settings',
                    '$hooks/claude-settings.json',
                    '--plugin-dir',
                    '$hooks/plugin',
                    '--resume',
                    's86-old',
                  ]),
                );
              },
            );

            test(
              'then the skill it comes back with teaches a check\'s `--answer Approve`.',
              () {
                expect(
                  skill.contains(
                    'A check that asks leave to act, such as a merge or a '
                    'push, takes `--answer Approve`',
                  ),
                  isTrue,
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
