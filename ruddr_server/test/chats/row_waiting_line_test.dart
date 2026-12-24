import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show roleNote;
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudeDequeue, claudeEnqueue, claudePrompt, claudeReply, claudeTurnEnd;

/// What each chat's row on [list] says as its line from now on, by the
/// chat's id, null for none, each time it says another, as a rail's first
/// rows tell it and then each change.
Map<int, List<String?>> linesSaidOn(ChatList list) {
  final said = <int, List<String?>>{};
  final watching = list.watchList().listen((event) {
    for (final row in [...?event.rows, ?event.row]) {
      final text = row.line?.text;
      final lines = said[row.chatId] ??= [];
      if (lines.isEmpty || lines.last != text) lines.add(text);
    }
  });
  addTearDown(watching.cancel);
  return said;
}

/// A chat's row says your message that waits for its agent (L602), as you
/// wrote it, until its transcript holds it: a new chat's first, and one an
/// agent resumes or starts fresh for.
void main() {
  final readAt = DateTime.utc(2026, 12, 24, 9);
  final sentAt = DateTime.utc(2026, 12, 24, 9, 5);
  final takenAt = DateTime.utc(2026, 12, 24, 9, 6);
  final saidAt = DateTime.utc(2026, 12, 24, 9, 7);

  withServerpod(
    'A chat row\'s line while your message waits',
    (builder, _) {
      group('Given a rail open on the chats,', () {
        late DateTime clock;
        late ChatWorld world;
        late Map<int, List<String?>> said;

        setUp(() async {
          clock = sentAt;
          world = await ChatWorld.start(builder, now: () => clock);
          said = linesSaidOn(world.list);
        });

        test(
          'when you start a chat with "Map the parser.", its Claude writes it in its own queue, takes it and answers "Mapped.", '
          'then its row says your message from its first moment until the answer.',
          () async {
            final agent = await world.launch(task: 'Map the parser.');
            world.terminals.status(agent.id, 'idle');
            await untilHeld(builder, agent.chatId, [
              ('Map the parser.', HeldState.typed),
            ]);
            final path = await world.recordFor(agent, [
              claudeEnqueue('Map the parser.', takenAt),
            ], session: 'l602-new');
            await untilHeld(builder, agent.chatId, []);
            await appendLines(path, [
              claudeDequeue(takenAt),
              claudePrompt('p1', 'Map the parser.', takenAt),
            ]);
            await world.readThrough(agent.chatId, path);
            await appendLines(path, [
              claudeReply('r1', 'Mapped.', saidAt, tokens: 1000),
              claudeTurnEnd('e1', saidAt),
            ]);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.line?.text == 'Mapped.',
            );

            expect(said[agent.chatId], ['Map the parser.', 'Mapped.']);
          },
        );
      });

      group(
        'Given a paused Claude chat whose agent last said "Done with the lexer.",',
        () {
          late DateTime clock;
          late ChatWorld world;
          late AgentView agent;
          late String path;
          late Map<int, List<String?>> said;

          setUp(() async {
            clock = readAt;
            world = await ChatWorld.start(builder, now: () => clock);
            agent = await world.launch();
            path = await world.recordFor(agent, [
              claudePrompt('p1', 'Fix the lexer.', readAt),
              claudeReply('r1', 'Done with the lexer.', readAt, tokens: 1000),
              claudeTurnEnd('e1', readAt),
            ], session: 'l602-paused');
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.line?.text == 'Done with the lexer.',
            );
            await world.pause(agent.chatId, session: 'l602-paused');
            said = linesSaidOn(world.list);
            clock = sentAt;
          });

          test(
            'when you send "Is the parser done?", and its agent resumes, takes it and answers "It is.", '
            'then its row says your message from when you sent it until the answer.',
            () async {
              await world.agents.sendToChat(
                agent.chatId,
                'Is the parser done?',
              );
              final back = await world.readyBack(agent.chatId);
              await untilHeld(builder, agent.chatId, [
                ('Is the parser done?', HeldState.typed),
              ]);
              await world.labelSession(
                back.id,
                sessionId: 'l602-paused',
                path: path,
                source: 'resume',
              );
              await appendLines(path, [
                claudePrompt('p2', 'Is the parser done?', takenAt),
                claudeReply('r2', 'It is.', saidAt, tokens: 1200),
                claudeTurnEnd('e2', saidAt),
              ]);
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.line?.text == 'It is.',
              );

              expect(said[agent.chatId], [
                'Done with the lexer.',
                'Is the parser done?',
                'It is.',
              ]);
            },
          );

          test(
            'when you send "Is the parser done?" and take it back before its agent is up, '
            'then its row says its agent\'s words again.',
            () async {
              await world.agents.sendToChat(
                agent.chatId,
                'Is the parser done?',
              );
              final waiting = world.list.rowOf(agent.chatId)?.line?.text;
              final id = world.agents.heldOf(agent.chatId).single.id;
              await world.agents.cancelHeld(agent.chatId, id);
              await pumpEventQueue();

              expect(
                [waiting, world.list.rowOf(agent.chatId)?.line?.text],
                ['Is the parser done?', 'Done with the lexer.'],
              );
            },
          );

          test(
            'when the server starts again holding only Ruddr\'s own note of its role for its agent, '
            'then its row says its agent\'s words.',
            () async {
              final terminals = world.terminals.records.values.toList();
              await world.close();
              await HeldMessage.db.insertRow(
                builder.build(),
                HeldMessage(
                  chatId: agent.chatId,
                  text: roleNote('You review the lexer.'),
                  at: sentAt,
                  seq: 1,
                  wakes: false,
                ),
              );
              final after = await ChatWorld.start(
                builder,
                now: () => clock,
                hcTerminals: terminals,
              );
              await rowRead(
                after.list,
                agent.chatId,
                (row) => row.latestMessage == 'Done with the lexer.',
              );

              expect(after.agents.heldOf(agent.chatId), hasLength(1));
              expect(
                after.list.rowOf(agent.chatId)?.line?.text,
                'Done with the lexer.',
              );
            },
          );

          test(
            'when it starts fresh and you send "Read the parser." before its new agent is up, '
            'then its row says your message.',
            () async {
              await world.agents.startFresh(agent.chatId);
              await world.agents.sendToChat(agent.chatId, 'Read the parser.');
              await pumpEventQueue();

              expect(
                world.list.rowOf(agent.chatId)?.line?.text,
                'Read the parser.',
              );
            },
          );
        },
      );

      test(
        'Given a Claude at work that last said "Reading the lexer.", '
        'when you send "And the parser." and it waits in Claude\'s own queue, '
        'then its row still says what its agent said.',
        () async {
          final world = await ChatWorld.start(builder, now: () => sentAt);
          final agent = await world.launch();
          final path = await world.recordFor(agent, [
            claudePrompt('p1', 'Fix the lexer.', readAt),
            claudeReply('r1', 'Reading the lexer.', readAt, tokens: 1000),
          ], session: 'l602-queued');
          await world.report(agent.id, 'working');
          await world.readThrough(agent.chatId, path);
          await world.agents.sendToChat(agent.chatId, 'And the parser.');
          await appendLines(path, [claudeEnqueue('And the parser.', takenAt)]);
          await until(
            () => world.transcripts.queuedOf(agent.chatId).isNotEmpty,
            what: 'your message in Claude\'s queue',
          );
          await pumpEventQueue();

          expect(
            world.list.rowOf(agent.chatId)?.line?.text,
            'Reading the lexer.',
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
