import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/recorded_lines.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// The lines of a chat that only the server's records hold, as they stand at one
/// moment (S1008): its decisions' and pages' may take a while to make, and an
/// Allow? that went meanwhile is among them.
void main() {
  withServerpod(
    'A chat\'s recorded lines, at one moment',
    (builder, _) {
      group(
        'Given a chat whose agent asks an Allow? for ls -la, and its records\' lines asked for and still being made,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String id;
          late Completer<List<ChatItem>> records;
          late Future<List<ChatItem>> asked;

          setUp(() async {
            world = await ApprovalWorld.start(builder);
            agent = await world.launch();
            world
              ..hookTakesReplies()
              ..block(agent.id, turn: 1);
            id = await world.ask(agent.id, what: 'ls -la');
            records = Completer();
            final making = Completer<void>();
            asked = recordedAtOnce(
              approvals: () => world.lines.linesOf(agent.chatId),
              records: () {
                making.complete();
                return records.future;
              },
              others: () => [],
            );
            await untilDone(making.future, 'the records\' lines being made');
          });

          test(
            'when you deny it, then those lines are made, '
            'then its line is among the chat\'s.',
            () async {
              await world.approvals.answer(id, allow: false);
              await world.lineOnce(agent.chatId, id);
              records.complete([]);
              final lines = await untilDone(asked, 'the chat\'s lines');

              expect([for (final line in lines) line.approval?.id], [id]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
