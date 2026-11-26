import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The members' rule for their sends, `ruddr agent send` to any target
/// (L161), which Codex reads only as it starts, as it reads the rule for
/// their `ruddr unit` verbs (docs/probes/s107-probe.txt): it reaches the
/// Codex chats already running through launch 22 (SPEC §8.6), and no
/// Claude chat is relaunched for it, its settings allowing `ruddr agent`
/// already.
void main() {
  withServerpod(
    'The members\' send rule reaches running Codex agents',
    (builder, _) {
      group(
        'Given a chat\'s own Codex on gpt-6-astra at effort xhigh launched under launch 21, reporting thread "l161-codex", its turn ended, and a Claude launched under Claude\'s latest launch, its turn ended (L227),',
        () {
          late PauseWorld before;
          late AgentView codex;
          late AgentView claude;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            codex = await codexIn(
              before,
              session: 'l161-codex',
              model: 'gpt-6-astra',
              effort: 'xhigh',
              state: 'idle',
            );
            claude = await claudeIn(
              before,
              session: 'l161-claude',
              state: 'done',
            );
            asLaunchedUnder(before, codex, 21);
            asLaunchedUnder(
              before,
              claude,
              LaunchRecipe.latestFor(AgentKind.claude),
            );
            await before.close();
          });

          group('when the server starts with launch 22 or a later one,', () {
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
                    'l161-codex',
                  ]),
                );
              },
            );

            test('then its terminal is labelled launch 22 or later.', () {
              expect(int.parse(launch ?? ''), greaterThanOrEqualTo(22));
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
