import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/held_reads.dart';
import 'support/call_world.dart';

/// What an agent asks in its new session calls you once its turn there ends,
/// though the chat's tail was on the session before it as it asked, and as
/// the end was read (S725).
void main() {
  withServerpod(
    'Calls across a switch of a chat\'s session',
    (sessionBuilder, _) {
      group(
        'Given a coordinator in "app" that a `/clear` moved to the transcript "next", its tail slow to leave the one before, and a decision it waits for, opened in "next",',
        () {
          late HeldTranscript held;
          late CallWorld world;
          late String agentId;
          late int chatId;
          late int decisionId;
          late String next;
          late DateTime began;

          setUpAll(() async {
            final old = '${(await scratchFolder()).path}/old.jsonl';
            next = '$old.next';
            held = HeldTranscript(old);
            world = await held.run(
              () => CallWorld.start(sessionBuilder, typesNotes: true),
            );
            addTearDown(held.release);
            final caller = await world.decisions.coordinatorOf('app');
            agentId = caller.agent.id;
            chatId = caller.chatId;
            final before = DateTime.now().toUtc().subtract(
              const Duration(hours: 1),
            );
            await writeLines(old, [
              claudePrompt('u1', 'Plan the window.', before),
              claudeReply('r1', 'Planned.', before, tokens: 3000),
              claudeTurnEnd('e1', before),
            ]);
            await world.chats.labelSession(
              caller.agent.id,
              sessionId: 'old-$chatId',
              path: old,
            );
            await rowRead(
              world.chats.list,
              chatId,
              (row) => row.lastTurnEndedAt != null,
              what: 'the end of its turn in "old"',
            );
            await world.statusOf(caller.agent, 'working');
            began = before.add(const Duration(minutes: 30));
            await writeLines(next, [
              claudePrompt('u2', 'Where does it go?', began),
            ]);
            held.holdLeaving();
            await world.chats.labelSession(
              caller.agent.id,
              sessionId: 'next-$chatId',
              path: next,
              source: 'clear',
              at: 1794034800000,
            );
            await untilDone(held.held, 'its tail leaving "old"');
            await world.decisions.decisions.open(
              caller.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Where does the window go?\n## A. Beside the chat',
            );
            decisionId = (await world.decisions.rowsOf(caller)).single.id!;
          });

          group(
            'when its turn there ends while hc is away, its row reads that end as hc comes back, and its tail moves there after,',
            () {
              late List<Call> made;

              setUpAll(() async {
                await world.chats.core.down();
                await until(
                  () => !world.chats.agents.gateway.connected,
                  what: 'hc gone',
                );
                final end = DateTime.now().toUtc();
                await appendLines(next, [
                  claudeReply('r2', 'I asked you.', end, tokens: 3000),
                  claudeTurnEnd('e2', end),
                ]);
                world.chats.terminals.records[agentId]!
                  ..['status'] = {'state': 'idle'}
                  ..['status_ms'] = end.millisecondsSinceEpoch;
                await world.chats.core.restart(
                  seq: 0,
                  terminals: world.chats.terminals.records.values.toList(),
                );
                // That read tells when "next" began last.
                await rowRead(
                  world.chats.list,
                  chatId,
                  (row) => row.sessionSince == began,
                  what: 'its row to read "next"',
                );
                held.release();
                await until(
                  () => world.chats.transcripts.placeOf(chatId)?.path == next,
                  what: 'its tail on "next"',
                );
                made = await world.made();
              });

              test('then the decision calls you once.', () {
                expect(
                  [
                    for (final call in made)
                      if (call.decisionId == decisionId) call.type,
                  ],
                  [CallType.decision],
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
