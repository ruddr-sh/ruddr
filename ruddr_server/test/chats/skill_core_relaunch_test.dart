import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The CLI's skill a core, what help can't say and each unit's calls, the
/// rest in `ruddr --help` (S122): it reaches the Claude chats already
/// running through launch 23 (SPEC §8.6). A Codex chat isn't relaunched
/// for it: its skills' text follows their hash (S45).
void main() {
  withServerpod(
    'The skill\'s core reaches running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 22 by a server whose hooks are the real ones, reporting session "s122-old", its turn ended, '
        'and a Codex launched under Codex\'s latest launch, its turn ended,',
        () {
          final hooks = '${Directory.current.path}/hooks';
          late PauseWorld before;
          late AgentView old;
          late AgentView codex;

          setUpAll(() async {
            before = await PauseWorld.start(builder, hooksDirectory: hooks);
            old = await claudeIn(before, session: 's122-old', state: 'done');
            codex = await codexIn(
              before,
              session: 's122-codex',
              model: 'gpt-6-astra',
              effort: 'xhigh',
              state: 'idle',
            );
            asLaunchedUnder(before, old, 22);
            asLaunchedUnder(
              before,
              codex,
              LaunchRecipe.latestFor(AgentKind.codex),
            );
            await before.close();
          });

          group(
            'when the server starts with launch 23 or a later one, and you send it "Go on.",',
            () {
              late PauseWorld after;
              late List<String> resumed;
              late String? launch;
              late String skill;
              late Object? allowed;

              setUpAll(() async {
                after = await PauseWorld.start(
                  builder,
                  hooksDirectory: hooks,
                  core: before.core,
                  terminals: before.terminals,
                  relaunching: true,
                );
                await workFor(after, old);
                await backAgain(after, old);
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
                final settings = resumed[resumed.indexOf('--settings') + 1];
                allowed = switch (jsonDecode(
                  await File(settings).readAsString(),
                )) {
                  {'permissions': {'allow': final List<Object?> allow}} =>
                    allow,
                  _ => null,
                };
              });

              test(
                'then its Claude comes back on its session with the plugins of launch 23 or later.',
                () {
                  expect(int.parse(launch ?? ''), greaterThanOrEqualTo(23));
                  expect(
                    resumed,
                    containsAllInOrder([
                      '--plugin-dir',
                      '$hooks/plugin',
                      '--resume',
                      's122-old',
                    ]),
                  );
                },
              );

              test(
                'then the skill it comes back with is the core, sending anything else to `ruddr --help`.',
                () {
                  expect(
                    skill.trimRight(),
                    allOf(
                      contains('## Each unit\'s calls'),
                      endsWith('Anything else: `ruddr --help`.'),
                    ),
                  );
                },
              );

              test(
                'then its settings let it run `ruddr --help`, where the skill sends it, with no prompt.',
                () {
                  expect(allowed, contains('Bash(ruddr --help)'));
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
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
