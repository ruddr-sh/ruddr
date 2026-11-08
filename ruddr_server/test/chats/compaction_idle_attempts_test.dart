import 'dart:async';

import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

void main() {
  withServerpod(
    'How an idle compaction that doesn\'t go in ends',
    (builder, _) {
      /// Launches Claude in [world], reported [state] by hc, with a
      /// transcript at [tokens] whose turn ended at [ended].
      Future<AgentView> chatOf(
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
        await until(
          () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt == ended,
        );
        return agent;
      }

      /// A log whose first write waits for [release] once it has begun,
      /// which [writing] tells.
      ({CompactionLog log, Completer<void> writing, Completer<void> release})
      heldFirstWrite() {
        final writing = Completer<void>();
        final release = Completer<void>();
        addTearDown(() {
          if (!release.isCompleted) release.complete();
        });
        final log = CompactionLog(
          withSession: <T>(Future<T> Function(Session) action) async {
            if (!writing.isCompleted) {
              writing.complete();
              await release.future;
            }
            return action(builder.build());
          },
        );
        return (log: log, writing: writing, release: release);
      }

      /// The idle rule's own compactor in [world], on [log], its lines
      /// kept in [lines], started.
      void startDue(
        CompactionWorld world,
        CompactionLog log,
        List<String> lines,
      ) {
        final due = Compactor(
          agents: world.agents,
          transcripts: world.transcripts,
          list: world.list,
          log: log,
          logLine: lines.add,
        );
        addTearDown(due.close);
        due.start();
      }

      group(
        'Given an idle Claude chat at 160000 tokens whose turn ended 51 minutes ago, its idle compaction\'s record being written,',
        () {
          late CompactionWorld world;
          late AgentView agent;
          late Completer<void> release;
          late List<String> lines;

          setUpAll(() async {
            world = await CompactionWorld.start(
              builder,
              idleAfter: const Duration(hours: 1),
            );
            agent = await chatOf(
              world,
              tokens: 160000,
              ended: DateTime.now().toUtc().subtract(
                const Duration(minutes: 51),
              ),
              state: 'idle',
            );
            await world.compactor.close();
            final held = heldFirstWrite();
            release = held.release;
            lines = [];
            startDue(world, held.log, lines);
            await held.writing.future;
          });

          group('when hc reports it working before the record is written,', () {
            late List<Compaction> records;
            late List<String> calls;

            setUpAll(() async {
              await world.status(agent.id, 'working');
              release.complete();
              try {
                await until(
                  () => lines.contains(
                    'chat ${agent.chatId} was not idle at its idle compaction: '
                    'dropped',
                  ),
                );
              } on TimeoutException {
                // Capture an attempt that ended without its drop.
              }
              records = await Compaction.db.find(
                builder.build(),
                where: (t) => t.chatId.equals(agent.chatId),
              );
              calls = world.typedInto(agent.id);
            });

            test(
              'then the server keeps its stretch dropped on disk, with no record of a /compact that went in.',
              () {
                expect(
                  [for (final row in records) (row.cause, row.dropped)],
                  [(CompactionCause.idle, true)],
                );
              },
            );

            test('then nothing is typed into it.', () {
              expect(calls, isEmpty);
            });
          });
        },
      );

      group(
        'Given an idle Claude chat at 160000 tokens whose turn ended 51 minutes ago, its idle compaction\'s record being written,',
        () {
          late CompactionWorld world;
          late AgentView agent;
          late Completer<void> release;
          late List<String> lines;

          setUpAll(() async {
            world = await CompactionWorld.start(
              builder,
              idleAfter: const Duration(hours: 1),
            );
            agent = await chatOf(
              world,
              tokens: 160000,
              ended: DateTime.now().toUtc().subtract(
                const Duration(minutes: 51),
              ),
              state: 'idle',
            );
            await world.compactor.close();
            final held = heldFirstWrite();
            release = held.release;
            lines = [];
            startDue(world, held.log, lines);
            await held.writing.future;
          });

          group(
            'when you turn its auto-compact off before the record is written,',
            () {
              late List<Compaction> records;
              late List<String> calls;

              setUpAll(() async {
                await world.agents.setAutoCompact(agent.chatId, false);
                await until(
                  () => world.list.rowOf(agent.chatId)?.autoCompact == false,
                );
                release.complete();
                await until(
                  () =>
                      lines.contains(
                        'chat ${agent.chatId} was not idle at its idle '
                        'compaction: dropped',
                      ) ||
                      world.typedInto(agent.id).contains('/compact'),
                );
                records = await Compaction.db.find(
                  builder.build(),
                  where: (t) => t.chatId.equals(agent.chatId),
                );
                calls = world.typedInto(agent.id);
              });

              test('then no /compact is typed into it.', () {
                expect(calls, isEmpty);
              });

              test(
                'then the server keeps its stretch dropped on disk, with no record of a /compact that went in.',
                () {
                  expect(
                    [for (final row in records) (row.cause, row.dropped)],
                    [(CompactionCause.idle, true)],
                  );
                },
              );
            },
          );
        },
      );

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
            agent = await chatOf(
              world,
              tokens: 160000,
              ended: DateTime.now().toUtc().subtract(
                const Duration(minutes: 51),
              ),
              state: 'working',
            );
            await world.compactor.close();
          });

          group(
            'when its idle compaction comes due and its drop is written after a wait,',
            () {
              late List<String> linesWhileWriting;
              late List<String> linesWritten;

              setUpAll(() async {
                final held = heldFirstWrite();
                final lines = <String>[];
                startDue(world, held.log, lines);
                await held.writing.future;
                await pumpEventQueue();
                linesWhileWriting = List.of(lines);
                held.release.complete();
                await until(() => lines.isNotEmpty);
                linesWritten = List.of(lines);
              });

              test(
                'then nothing says it was dropped while its drop is written.',
                () {
                  expect(linesWhileWriting, isEmpty);
                },
              );

              test(
                'then once its drop is written, the server says it was dropped.',
                () {
                  expect(linesWritten, [
                    'chat ${agent.chatId} was not idle at its idle compaction: '
                        'dropped',
                  ]);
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
