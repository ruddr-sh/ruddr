import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart' show claudeIn;

/// A chat whose agent's record a newer Ruddr wrote, with a name this one
/// doesn't know (S888), as once an update went back: it holds up nothing but
/// itself. Every other chat goes on, its own agent is asked nothing, its
/// record stays as the newer one left it, and what you send it is kept, saying
/// what it needs.
void main() {
  withServerpod(
    'A chat a newer Ruddr wrote',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      setUp(() => noEarlierChats(builder));

      /// Chat [chatId]'s record as its row holds it.
      Future<String> recordOf(int chatId) async =>
          (await Chat.db.findById(builder.build(), chatId))!.agentRecord!;

      /// Writes [record] as chat [chatId]'s.
      Future<void> writeRecord(int chatId, String record) async {
        final session = builder.build();
        final row = (await Chat.db.findById(session, chatId))!;
        await Chat.db.updateRow(
          session,
          row.copyWith(agentRecord: record),
          columns: (t) => [t.agentRecord],
        );
      }

      /// Chat [chatId]'s record as a newer Ruddr wrote it, [newer] where it
      /// holds [known]; returns it.
      Future<String> writeNewer(
        int chatId, {
        required String known,
        required String newer,
      }) async {
        final record = await recordOf(chatId);
        expect(record, contains(known));
        final written = record.replaceFirst(known, newer);
        await writeRecord(chatId, written);
        return written;
      }

      /// A server on the core and the terminals [before] left, once its state
      /// is whole.
      Future<PauseWorld> startedAfter(PauseWorld before) async {
        await before.close();
        final world = await PauseWorld.start(
          builder,
          core: before.core,
          terminals: before.terminals,
        );
        await world.agents.ready;
        return world;
      }

      /// What chat [chatId] shows waiting or Not sent: each one's words, and
      /// why it's Not sent.
      List<(String, String?)> shownIn(PauseWorld world, int chatId) => [
        for (final item in world.agents.heldOf(chatId))
          (item.text!, item.notSent),
      ];

      /// What [world]'s hc was asked to do to [agent]: typed, pressed or ended,
      /// never only read.
      List<String> askedOf(PauseWorld world, AgentView agent) => [
        for (final method in world.callsTo(agent.id))
          if (const {
            'terminal.send',
            'terminal.keys',
            'terminal.interrupt',
            'terminal.kill',
            'terminal.rm',
          }.contains(method))
            method,
      ];

      /// The refusal of [ask], or null for none.
      Future<String?> refusalOf(Future<Object?> Function() ask) async {
        try {
          await ask();
          return null;
        } on AgentException catch (error) {
          return error.message;
        }
      }

      group(
        'Given two paused chats, the first\'s pause at "handoff", a step only a newer Ruddr knows,',
        () {
          late PauseWorld before;
          late AgentView first;
          late AgentView second;
          late String known;
          late String newer;

          setUp(() async {
            before = await PauseWorld.start(builder);
            (first, _) = await before.pausedChat('s888-first');
            (second, _) = await before.pausedChat('s888-second');
            await before.close();
            known = await recordOf(first.chatId);
            newer = await writeNewer(
              first.chatId,
              known: '"step":"stop"',
              newer: '"step":"handoff"',
            );
          });

          test(
            'when the server starts, '
            'then the second is paused as it was.',
            () async {
              final world = await startedAfter(before);

              expect(
                world.agents.recordOf(second.chatId)!.stand,
                isA<m.Paused>(),
              );
            },
          );

          test(
            'when the server starts, '
            'then the first stands in the list, its agent at rest.',
            () async {
              final world = await startedAfter(before);
              await world.list.ready;
              final row = world.list.rowOf(first.chatId)!;

              expect(
                (row.agentId, row.pausing ?? false, row.resuming ?? false),
                (null, false, false),
              );
            },
          );

          test(
            'when the server starts, '
            'then its log names the first, and the step it couldn\'t read.',
            () async {
              final world = await startedAfter(before);

              expect(
                world.logLines.where(
                  (line) => line.startsWith('chat ${first.chatId} needs'),
                ),
                [
                  'chat ${first.chatId} needs a newer Ruddr, which wrote its '
                      'record: no PauseStep this Ruddr knows is called '
                      '"handoff". Its agent is asked nothing, and its record '
                      'stays as it is',
                ],
              );
            },
          );

          test(
            'when the server starts, and you send the first "Merge it.", '
            'then it\'s Not sent, as its chat needs a newer Ruddr.',
            () async {
              final world = await startedAfter(before);
              await world.agents.sendToChat(
                first.chatId,
                'Merge it.',
                sendId: 's888-merge',
              );

              expect(shownIn(world, first.chatId), [
                ('Merge it.', 'this chat needs a newer Ruddr'),
              ]);
            },
          );

          test(
            'when the server starts, and you send the first "Merge it.", then send it again, '
            'then it\'s Not sent still, once.',
            () async {
              final world = await startedAfter(before);
              await world.agents.sendToChat(
                first.chatId,
                'Merge it.',
                sendId: 's888-again',
              );
              final item = world.agents.heldOf(first.chatId).single;
              await refusalOf(
                () => world.agents.sendAgain(first.chatId, item.id),
              );

              expect(shownIn(world, first.chatId), [
                ('Merge it.', 'this chat needs a newer Ruddr'),
              ]);
            },
          );

          test(
            'when the server starts, and the second\'s agent sends the first "Merge it.", '
            'then it\'s refused, as that chat needs a newer Ruddr.',
            () async {
              final world = await startedAfter(before);
              final refusal = await refusalOf(
                () => world.agents.sendToChat(
                  first.chatId,
                  'Merge it.',
                  caller: second.id,
                ),
              );

              expect(
                (refusal, shownIn(world, first.chatId).length),
                ('this chat needs a newer Ruddr', 0),
              );
            },
          );

          test(
            'when the server starts, and you resume the first and start it fresh, '
            'then each is refused, as it needs a newer Ruddr.',
            () async {
              final world = await startedAfter(before);
              final resumed = await refusalOf(
                () => world.agents.resume(first.chatId),
              );
              final fresh = await refusalOf(
                () => world.agents.startFresh(first.chatId),
              );

              expect(
                [resumed, fresh],
                everyElement(
                  'chat ${first.chatId}: it needs a newer Ruddr',
                ),
              );
            },
          );

          test(
            'when the server starts, you send the first a message and resume it, and the server stops, '
            'then its record is as the newer Ruddr left it.',
            () async {
              final world = await startedAfter(before);
              await world.agents.sendToChat(first.chatId, 'Merge it.');
              await refusalOf(() => world.agents.resume(first.chatId));
              await world.close();

              expect(await recordOf(first.chatId), newer);
            },
          );

          test(
            'when the server starts, the first on a new session with nothing said in it, and you answer its decision, '
            'then it\'s on that session still.',
            () async {
              final session = builder.build();
              final row = (await Chat.db.findById(session, first.chatId))!;
              await Chat.db.updateRow(
                session,
                row.copyWith(sessionId: 's888-new'),
                columns: (t) => [t.sessionId],
              );
              final world = await startedAfter(before);
              await world.agents.wakeForNote(first.chatId);
              final after = await Chat.db.findById(session, first.chatId);

              expect(after!.sessionId, 's888-new');
            },
          );

          test(
            'when the server starts, and you delete the first, '
            'then it\'s gone.',
            () async {
              final world = await startedAfter(before);
              await world.agents.forget([first.chatId]);

              expect(world.agents.chat(first.chatId), isNull);
            },
          );

          test(
            'when you send the first "Merge it.", a Ruddr that can read its record starts, and you send it again, '
            'then its agent comes back and takes it.',
            () async {
              final world = await startedAfter(before);
              await world.agents.sendToChat(
                first.chatId,
                'Merge it.',
                sendId: 's888-later',
              );
              await world.close();
              await writeRecord(first.chatId, known);
              final after = await startedAfter(world);
              final item = after.agents.heldOf(first.chatId).single;
              await after.agents.sendAgain(first.chatId, item.id);
              final back = await after.readyResumed(first);
              await until(
                () => after.typedInto(back.id).contains('Merge it.'),
                what: 'its words typed',
              );

              expect(shownIn(after, first.chatId), [('Merge it.', null)]);
            },
          );
        },
      );

      test(
        'Given an archived chat whose pause is at a step only a newer Ruddr knows, '
        'when the server starts, '
        'then it\'s in the archive still.',
        () async {
          final before = await PauseWorld.start(builder);
          final (agent, _) = await before.pausedChat('s888-archived');
          await before.pauses.archive(agent.chatId);
          await before.close();
          await writeNewer(
            agent.chatId,
            known: '"step":"stop"',
            newer: '"step":"handoff"',
          );
          final world = await startedAfter(before);

          await world.list.ready;

          final row = world.list.rowOf(agent.chatId)!;
          expect(row.archivedAt, isNotNull);
        },
      );

      test(
        'Given two Claude chats at rest in hc, the first\'s terminal in a phase only a newer Ruddr knows, a message of yours left in each one\'s box, '
        'when the server starts, and the second\'s goes in, '
        'then the first\'s agent was asked nothing.',
        () async {
          final before = await PauseWorld.start(builder);
          final first = await claudeIn(
            before,
            session: 's888-box-1',
            state: 'idle',
          );
          final second = await claudeIn(
            before,
            session: 's888-box-2',
            state: 'idle',
          );
          await before.close();
          await writeNewer(
            first.chatId,
            known: '"phase":"live"',
            newer: '"phase":"parked"',
          );
          for (final agent in [first, second]) {
            await HeldMessage.db.insertRow(
              builder.build(),
              HeldMessage(
                chatId: agent.chatId,
                text: 'Merge it.',
                at: DateTime.now().toUtc(),
                seq: agent.chatId,
                state: HeldState.inBox,
                sentAt: DateTime.now().toUtc(),
              ),
            );
          }
          final asked = askedOf(before, first).length;
          final entered = askedOf(before, second).length;
          final world = await startedAfter(before);
          await until(
            () => askedOf(world, second).length > entered,
            what: 'the second\'s Enter',
          );

          expect(askedOf(world, first).skip(asked), isEmpty);
        },
      );
    },
  );
}
