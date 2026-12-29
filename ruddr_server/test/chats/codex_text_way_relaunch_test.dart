import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show runOf;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// How Codex gives one of Ruddr's calls its text (S609), a variable of its
/// launch the CLI's help and refusals read: it reaches the Codex chats
/// already running through launch 42 (SPEC §8.6), and no Claude chat is
/// relaunched for it, Claude piping its texts in as before.
void main() {
  withServerpod(
    'Codex\'s way to give a text reaches running Codex agents',
    (builder, _) {
      group(
        'Given a chat\'s own Codex on gpt-6-astra at effort xhigh launched under launch 41, reporting thread "s609-codex", its turn ended, and a Claude launched under Claude\'s latest launch, its turn ended,',
        () {
          late PauseWorld before;
          late AgentView codex;
          late AgentView claude;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            codex = await codexIn(
              before,
              session: 's609-codex',
              model: 'gpt-6-astra',
              effort: 'xhigh',
              state: 'idle',
            );
            claude = await claudeIn(
              before,
              session: 's609-claude',
              state: 'done',
            );
            asLaunchedUnder(before, codex, 41);
            asLaunchedUnder(
              before,
              claude,
              LaunchRecipe.latestFor(AgentKind.claude),
            );
            await before.close();
          });

          group(
            'when the server starts with launch 42 or a later one, and you send it "Go on.",',
            () {
              late PauseWorld after;
              late List<String> resumed;
              late String? launch;
              late Object? textWay;

              setUpAll(() async {
                after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  relaunching: true,
                );
                await workFor(after, codex);
                await until(
                  () =>
                      after.resumedAgentOf(codex) != null &&
                      after.stateOf(codex.chatId).hcAddress ==
                          after.resumedAgentOf(codex)!.id,
                  what: 'the Codex chat back on a new launch',
                );
                resumed = after.runsOf(codex.chatId).last;
                launch = after
                    .agents
                    .gateway
                    .terminals[after.resumedAgentOf(codex)!.id]
                    ?.labels['ruddr.launch'];
                textWay =
                    (runOf(after.core, codex.chatId)['env']!
                        as Map)['RUDDR_TEXT_WAY'];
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
                      's609-codex',
                    ]),
                  );
                },
              );

              test('then its terminal is labelled launch 42 or later.', () {
                expect(int.parse(launch ?? ''), greaterThanOrEqualTo(42));
              });

              test('then its launch says it gives a text in a file.', () {
                expect(textWay, 'file');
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
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
