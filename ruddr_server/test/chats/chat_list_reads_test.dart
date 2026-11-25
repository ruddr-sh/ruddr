import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

void main() {
  withServerpod('What a snapshot reads again', (sessionBuilder, endpoints) {
    ChatListRow rowOf(ChatWorld world, int chatId) =>
        world.list.rows.singleWhere((row) => row.chatId == chatId);

    /// Takes hc away, runs [whileAway], and brings it back with the
    /// terminals as they are then: the list gets a fresh snapshot.
    Future<void> reconnect(
      ChatWorld world,
      Future<void> Function() whileAway,
    ) async {
      final connections = world.core.connections;
      await world.core.down();
      await until(() => !world.agents.gateway.connected);
      await whileAway();
      await world.core.restart(
        seq: 0,
        terminals: world.terminals.records.values.toList(),
      );
      await until(
        () =>
            world.core.connections > connections &&
            world.agents.gateway.connected,
      );
    }

    /// Moves [agent]'s hook labels to a new transcript at [path], as a
    /// `/clear` while hc was away.
    void relabel(ChatWorld world, AgentView agent, String id, String path) {
      final record = world.terminals.records[agent.id]!;
      record['labels'] = {
        ...(record['labels'] as Map).cast<String, String>(),
        'ruddr.session': id,
        'ruddr.transcript': path,
        'ruddr.source': 'clear',
        'ruddr.s.$id': jsonEncode({
          'path': path,
          'source': 'clear',
          'at': DateTime.now().millisecondsSinceEpoch,
        }),
      };
    }

    group(
      'Given an ended chat, a live chat and a probe chat whose rows were '
      'read from their transcripts,',
      () {
        late ChatWorld world;
        late Chat ended;
        late String endedPath;
        late AgentView live;
        late String livePath;
        late AgentView probe;
        late String folder;
        final written = DateTime.utc(2026, 11, 7, 8);

        setUpAll(() async {
          folder = (await scratchFolder()).path;
          endedPath = '$folder/ended.jsonl';
          await writeLines(endedPath, [prompt('e1', 'Ended first', '08:00')]);
          final session = sessionBuilder.build();
          ended = await Chat.db.insertRow(
            session,
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: '/work/ended',
                createdAt: DateTime.utc(2026, 11, 7, 6),
              ),
              AgentColumns(
                hcAddress: 't80',
                endedAt: DateTime.utc(2026, 11, 7, 7),
              ),
            ),
          );
          await ChatTranscript.db.insertRow(
            session,
            ChatTranscript(
              chatId: ended.id!,
              sessionId: 'ended',
              path: endedPath,
              source: 'startup',
              at: DateTime.utc(2026, 11, 7, 6, 30),
            ),
          );
          world = await ChatWorld.start(sessionBuilder);
          await until(
            () => rowOf(world, ended.id!).latestMessage == 'Ended first',
          );

          live = await world.launch();
          livePath = '$folder/live.jsonl';
          await writeLines(livePath, [prompt('l1', 'Live first', '08:00')]);
          await File(livePath).setLastModified(written);
          await world.labelSession(live.id, sessionId: 'live', path: livePath);
          probe = await world.launch();
          // One snapshot, after which every row was read from its
          // transcripts as they are now.
          await reconnect(world, () async {
            final path = '$folder/probe-1.jsonl';
            await writeLines(path, [prompt('p1', 'Probe moved', '08:00')]);
            relabel(world, probe, 'probe-1', path);
          });
          await until(
            () => rowOf(world, probe.chatId).latestMessage == 'Probe moved',
          );
        });

        group(
          'when the ended chat\'s transcript grows, the live chat\'s changes '
          'in place with the same length and modification time, and hc '
          'sends a snapshot after the probe moved on,',
          () {
            setUpAll(() async {
              await appendLines(endedPath, [
                prompt('e2', 'Ended later', '08:30'),
              ]);
              await overwrite(
                livePath,
                '${prompt('l1', 'Live later', '08:30')}\n',
              );
              await File(livePath).setLastModified(written);
              await reconnect(world, () async {
                final path = '$folder/probe-2.jsonl';
                await writeLines(path, [
                  prompt('p2', 'Probe again', '08:30'),
                ]);
                relabel(world, probe, 'probe-2', path);
              });
              // Rows are read in the chats' order, the probe's last.
              await until(
                () => rowOf(world, probe.chatId).latestMessage == 'Probe again',
              );
            });

            test(
              'then the ended chat\'s row still shows what was read at '
              'start.',
              () {
                expect(rowOf(world, ended.id!).latestMessage, 'Ended first');
              },
            );

            test(
              'then the live chat\'s row still shows what was read before.',
              () {
                expect(rowOf(world, live.chatId).latestMessage, 'Live first');
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// Writes [text] over the start of [path] in place, without truncating it
/// first, as a tail would never see it shrink.
Future<void> overwrite(String path, String text) async {
  final file = await File(path).open(mode: FileMode.append);
  try {
    await file.setPosition(0);
    await file.writeString(text);
  } finally {
    await file.close();
  }
}

/// A user line at 2026-11-07 [time] UTC; same-length texts and times make
/// same-length lines.
String prompt(String id, String text, String time) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': '2026-11-07T$time:00Z',
  'message': {'content': text},
});
