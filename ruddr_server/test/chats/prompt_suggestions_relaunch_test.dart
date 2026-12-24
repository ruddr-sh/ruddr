import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// Claude's suggestion of your next message, off in every Claude launch
/// since launch 43 (S680): it reaches the Claude chats already running at
/// their next launch, a resume as any, and none is relaunched for it
/// (SPEC §8.6).
void main() {
  withServerpod(
    'Claude\'s prompt suggestions off reach running chats at their next launch',
    (builder, _) {
      group(
        'Given a Claude launched under launch 42, the one before S680, reporting session "s680-running", '
        'and one launched under a launch older than Claude\'s latest, reporting session "s680-behind", both their turns ended,',
        () {
          late PauseWorld before;
          late AgentView running;
          late AgentView behind;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            running = await claudeIn(
              before,
              session: 's680-running',
              state: 'done',
            );
            behind = await claudeIn(
              before,
              session: 's680-behind',
              state: 'done',
            );
            asLaunchedUnder(before, running, 42);
            asLaunchedUnder(
              before,
              behind,
              LaunchRecipe.latestFor(AgentKind.claude) - 1,
            );
            await before.close();
          });

          group(
            'when the server starts with launch 43 and resumes the one behind,',
            () {
              late PauseWorld after;

              setUpAll(() async {
                after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  relaunching: true,
                );
                await until(
                  () =>
                      after.resumedAgentOf(behind) != null &&
                      after.stateOf(behind.chatId).hcAddress ==
                          after.resumedAgentOf(behind)!.id,
                  what: 'the Claude behind resumed under launch 43',
                );
              });

              test(
                'then the resume turns its suggestions off, CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION false.',
                () {
                  expect(
                    after
                        .runEnvsOf(behind.chatId)
                        .last['CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION'],
                    'false',
                  );
                },
              );

              test('then the Claude under launch 42 runs on, untouched.', () {
                expect(
                  (
                    after.callsTo(running.id).contains('terminal.kill'),
                    after.runsOf(running.chatId).length,
                  ),
                  (false, 1),
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
