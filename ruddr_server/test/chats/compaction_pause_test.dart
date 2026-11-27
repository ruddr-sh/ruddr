import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudeCompaction, claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';

/// A compaction across a pause (S190; compaction.md, Each compactor): an ask
/// the pause meets is kept, its focus with it (compaction-path/p4 A); over
/// the threshold the pause's own `/compact` takes it, else it goes first
/// once the agent is back. The switch off stops the pause's own
/// (compaction-path/p3 A).
void main() {
  withServerpod('A compaction across a pause', (builder, _) {
    /// Launches Claude in [world], reporting [session], at a transcript of
    /// one turn at [tokens], ended 5 seconds ago, hc saying [state].
    /// Returns its agent and its transcript's path.
    Future<(AgentView, String)> chatOf(
      PauseWorld world, {
      required String session,
      required int tokens,
      String state = 'idle',
    }) async {
      final agent = await world.launch();
      final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
      final path = '${(await scratchFolder()).path}/chat.jsonl';
      await writeLines(path, [
        claudeReply('reply', 'Ready.', at, tokens: tokens),
        claudeTurnEnd('end', at),
      ]);
      await world.labelSession(agent.id, sessionId: session, path: path);
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.lastTurnEndedAt == at,
      );
      await world.status(agent.id, state);
      return (agent, path);
    }

    /// [future]'s error, or null once it completes.
    Future<Object?> outcomeOf(Future<void> future) =>
        future.then<Object?>((_) => null, onError: (Object error) => error);

    /// Pauses [agent], working, and ends its turn in its transcript at
    /// [path] at [tokens], hc then saying idle; returns the pause under way
    /// (mechanics only).
    Future<Future<Object?>> pausedAtItsTurnEnd(
      PauseWorld world,
      AgentView agent,
      String path, {
      required int tokens,
    }) async {
      final pausing = outcomeOf(world.pauses.pause(agent.chatId));
      final end = DateTime.now().toUtc();
      await appendLines(path, [
        claudeReply('reply-2', 'Done.', end, tokens: tokens),
        claudeTurnEnd('end-2', end),
      ]);
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.lastTurnEndedAt == end,
      );
      await world.status(agent.id, 'idle');
      return pausing;
    }

    group(
      'Given a working Claude chat at 120,000 tokens reporting session "s190-under", its coordinator\'s ask with the focus "Keep the plan." owed, another agent\'s "Mail." held behind it,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          (agent, path) = await chatOf(
            world,
            session: 's190-under',
            tokens: 120000,
            state: 'working',
          );
          final other = await world.launch();
          await world.compactor.compactMember(
            agent.chatId,
            focus: 'Keep the plan.',
          );
          await world.agents.sendToChat(
            agent.chatId,
            'Mail.',
            caller: other.id,
          );
          await until(() => world.agents.recordOf(agent.chatId)?.held == 1);
        });

        group('when you pause it at its turn\'s end, and then resume it,', () {
          late List<String> typedAsItPaused;
          late List<String> typed;
          late int? held;

          setUpAll(() async {
            await await pausedAtItsTurnEnd(
              world,
              agent,
              path,
              tokens: 120000,
            );
            typedAsItPaused = world.typedInto(agent.id);
            await world.agents.resume(agent.chatId);
            final back = await world.readyResumed(agent);
            await until(() => world.typedInto(back.id).isNotEmpty);
            typed = world.typedInto(back.id);
            held = world.agents.recordOf(agent.chatId)?.held;
          });

          test('then nothing was typed as it paused.', () {
            expect(typedAsItPaused, isEmpty);
          });

          test(
            'then on its resume its /compact, with its focus, goes in first, the mail held behind it.',
            () {
              expect(
                [typed, held],
                [
                  ['/compact Keep the plan.'],
                  1,
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a working Claude chat at 200,000 tokens reporting session "s190-over", its coordinator\'s ask with the focus "Keep the plan." owed,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          (agent, path) = await chatOf(
            world,
            session: 's190-over',
            tokens: 200000,
            state: 'working',
          );
          await world.compactor.compactMember(
            agent.chatId,
            focus: 'Keep the plan.',
          );
        });

        group(
          'when you pause it at its turn\'s end, and its compaction lands,',
          () {
            late List<String> typed;
            late Object? outcome;

            setUpAll(() async {
              final pausing = await pausedAtItsTurnEnd(
                world,
                agent,
                path,
                tokens: 200000,
              );
              await until(() => world.typedInto(agent.id).isNotEmpty);
              await appendLines(path, [
                claudeCompaction(
                  'compacted',
                  DateTime.now().toUtc(),
                  trigger: 'manual',
                  before: 200000,
                  after: 20000,
                ),
              ]);
              outcome = await pausing;
              typed = world.typedInto(agent.id);
            });

            test(
              'then the pause\'s own /compact, alone, carries its focus.',
              () {
                expect(typed, ['/compact Keep the plan.']);
              },
            );

            test('then its pause completes.', () {
              expect(outcome, isNull);
            });
          },
        );
      },
    );

    group(
      'Given an idle Claude chat at 160000 tokens reporting session "s190-off", its compaction switch off,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          (agent, _) = await chatOf(
            world,
            session: 's190-off',
            tokens: 160000,
          );
          await world.agents.setAutoCompact(agent.chatId, false);
          await until(
            () => world.list.rowOf(agent.chatId)?.autoCompact == false,
          );
        });

        group('when you pause it,', () {
          late Object? outcome;
          late List<String> typed;

          setUpAll(() async {
            outcome = await outcomeOf(world.pauses.pause(agent.chatId));
            typed = world.typedInto(agent.id);
          });

          test('then it pauses with no /compact typed.', () {
            expect([outcome, typed], [isNull, isEmpty]);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
