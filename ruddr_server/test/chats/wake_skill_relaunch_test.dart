import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The CLI's skill's ask to be woken once a unit's land ends or another
/// agent rests, `ruddr wake land` and `ruddr wake rest`, in place of a held
/// call (S157): it reaches the Claude chats already running through launch
/// 24 (SPEC §8.6). A Codex chat isn't relaunched for it: its skills' text
/// follows their hash (S45).
void main() {
  withServerpod(
    'The skill\'s wakes reach running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 23 by a server whose hooks are the real ones, reporting session "s157-old", its turn ended, and a Codex launched under Codex\'s latest launch, its turn ended,',
        () {
          final hooks = '${Directory.current.path}/hooks';
          late PauseWorld before;
          late AgentView old;
          late AgentView codex;

          setUpAll(() async {
            before = await PauseWorld.start(builder, hooksDirectory: hooks);
            old = await claudeIn(before, session: 's157-old', state: 'done');
            codex = await codexIn(
              before,
              session: 's157-codex',
              model: 'gpt-6-astra',
              effort: 'xhigh',
              state: 'idle',
            );
            asLaunchedUnder(before, old, 23);
            asLaunchedUnder(
              before,
              codex,
              LaunchRecipe.latestFor(AgentKind.codex),
            );
            await before.close();
          });

          group('when the server starts with launch 24 or a later one,', () {
            late PauseWorld after;
            late List<String> resumed;
            late String? launch;
            late String skill;

            setUpAll(() async {
              after = await PauseWorld.start(
                builder,
                hooksDirectory: hooks,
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
              final plugin = resumed[resumed.indexOf('--plugin-dir') + 1];
              skill = await File(
                '$plugin/skills/ruddr/SKILL.md',
              ).readAsString();
            });

            test(
              'then its Claude comes back on its session with the plugins of launch 24 or later.',
              () {
                expect(int.parse(launch ?? ''), greaterThanOrEqualTo(24));
                expect(
                  resumed,
                  containsAllInOrder([
                    '--plugin-dir',
                    '$hooks/plugin',
                    '--resume',
                    's157-old',
                  ]),
                );
              },
            );

            test(
              'then the skill it comes back with asks Ruddr to wake it once a unit\'s land ends, an agent rests or a time comes, never a held call.',
              () {
                expect(
                  skill,
                  contains(
                    '- Never hold a call or a loop to wait. Ask Ruddr to wake you once a unit\'s land ends, an agent\n'
                    '  rests or a time comes: `ruddr wake land <unit>`, `ruddr wake rest <name>`, `ruddr wake at <time>`.\n',
                  ),
                );
              },
            );

            test('then the Codex runs on, untouched.', () {
              expect(
                (
                  after.callsTo(codex.id).contains('terminal.kill'),
                  after.runsOf(codex.chatId).length,
                ),
                (false, 1),
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
