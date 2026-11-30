import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// An agent an older server launched through `/bin/bash -lic` survives the
/// login shell (S267; AGENTS.md, Agents survive every change): its launch's
/// command line is read back as it ran, whatever shell started it, and its
/// next launch goes through the login shell launches take now, given the
/// full paths, and comes back as it ran, with its model and effort.
void main() {
  withServerpod(
    'An agent launched through /bin/bash, after the login shell',
    (
      builder,
      _,
    ) {
      group(
        'Given Claude an older server launched through /bin/bash -lic with --model opus --effort max, before its chat kept its launch, reporting session "s267-old", its turn ended, its reply by claude-opus-5-5,',
        () {
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            old = await claudeIn(
              before,
              session: 's267-old',
              model: 'opus',
              effort: 'max',
              replyModel: 'claude-opus-5-5',
              state: 'done',
            );
            await asLaunchedBefore(builder, before, old);
            before.terminals.records[old.id]!['argv'] = [
              '/bin/bash',
              '-lic',
              r'exec "$0" "$@"',
              'claude',
              '--settings',
              '/srv/ruddr/hooks/claude-settings.json',
              '--plugin-dir',
              '/srv/ruddr/hooks/plugin',
              '--model',
              'opus',
              '--effort',
              'max',
            ];
            await before.close();
          });

          group(
            'when the server starts with zsh as your login shell, and the server\'s address and the CLI\'s and hc\'s full paths to give,',
            () {
              late PauseWorld after;
              late Map<String, Object?> resumed;

              setUpAll(() async {
                after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  relaunching: true,
                  launchPaths: LaunchPaths(
                    shell: LoginShell.of('/usr/bin/zsh'),
                    server: 'http://localhost:8741/',
                    cli: '/home/you/.local/bin/ruddr',
                    hc: '/home/you/.local/bin/hc',
                  ),
                );
                await until(
                  () =>
                      after.resumedAgentOf(old) != null &&
                      after.stateOf(old.chatId).hcAddress ==
                          after.resumedAgentOf(old)!.id,
                );
                resumed = runOf(after.core, old.chatId);
              });

              test(
                'then its agent comes back on its session through zsh, on the claude-opus-5-5 it ran with and its launch\'s effort max.',
                () {
                  expect(
                    resumed['argv'],
                    containsAllInOrder([
                      '/usr/bin/zsh',
                      '-lic',
                      'claude',
                      '--model',
                      'claude-opus-5-5',
                      '--effort',
                      'max',
                      '--resume',
                      's267-old',
                    ]),
                  );
                },
              );

              test(
                'then its launch is given the server\'s address and the CLI\'s and hc\'s full paths.',
                () {
                  final env = (resumed['env']! as Map).cast<String, String>();

                  expect(
                    {
                      for (final variable in [
                        'RUDDR_SERVER',
                        'RUDDR_CLI',
                        'RUDDR_HC',
                      ])
                        variable: env[variable],
                    },
                    {
                      'RUDDR_SERVER': 'http://localhost:8741/',
                      'RUDDR_CLI': '/home/you/.local/bin/ruddr',
                      'RUDDR_HC': '/home/you/.local/bin/hc',
                    },
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
