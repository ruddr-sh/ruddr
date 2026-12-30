import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart'
    show claudeInterrupt, claudePrompt, claudeReply, claudeTurnEnd;
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// A chat's row says when its agent went to work on its open turn, as its
/// machine knows it (S404; chat.md, *Its next step*, 4: one count for the
/// turn, from when the agent went to work, at the turn's start or back from
/// an Allow? or a question): the live line counts from it, so hc's idle
/// report before a paused turn's end never starts the count over, and a
/// new turn starts its own. Once it's over, the row says when, however it
/// ended (A480; shell.md, *A project's Overview*).
void main() {
  withServerpod(
    "An open turn's count",
    (builder, _) {
      // No chat an earlier scenario's Pause all held holds this one's.
      setUp(() => holdNoChat(builder));

      group(
        'Given a Claude chat at rest whose next turn, on your message "Run the parser tests.", began 2 s ago by its transcript, at T, hc saying it works,',
        () {
          late PauseWorld world;
          late String address;
          late int chatId;
          late String path;
          late DateTime begun;

          setUp(() async {
            world = await PauseWorld.start(builder);
            final (agent, transcript) = await idleChat(world, 'ts-turn');
            (address, chatId, path) = (agent.id, agent.chatId, transcript);
            await world.agents.sendToChat(chatId, 'Run the parser tests.');
            // To the millisecond, as its transcript dates it: after its
            // last turn's end, 5 s before [idleChat] read it.
            begun = DateTime.fromMillisecondsSinceEpoch(
              DateTime.now().millisecondsSinceEpoch,
              isUtc: true,
            ).subtract(const Duration(seconds: 2));
            await appendLines(path, [
              claudePrompt('prompt-parser', 'Run the parser tests.', begun),
            ]);
            world.terminals.status(address, 'working');
            await rowRead(world.list, chatId, (row) => row.atWork == true);
          });

          tearDown(() => world.close());

          test(
            'when you pause it and hc reports it idle before its transcript ends that turn, '
            'then its row counts the turn from its start, still open (S404).',
            () async {
              await world.pauses.begin(chatId);
              world.terminals.status(address, 'idle');
              await rowRead(
                world.list,
                chatId,
                (row) =>
                    row.pausing == true && row.status?.state == AgentState.idle,
              );

              final row = world.list.rowOf(chatId)!;
              expect([row.turnOpen, row.turnSince], [true, begun]);
            },
          );

          test(
            'when its transcript ends that turn at T + 1 s and its next, on your message "Now the docs.", begins at T + 2 s, hc saying it works all along, '
            'then its row counts from that next turn\'s start (S404).',
            () async {
              final ended = begun.add(const Duration(seconds: 1));
              final next = begun.add(const Duration(seconds: 2));
              await appendLines(path, [
                claudeReply('reply-parser', 'Done.', ended, tokens: 40000),
                claudeTurnEnd('end-parser', ended),
                claudePrompt('prompt-docs', 'Now the docs.', next),
              ]);
              await rowRead(
                world.list,
                chatId,
                (row) => row.turnSince != null && row.turnSince != begun,
                what: "chat $chatId's row to count another turn",
              );

              expect(world.list.rowOf(chatId)!.turnSince, next);
            },
          );

          test(
            'when hc says it waits on your Allow?, '
            'then its row, its turn not open, has no count, as its live line shows none (S404).',
            () async {
              world.terminals.status(address, 'blocked', kind: 'permission');
              await rowRead(
                world.list,
                chatId,
                (row) =>
                    row.status?.state == AgentState.blocked &&
                    row.turnOpen == false,
              );

              expect(world.list.rowOf(chatId)!.turnSince, isNull);
            },
          );

          test(
            'when hc says it waits on your Allow?, then works again, '
            'then its row counts from its return, as hc dates it, not from T (S404).',
            () async {
              world.terminals.status(address, 'blocked', kind: 'permission');
              await rowRead(world.list, chatId, (row) => row.turnOpen == false);
              world.terminals.status(address, 'working');
              await rowRead(world.list, chatId, (row) => row.turnOpen == true);

              final row = world.list.rowOf(chatId)!;
              expect(row.turnSince, row.status?.since);
            },
          );

          test(
            'when hc says it waits on your Allow?, then, down meanwhile, comes back saying it works again since now, '
            'then its row counts from that return, not from T (S404).',
            () async {
              world.terminals.status(address, 'blocked', kind: 'permission');
              await rowRead(world.list, chatId, (row) => row.turnOpen == false);
              final returned = DateTime.fromMillisecondsSinceEpoch(
                DateTime.now().millisecondsSinceEpoch,
                isUtc: true,
              );
              await world.core.down();
              await until(() => !world.agents.gateway.connected);
              world.terminals.records[address]!
                ..['status'] = {'state': 'working'}
                ..['status_ms'] = returned.millisecondsSinceEpoch;
              await world.core.restart(
                seq: 0,
                terminals: world.terminals.records.values.toList(),
              );
              await rowRead(
                world.list,
                chatId,
                (row) => row.turnOpen == true && row.status?.since == returned,
              );

              expect(world.list.rowOf(chatId)!.turnSince, returned);
            },
          );

          test(
            'when hc says it waits on your Allow?, and the server restarts as hc, meanwhile, says it works again since now, '
            'then its row counts from that return, not from T (S404).',
            () async {
              world.terminals.status(address, 'blocked', kind: 'permission');
              await rowRead(world.list, chatId, (row) => row.turnOpen == false);
              await world.close();
              final returned = DateTime.fromMillisecondsSinceEpoch(
                DateTime.now().millisecondsSinceEpoch,
                isUtc: true,
              );
              world.terminals.records[address]!
                ..['status'] = {'state': 'working'}
                ..['status_ms'] = returned.millisecondsSinceEpoch;
              world = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
              );
              await rowRead(
                world.list,
                chatId,
                (row) => row.turnOpen == true && row.turnSince != null,
              );

              expect(world.list.rowOf(chatId)!.turnSince, returned);
            },
          );

          test(
            'when hc says it waits on your Allow?, then idle, its dialog gone, before its transcript ends that turn, '
            'then its row still counts from T, its turn open (S404).',
            () async {
              world.terminals.status(address, 'blocked', kind: 'permission');
              await rowRead(world.list, chatId, (row) => row.turnOpen == false);
              world.terminals.status(address, 'idle');
              await rowRead(world.list, chatId, (row) => row.turnOpen == true);

              expect(world.list.rowOf(chatId)!.turnSince, begun);
            },
          );

          test(
            'when the server restarts, hc still saying it works, as it has since it first said so, 2 s after T, '
            'then its row still counts from T (S404).',
            () async {
              await world.close();
              world = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
              );
              await rowRead(
                world.list,
                chatId,
                (row) => row.turnOpen == true && row.turnSince != null,
              );

              expect(world.list.rowOf(chatId)!.turnSince, begun);
            },
          );

          test(
            'when you stop it at T + 1 s, its transcript recording your interrupt with no end of its own, '
            'then its row says its newest turn was over then, where its last own end is still the one before T (A480).',
            () async {
              final before = world.list.rowOf(chatId)!.lastTurnEndedAt!;
              final stopped = begun.add(const Duration(seconds: 1));
              await appendLines(path, [claudeInterrupt('stop', stopped)]);
              await rowRead(world.list, chatId, (row) => row.turnOpen == false);

              final row = world.list.rowOf(chatId)!;
              expect(before.isBefore(begun), isTrue);
              expect([row.turnOverAt, row.lastTurnEndedAt], [stopped, before]);
            },
          );

          test(
            'when you stop it at T + 1 s, and the server restarts, '
            'then its row still says its newest turn was over then (A480).',
            () async {
              final stopped = begun.add(const Duration(seconds: 1));
              await appendLines(path, [claudeInterrupt('stop', stopped)]);
              world.terminals.status(address, 'idle');
              await rowRead(
                world.list,
                chatId,
                (row) =>
                    row.turnOpen == false &&
                    row.status?.state == AgentState.idle,
              );
              await world.close();
              world = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
              );
              await rowRead(
                world.list,
                chatId,
                (row) => row.status?.state == AgentState.idle,
              );

              expect(world.list.rowOf(chatId)!.turnOverAt, stopped);
            },
          );

          test(
            'when its transcript ends that turn at T + 1 s, '
            'then its row says its newest turn was over then (A480).',
            () async {
              final ended = begun.add(const Duration(seconds: 1));
              await appendLines(path, [
                claudeReply('reply-parser', 'Done.', ended, tokens: 40000),
                claudeTurnEnd('end-parser', ended),
              ]);
              await rowRead(world.list, chatId, (row) => row.turnOpen == false);

              expect(world.list.rowOf(chatId)!.turnOverAt, ended);
            },
          );

          test(
            'when you pause it, hc reports it idle, then its transcript ends that turn, '
            'then each row told meanwhile that says its turn open counts from T (S404).',
            () async {
              final told = <DateTime?>[];
              final rows = world.list.changes.listen((event) {
                if (event.row case final row?
                    when row.chatId == chatId && row.turnOpen == true) {
                  told.add(row.turnSince);
                }
              });
              addTearDown(rows.cancel);
              await world.pauses.begin(chatId);
              world.terminals.status(address, 'idle');
              await rowRead(
                world.list,
                chatId,
                (row) =>
                    row.pausing == true && row.status?.state == AgentState.idle,
              );
              final ended = DateTime.now().toUtc();
              await appendLines(path, [
                claudeReply('reply-parser', 'Done.', ended, tokens: 40000),
                claudeTurnEnd('end-parser', ended),
              ]);
              await rowRead(world.list, chatId, (row) => row.turnOpen == false);

              expect(told, allOf(isNotEmpty, everyElement(begun)));
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
