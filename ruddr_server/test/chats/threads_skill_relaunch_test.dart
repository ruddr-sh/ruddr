import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A chat's threads, their tag and `ruddr thread`, in the CLI's skill with
/// their allow rule (threads.md): they reach the Claude chats already
/// running through launch 16 (S94, SPEC §8.6).
void main() {
  withServerpod(
    'A chat\'s threads reach running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 15 by a server whose hooks are the real ones, reporting session "s94-old", its turn ended,',
        () {
          final hooks = '${Directory.current.path}/hooks';
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(builder, hooksDirectory: hooks);
            old = await claudeIn(before, session: 's94-old', state: 'done');
            asLaunchedUnder(before, old, 15);
            await before.close();
          });

          group(
            'when the server starts with launch 16 or a later one, and you send it "Go on.",',
            () {
              late List<String> resumed;
              late String? launch;
              late String skill;
              late Object? allowed;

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
                'then its agent comes back on its session with the settings and plugins of launch 16 or later.',
                () {
                  expect(int.parse(launch ?? ''), greaterThanOrEqualTo(16));
                  expect(
                    resumed,
                    containsAllInOrder([
                      '--settings',
                      '$hooks/claude-settings.json',
                      '--plugin-dir',
                      '$hooks/plugin',
                      '--resume',
                      's94-old',
                    ]),
                  );
                },
              );

              test(
                'then the skill it comes back with teaches a thread\'s reply.',
                () {
                  expect(
                    {
                      for (final call in RegExp(
                        r'`ruddr thread ([a-z]+)',
                      ).allMatches(skill))
                        call[1],
                    },
                    {'reply'},
                  );
                },
              );

              test(
                'then that skill shows the tag a thread\'s message comes with.',
                () {
                  expect(
                    skill,
                    contains('`[thread t4 · <topic>] <their words>`'),
                  );
                },
              );

              test(
                'then its settings let it run the thread calls with no prompt.',
                () {
                  expect(allowed, contains('Bash(ruddr thread:*)'));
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
