import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// Claude's 10 tries of a request that fails, which each launch of its
/// names since launch 47 (S716), so a lost connection stops its turn in
/// minutes, whichever way its chat came to run it: a new chat, a resume, a
/// fresh start, a move from another agent. A Claude already running takes
/// it at its next launch (SPEC §8.6).
void main() {
  withServerpod(
    'Claude\'s tries of a lost connection, named in every launch of its',
    (builder, _) {
      /// The tries each launch of chat [chatId] named, in order.
      List<String?> triesOf(PauseWorld world, int chatId) => [
        for (final env in world.runEnvsOf(chatId))
          env['CLAUDE_CODE_MAX_RETRIES'],
      ];

      group(
        'Given a Claude in a new chat, idle after a turn on session "s716-paused", and paused,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            claude = await claudeIn(
              world,
              session: 's716-paused',
              state: 'idle',
            );
            await world.pauses.pause(claude.chatId);
          });

          group('when it is resumed,', () {
            late List<String?> tries;

            setUpAll(() async {
              await world.agents.resume(claude.chatId);
              tries = triesOf(world, claude.chatId);
            });

            test('then its launch and its resume each named 10 tries.', () {
              expect(tries, ['10', '10']);
            });
          });
        },
      );

      group(
        'Given a Claude in a chat, idle after a turn on session "s716-fresh",',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            claude = await claudeIn(
              world,
              session: 's716-fresh',
              state: 'idle',
            );
          });

          group('when it is started fresh,', () {
            late String? tries;

            setUpAll(() async {
              await world.agents.startFresh(claude.chatId);
              tries = triesOf(world, claude.chatId).last;
            });

            test('then its new session\'s launch names 10 tries.', () {
              expect(tries, '10');
            });
          });
        },
      );

      group(
        'Given Codex in a chat, idle after a turn on session "s716-codex", with Claude picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView codex;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(handoverModels),
            );
            codex = await codexIn(
              world,
              session: 's716-codex',
              state: 'idle',
            );
            await world.agents.pickAgent(
              codex.chatId,
              NextAgent(agentKind: AgentKind.claude),
            );
          });

          group('when your message "Look again." moves the chat to Claude,', () {
            late List<String?> tries;

            setUpAll(() async {
              await world.agents.sendToChat(codex.chatId, 'Look again.');
              await until(
                () => world.runEnvsOf(codex.chatId).length == 2,
                what: 'Claude\'s launch in Codex\'s chat',
              );
              tries = triesOf(world, codex.chatId);
            });

            test(
              'then Claude\'s launch names 10 tries, and Codex\'s named none.',
              () {
                expect(tries, [null, '10']);
              },
            );
          });
        },
      );

      group(
        'Given a Claude launched under Claude\'s latest launch, reporting session "s716-running", '
        'and one launched under the launch before it, reporting session "s716-behind", both their turns ended,',
        () {
          late PauseWorld before;
          late AgentView running;
          late AgentView behind;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            running = await claudeIn(
              before,
              session: 's716-running',
              state: 'done',
            );
            behind = await claudeIn(
              before,
              session: 's716-behind',
              state: 'done',
            );
            asLaunchedUnder(
              before,
              running,
              LaunchRecipe.latestFor(AgentKind.claude),
            );
            asLaunchedUnder(
              before,
              behind,
              LaunchRecipe.latestFor(AgentKind.claude) - 1,
            );
            await before.close();
          });

          group(
            'when the server starts with launch 47, you send each "Go on.", and the one behind comes back,',
            () {
              late PauseWorld after;

              setUpAll(() async {
                after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  relaunching: true,
                );
                await workFor(after, behind);
                await after.agents.sendToChat(running.chatId, 'Go on.');
                await until(
                  () =>
                      after.resumedAgentOf(behind) != null &&
                      after.stateOf(behind.chatId).hcAddress ==
                          after.resumedAgentOf(behind)!.id,
                  what: 'the Claude behind resumed',
                );
              });

              test('then the resume names 10 tries.', () {
                expect(triesOf(after, behind.chatId).last, '10');
              });

              test('then the one under the latest runs on, untouched.', () {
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
