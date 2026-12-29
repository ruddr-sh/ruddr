import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/goal_lines.dart' show claudeCronCarry;
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show
        claudeCronDeleteCall,
        claudeCronDeleted,
        claudeCronFired,
        claudePrompt,
        claudeReply,
        claudeTurnEnd;
import 'support/model_world.dart';
import 'support/sends.dart' show fateOnce, writeLines;

/// A loop's Stop (S531; goals.md): the strip sends `Stop the loop "<its
/// words>".`, marked a stop in its send's own record, which draws nothing,
/// neither your message nor a line. The loop's one stop line is its
/// agent's own, its CronDelete, as the loop really ends: by you when it
/// comes in the turn your Stop opened, kept on that Stop's record, so a
/// restart days later reads it so too; by the agent when it stops the loop
/// by itself. A Stop the agent ignores draws no line, and its loop stands
/// on. What makes a stop is the record, never the words: the same words
/// sent unmarked are your message. A device holding the chat's model holds
/// nothing of a Stop either, though its tail told its line before its send
/// was proved. The chats are made up.
void main() {
  withServerpod('A loop\'s Stop', (builder, _) {
    const stop = 'Stop the loop "Check the nightly build".';

    /// An idle Claude chat in [world], its transcript named [session]
    /// running the loop task 4f2a9c10 every 5 minutes, "Check the nightly
    /// build", which a `/clear` carried at [since]; returns it and its
    /// transcript's path (mechanics only).
    Future<(AgentView, String)> loopIn(
      ChatWorld world,
      String session,
      DateTime since,
    ) async {
      final agent = await world.launch();
      final path = await world.recordFor(agent, [
        claudeCronCarry(
          'carry-$session',
          since,
          taskId: '4f2a9c10',
          cron: '*/5 * * * *',
          prompt: 'Check the nightly build',
        ),
      ], session: session);
      world.terminals.status(agent.id, 'idle');
      await until(
        () =>
            world.agents.recordOf(agent.chatId)?.liveTerminal?.status ==
            AgentState.idle,
        what: 'its terminal idle',
      );
      return (agent, path);
    }

    /// Writes [lines] into the transcript at [path], the last the end of
    /// the turn at [endedAt], and waits until chat [agent]'s row in [world]
    /// read that end (mechanics only).
    Future<void> turnRead(
      ChatWorld world,
      AgentView agent,
      String path,
      List<String> lines,
      DateTime endedAt,
    ) async {
      await writeLines(path, [...lines, claudeTurnEnd('end', endedAt)]);
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.lastTurnEndedAt == endedAt,
        what: 'its turn\'s end read',
      );
    }

    /// Whether [stream]'s device holds chat [chatId]'s item [id] once
    /// each event since its latest model came: as that model's turn held
    /// it, then each turn told in its place, each items event that told it
    /// and each that removed it, in their order (mechanics only).
    bool holds(ModelStream stream, int chatId, String id) {
      var held =
          stream.heldModelOf(chatId)?.turn.items.any((item) => item.id == id) ??
          false;
      for (final event in stream.after(chatId)) {
        if (event.kind == ChatModelEventKind.turn) {
          held = event.turn?.items.any((item) => item.id == id) ?? false;
        }
        if (event.kind != ChatModelEventKind.items) continue;
        if (event.items?.any((item) => item.id == id) ?? false) held = true;
        if (event.removedIds?.contains(id) ?? false) held = false;
      }
      return held;
    }

    /// Each line of [items] that says a loop stopped, as its id, who
    /// stopped it, and the send it carries.
    List<(String, GoalActor?, String?)> stopsIn(List<ChatItem> items) => [
      for (final item in items)
        if (item.goalLine?.step == GoalStep.stopped)
          (item.id, item.goalLine?.by, item.sendId),
    ];

    /// The lines of a page of [agent]'s thread in [world] that say a loop
    /// stopped, once one of them is yours (mechanics only).
    Future<List<(String, GoalActor?, String?)>> stopsYours(
      ChatWorld world,
      AgentView agent,
    ) async {
      var stops = const <(String, GoalActor?, String?)>[];
      await until(() async {
        stops = stopsIn((await world.transcripts.page(agent.chatId)).items);
        return stops.any((stop) => stop.$2 == GoalActor.you);
      }, what: 'a loop\'s stop by you');
      return stops;
    }

    group(
      'Given an idle Claude chat running the loop 4f2a9c10, your Stop of it sent from the strip with the id stop-1, its line read as Claude records it, then Claude\'s CronDelete of that loop in the turn it opened, and that turn\'s end,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ChatWorld.start(builder);
          final now = DateTime.now().toUtc();
          final (chat, path) = await loopIn(
            world,
            'loop-stop-1',
            now.subtract(const Duration(minutes: 1)),
          );
          agent = chat;
          await world.agents.sendToChat(
            agent.chatId,
            stop,
            sendId: 'stop-1',
            stopsLoop: true,
          );
          // Its line comes after it was typed, as Claude writes it.
          final at = DateTime.now().toUtc();
          await writeLines(path, [claudePrompt('line-stop-1', stop, at)]);
          await fateOnce(world, 'stop-1', SendFateKind.typed);
          await turnRead(world, agent, path, [
            claudeCronDeleteCall('d1', '4f2a9c10', at),
            claudeCronDeleted('d1', '4f2a9c10', at),
          ], at.add(const Duration(seconds: 1)));
        });

        group('when a page of its thread is read,', () {
          late List<ChatItem> items;

          setUp(() async {
            items = (await world.transcripts.page(agent.chatId)).items;
          });

          test(
            'then the loop\'s stop is one line, Claude\'s CronDelete\'s, by you, with your Stop\'s id.',
            () {
              expect(stopsIn(items), [('call-d1', GoalActor.you, 'stop-1')]);
            },
          );

          test(
            'then your Stop\'s own line draws nothing, neither your message nor a line.',
            () {
              expect([
                for (final item in items)
                  if (item.id == 'line-stop-1') item.kind,
              ], isEmpty);
            },
          );
        });

        test(
          'when the server starts again two days later and a page of its thread is read, '
          'then its stop is still that one line, by you: its Stop\'s record keeps it as long as its chat.',
          () async {
            await world.close();
            final after = await ChatWorld.start(
              builder,
              core: world.core,
              terminals: world.terminals,
              now: () => DateTime.now().toUtc().add(const Duration(days: 2)),
            );
            await until(
              () => after.list.caughtUp(agent.chatId),
              what: 'the chat caught up',
            );

            final items = (await after.transcripts.page(agent.chatId)).items;

            expect(stopsIn(items), [('call-d1', GoalActor.you, 'stop-1')]);
          },
        );
      },
    );

    test(
      'Given an idle Claude chat running the loop 4f2a9c10, and your Stop of it, sent from the strip with the id stop-6, as the server stopped, before Claude took it, '
      'when Claude takes it, stops that loop and ends its turn, and the server starts again, '
      'then the loop\'s stop is one line, by you, with your Stop\'s id.',
      () async {
        final before = await ChatWorld.start(builder);
        final now = DateTime.now().toUtc();
        final (agent, path) = await loopIn(
          before,
          'loop-stop-6',
          now.subtract(const Duration(minutes: 1)),
        );
        await before.agents.sendToChat(
          agent.chatId,
          stop,
          sendId: 'stop-6',
          stopsLoop: true,
        );
        await before.close();

        final at = DateTime.now().toUtc();
        await writeLines(path, [
          claudePrompt('line-stop-6', stop, at),
          claudeCronDeleteCall('d6', '4f2a9c10', at),
          claudeCronDeleted('d6', '4f2a9c10', at),
          claudeTurnEnd('end', at.add(const Duration(seconds: 1))),
        ]);
        final after = await ChatWorld.start(
          builder,
          core: before.core,
          terminals: before.terminals,
        );
        final stops = await stopsYours(after, agent);

        expect(stops, [('call-d6', GoalActor.you, 'stop-6')]);
      },
    );

    test(
      'Given an idle Claude chat running the loop 4f2a9c10, and your Stop of it, sent from the strip with the id stop-7, which Claude took as the server stopped, '
      'when Claude stops that loop and ends its turn, and the server starts again, '
      'then the loop\'s stop is one line, by you, with your Stop\'s id.',
      () async {
        final before = await ChatWorld.start(builder);
        final now = DateTime.now().toUtc();
        final (agent, path) = await loopIn(
          before,
          'loop-stop-7',
          now.subtract(const Duration(minutes: 1)),
        );
        await before.agents.sendToChat(
          agent.chatId,
          stop,
          sendId: 'stop-7',
          stopsLoop: true,
        );
        final at = DateTime.now().toUtc();
        await writeLines(path, [claudePrompt('line-stop-7', stop, at)]);
        await fateOnce(before, 'stop-7', SendFateKind.typed);
        await before.close();

        await writeLines(path, [
          claudeCronDeleteCall('d7', '4f2a9c10', at),
          claudeCronDeleted('d7', '4f2a9c10', at),
          claudeTurnEnd('end', at.add(const Duration(seconds: 1))),
        ]);
        final after = await ChatWorld.start(
          builder,
          core: before.core,
          terminals: before.terminals,
        );
        final stops = await stopsYours(after, agent);

        expect(stops, [('call-d7', GoalActor.you, 'stop-7')]);
      },
    );

    group(
      'Given an idle Claude chat running the loop 4f2a9c10, its model held by a device watching the models,',
      () {
        late ModelWorld world;
        late AgentView agent;
        late String path;
        late ModelStream stream;

        setUp(() async {
          world = await ModelWorld.start(builder);
          final now = DateTime.now().toUtc();
          (agent, path) = await loopIn(
            world.chats,
            'loop-stop-5',
            now.subtract(const Duration(minutes: 1)),
          );
          stream = world.watch();
          await stream.modelOf(agent.chatId);
        });

        test(
          'when your Stop of it is sent from the strip with the id stop-5, its line read as Claude records it, then Claude\'s reply and that turn\'s end, '
          'then the device holds nothing of your Stop\'s line, neither your message nor a line.',
          () async {
            await world.chats.agents.sendToChat(
              agent.chatId,
              stop,
              sendId: 'stop-5',
              stopsLoop: true,
            );
            // Its line comes after it was typed, as Claude writes it.
            final at = DateTime.now().toUtc();
            await writeLines(path, [claudePrompt('line-stop-5', stop, at)]);
            await fateOnce(world.chats, 'stop-5', SendFateKind.typed);
            await turnRead(world.chats, agent, path, [
              claudeReply('reply-5', 'Stopping the loop.', at, tokens: 40000),
            ], at.add(const Duration(seconds: 1)));
            await stream.until(
              (_) => holds(stream, agent.chatId, 'reply-5'),
              what: 'Claude\'s reply on the device',
            );

            expect(holds(stream, agent.chatId, 'line-stop-5'), isFalse);
          },
        );
      },
    );

    group(
      'Given an idle Claude chat running the loop 4f2a9c10, which fires, and in that firing\'s turn Claude\'s CronDelete stops it by itself, then that turn ends,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ChatWorld.start(builder);
          final now = DateTime.now().toUtc();
          final (chat, path) = await loopIn(
            world,
            'loop-stop-alone',
            now.subtract(const Duration(minutes: 1)),
          );
          agent = chat;
          await turnRead(world, agent, path, [
            claudeCronFired('4f2a9c10', 'Check the nightly build', now),
            claudeCronDeleteCall('d2', '4f2a9c10', now),
            claudeCronDeleted('d2', '4f2a9c10', now),
          ], now.add(const Duration(seconds: 1)));
        });

        test(
          'when a page of its thread is read, '
          'then the loop\'s stop is one line, Claude\'s CronDelete\'s, by the agent, with no send\'s id.',
          () async {
            final items = (await world.transcripts.page(agent.chatId)).items;

            expect(stopsIn(items), [('call-d2', GoalActor.agent, null)]);
          },
        );
      },
    );

    group(
      'Given an idle Claude chat running the loop 4f2a9c10, the same words, Stop the loop "Check the nightly build"., sent from the box with the id stop-2, unmarked, its line read as Claude records it, then Claude\'s CronDelete in the turn it opened, and that turn\'s end,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ChatWorld.start(builder);
          final now = DateTime.now().toUtc();
          final (chat, path) = await loopIn(
            world,
            'loop-stop-2',
            now.subtract(const Duration(minutes: 1)),
          );
          agent = chat;
          await world.agents.sendToChat(agent.chatId, stop, sendId: 'stop-2');
          // Its line comes after it was typed, as Claude writes it.
          final at = DateTime.now().toUtc();
          await writeLines(path, [claudePrompt('line-stop-2', stop, at)]);
          await fateOnce(world, 'stop-2', SendFateKind.typed);
          await turnRead(world, agent, path, [
            claudeCronDeleteCall('d3', '4f2a9c10', at),
            claudeCronDeleted('d3', '4f2a9c10', at),
          ], at.add(const Duration(seconds: 1)));
        });

        group('when a page of its thread is read,', () {
          late List<ChatItem> items;

          setUp(() async {
            items = (await world.transcripts.page(agent.chatId)).items;
          });

          test(
            'then its line is your message, with the send\'s id: words never make a Stop.',
            () {
              final line = items.singleWhere(
                (item) => item.id == 'line-stop-2',
              );

              expect(
                (line.kind, line.text, line.goalLine, line.sendId),
                (ChatItemKind.userText, stop, null, 'stop-2'),
              );
            },
          );

          test(
            'then the loop\'s stop is Claude\'s CronDelete\'s line, by the agent.',
            () {
              expect(stopsIn(items), [('call-d3', GoalActor.agent, null)]);
            },
          );
        });
      },
    );

    group(
      'Given an idle Claude chat running the loop 4f2a9c10, your Stop of it sent from the strip with the id stop-3, its line read as Claude records it, then Claude\'s reply that leaves the loop running, and that turn\'s end,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ChatWorld.start(builder);
          final now = DateTime.now().toUtc();
          final (chat, path) = await loopIn(
            world,
            'loop-stop-3',
            now.subtract(const Duration(minutes: 1)),
          );
          agent = chat;
          await world.agents.sendToChat(
            agent.chatId,
            stop,
            sendId: 'stop-3',
            stopsLoop: true,
          );
          // Its line comes after it was typed, as Claude writes it.
          final at = DateTime.now().toUtc();
          await writeLines(path, [claudePrompt('line-stop-3', stop, at)]);
          await fateOnce(world, 'stop-3', SendFateKind.typed);
          await turnRead(world, agent, path, [
            claudeReply(
              'reply-3',
              'I will keep checking the build.',
              at,
              tokens: 40000,
            ),
          ], at.add(const Duration(seconds: 1)));
        });

        test(
          'when a page of its thread is read, '
          'then no line says the loop stopped, and your Stop draws nothing.',
          () async {
            final items = (await world.transcripts.page(agent.chatId)).items;

            expect(
              [
                stopsIn(items),
                [
                  for (final item in items)
                    if (item.id == 'line-stop-3') item.kind,
                ],
              ],
              [isEmpty, isEmpty],
            );
          },
        );

        test(
          'when its goal and loop are read, '
          'then its loop still stands, as the chat\'s model carries it.',
          () async {
            final stand = await world.transcripts.goals(agent.chatId);

            expect(stand.loop?.taskId, '4f2a9c10');
          },
        );
      },
    );
    group(
      'Given an idle Claude chat running the loop 4f2a9c10, your Stop of it sent from the strip with the id stop-4, its line read as Claude records it, Claude\'s reply that leaves the loop running and that turn\'s end, then the loop\'s firing, in whose turn Claude\'s CronDelete stops it by itself, and that turn\'s end,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ChatWorld.start(builder);
          final now = DateTime.now().toUtc();
          final (chat, path) = await loopIn(
            world,
            'loop-stop-4',
            now.subtract(const Duration(minutes: 1)),
          );
          agent = chat;
          await world.agents.sendToChat(
            agent.chatId,
            stop,
            sendId: 'stop-4',
            stopsLoop: true,
          );
          // Its line comes after it was typed, as Claude writes it.
          final at = DateTime.now().toUtc();
          await writeLines(path, [claudePrompt('line-stop-4', stop, at)]);
          await fateOnce(world, 'stop-4', SendFateKind.typed);
          await turnRead(world, agent, path, [
            claudeReply(
              'reply-4',
              'I will keep checking the build.',
              at,
              tokens: 40000,
            ),
          ], at.add(const Duration(seconds: 1)));
          final fired = at.add(const Duration(seconds: 2));
          await turnRead(world, agent, path, [
            claudeCronFired('4f2a9c10', 'Check the nightly build', fired),
            claudeCronDeleteCall('d4', '4f2a9c10', fired),
            claudeCronDeleted('d4', '4f2a9c10', fired),
          ], fired.add(const Duration(seconds: 1)));
        });

        test(
          'when a page of its thread is read, '
          'then the loop\'s stop is one line, Claude\'s CronDelete\'s, by the agent: it came in no turn your Stop opened.',
          () async {
            final items = (await world.transcripts.page(agent.chatId)).items;

            expect(stopsIn(items), [('call-d4', GoalActor.agent, null)]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
