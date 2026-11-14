import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The units' calls, `ruddr unit`, the coordinator's, a member's and a
/// reviewer's, in the CLI's skill (design page 10): they reach the Claude
/// chats already running through launch 15 (S79, SPEC §8.6).
void main() {
  withServerpod(
    'The units\' calls reach running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 14 by a server whose hooks are the real ones, reporting session "s79-old", its turn ended,',
        () {
          final hooks = '${Directory.current.path}/hooks';
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(builder, hooksDirectory: hooks);
            old = await claudeIn(before, session: 's79-old', state: 'done');
            asLaunchedUnder(before, old, 14);
            await before.close();
          });

          group('when the server starts with launch 15 or a later one,', () {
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
              'then its agent comes back on its session with the settings and plugins of launch 15 or later.',
              () {
                expect(int.parse(launch ?? ''), greaterThanOrEqualTo(15));
                expect(
                  resumed,
                  containsAllInOrder([
                    '--settings',
                    '$hooks/claude-settings.json',
                    '--plugin-dir',
                    '$hooks/plugin',
                    '--resume',
                    's79-old',
                  ]),
                );
              },
            );

            test(
              'then the skill it comes back with teaches every unit call, the coordinator\'s, a member\'s and a reviewer\'s.',
              () {
                expect(
                  {
                    for (final call in RegExp(
                      r'`ruddr unit ([a-z]+)',
                    ).allMatches(skill))
                      call[1],
                  },
                  {
                    'add',
                    'move',
                    'drop',
                    'hold',
                    'release',
                    'answer',
                    'land',
                    'show',
                    'next',
                    'done',
                    'ask',
                    'findings',
                    'pass',
                  },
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
