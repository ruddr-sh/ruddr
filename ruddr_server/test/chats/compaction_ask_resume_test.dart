import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

/// An agent's own compaction (S165) waits for its turn's end, and a turn
/// that fails on a lost connection is taken up by its automatic resume
/// (docs/features/agents.md, Auto resume): the resume goes ahead of the
/// compaction and of what waits behind it, and the compaction then waits
/// for the resumed turn's end.
void main() {
  withServerpod(
    'An agent compacting itself as its turn fails',
    (builder, _) {
      /// Ends [agent]'s turn at [at] in an API error whose kind is
      /// [apiError], as Claude writes it, and has hc tell it error
      /// (mechanics only).
      Future<void> failsAt(
        ResumeWorld world,
        ({String agentId, int chatId, String path}) agent,
        DateTime at, {
        required String apiError,
      }) async {
        await world.writes(agent.path, [
          claudeApiError(
            'e1',
            'API Error: Connection refused',
            at,
            error: 'server_error',
            apiError: apiError,
          ),
        ]);
        await world.status(agent.agentId, 'error');
      }

      group('Given a working Claude agent, the clock at 17:00,', () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUp(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          world.resume.compactor.start();
          addTearDown(world.resume.compactor.close);
          agent = await world.idleAgent('s165-failure');
          await world.status(agent.agentId, 'working');
        });

        group(
          'when its coordinator compacts it with the focus "Keep the pending review.", its turn fails at 17:00 on a lost connection, its retry is timed for 17:01, and the clock reaches 17:01,',
          () {
            late List<String> typed;

            setUp(() async {
              await world.resume.compactor.compactMember(
                agent.chatId,
                focus: 'Keep the pending review.',
              );
              await failsAt(
                world,
                agent,
                DateTime.utc(2026, 11, 20, 17),
                apiError: 'connection_failed',
              );
              await until(
                () =>
                    world.interruptionOf(agent.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 11, 20, 17, 1),
              );
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
              // Its close waits for the try the clock just started.
              await world.resume.close();
              typed = world.typedInto(agent.agentId);
            });

            test(
              'then its automatic resume goes in, and the compaction waits for that turn.',
              () {
                expect(typed, [resumeNote]);
              },
            );
          },
        );

        group(
          'when its coordinator compacts it, another agent then sends it "Mail.", its turn fails at 17:00 on a lost connection, its retry is timed for 17:01, and the clock reaches 17:01,',
          () {
            late List<String> typed;

            setUp(() async {
              final other = await world.idleAgent('s165-other');
              await world.resume.compactor.compactMember(agent.chatId);
              await world.chats.agents.sendToChat(
                agent.chatId,
                'Mail.',
                caller: other.agentId,
              );
              await failsAt(
                world,
                agent,
                DateTime.utc(2026, 11, 20, 17),
                apiError: 'connection_failed',
              );
              await until(
                () =>
                    world.interruptionOf(agent.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 11, 20, 17, 1),
              );
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
              await world.resume.close();
              typed = world.typedInto(agent.agentId);
            });

            test(
              'then its automatic resume goes in ahead of the mail, which waits behind the compaction.',
              () {
                expect(typed, [resumeNote]);
              },
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
