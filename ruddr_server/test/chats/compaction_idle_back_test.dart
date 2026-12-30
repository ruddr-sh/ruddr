import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/outside_homes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

/// The idle rule waits for rest within its stretch, until the next turn
/// starts, and never drops (compaction.md, Each compactor): an agent that
/// comes back at rest, past its idle time, takes the `/compact` it is owed
/// (L444).
void main() {
  withServerpod(
    'Compacting an agent that comes back at rest',
    (
      sessionBuilder,
      endpoints,
    ) {
      /// A turn of yours that read [tokens] and ended at [end].
      List<String> turnEndedAt(DateTime end, {required int tokens}) => [
        claudePrompt(
          'p1',
          'Write it.',
          end.subtract(const Duration(seconds: 2)),
        ),
        claudeReply(
          'r1',
          'Written.',
          end.subtract(const Duration(seconds: 1)),
          tokens: tokens,
        ),
        claudeTurnEnd('e1', end),
      ];

      /// Waits until chat [chatId]'s record handed a `/compact` to hc, and
      /// returns the causes its compactions were asked for.
      Future<List<m.CompactionFor>> handedFor(
        CompactionWorld world,
        int chatId,
      ) async {
        final record = await world.agents.until(
          chatId,
          (record) => record.compactions.any((it) => it.handed),
          timeout: hangAfter,
        );
        if (record == null) {
          throw TimeoutException('chat $chatId handed no /compact', hangAfter);
        }
        return [
          for (final compaction in record.compactions)
            for (final ask in compaction.asks) ask.cause,
        ];
      }

      /// What hc's core heard typed into [agentId], once it heard something:
      /// the record can hold a `/compact` handed a moment before the core
      /// hears it typed.
      Future<List<String>> typedHeard(
        CompactionWorld world,
        String agentId,
      ) async {
        await until(
          () => world.typedInto(agentId).isNotEmpty,
          what: 'hc hearing what was typed into $agentId',
        );
        return world.typedInto(agentId);
      }

      group(
        'Given a Claude chat at 160000 tokens whose turn ended 51 minutes ago, launched, its first status not in yet,',
        () {
          late CompactionWorld world;
          late AgentView agent;

          setUp(() async {
            final end = DateTime.now().toUtc().subtract(
              const Duration(minutes: 51),
            );
            world = await CompactionWorld.start(sessionBuilder);
            agent = await world.launch();
            final path = '${(await scratchFolder()).path}/transcript.jsonl';
            await writeLines(path, turnEndedAt(end, tokens: 160000));
            await world.labelSession(agent.id, path);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt != null && row.contextTokens != null,
            );
          });

          group('when its first status comes, idle,', () {
            late List<String> typed;
            late List<m.CompactionFor> causes;

            setUp(() async {
              await world.status(agent.id, 'idle');
              causes = await handedFor(world, agent.chatId);
              typed = await typedHeard(world, agent.id);
            });

            test('then /compact goes in once.', () {
              expect(typed, ['/compact']);
            });

            test('then its record holds it as the idle rule\'s.', () {
              expect(causes, [m.CompactionFor.idle]);
            });
          });
        },
      );

      group(
        'Given a Claude chat at 160000 tokens whose turn ended 51 minutes ago, paused at rest a minute after that end,',
        () {
          late CompactionWorld world;
          late AgentView agent;
          late String path;
          var behind = Duration.zero;

          setUp(() async {
            final end = DateTime.now().toUtc().subtract(
              const Duration(minutes: 51),
            );
            // The server's clock stands a minute after the turn's end until
            // the pause is in, then 51 minutes after it, as now.
            behind = const Duration(minutes: 50);
            world = await CompactionWorld.start(
              sessionBuilder,
              now: () => DateTime.now().toUtc().subtract(behind),
            );
            agent = await world.launch();
            path = '${(await scratchFolder()).path}/transcript.jsonl';
            await writeLines(path, turnEndedAt(end, tokens: 160000));
            await world.labelSession(agent.id, path);
            await world.status(agent.id, 'idle');
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt != null && row.compactsAt != null,
            );
            await world.agents.ask(agent.chatId, const m.Pause());
            await world.agents.until(
              agent.chatId,
              (record) => record.stand is m.Paused,
              timeout: hangAfter,
            );
            behind = Duration.zero;
          });

          group('when you resume it, and its agent is back, idle,', () {
            late List<String> typed;
            late List<m.CompactionFor> causes;

            setUp(() async {
              final back = await world.agents.resume(agent.chatId);
              await world.labelSession(back.id, path);
              await world.status(back.id, 'idle');
              causes = await handedFor(world, agent.chatId);
              typed = await typedHeard(world, back.id);
            });

            test('then /compact goes in once.', () {
              expect(typed, ['/compact']);
            });

            test('then its record holds it as the idle rule\'s.', () {
              expect(causes, [m.CompactionFor.idle]);
            });
          });

          test(
            'when you send "Go on." to it, and its agent is back, idle, '
            'then your message goes in, with no /compact before it.',
            () async {
              await world.agents.sendToChat(agent.chatId, 'Go on.');
              await until(
                () => switch (world.agents.agentOf(agent.chatId)) {
                  final now? => now.id != agent.id,
                  null => false,
                },
                what: 'its agent back',
              );
              final back = world.agents.agentOf(agent.chatId)!;
              await world.labelSession(back.id, path);
              await world.status(back.id, 'idle');
              await until(
                () =>
                    world.typedInto(back.id).any((it) => it.contains('Go on.')),
                what: 'your message typed',
              );

              expect(world.typedInto(back.id).first, contains('Go on.'));
            },
          );
        },
      );

      group(
        'Given a Claude session of yours at 160000 tokens whose turn ended 51 minutes ago, outside Ruddr,',
        () {
          late CompactionWorld world;
          late String cwd;
          late String session;

          setUp(() async {
            final end = DateTime.now().toUtc().subtract(
              const Duration(minutes: 51),
            );
            final homes = await OutsideHomes.create();
            world = await CompactionWorld.start(
              sessionBuilder,
              outside: homes.sessions,
            );
            cwd = await homes.folder('kestrel');
            // A session id of its own: the database is shared.
            session =
                '44440000-0000-4000-8000-'
                '${'${DateTime.now().microsecondsSinceEpoch % 1000000000000}'.padLeft(12, '0')}';
            final path = await homes.claudeSession(session, cwd: cwd);
            await homes.claudeRuns(session);
            await appendLines(path, turnEndedAt(end, tokens: 160000));
          });

          group(
            'when you bring it in, its row reads its turn before its agent reports, and its first status comes, idle,',
            () {
              late List<String> typed;
              late List<m.CompactionFor> causes;

              setUp(() async {
                final brought = await world.agents.bringIn(
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: cwd,
                    session: session,
                    stop: true,
                  ),
                );
                await rowRead(
                  world.list,
                  brought.agent.chatId,
                  (row) =>
                      row.lastTurnEndedAt != null && row.contextTokens != null,
                );
                await world.status(brought.agent.id, 'idle');
                causes = await handedFor(world, brought.agent.chatId);
                typed = await typedHeard(world, brought.agent.id);
              });

              test('then /compact goes in once.', () {
                expect(typed, ['/compact']);
              });

              test('then its record holds it as the idle rule\'s.', () {
                expect(causes, [m.CompactionFor.idle]);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
