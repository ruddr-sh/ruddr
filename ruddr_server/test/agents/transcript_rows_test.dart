import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/noted_reads.dart';
import 'support/outside_homes.dart';

/// A chat keeps a row for each session it ever ran, hundreds in a year, and
/// what looks for one of them reads what it needs (S859): Bring in's list
/// those of its folder's sessions, and a resume the newest few.
void main() {
  final reads = NotedReads();

  withServerpod(
    'A chat\'s many sessions',
    (builder, _) {
      /// Keeps [sessions] among chat [chatId]'s transcripts, each a minute
      /// newer than the one before it, the first at [from], and its file
      /// nowhere.
      Future<void> ranIn(
        int chatId,
        List<String> sessions, {
        required DateTime from,
      }) => ChatTranscript.db.insert(builder.build(), [
        for (final (index, session) in sessions.indexed)
          ChatTranscript(
            chatId: chatId,
            sessionId: session,
            path: '/dev/shm/none/$session.jsonl',
            source: 'clear',
            at: from.add(Duration(minutes: index)),
          ),
      ]);

      group(
        'Given a Claude chat that ran thirty sessions before its own, and two sessions run in the folder "sled", one of those thirty and one no chat holds,',
        () {
          const free = '0b0e5d9c-8590-4a1a-8a1a-000000000001';
          const held = '0b0e5d9c-8590-4a1a-8a1a-000000000002';
          late PauseWorld world;
          late String folder;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            world = await PauseWorld.start(builder, outside: homes.sessions);
            final agent = await claudeIn(
              world,
              session: 's859-own',
              state: 'idle',
            );
            await ranIn(agent.chatId, [
              held,
              for (var n = 2; n <= 30; n++) 's859-before-$n',
            ], from: DateTime.utc(2026, 11, 1));
            folder = await homes.folder('sled');
            for (final session in [free, held]) {
              await homes.claudeSession(session, cwd: folder);
            }
          });

          group('when Bring in lists that folder\'s sessions,', () {
            late List<String> listed;
            late int read;
            late int given;

            setUpAll(() async {
              reads.clear();
              final sessions = await world.agents.sessions(
                AgentKind.claude,
                folder,
              );
              read = reads.of<ChatTranscript>();
              given = reads.given(ChatTranscript.t);
              listed = [for (final session in sessions) session.id];
            });

            test('then it offers the one no chat holds.', () {
              expect(listed, [free]);
            });

            test('then no transcript\'s row was read whole.', () {
              expect(read, 0);
            });

            test(
              'then of the chat\'s sessions, only the one in that folder was given.',
              () {
                expect(given, 1);
              },
            );
          });
        },
      );

      group(
        'Given Claude that ran sixty sessions, then "s859-own", then five more whose files are gone since, and was stopped, so it ended,',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            old = await claudeIn(world, session: 's859-own', state: 'idle');
            await world.transcripts.transcriptsOf(old.chatId);
            await world.agents.stop(old.id);
            await until(
              () => world.stateOf(old.chatId).endedAt != null,
              what: 'its end',
            );
            await ranIn(old.chatId, [
              for (var n = 1; n <= 60; n++) 's859-before-$n',
            ], from: DateTime.utc(2026, 11, 1));
            await ranIn(
              old.chatId,
              [for (var n = 1; n <= 5; n++) 's859-gone-$n'],
              from: DateTime.now().toUtc().add(const Duration(minutes: 1)),
            );
          });

          group('when you send it "Go on",', () {
            late List<String> run;
            late int read;

            setUpAll(() async {
              reads.clear();
              await world.agents.sendToChat(old.chatId, 'Go on');
              await until(
                () => world.resumedAgentOf(old) != null,
                what: 'its resumed agent',
              );
              read = reads.of<ChatTranscript>();
              run = world.runsOf(old.chatId).last;
            });

            test('then its agent resumes "s859-own".', () {
              expect(run, containsAllInOrder(['--resume', 's859-own']));
            });

            test('then not all of its transcripts\' rows were read.', () {
              expect(read, lessThan(60));
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
    databaseInterceptor: (_, database) => reads.under(database),
  );
}
