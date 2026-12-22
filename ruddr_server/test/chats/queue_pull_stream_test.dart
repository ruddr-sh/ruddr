import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudeEnqueue, claudePopAll, claudePrompt, claudeRemove;

/// A chat's stream names the queued messages Up pulled back into Claude's
/// input apart from those gone (S57), whether Up was pressed in the app or
/// in the TUI; those gone name them too, for an app from before.
void main() {
  withServerpod('Pulled back in a chat\'s stream', (sessionBuilder, _) {
    final at = DateTime.utc(2026, 11, 10, 18);
    final queuedId =
        'live:q:${at.add(const Duration(seconds: 1)).millisecondsSinceEpoch}';

    /// A working Claude chat in [world] whose transcript holds your
    /// [queued], queued; returns its agent and transcript.
    Future<(AgentView, String)> withQueued(
      ChatWorld world,
      String queued,
    ) async {
      final agent = await world.launch();
      world.terminals.status(agent.id, 'working');
      final path = '${(await scratchFolder()).path}/pulled.jsonl';
      await writeLines(path, [
        claudePrompt('prompt', 'Run the long task.', at),
        claudeEnqueue(queued, at.add(const Duration(seconds: 1))),
      ]);
      await world.labelSession(agent.id, sessionId: 'pulled', path: path);
      // Held by its chat before it's watched (L508).
      await world.holdsTranscript(agent.chatId, path);
      return (agent, path);
    }

    /// [chatId]'s stream in [world], its events as they come, once its
    /// resync came; cancelled after the test or group.
    Future<List<ChatEvent>> watched(ChatWorld world, int chatId) async {
      final events = <ChatEvent>[];
      final subscription = world.streams.watch(chatId).listen(events.add);
      addTearDown(subscription.cancel);
      await until(() => events.isNotEmpty);
      return events;
    }

    group(
      'Given a watched working Claude chat with your "Fix the typo." queued,',
      () {
        late ChatWorld world;
        late String path;
        late List<ChatEvent> events;

        setUpAll(() async {
          world = await ChatWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          final AgentView agent;
          (agent, path) = await withQueued(world, 'Fix the typo.');
          events = await watched(world, agent.chatId);
        });

        group('when Up in its TUI pulls it back, its popAll written,', () {
          setUpAll(() async {
            await appendLines(path, [
              claudePopAll('Fix the typo.', at.add(const Duration(seconds: 2))),
            ]);
            await until(
              () =>
                  events.any((event) => event.removedIds?.isNotEmpty ?? false),
            );
          });

          test('then the stream names it pulled back.', () {
            expect(
              [for (final event in events) ...?event.pulledIds],
              [
                queuedId,
              ],
            );
          });

          test('then it names it gone too, for an app from before.', () {
            expect(
              [for (final event in events) ...?event.removedIds],
              [
                queuedId,
              ],
            );
          });
        });
      },
    );

    group(
      'Given a watched working Claude chat with your "Fix the typo." queued,',
      () {
        late ChatWorld world;
        late String path;
        late List<ChatEvent> events;

        setUpAll(() async {
          world = await ChatWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          final AgentView agent;
          (agent, path) = await withQueued(world, 'Fix the typo.');
          events = await watched(world, agent.chatId);
        });

        test(
          'when the agent takes it mid-turn, its remove written, '
          'then the stream names it gone, and not pulled back.',
          () async {
            await appendLines(path, [
              claudeRemove('Fix the typo.', at.add(const Duration(seconds: 2))),
            ]);
            await until(
              () =>
                  events.any((event) => event.removedIds?.isNotEmpty ?? false),
            );

            expect(
              [
                [for (final event in events) ...?event.removedIds],
                [for (final event in events) ...?event.pulledIds],
              ],
              [
                [queuedId],
                <String>[],
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
