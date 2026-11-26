import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The members' rule for their `ruddr unit` verbs (S107), which Codex
/// reads only as it starts (docs/probes/s107-probe.txt): it reaches the
/// Codex chats already running through launch 18 (SPEC §8.6), and no
/// Claude chat is relaunched for it.
void main() {
  withServerpod(
    'The members\' rule reaches running Codex agents',
    (builder, _) {
      group(
        'Given a chat\'s own Codex on gpt-6-astra at effort xhigh launched under launch 17, reporting thread "s107-codex", its turn ended, and a Claude launched under Claude\'s latest launch, its turn ended (L227),',
        () {
          late PauseWorld before;
          late AgentView codex;
          late AgentView claude;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            codex = await codexIn(
              before,
              session: 's107-codex',
              model: 'gpt-6-astra',
              effort: 'xhigh',
              state: 'idle',
            );
            claude = await claudeIn(
              before,
              session: 's107-claude',
              state: 'done',
            );
            asLaunchedUnder(before, codex, 17);
            asLaunchedUnder(
              before,
              claude,
              LaunchRecipe.latestFor(AgentKind.claude),
            );
            await before.close();
          });

          group('when the server starts with launch 18 or a later one,', () {
            late PauseWorld after;
            late List<String> resumed;
            late String? launch;

            setUpAll(() async {
              after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                relaunching: true,
              );
              await until(
                () =>
                    after.resumedAgentOf(codex) != null &&
                    after.stateOf(codex.chatId).hcAddress ==
                        after.resumedAgentOf(codex)!.id,
              );
              resumed = after.runsOf(codex.chatId).last;
              launch = after
                  .agents
                  .gateway
                  .terminals[after.resumedAgentOf(codex)!.id]
                  ?.labels['ruddr.launch'];
            });

            test(
              'then its Codex comes back on its thread, on gpt-6-astra at effort xhigh.',
              () {
                expect(
                  resumed,
                  containsAllInOrder([
                    'codex',
                    '-m',
                    'gpt-6-astra',
                    '-c',
                    'model_reasoning_effort=xhigh',
                    'resume',
                    's107-codex',
                  ]),
                );
              },
            );

            test('then its terminal is labelled launch 18 or later.', () {
              expect(int.parse(launch ?? ''), greaterThanOrEqualTo(18));
            });

            test('then the Claude runs on, untouched.', () {
              expect(
                (
                  after.callsTo(claude.id).contains('terminal.kill'),
                  after.runsOf(claude.chatId).length,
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
