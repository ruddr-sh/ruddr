import 'package:ruddr_server/src/generated/protocol.dart'
    show AgentView, ChatStepKind;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder, writeLines;
import 'support/compaction_world.dart';
import 'support/pull_world.dart';

/// Since when an agent is on the step its row names (S699; ChatStep.since),
/// which Pause all's sheet counts from as it waits for it: a command's own
/// start, a compaction's; its step stays on its row until it has stopped.
void main() {
  final promptedAt = DateTime.utc(2026, 12, 24, 18, 40);
  final calledAt = DateTime.utc(2026, 12, 24, 18, 41);
  final pulledAt = DateTime.utc(2026, 12, 24, 18, 42);

  withServerpod(
    'Since when a step runs',
    (builder, _) {
      late PullWorld world;

      setUp(() async => world = await PullWorld.start(builder, at: promptedAt));

      group(
        'Given a Claude chat at work since 18:40, running `sleep 600` since 18:41,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's699-since',
              lines: [
                claudePrompt('u1', 'Check the parser.', promptedAt),
                claudeCommandCall('c1', 'sleep 600', calledAt),
              ],
            );
          });

          test(
            'when its row is read, '
            'then its step is that command, since 18:41.',
            () async {
              final row = await world.rowOf(
                agent,
                (row) => row.step?.kind == ChatStepKind.call,
              );

              expect(row.step?.since, calledAt);
            },
          );

          test(
            'when Pause all is pulled at 18:42, '
            'then its row says pausing, still on that command since 18:41.',
            () async {
              await world.pullAt(pulledAt);
              final row = await world.rowOf(
                agent,
                (row) => row.pausing == true,
              );

              expect(
                [row.turnOpen, row.step?.kind, row.step?.since],
                [true, ChatStepKind.call, calledAt],
              );
            },
          );
        },
      );

      group('Given a Claude chat at rest since 18:41,', () {
        late CompactionWorld compacting;
        late AgentView agent;

        setUp(() async {
          compacting = await CompactionWorld.start(
            builder,
            now: () => pulledAt,
          );
          agent = await compacting.launch();
          final path = '${(await scratchFolder()).path}/transcript.jsonl';
          await writeLines(path, [
            claudePrompt('u1', 'Check the parser.', promptedAt),
            claudeReply('r1', 'It reads.', calledAt, tokens: 40000),
            claudeTurnEnd('e1', calledAt),
          ]);
          await compacting.labelSession(agent.id, path);
          await rowRead(
            compacting.list,
            agent.chatId,
            (row) => row.lastTurnEndedAt != null,
          );
          await compacting.status(agent.id, 'idle');
        });

        test(
          'when it compacts at 18:42, '
          'then its row\'s step runs since 18:42.',
          () async {
            await compacting.compactor.compact(agent.chatId);
            await until(
              () => compacting.typedInto(agent.id).contains('/compact'),
              what: 'its `/compact` typed',
            );
            await compacting.status(agent.id, 'working');
            await rowRead(
              compacting.list,
              agent.chatId,
              (row) => row.compactingSince != null && row.step != null,
            );

            expect(
              compacting.list.rowOf(agent.chatId)?.step?.since,
              pulledAt,
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
