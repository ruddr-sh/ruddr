import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

/// A chat started fresh, on its first turn as the server restarts (S674): the
/// start reads its transcripts back to their newest turn's end, which is the
/// session's before, and that one ends nothing of this one's.
void main() {
  withServerpod(
    'A chat started fresh across a restart',
    (builder, _) {
      group(
        'Given a chat whose first session answered "Read.", started fresh and at work on "Fix the parser", its first message there, '
        'and the server stopped,',
        () {
          final start = DateTime.utc(2026, 11, 26, 17);
          late FakeClock clock;
          late ResumeWorld before;
          late AgentView agent;

          setUpAll(() async {
            clock = FakeClock(start);
            before = await ResumeWorld.start(builder, clock: clock);
            final first = await before.idleAgent('fresh-restart-first');
            await before.writes(first.path, [
              claudePrompt('p0', 'Read the docs', start),
              claudeReply('r0', 'Read.', start, tokens: 9000),
              claudeTurnEnd('e0', start),
            ]);
            await before.readThrough(first.chatId, first.path);
            agent = await before.chats.agents.startFresh(first.chatId);
            final path = await before.chats.recordFor(
              agent,
              const [],
              session: 'fresh-restart-second',
            );
            await before.status(agent.id, 'idle');
            clock.moveTo(start.add(const Duration(minutes: 5)));
            await before.chats.agents.sendToChat(
              agent.chatId,
              'Fix the parser',
            );
            await before.status(agent.id, 'working');
            await before.writes(path, [
              claudePrompt('p1', 'Fix the parser', clock.now()),
            ]);
            await before.chats.agents.until(
              agent.chatId,
              (record) => record.atWork,
              timeout: hangAfter,
            );
            await before.close();
          });

          group(
            'when the server starts again and has read its transcripts back to that answer\'s end,',
            () {
              late bool atWork;

              setUpAll(() async {
                final after = await ResumeWorld.start(
                  builder,
                  clock: clock,
                  core: before.chats.core,
                  terminals: before.chats.terminals,
                );
                // The first session's end, the newest its transcripts tell.
                await after.chats.agents.until(
                  agent.chatId,
                  (record) => record.liveTerminal?.endedAt == start,
                  timeout: hangAfter,
                );
                atWork = after.chats.agents.atWorkOf(agent.chatId);
              });

              test('then the chat is at work.', () {
                expect(atWork, isTrue);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
