import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// Taking back a decision or a page opened by mistake, `ruddr decision
/// withdraw` and `ruddr page drop`, reaches the Claude chats already running
/// through launch 12 (S83, SPEC §8.6).
void main() {
  withServerpod(
    'Withdraw and drop reach running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 11 by a server whose hooks are the real ones, reporting session "s83-old", its turn ended,',
        () {
          final hooks = '${Directory.current.path}/hooks';
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(builder, hooksDirectory: hooks);
            old = await claudeIn(before, session: 's83-old', state: 'done');
            asLaunchedUnder(before, old, 11);
            await before.close();
          });

          group(
            'when the server starts with launch 12 or a later one, and you send it "Go on.",',
            () {
              late List<String> resumed;
              late String? launch;

              setUpAll(() async {
                final after = await PauseWorld.start(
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
              });

              test(
                'then its agent comes back on its session with the settings and plugins of launch 12 or later.',
                () {
                  expect(int.parse(launch ?? ''), greaterThanOrEqualTo(12));
                  expect(
                    resumed,
                    containsAllInOrder([
                      '--settings',
                      '$hooks/claude-settings.json',
                      '--plugin-dir',
                      '$hooks/plugin',
                      '--resume',
                      's83-old',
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
