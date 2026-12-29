import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudeTurnEnd;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// A chat's row says that it moves to another agent, from the message that
/// moves it until that agent is in (A525), so that the app says what waits
/// there waits for the next one, whatever else the row goes through.
void main() {
  withServerpod(
    'The row of a chat that moves to another agent',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      group(
        'Given Claude at work in a chat on session "a525-row", and Codex picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUp(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            claude = await claudeIn(
              world,
              session: 'a525-row',
              state: 'working',
            );
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(agentKind: AgentKind.codex),
            );
          });

          test(
            'when nothing is sent, then its row says that it stays.',
            () {
              expect(world.list.rowOf(claude.chatId)!.handsOver, isFalse);
            },
          );

          test(
            'when your message "After this." goes, then its row says that it moves, Claude still at work in it.',
            () async {
              await world.agents.sendToChat(claude.chatId, 'After this.');
              await until(
                () => world.list.rowOf(claude.chatId)!.handsOver ?? false,
                what: 'its row saying that it moves',
              );

              final row = world.list.rowOf(claude.chatId)!;
              expect(
                [row.agentId, row.agentKind],
                [claude.id, AgentKind.claude],
              );
            },
          );

          test(
            'when your message "After this." goes and you cancel it, then its row says that it stays.',
            () async {
              await world.agents.sendToChat(claude.chatId, 'After this.');
              await until(
                () => world.list.rowOf(claude.chatId)!.handsOver ?? false,
                what: 'its row saying that it moves',
              );
              await world.agents.cancelHeld(
                claude.chatId,
                world.agents.heldOf(claude.chatId).single.id,
              );

              expect(world.list.rowOf(claude.chatId)!.handsOver, isFalse);
            },
          );

          group(
            'when your message "After this." goes, Claude ends its turn, and Codex comes in and is typed it,',
            () {
              late List<ChatListRow> told;

              setUp(() async {
                told = [];
                final heard = world.list.changes.listen((event) {
                  if (event.row case final row?
                      when row.chatId == claude.chatId) {
                    told.add(row);
                  }
                });
                addTearDown(heard.cancel);
                await world.agents.sendToChat(claude.chatId, 'After this.');
                await until(
                  () => world.agents.heldOf(claude.chatId).isNotEmpty,
                  what: 'your message held',
                );
                await appendLines(transcriptOf(world, claude), [
                  claudeTurnEnd('end-a525-row', DateTime.now().toUtc()),
                ]);
                await world.status(claude.id, 'idle');
                final codex = await movedAgentIn(
                  world,
                  claude.chatId,
                  left: claude,
                  session: 'a525-row-codex',
                  path: await newTranscript('a525-row-codex'),
                );
                await until(
                  () => world.typedInto(codex.id).isNotEmpty,
                  what: 'Codex\'s first message',
                );
                await until(
                  () => !(told.last.handsOver ?? true),
                  what: 'its row saying that it stays',
                );
              });

              test(
                'then its row says once that it moves, and once that it stays.',
                () {
                  final said = <bool?>[];
                  for (final row in told) {
                    if (said.isEmpty || said.last != row.handsOver) {
                      said.add(row.handsOver);
                    }
                  }

                  expect(said, [true, false]);
                },
              );

              test(
                'then its row says that it moves while it has no agent, Codex picked for it no more.',
                () {
                  final between = [
                    for (final row in told)
                      if (row.agentId == null && row.nextAgent == null)
                        row.handsOver,
                  ];

                  expect(between, isNotEmpty);
                  expect(between, everyElement(isTrue));
                },
              );
            },
          );
        },
      );
    },
  );
}
