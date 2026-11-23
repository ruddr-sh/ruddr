import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// An agent's own compaction, `ruddr agent compact` (S165): the CLI's
/// skill says when to call it, and the members' rule lets Codex call it
/// with `--file`, which Codex reads only as it starts. Both reach the
/// chats already running through launch 25 (SPEC §8.6).
void main() {
  withServerpod(
    'The skill\'s compaction reaches running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 24 by a server whose hooks are the real ones, reporting session "s165-old", its turn ended, and a Codex on gpt-6-astra at effort xhigh launched under launch 24, reporting thread "s165-codex", its turn ended,',
        () {
          final hooks = '${Directory.current.path}/hooks';
          late PauseWorld before;
          late AgentView claude;
          late AgentView codex;

          setUpAll(() async {
            before = await PauseWorld.start(builder, hooksDirectory: hooks);
            claude = await claudeIn(
              before,
              session: 's165-old',
              state: 'done',
            );
            codex = await codexIn(
              before,
              session: 's165-codex',
              model: 'gpt-6-astra',
              effort: 'xhigh',
              state: 'idle',
            );
            asLaunchedUnder(before, claude, 24);
            asLaunchedUnder(before, codex, 24);
            await before.close();
          });

          group('when the server starts with launch 25 or a later one,', () {
            late PauseWorld after;
            late List<String> claudeRun;
            late String? claudeLaunch;
            late String skill;
            late List<String> codexRun;
            late String? codexLaunch;

            setUpAll(() async {
              after = await PauseWorld.start(
                builder,
                hooksDirectory: hooks,
                core: before.core,
                terminals: before.terminals,
                relaunching: true,
              );
              bool back(AgentView agent) =>
                  after.resumedAgentOf(agent) != null &&
                  after.chatOf(agent.chatId).hcAddress ==
                      after.resumedAgentOf(agent)!.id;
              await until(() => back(claude) && back(codex));
              String? launchOf(AgentView agent) => after
                  .agents
                  .gateway
                  .terminals[after.resumedAgentOf(agent)!.id]
                  ?.labels['ruddr.launch'];
              claudeRun = after.runsOf(claude.chatId).last;
              claudeLaunch = launchOf(claude);
              codexRun = after.runsOf(codex.chatId).last;
              codexLaunch = launchOf(codex);
              final plugin = claudeRun[claudeRun.indexOf('--plugin-dir') + 1];
              skill = await File(
                '$plugin/skills/ruddr/SKILL.md',
              ).readAsString();
            });

            test(
              'then its Claude comes back on its session with the plugins of launch 25 or later.',
              () {
                expect(int.parse(claudeLaunch ?? ''), greaterThanOrEqualTo(25));
                expect(
                  claudeRun,
                  containsAllInOrder([
                    '--plugin-dir',
                    '$hooks/plugin',
                    '--resume',
                    's165-old',
                  ]),
                );
              },
            );

            test(
              'then the skill it comes back with says to end a turn with `ruddr agent compact` at a natural break or over ~200k.',
              () {
                expect(
                  skill,
                  contains(
                    '- At a natural break (a land, a settled round, a new topic) or over ~200k: end your turn with\n'
                    '  `ruddr agent compact`, its focus what you\'ll carry.\n',
                  ),
                );
              },
            );

            test(
              'then its Codex comes back on its thread, on gpt-6-astra at effort xhigh, under launch 25 or later.',
              () {
                expect(int.parse(codexLaunch ?? ''), greaterThanOrEqualTo(25));
                expect(
                  codexRun,
                  containsAllInOrder([
                    'codex',
                    '-m',
                    'gpt-6-astra',
                    '-c',
                    'model_reasoning_effort=xhigh',
                    'resume',
                    's165-codex',
                  ]),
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
