import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudePrompt;
import 'support/pause_world.dart';

/// Each transcript line lets one held message go, in the order they were
/// typed (SPEC §21): a line read again, by a settle or after a restart,
/// lets none go.
void main() {
  withServerpod('A transcript line read again', (builder, _) {
    /// Pauses a Claude chat in [world] to resume [session], sends it "Same"
    /// twice, and makes its resumed agent ready, both typed in; then its
    /// transcript records "Same" once, which lets the first go. Returns its
    /// resumed agent.
    Future<AgentView> sameTwiceRecordedOnce(
      PauseWorld world,
      String session,
    ) async {
      final (paused, path) = await world.pausedChat(session);
      await world.agents.sendToChat(paused.chatId, 'Same');
      await world.agents.sendToChat(paused.chatId, 'Same');
      final resumed = await world.readyResumed(paused);
      await untilHeld(builder, paused.chatId, [
        ('Same', HeldState.typed),
        ('Same', HeldState.typed),
      ]);
      await world.labelSession(
        resumed.id,
        sessionId: session,
        path: path,
        source: 'resume',
      );
      await world.untilTailReads(paused.chatId, path);
      await appendLines(path, [
        claudePrompt('only-first', 'Same', DateTime.now().toUtc()),
      ]);
      await untilHeld(builder, paused.chatId, [('Same', HeldState.typed)]);
      return resumed;
    }

    group(
      'Given two typed messages "Same", the transcript recording the first only,',
      () {
        late PauseWorld world;
        late AgentView resumed;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          resumed = await sameTwiceRecordedOnce(world, 'lm-again');
        });

        test(
          'when its newest page is read again, as a settle reads it, '
          'then the second still waits for its own line.',
          () async {
            await world.agents.readHeldBack(
              resumed.chatId,
              after: TranscriptPlace.start,
            );

            expect(
              [
                for (final item in world.agents.heldOf(resumed.chatId))
                  item.text,
              ],
              ['Same'],
            );
          },
        );
      },
    );

    group(
      'Given two typed messages "Same", the transcript recording the first only, and the server started again,',
      () {
        late PauseWorld after;
        late AgentView resumed;

        setUpAll(() async {
          final before = await PauseWorld.start(builder);
          resumed = await sameTwiceRecordedOnce(before, 'lm-restart');
          await before.close();
          after = await PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
          );
        });

        test(
          'when the new server reads its newest page, '
          'then the second still waits for its own line.',
          () async {
            await after.agents.readHeldBack(
              resumed.chatId,
              after: TranscriptPlace.start,
            );

            expect(
              [
                for (final item in after.agents.heldOf(resumed.chatId))
                  item.text,
              ],
              ['Same'],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
