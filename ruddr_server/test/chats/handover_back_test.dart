import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// Each agent a chat had keeps its session (S650, item 5; handover/p2 A):
/// there and back, and there and back again, each going back resumes the
/// session that agent left, told of the agents that had the chat since.
void main() {
  withServerpod(
    'A chat goes back to an agent it had, twice',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      group(
        'Given a chat moved from Claude on session "s650-t1a" to Codex on "s650-t1b", and back to Claude, with Codex picked again,',
        () {
          late PauseWorld world;
          late AgentView claudeBack;
          late String claudeFile;
          late String codexFile;
          late int chatId;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            final claude = await claudeIn(
              world,
              session: 's650-t1a',
              state: 'idle',
            );
            chatId = claude.chatId;
            claudeFile = transcriptOf(world, claude);
            codexFile = await newTranscript('s650-t1b');
            final codex = await moveTo(
              world,
              chatId,
              left: claude,
              kind: AgentKind.codex,
              message: 'First.',
              session: 's650-t1b',
              path: codexFile,
            );
            claudeBack = await moveTo(
              world,
              chatId,
              left: codex,
              kind: AgentKind.claude,
              message: 'Second.',
              session: 's650-t1a',
              path: claudeFile,
            );
            await world.agents.pickAgent(
              chatId,
              NextAgent(agentKind: AgentKind.codex),
            );
          });

          group('when your message "Third." goes,', () {
            late AgentView codexBack;

            setUpAll(() async {
              await world.agents.sendToChat(chatId, 'Third.');
              codexBack = await movedAgentIn(
                world,
                chatId,
                left: claudeBack,
                session: 's650-t1b',
                path: codexFile,
              );
              await until(
                () => world.typedInto(codexBack.id).isNotEmpty,
                what: 'Codex\'s first message',
              );
            });

            test(
              'then Codex resumes session "s650-t1b", typed the note of getting the chat back from Claude, naming Claude\'s transcript, with your message at its end.',
              () {
                expect(
                  [world.runsOf(chatId).last, world.typedInto(codexBack.id)],
                  [
                    allOf(contains('codex'), contains('s650-t1b')),
                    [
                      allOf(
                        startsWith('You have this chat back from Claude'),
                        contains(
                          'Claude\'s own transcript, with every command\'s '
                          'output:\n  $claudeFile  1 KB\n',
                        ),
                        endsWith('\n\nThird.'),
                      ),
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a chat moved from Claude on session "s650-t2a" to Codex on "s650-t2b", back to Claude, and to Codex again, with Claude picked again,',
        () {
          late PauseWorld world;
          late AgentView codexAgain;
          late String claudeFile;
          late String codexFile;
          late int chatId;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            final claude = await claudeIn(
              world,
              session: 's650-t2a',
              state: 'idle',
            );
            chatId = claude.chatId;
            claudeFile = transcriptOf(world, claude);
            codexFile = await newTranscript('s650-t2b');
            final codex = await moveTo(
              world,
              chatId,
              left: claude,
              kind: AgentKind.codex,
              message: 'First.',
              session: 's650-t2b',
              path: codexFile,
            );
            final claudeBack = await moveTo(
              world,
              chatId,
              left: codex,
              kind: AgentKind.claude,
              message: 'Second.',
              session: 's650-t2a',
              path: claudeFile,
            );
            codexAgain = await moveTo(
              world,
              chatId,
              left: claudeBack,
              kind: AgentKind.codex,
              message: 'Third.',
              session: 's650-t2b',
              path: codexFile,
            );
            await world.agents.pickAgent(
              chatId,
              NextAgent(agentKind: AgentKind.claude),
            );
          });

          group('when your message "Fourth." goes,', () {
            late AgentView claudeAgain;
            late ChatPage page;

            setUpAll(() async {
              await world.agents.sendToChat(chatId, 'Fourth.');
              claudeAgain = await movedAgentIn(
                world,
                chatId,
                left: codexAgain,
                session: 's650-t2a',
                path: claudeFile,
              );
              await until(
                () => world.typedInto(claudeAgain.id).isNotEmpty,
                what: 'Claude\'s first message',
              );
              page = await world.streams.page(chatId);
            });

            test(
              'then Claude resumes session "s650-t2a", typed the note of getting the chat back from Codex, naming Codex\'s transcript, with your message at its end.',
              () {
                expect(
                  [world.runsOf(chatId).last, world.typedInto(claudeAgain.id)],
                  [
                    containsAllInOrder(['--resume', 's650-t2a']),
                    [
                      allOf(
                        startsWith('You have this chat back from Codex'),
                        contains(
                          'Codex\'s own transcript, with every command\'s '
                          'output:\n  $codexFile  1 KB\n',
                        ),
                        // Each blank line typed into Claude holds a
                        // zero-width space (S369).
                        endsWith('\n\u200b\nFourth.'),
                      ),
                    ],
                  ],
                );
              },
            );

            test(
              'then its chat shows the four lines of its moves, in order.',
              () {
                expect(
                  [
                    for (final item in page.items)
                      if (item.agentSwitch case final line?)
                        '${line.from.name} → ${line.to.name}',
                  ],
                  [
                    'claude → codex',
                    'codex → claude',
                    'claude → codex',
                    'codex → claude',
                  ],
                );
              },
            );
          });
        },
      );
    },
  );
}
