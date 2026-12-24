import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/call_world.dart';

/// What comes to wait on you calls, and shows as new, on a computer whose
/// clock steps back (S674): a turn's end past what it answers, however it's
/// dated.
void main() {
  withServerpod(
    'Calls on a clock that steps back',
    (sessionBuilder, _) {
      test(
        'Given a working coordinator in "app" that opened a decision it waits for, '
        'when its turn ends, dated 2.4 s before it opened it, '
        'then one decision call is made.',
        () async {
          final world = await CallWorld.start(sessionBuilder, typesNotes: true);
          final caller = await world.decisions.coordinatorOf('app');
          await world.transcriptOf(caller.agent);
          await world.statusOf(caller.agent, 'working');
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Where does the window go?\n## A. Beside the chat',
          );
          final opened = (await world.decisions.rowsOf(
            caller,
          )).single.openedAt!;

          await world.endTurnOf(
            caller.agent,
            at: opened.toUtc().subtract(const Duration(milliseconds: 2400)),
          );

          expect(
            [for (final call in await world.made()) call.type],
            [CallType.decision],
          );
        },
      );

      test(
        'Given a working chat on a server that has just begun to make calls, '
        'when its turn answers you, dated 2.4 s before the calls began, '
        'then one call for its answer is made.',
        () async {
          final world = await CallWorld.start(sessionBuilder);
          final agent = await world.launch();
          final transcript = await world.transcriptOf(agent);
          final began = (await CallSince.db.findFirstRow(
            sessionBuilder.build(),
          ))!.at.toUtc();
          final at = began.subtract(const Duration(milliseconds: 2400));

          await world.write(agent, transcript, [
            claudePrompt('u1', 'Fix the parser', at),
            claudeReply('r1', 'Fixed.', at, tokens: 3000),
            claudeTurnEnd('e1', at),
          ], end: at);

          expect(
            [for (final call in await world.made()) call.type],
            [CallType.finished],
          );
        },
      );

      group(
        'Given a chat you looked at after its turn answered you,',
        () {
          late CallWorld world;
          late AgentView agent;
          late ChatListRow seen;

          setUp(() async {
            world = await CallWorld.start(sessionBuilder);
            agent = await world.launch();
            final transcript = await world.transcriptOf(agent);
            final at = DateTime.now().toUtc();
            await world.write(agent, transcript, [
              claudePrompt('u1', 'Fix the parser', at),
              claudeReply('r1', 'Fixed.', at, tokens: 3000),
              claudeTurnEnd('e1', at),
            ], end: at);
            await world.made();
            await world.chats.agents.seen(agent.chatId);
            seen = world.chats.list.rowOf(agent.chatId)!;
          });

          test(
            'when its next turn answers you, dated 2.4 s before you looked, '
            'then its event for you is after your look.',
            () async {
              final at = seen.seenAt!.toUtc().subtract(
                const Duration(milliseconds: 2400),
              );
              await world.write(
                agent,
                await world.transcriptOf(agent),
                [
                  claudePrompt('u2', 'And the docs', at),
                  claudeReply('r2', 'Updated.', at, tokens: 3000),
                  claudeTurnEnd('e2', at),
                ],
                end: at,
              );
              await world.made();

              final row = world.chats.list.rowOf(agent.chatId)!;

              expect(row.forYouAt!.isAfter(seen.seenAt!), isTrue);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
