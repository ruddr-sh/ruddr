import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A running agent follows the paths its launch was given (S267; SPEC
/// §8.6): its terminal keeps what its launch was given, and a server that
/// starts with other paths, as on another port, relaunches each agent given
/// the old ones with its next work (S782), given the new, on its session with
/// its model and effort. One given the same paths runs on, and so does one
/// launched before its paths had a mark, which finds the server by its
/// port's file.
void main() {
  withServerpod(
    'Agents follow the server\'s paths',
    (builder, _) {
      group(
        'Given Claude launched by a server at http://localhost:8741/, with the CLI at /home/you/.local/bin/ruddr and hc at /home/you/.local/bin/hc, on opus at max, reporting session "s267-port", its turn ended, its reply by claude-opus-5-5,',
        () {
          late PauseWorld before;
          late AgentView claude;

          setUpAll(() async {
            before = await PauseWorld.start(
              builder,
              launchPaths: const LaunchPaths(
                server: 'http://localhost:8741/',
                cli: '/home/you/.local/bin/ruddr',
                hc: '/home/you/.local/bin/hc',
              ),
            );
            claude = await claudeIn(
              before,
              session: 's267-port',
              model: 'opus',
              effort: 'max',
              replyModel: 'claude-opus-5-5',
              state: 'done',
            );
            await before.close();
          });

          group(
            'when the server starts again at http://localhost:8740/, with the same CLI and hc,',
            () {
              late PauseWorld after;
              late Map<String, Object?> resumed;

              setUpAll(() async {
                after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  relaunching: true,
                  launchPaths: const LaunchPaths(
                    server: 'http://localhost:8740/',
                    cli: '/home/you/.local/bin/ruddr',
                    hc: '/home/you/.local/bin/hc',
                  ),
                );
                await workFor(after, claude);
                await until(
                  () =>
                      after.resumedAgentOf(claude) != null &&
                      after.stateOf(claude.chatId).hcAddress ==
                          after.resumedAgentOf(claude)!.id,
                  what: 'its Claude back',
                );
                resumed = runOf(after.core, claude.chatId);
              });

              test(
                'then its agent comes back on its session, on the claude-opus-5-5 it ran with at max.',
                () {
                  expect(
                    resumed['argv'],
                    containsAllInOrder([
                      'claude',
                      '--model',
                      'claude-opus-5-5',
                      '--effort',
                      'max',
                      '--resume',
                      's267-port',
                    ]),
                  );
                },
              );

              test(
                'then its launch is given the server at http://localhost:8740/.',
                () {
                  expect(
                    (resumed['env']! as Map)[LaunchPaths.serverVariable],
                    'http://localhost:8740/',
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Claude launched by a server at http://localhost:8741/, with the CLI at /home/you/.local/bin/ruddr and hc at /home/you/.local/bin/hc, reporting session "s267-same", its turn ended,',
        () {
          late PauseWorld before;
          late AgentView claude;

          setUpAll(() async {
            before = await PauseWorld.start(
              builder,
              launchPaths: const LaunchPaths(
                server: 'http://localhost:8741/',
                cli: '/home/you/.local/bin/ruddr',
                hc: '/home/you/.local/bin/hc',
              ),
            );
            claude = await claudeIn(
              before,
              session: 's267-same',
              state: 'done',
            );
            await before.close();
          });

          group(
            'when the server starts again with the same address, CLI and hc,',
            () {
              late PauseWorld after;

              setUpAll(() async {
                after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  launchPaths: const LaunchPaths(
                    server: 'http://localhost:8741/',
                    cli: '/home/you/.local/bin/ruddr',
                    hc: '/home/you/.local/bin/hc',
                  ),
                );
                await hcHolds(
                  after.agents.gateway,
                  address: claude.id,
                  what: 'its terminal known',
                );
              });

              test('then it isn\'t behind.', () {
                expect(after.agents.behind(claude.chatId), isFalse);
              });
            },
          );
        },
      );

      group(
        'Given Claude launched by a server before its paths had a mark, reporting session "s267-unmarked", its turn ended,',
        () {
          late PauseWorld before;
          late AgentView claude;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            claude = await claudeIn(
              before,
              session: 's267-unmarked',
              state: 'done',
            );
            await before.close();
          });

          group(
            'when the server starts again at http://localhost:8740/, with the CLI at /home/you/.local/bin/ruddr and hc at /home/you/.local/bin/hc,',
            () {
              late PauseWorld after;

              setUpAll(() async {
                after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  launchPaths: const LaunchPaths(
                    server: 'http://localhost:8740/',
                    cli: '/home/you/.local/bin/ruddr',
                    hc: '/home/you/.local/bin/hc',
                  ),
                );
                await hcHolds(
                  after.agents.gateway,
                  address: claude.id,
                  what: 'its terminal known',
                );
              });

              test('then it isn\'t behind.', () {
                expect(after.agents.behind(claude.chatId), isFalse);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
