import 'dart:io';

import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show isSkillsNote, skillsNote;
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// Where Ruddr's plugin keeps its rules in a chat's folder of rules.
const _rules = '.agents/plugins/ruddr/rules/AGENTS.md';

/// Where Ruddr's plugin names itself in a chat's folder of rules.
const _plugin = '.agents/plugins/ruddr/plugin.json';

/// An Antigravity chat's folder of rules (S337) lives with its chat: it
/// holds Ruddr's plugin alone, written whole at each write, and is written
/// again for each running agent as the server starts, as the skills may
/// have changed while it was away; it goes with a chat that never came in.
/// A note of its skills or role saved to be typed, from before it, goes.
void main() {
  withServerpod(
    'An Antigravity chat\'s folder of rules',
    (sessionBuilder, _) {
      group(
        'Given an Antigravity chat you talk to, at work, on a server whose skills are "## ruddr: Run your team." and "## quiet: Work quietly.", which stops while its agent runs,',
        () {
          late ChatWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await ChatWorld.start(
              sessionBuilder,
              taughtSkills: const TaughtSkills(
                ruddr: '## ruddr: Run your team.',
                quiet: '## quiet: Work quietly.',
              ),
            );
            agent = await before.launch(kind: AgentKind.antigravity);
            await before.report(agent.id, 'working');
            await before.close();
          });

          group(
            'when the server starts again on the same hc, its skills now "## ruddr: Work through Ruddr." and "## quiet: Work quietly.", set before its chats load, as the server sets them,',
            () {
              late ChatWorld after;

              setUpAll(() async {
                after = await ChatWorld.start(
                  sessionBuilder,
                  core: before.core,
                  terminals: before.terminals,
                  rulesFolders: before.agents.rulesFolders,
                  taughtSkills: const TaughtSkills(
                    ruddr: '## ruddr: Work through Ruddr.',
                    quiet: '## quiet: Work quietly.',
                  ),
                );
                await after.agents.ready;
              });

              test(
                'then the agent running on still holds its terminal, its rules the new skills, by the time the server\'s state is whole.',
                () {
                  expect(
                    [
                      after.agents.agentOf(agent.chatId)?.id,
                      after.rulesOf(agent.chatId)[_rules],
                    ],
                    [
                      agent.id,
                      '## ruddr: Work through Ruddr.\n'
                          '\n'
                          '## quiet: Work quietly.\n',
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group('Given a server whose hc refuses to start a terminal,', () {
        late ChatWorld world;

        setUp(() async {
          world = await ChatWorld.start(sessionBuilder);
          world.terminals.refuseRun = 'spawn_failed';
        });

        test(
          'when you start an Antigravity chat, its folder of rules written for its launch, '
          'then the folder goes with the chat that never came in.',
          () async {
            Object? failure;
            try {
              await world.launch(kind: AgentKind.antigravity);
            } on Object catch (error) {
              failure = error;
            }
            final run = world.core.calls.lastWhere(
              (call) => call.$1 == 'terminal.run',
            );
            final chatId = int.parse(
              (run.$2['labels']! as Map)['ruddr.chat']! as String,
            );

            expect(
              [
                failure is AgentException,
                (run.$2['argv']! as List).contains(world.rulesFolderOf(chatId)),
                world.agents.chat(chatId),
                Directory(world.rulesFolderOf(chatId)).existsSync(),
              ],
              [true, true, null, false],
            );
          },
        );
      });

      group(
        'Given a running Antigravity chat whose folder of rules holds, beside Ruddr\'s plugin, a note its agent wrote and a part file a write cut short left,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await ChatWorld.start(
              sessionBuilder,
              taughtSkills: const TaughtSkills(
                ruddr: '## ruddr: Run your team.',
                quiet: '## quiet: Work quietly.',
              ),
            );
            agent = await world.launch(kind: AgentKind.antigravity);
            await world.report(agent.id, 'working');
            final folder = world.rulesFolderOf(agent.chatId);
            await File('$folder/notes.md').writeAsString('Remember this.');
            await File('$folder/$_rules.part').writeAsString('## ruddr: Run');
          });

          group(
            'when the server\'s skills become "## ruddr: Work through Ruddr." and "## quiet: Work quietly.",',
            () {
              setUpAll(() async {
                world.agents.taughtSkills = const TaughtSkills(
                  ruddr: '## ruddr: Work through Ruddr.',
                  quiet: '## quiet: Work quietly.',
                );
                final folder = world.rulesFolderOf(agent.chatId);
                await until(
                  () =>
                      !File('$folder/notes.md').existsSync() &&
                      !File('$folder/$_rules.part').existsSync(),
                  what: 'its rules written again',
                );
              });

              test(
                'then the folder holds Ruddr\'s plugin alone, its rules the new skills.',
                () {
                  final files = world.rulesOf(agent.chatId);

                  expect(
                    [files.keys.toSet(), files[_rules]],
                    [
                      {_plugin, _rules},
                      '## ruddr: Work through Ruddr.\n'
                          '\n'
                          '## quiet: Work quietly.\n',
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given an Antigravity chat from before its folder of rules, at rest, Ruddr\'s skills "## ruddr: Use the first skill." its first message, saved as typed, as an earlier server left it as it stopped,',
        () {
          late ChatWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await ChatWorld.start(sessionBuilder);
            agent = await before.launch(kind: AgentKind.antigravity);
            await before.report(agent.id, 'done');
            await before.close();
            final now = DateTime.now().toUtc();
            await HeldMessage.db.insertRow(
              sessionBuilder.build(),
              HeldMessage(
                chatId: agent.chatId,
                text: skillsNote('## ruddr: Use the first skill.'),
                at: now.subtract(const Duration(seconds: 1)),
                seq: 0,
                sentAt: now.subtract(const Duration(milliseconds: 500)),
                state: HeldState.typed,
              ),
            );
          });

          group(
            'when the server starts again, and you pause the chat, resume it and send it "Check the parser.", its agent ready,',
            () {
              late ChatWorld after;
              late AgentView resumed;
              late List<(String, HeldState)> held;

              setUpAll(() async {
                after = await ChatWorld.start(
                  sessionBuilder,
                  core: before.core,
                  terminals: before.terminals,
                );
                await after.agents.ready;
                await after.pause(
                  agent.chatId,
                  session: 'c0ffee00-0000-4000-8000-000000000340',
                );
                resumed = await after.agents.resume(agent.chatId);
                await after.agents.sendToChat(
                  agent.chatId,
                  'Check the parser.',
                );
                await after.report(resumed.id, 'idle');
                await until(
                  () => after.typedInto(resumed.id).isNotEmpty,
                  what: 'its resumed agent typed into',
                );
                held = await heldOnDisk(sessionBuilder, agent.chatId);
              });

              test('then your message is all that is typed into it.', () {
                expect(after.typedInto(resumed.id), ['Check the parser.']);
              });

              test('then the saved note of its skills is gone.', () {
                expect(
                  held.where((message) => isSkillsNote(message.$1)),
                  isEmpty,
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
