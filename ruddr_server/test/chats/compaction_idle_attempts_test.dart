import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/cut_reads.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

/// The idle rule's compaction waits for rest within its stretch, until the
/// next turn starts, and never drops: work, shells, a queue or an Allow?
/// at its mark no longer cost it the stretch (compaction.md, Each
/// compactor).
void main() {
  withServerpod(
    'How the idle rule\'s compaction waits within its stretch',
    (builder, _) {
      /// Launches Claude in [world], reported [state] by hc, with a
      /// transcript at [tokens] whose turn ended at [ended]; returns it and
      /// its transcript's path.
      Future<(AgentView, String)> chatOf(
        CompactionWorld world, {
        required int tokens,
        required DateTime ended,
        required String state,
      }) async {
        final agent = await world.launch();
        final path = '${(await scratchFolder()).path}/idle.jsonl';
        await writeLines(path, [
          claudeReply('reply', 'Ready.', ended, tokens: tokens),
          claudeTurnEnd('end', ended),
        ]);
        await world.labelSession(agent.id, path);
        await world.status(agent.id, state);
        await rowRead(
          world.list,
          agent.chatId,
          (row) => row.lastTurnEndedAt == ended,
        );
        return (agent, path);
      }

      /// Starts the idle rule at 50 minutes in [world], in place of its own,
      /// which waits an hour: one compactor times each row, as the server's
      /// does. Waits until [agent]'s record owes its ask.
      Future<void> idleDue(CompactionWorld world, AgentView agent) async {
        await world.compactor.close();
        final due = Compactor(
          agents: world.agents,
          transcripts: world.transcripts,
          list: world.list,
          log: world.log,
        );
        addTearDown(due.close);
        due.start();
        await world.agents.until(
          agent.chatId,
          (record) =>
              record.compactions.any((it) => it.asked(m.CompactionFor.idle)),
        );
      }

      group(
        'Given a Claude chat at 160000 tokens whose turn ended 51 minutes ago, that hc reports working,',
        () {
          late CompactionWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await CompactionWorld.start(
              builder,
              idleAfter: const Duration(hours: 1),
            );
            (agent, _) = await chatOf(
              world,
              tokens: 160000,
              ended: DateTime.now().toUtc().subtract(
                const Duration(minutes: 51),
              ),
              state: 'working',
            );
          });

          group(
            'when its idle compaction comes due, and hc then reports it idle,',
            () {
              late List<String> whileWorking;
              late List<String> atRest;

              setUpAll(() async {
                await idleDue(world, agent);
                whileWorking = world.typedInto(agent.id);
                await world.status(agent.id, 'idle');
                await until(
                  () => world.typedInto(agent.id).contains('/compact'),
                );
                atRest = world.typedInto(agent.id);
              });

              test('then nothing is typed into it while it works.', () {
                expect(whileWorking, isEmpty);
              });

              test('then its /compact goes in once it rests.', () {
                expect(atRest, ['/compact']);
              });
            },
          );
        },
      );

      group(
        'Given an idle Claude chat at 160000 tokens whose turn ended 51 minutes ago, its server asked to end,',
        () {
          late CompactionWorld before;
          late AgentView agent;

          setUp(() async {
            before = await CompactionWorld.start(
              builder,
              idleAfter: const Duration(hours: 1),
            );
            (agent, _) = await chatOf(
              before,
              tokens: 160000,
              ended: DateTime.now().toUtc().subtract(
                const Duration(minutes: 51),
              ),
              state: 'idle',
            );
          });

          test(
            'when its idle compaction comes due before the server is gone, and the server starts again, '
            'then the next server alone types its /compact, once (S983).',
            () async {
              late List<String> typedByFirst;
              await withReadsCut(() async {
                await idleDue(before, agent);
                // Its turn to go in comes: typed, or left for the next start.
                await until(
                  () =>
                      before.typedInto(agent.id).isNotEmpty ||
                      before.agentLines.any(
                        (line) => line.contains('waits for the next start'),
                      ),
                  what: 'its /compact typed, or left',
                );
                typedByFirst = before.typedInto(agent.id);
                await before.close();
              });
              final after = await CompactionWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                idleAfter: const Duration(hours: 1),
              );
              await until(
                () => after.typedInto(agent.id).isNotEmpty,
                what: 'its /compact typed',
              );

              expect(
                [typedByFirst, after.typedInto(agent.id)],
                [
                  <String>[],
                  ['/compact'],
                ],
              );
            },
          );
        },
      );

      group(
        'Given an idle Claude chat at 160000 tokens whose turn ended 51 minutes ago, an Allow? of its waiting,',
        () {
          late CompactionWorld world;
          late AgentView agent;

          setUp(() async {
            world = await CompactionWorld.start(
              builder,
              idleAfter: const Duration(hours: 1),
            );
            (agent, _) = await chatOf(
              world,
              tokens: 160000,
              ended: DateTime.now().toUtc().subtract(
                const Duration(minutes: 51),
              ),
              state: 'idle',
            );
            await world.askAllow(agent.id, 'a1');
          });

          test(
            'when its idle compaction comes due and the Allow? is then answered, '
            'then its /compact goes in once it rests, nothing before.',
            () async {
              await idleDue(world, agent);
              final whileAsked = world.typedInto(agent.id);
              await world.answerAllow(agent.id, 'a1');
              await until(() => world.typedInto(agent.id).contains('/compact'));

              expect(
                [whileAsked, world.typedInto(agent.id)],
                [
                  <String>[],
                  ['/compact'],
                ],
              );
            },
          );

          test(
            'when its idle compaction comes due, another agent sends it "Mail.", and the Allow? is then answered, '
            'then "Mail." goes in, and no /compact, its ask ended with its stretch.',
            () async {
              final other = await world.launch();
              await idleDue(world, agent);
              await world.agents.sendToChat(
                agent.chatId,
                'Mail.',
                caller: other.id,
              );
              await world.answerAllow(agent.id, 'a1');
              // It waited for the answer (S916), and starts a new turn.
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'its "Mail." to go in',
              );
              final ended = await world.agents.until(
                agent.chatId,
                (record) => !record.compactions.any((it) => it.open),
              );
              try {
                await until(
                  () => world.typedInto(agent.id).contains('/compact'),
                  within: absentFor,
                );
              } on TimeoutException {
                // None went in: the stretch had ended.
              }

              expect(
                [ended?.compactions.last.phase, world.typedInto(agent.id)],
                [
                  m.CompactionPhase.skipped,
                  ['<hc from="${other.id}">Mail.</hc>'],
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
