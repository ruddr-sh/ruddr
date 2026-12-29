import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// An agent's own compaction, `ruddr agent compact` (S165), out again
/// (S175; rollback/p1 A): the CLI's skill no longer says when to call it,
/// nor the members' rule lets Codex call it, which Codex reads only as it
/// starts. Both reach the chats launched under launch 25 through launch 26
/// (SPEC §8.6), forward, never back to 24's.
void main() {
  withServerpod(
    'The skill\'s compaction leaves running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 25 by a server whose hooks are the real ones, reporting session "s175-old", its turn ended, and a Codex on gpt-6-astra at effort xhigh launched under launch 25, reporting thread "s175-codex", its turn ended,',
        () {
          final hooks = '${Directory.current.path}/hooks';
          late PauseWorld before;
          late AgentView claude;
          late AgentView codex;

          setUpAll(() async {
            before = await PauseWorld.start(builder, hooksDirectory: hooks);
            claude = await claudeIn(
              before,
              session: 's175-old',
              state: 'done',
            );
            codex = await codexIn(
              before,
              session: 's175-codex',
              model: 'gpt-6-astra',
              effort: 'xhigh',
              state: 'idle',
            );
            asLaunchedUnder(before, claude, 25);
            asLaunchedUnder(before, codex, 25);
            await before.close();
          });

          group(
            'when the server starts with launch 26 or a later one, and you send each "Go on.",',
            () {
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
                await workFor(after, claude);
                await workFor(after, codex);
                await backAgain(after, claude);
                await backAgain(after, codex);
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
                'then its Claude comes back on its session with the plugins of launch 26 or later.',
                () {
                  expect(
                    int.parse(claudeLaunch ?? ''),
                    greaterThanOrEqualTo(26),
                  );
                  expect(
                    claudeRun,
                    containsAllInOrder([
                      '--plugin-dir',
                      '$hooks/plugin',
                      '--resume',
                      's175-old',
                    ]),
                  );
                },
              );

              test(
                'then the skill it comes back with names no compaction: neither a natural break\'s nor `ruddr agent compact`.',
                () {
                  expect(
                    skill,
                    allOf(
                      isNot(contains('At a natural break')),
                      isNot(contains('ruddr agent compact')),
                    ),
                  );
                },
              );

              test(
                'then its Codex comes back on its thread, on gpt-6-astra at effort xhigh, under launch 26 or later.',
                () {
                  expect(
                    int.parse(codexLaunch ?? ''),
                    greaterThanOrEqualTo(26),
                  );
                  expect(
                    codexRun,
                    containsAllInOrder([
                      'codex',
                      '-m',
                      'gpt-6-astra',
                      '-c',
                      'model_reasoning_effort=xhigh',
                      'resume',
                      's175-codex',
                    ]),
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
