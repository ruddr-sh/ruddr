import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A review opened with `ruddr review open`, its notes on lines and their
/// replies, in the CLI's skill with its allow rule (S115; review.md, Built
/// in Ruddr): they reach the Claude chats already running through launch
/// 21 (SPEC §8.6).
void main() {
  withServerpod(
    'A review\'s calls reach running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 20 by a server whose hooks are the real ones, reporting session "s115-old", its turn ended,',
        () {
          final hooks = '${Directory.current.path}/hooks';
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(builder, hooksDirectory: hooks);
            old = await claudeIn(before, session: 's115-old', state: 'done');
            asLaunchedUnder(before, old, 20);
            await before.close();
          });

          group('when the server starts with launch 21 or a later one,', () {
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
              await until(
                () =>
                    after.resumedAgentOf(old) != null &&
                    after.chatOf(old.chatId).hcAddress ==
                        after.resumedAgentOf(old)!.id,
              );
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
                {'permissions': {'allow': final List<Object?> allow}} => allow,
                _ => null,
              };
            });

            test(
              'then its agent comes back on its session with the settings and plugins of launch 21 or later.',
              () {
                expect(int.parse(launch ?? ''), greaterThanOrEqualTo(21));
                expect(
                  resumed,
                  containsAllInOrder([
                    '--settings',
                    '$hooks/claude-settings.json',
                    '--plugin-dir',
                    '$hooks/plugin',
                    '--resume',
                    's115-old',
                  ]),
                );
              },
            );

            test(
              'then the skill it comes back with teaches a review\'s open, with a PR\'s URL or none.',
              () {
                expect(
                  [
                    skill.contains('`ruddr review open` opens'),
                    skill.contains('`ruddr review open <PR URL>`'),
                  ],
                  [true, true],
                );
              },
            );

            test(
              'then that skill shows the watch line a note on a review\'s lines comes as.',
              () {
                expect(
                  skill,
                  contains(
                    '`review-picker page note n3 on lib/picker.dart:58-60 at 74271bd · “…”`',
                  ),
                );
              },
            );

            test(
              'then its settings let it run the review calls with no prompt.',
              () {
                expect(allowed, contains('Bash(ruddr review:*)'));
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
