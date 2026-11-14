import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The state's own calls, `item`, `next`, `done`, `fact` and `flag`, and a
/// unit's `--fix`, in the CLI's skill (S102; state.md, What the agent
/// writes): they reach the Claude chats already running through launch 17
/// (SPEC §8.6).
void main() {
  withServerpod(
    'The state\'s calls reach running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 16 by a server whose hooks are the real ones, reporting session "s102-old", its turn ended,',
        () {
          final hooks = '${Directory.current.path}/hooks';
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(builder, hooksDirectory: hooks);
            old = await claudeIn(before, session: 's102-old', state: 'done');
            asLaunchedUnder(before, old, 16);
            await before.close();
          });

          group('when the server starts with launch 17 or a later one,', () {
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
              'then its agent comes back on its session with the plugins of launch 17 or later.',
              () {
                expect(int.parse(launch ?? ''), greaterThanOrEqualTo(17));
                expect(
                  resumed,
                  containsAllInOrder([
                    '--plugin-dir',
                    '$hooks/plugin',
                    '--resume',
                    's102-old',
                  ]),
                );
              },
            );

            test(
              'then the skill it comes back with teaches the state\'s own calls: item, next, done, fact and flag.',
              () {
                expect(
                  {
                    for (final call in RegExp(
                      r'`ruddr state ([a-z]+)',
                    ).allMatches(skill))
                      call[1],
                  },
                  containsAll(['item', 'next', 'done', 'fact', 'flag']),
                );
              },
            );

            test(
              'then that skill teaches a unit\'s --fix and the item its units make.',
              () {
                expect(
                  skill,
                  allOf(
                    contains('`--fix` makes it a fix, a feature without it.'),
                    contains('the first unit under one makes it'),
                  ),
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
