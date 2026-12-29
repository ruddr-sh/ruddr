import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/looks.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;

/// A live chat's links are held for its Pages (S808): read again as its
/// agent's turn ends, or as you take one off, and never as its Pages asks,
/// however much its agent wrote meanwhile.
void main() {
  withServerpod('A live chat\'s links, held', (builder, _) {
    DateTime at(int minute) => DateTime.utc(2026, 12, 27, 9, minute);

    /// A turn of Claude's, begun by you at [minute], that ends with
    /// [words].
    List<String> turn(int minute, String words) => [
      claudePrompt('ask-$minute', 'Go on.', at(minute)),
      claudeReply('say-$minute', words, at(minute), tokens: 30000),
      claudeTurnEnd('end-$minute', at(minute)),
    ];

    group(
      'Given a live Claude chat whose first turn ended linking the tide tables, its Pages opened once,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String path;

        /// The links its Pages lists now, by their addresses.
        Future<List<String>> listed() async => [
          for (final link in (await world.list.artifacts.linksOf(
            agent.chatId,
          )).links)
            link.url,
        ];

        setUp(() async {
          world = await ChatWorld.start(builder);
          agent = await world.launch();
          path = '${(await scratchFolder()).path}/s808.jsonl';
          await writeLines(
            path,
            turn(1, 'See [the tables](https://tides.example/tables).'),
          );
          await world.labelSession(
            agent.id,
            sessionId: 's808-${agent.chatId}',
            path: path,
          );
          await rowRead(
            world.list,
            agent.chatId,
            (row) => row.lastTurnEndedAt == at(1),
          );
          await listed();
        });

        test(
          'when its next turn ends linking the harbor\'s plan, '
          'then its Pages lists both, the plan first.',
          () async {
            await appendLines(
              path,
              turn(2, 'See [the plan](https://harbor.example/plan).'),
            );
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt == at(2),
            );

            expect(await listed(), [
              'https://harbor.example/plan',
              'https://tides.example/tables',
            ]);
          },
        );

        test(
          'when its agent writes on, its turn not over, and its Pages asks again, '
          'then no file is looked at for it.',
          () async {
            await appendLines(path, [
              claudePrompt('ask-2', 'Go on.', at(2)),
              claudeReply('say-2', 'I read on.', at(2), tokens: 30000),
            ]);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.latestMessage == 'I read on.',
            );
            await listed();
            final looks = Looks();

            await looks.during(listed);

            expect(looks.paths, isEmpty);
          },
        );

        test(
          'when you take the tables off its Pages, '
          'then its Pages lists none.',
          () async {
            await world.agents.removeLink(
              agent.chatId,
              'https://tides.example/tables',
            );

            expect(await listed(), isEmpty);
          },
        );

        test(
          'when its agent ends, and its session goes on outside Ruddr, linking the harbor\'s plan, '
          'then its Pages lists both, the plan first.',
          () async {
            world.terminals.exit(agent.id, exitCode: 0);
            await until(
              () => !world.transcripts.isFollowed(agent.chatId),
              what: 'its tail to end',
            );
            await listed();
            await appendLines(
              path,
              turn(2, 'See [the plan](https://harbor.example/plan).'),
            );

            expect(await listed(), [
              'https://harbor.example/plan',
              'https://tides.example/tables',
            ]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
