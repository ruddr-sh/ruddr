import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// An answer that ends in a choice is its decision, the turn ending with
/// `·` alone (quiet/p1 A), in the quiet skill and the CLI's: it reaches the
/// Claude chats already running through launch 14 (L108, SPEC §8.6).
void main() {
  withServerpod(
    'An answer that ends in a choice as its decision reaches running agents',
    (builder, _) {
      group(
        'Given a chat\'s own Claude launched under launch 13 by a server whose hooks are the real ones, reporting session "l108-old", its turn ended,',
        () {
          final hooks = '${Directory.current.path}/hooks';
          late PauseWorld before;
          late AgentView old;

          setUpAll(() async {
            before = await PauseWorld.start(builder, hooksDirectory: hooks);
            old = await claudeIn(before, session: 'l108-old', state: 'done');
            asLaunchedUnder(before, old, 13);
            await before.close();
          });

          group('when the server starts with launch 14 or a later one,', () {
            late List<String> resumed;
            late String? launch;
            late String quietSkill;
            late String ruddrSkill;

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
              final plugins = [
                for (var i = 0; i < resumed.length - 1; i++)
                  if (resumed[i] == '--plugin-dir') resumed[i + 1],
              ];
              ruddrSkill = await File(
                '${plugins.first}/skills/ruddr/SKILL.md',
              ).readAsString();
              quietSkill = await File(
                '${plugins.last}/skills/quiet/SKILL.md',
              ).readAsString();
            });

            test(
              'then its agent comes back on its session with the settings and plugins of launch 14 or later.',
              () {
                expect(int.parse(launch ?? ''), greaterThanOrEqualTo(14));
                expect(
                  resumed,
                  containsAllInOrder([
                    '--settings',
                    '$hooks/claude-settings.json',
                    '--plugin-dir',
                    '$hooks/plugin',
                    '--plugin-dir',
                    '$hooks/quiet',
                    '--resume',
                    'l108-old',
                  ]),
                );
              },
            );

            test(
              'then the quiet skill it comes back with makes an answer that ends in a choice its decision, the turn ending with `·` alone.',
              () {
                expect(
                  quietSkill.contains(
                    '- When your answer ends in a choice, the decision is the '
                    'answer: its context holds the why, the numbers and the '
                    'options. End your turn with `·` alone, its code unsaid.',
                  ),
                  isTrue,
                );
              },
            );

            test(
              'then the CLI\'s skill it comes back with makes an answer that ends in a choice its decision, the turn ending with `·` alone.',
              () {
                expect(
                  ruddrSkill.contains(
                    '- When your answer ends in a choice, the decision is the '
                    'answer: its context holds the why, the\n'
                    '  numbers and the options. End your turn with `·` alone, '
                    'its code unsaid.',
                  ),
                  isTrue,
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
