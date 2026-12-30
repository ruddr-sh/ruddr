import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/codex/codex_hooks.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// Codex's permission hook (S189), which the installer adds to Codex's
/// `hooks.json` with your OK, at any time, and which Codex reads only as it
/// starts: a Codex launched without it is behind its home once it's there,
/// and relaunches with its next work, a resting one's launch known within
/// the minute's look (SPEC §8.6, S782). One launched with it runs on, and no
/// Claude is relaunched for it.
void main() {
  withServerpod(
    'Codex\'s permission hook reaches running Codex agents',
    (builder, _) {
      group(
        'Given a Codex home whose hooks.json holds no permission hook, a chat\'s own Codex launched from it on gpt-6-astra at effort xhigh, reporting thread "s189-codex", its turn ended, and a Claude, its turn ended,',
        () {
          late PauseWorld world;
          late AgentView codex;
          late AgentView claude;
          late String home;
          late StreamController<Object?> looks;

          setUpAll(() async {
            home = (await Directory.systemTemp.createTemp('codex-home.')).path;
            addTearDown(() => Directory(home).delete(recursive: true));
            looks = StreamController<Object?>();
            addTearDown(looks.close);
            world = await PauseWorld.start(
              builder,
              relaunching: true,
              roleLooks: looks.stream,
              homes: {AgentKind.codex: home},
            );
            codex = await codexIn(
              world,
              session: 's189-codex',
              model: 'gpt-6-astra',
              effort: 'xhigh',
              state: 'idle',
            );
            claude = await claudeIn(
              world,
              session: 's189-claude',
              state: 'done',
            );
          });

          group(
            'when the installer adds Ruddr\'s entries to that hooks.json as both rest, the minute\'s look comes, and you send each "Go on.",',
            () {
              late List<String> resumed;
              late Map<String, String> labels;

              setUpAll(() async {
                await installCodexHooks(
                  codexHome: home,
                  entries: const [codexSessionStartEntry, codexPermissionEntry],
                );
                looks.add(null);
                await workFor(world, codex);
                await world.agents.sendToChat(claude.chatId, 'Go on.');
                await until(
                  () =>
                      world.resumedAgentOf(codex) != null &&
                      world.stateOf(codex.chatId).hcAddress ==
                          world.resumedAgentOf(codex)!.id,
                  what: 'its Codex back',
                );
                resumed = world.runsOf(codex.chatId).last;
                labels = world
                    .agents
                    .gateway
                    .terminals[world.resumedAgentOf(codex)!.id]!
                    .labels;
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
                      's189-codex',
                    ]),
                  );
                },
              );

              test('then its terminal carries the hook\'s mark.', () {
                expect(labels[LaunchRecipe.homeLabel], 'permission-hook');
              });

              test('then the Claude runs on, untouched.', () {
                expect(
                  (
                    world.callsTo(claude.id).contains('terminal.kill'),
                    world.runsOf(claude.chatId).length,
                  ),
                  (false, 1),
                );
              });
            },
          );
        },
      );

      group(
        'Given a Codex home whose hooks.json holds Ruddr\'s permission hook, and the server with it as Codex\'s home,',
        () {
          late PauseWorld world;

          setUpAll(() async {
            final home = (await Directory.systemTemp.createTemp(
              'codex-home.',
            )).path;
            addTearDown(() => Directory(home).delete(recursive: true));
            await installCodexHooks(
              codexHome: home,
              entries: const [codexSessionStartEntry, codexPermissionEntry],
            );
            world = await PauseWorld.start(
              builder,
              relaunching: true,
              homes: {AgentKind.codex: home},
            );
          });

          group(
            'when a chat\'s own Codex launches from it, reporting thread "s189-hooked", and its turn ends,',
            () {
              late AgentView codex;

              setUpAll(() async {
                codex = await codexIn(
                  world,
                  session: 's189-hooked',
                  state: 'idle',
                );
              });

              test('then its terminal carries the hook\'s mark.', () {
                expect(
                  world.agents.gateway.terminals[codex.id]?.labels[LaunchRecipe
                      .homeLabel],
                  'permission-hook',
                );
              });

              test('then it isn\'t behind its home.', () {
                expect(world.agents.behind(codex.chatId), isFalse);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
