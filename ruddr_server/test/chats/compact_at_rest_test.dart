import 'package:ruddr_server/src/generated/protocol.dart'
    show AgentErrorKind, AgentException, ChatItem, CompactionCause;
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudePrompt,
        claudeReply,
        claudeTaskStarted,
        claudeTurnEnd;
import 'support/pause_chats.dart' show noEarlierChats;
import 'support/pull_world.dart';

/// Compact now on a chat at rest with no process, as Resume all or a restart
/// of this PC left it (S783): it starts, compacts and rests, with that
/// compaction's line and no other (S785). The machine's own cases are
/// agent_machine_compacts_at_rest_test's.
void main() {
  final startedAt = DateTime.utc(2026, 12, 24, 18, 40);
  final pulledAt = DateTime.utc(2026, 12, 24, 18, 42);

  withServerpod(
    'Compact now at rest',
    (builder, _) {
      group(
        'Given a chat at rest that Resume all let go of, with no process,',
        () {
          late PullWorld world;
          late PulledAgent resting;

          setUp(() async {
            await noEarlierChats(builder);
            world = await PullWorld.start(builder, at: startedAt);
            resting = await world.atRest(
              's785-asleep',
              lines: [
                claudePrompt('u1', 'Read the notes.', startedAt),
                claudeReply('r1', 'Done.', startedAt, tokens: 40000),
                claudeTurnEnd('e1', startedAt),
              ],
            );
            await world.pullAt(pulledAt);
            await world.untilPaused(resting);
            await world.resumeAll();
            await world.rowOf(resting, (row) => row.asleep ?? false);
          });

          group('when you press Compact now and it compacts,', () {
            late List<String> told;
            late int runs;
            late List<CompactionCause> causes;
            late List<ChatItem> pauseLines;

            setUp(() async {
              await world.compact(resting);
              final back = await world.backUp(resting);
              await world.compacts(back);
              await world.compacted(back);
              await world.untilBack(back);
              told = await world.told(back, count: 1);
              runs = await world.runsInTime(back);
              causes = await world.compactionsOf(back);
              pauseLines = await world.pauseLinesOf(back);
            });

            test('then it starts once for a single `/compact`.', () {
              expect(told, ['/compact']);
              expect(runs, 2);
            });

            test('then your compaction is the only line it adds.', () {
              expect(causes, [CompactionCause.you]);
              expect(pauseLines, isEmpty);
            });
          });

          group(
            'when you press Compact now and write "Where were we?" as it compacts,',
            () {
              late List<String> told;

              setUp(() async {
                await world.compact(resting);
                final back = await world.backUp(resting);
                await world.compacts(back);
                await world.write(back, 'Where were we?');
                await world.compacted(back);
                told = await world.told(back, count: 2);
              });

              test('then your message goes in after its `/compact`.', () {
                expect(told, ['/compact', 'Where were we?']);
              });
            },
          );

          group(
            'when you press Compact now and the server restarts before its new terminal reports,',
            () {
              late List<String> told;
              late int runs;

              setUp(() async {
                await world.compact(resting);
                await world.untilJoining(resting);
                await world.restart();
                told = await world.toldBack(resting, count: 1);
                runs = await world.runsInTime(resting);
              });

              test('then it starts once and its `/compact` goes in once.', () {
                expect(told, ['/compact']);
                expect(runs, 2);
              });
            },
          );

          group('and hc refuses the launch as unavailable,', () {
            setUp(() {
              world.refusesLaunch('unavailable');
            });

            test(
              'when you press Compact now, '
              'then you see the launch refusal.',
              () async {
                await expectLater(
                  world.compact(resting),
                  throwsA(
                    isA<AgentException>()
                        .having(
                          (error) => error.kind,
                          'kind',
                          AgentErrorKind.failed,
                        )
                        .having(
                          (error) => error.message,
                          'message',
                          'the agent\'s terminal isn\'t ready yet',
                        ),
                  ),
                );
              },
            );
          });

          group(
            'and Pause all is pulled again, holding another chat that left `sleep 600` running,',
            () {
              setUp(() async {
                final other = await world.atRest(
                  's785-waiting',
                  lines: [
                    claudePrompt('u1', 'Run the check.', startedAt),
                    claudeBackgroundCall('b1', 'sleep 600', startedAt),
                    claudeTaskStarted('b1', startedAt),
                    claudeTurnEnd('e1', startedAt),
                  ],
                  leftRunning: 1,
                );
                await world.pullAt(pulledAt.add(const Duration(minutes: 9)));
                await world.untilPaused(other);
              });

              test(
                'when you press Compact now, '
                'then it is refused in the same words as a paused chat and does not launch.',
                () async {
                  final refusal = await world
                      .compact(resting)
                      .then<AgentException?>(
                        (_) => null,
                        onError: (Object error) => error as AgentException,
                      );
                  final runs = await world.runsInTime(resting);

                  expect(refusal?.kind, AgentErrorKind.stopped);
                  expect(
                    refusal?.message,
                    'chat ${resting.chatId}: no agent is running to compact',
                  );
                  expect(refusal?.says, 'No agent is running to compact.');
                  expect(runs, 1);
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
