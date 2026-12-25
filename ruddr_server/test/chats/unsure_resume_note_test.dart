import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../agents/support/pull_world.dart' show claudeScreen;
import '../hc/support/unsure_answers.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

/// Auto resume's "Continue where you stopped." with no sure answer of hc's
/// (S750), as on a slow disk: it's on its way until its agent shows it, and
/// goes in again only once its agent shows it isn't there.
void main() {
  withServerpod('A resume hc may have typed', (builder, _) {
    /// [world]'s Claude agent of [session], its box empty, whose turn ended
    /// on a lost connection at 17:00, its try to come at 17:01 (mechanics
    /// only).
    Future<({String agentId, int chatId, String path})> stoppedAt1700(
      ResumeWorld world,
      String session,
    ) async {
      final agent = await world.idleAgent(session);
      world.chats.terminals.screens[agent.agentId] = claudeScreen('');
      await world.writes(agent.path, [
        claudeApiError(
          'e1',
          'API Error: Connection refused',
          DateTime.utc(2026, 11, 20, 17),
          error: 'server_error',
          apiError: 'connection_failed',
        ),
      ]);
      await world.status(agent.agentId, 'error');
      await until(
        () => world.interruptionOf(agent.chatId) != null,
        what: 'its interruption',
      );
      return agent;
    }

    group(
      'Given a Claude agent whose turn ended on a lost connection at 17:00, its box empty,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late List<String> typed;

        setUp(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            settleAfter: const Duration(hours: 3),
          );
          agent = await stoppedAt1700(world, 's750-resumed');
          typed = typedBy(world.chats.terminals);
        });

        test(
          'when its try comes at 17:01, which hc types and can\'t tell of, and its resumed turn ends with its words, '
          'then it went in once, and its row tells no interruption.',
          () async {
            nextUnsure(world.chats.core, typing, does: true);
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
            await until(() => typed.isNotEmpty, what: 'its resume typed');
            await world.status(agent.agentId, 'working');
            await world.writes(agent.path, [
              claudePrompt(
                'p1',
                resumeNote,
                DateTime.utc(2026, 11, 20, 17, 1, 1),
              ),
              claudeReply(
                'r1',
                'second',
                DateTime.utc(2026, 11, 20, 17, 1, 5),
                tokens: 2000,
              ),
              claudeTurnEnd('end', DateTime.utc(2026, 11, 20, 17, 1, 6)),
            ]);
            await world.status(agent.agentId, 'idle');
            await until(
              () => world.interruptionOf(agent.chatId) == null,
              what: 'its interruption over',
            );

            expect(typed, [resumeNote]);
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn ended on a lost connection at 17:00, its box empty, on a server that looks after 200 ms for what hc can\'t tell of,',
      () {
        late ResumeWorld world;
        late List<String> typed;

        setUp(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            settleAfter: const Duration(milliseconds: 200),
          );
          await stoppedAt1700(world, 's750-not-resumed');
          typed = typedBy(world.chats.terminals);
        });

        test(
          'when its try comes at 17:01, which hc can\'t tell of and never typed, '
          'then it goes in, once.',
          () async {
            nextUnsure(world.chats.core, typing, does: false);
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
            await until(() => typed.isNotEmpty, what: 'its resume typed');

            expect(typed, [resumeNote]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
