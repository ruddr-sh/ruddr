import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

void main() {
  withServerpod('Why a compaction ran', (sessionBuilder, endpoints) {
    /// Starts a world, launches [kind] and labels its transcript, a
    /// scratch file of [lines].
    Future<(CompactionWorld, AgentView, String)> chatOf(
      List<String> lines, {
      AgentKind kind = AgentKind.claude,
    }) async {
      final world = await CompactionWorld.start(sessionBuilder);
      final agent = await world.launch(kind: kind);
      final path = '${(await scratchFolder()).path}/transcript.jsonl';
      await writeLines(path, lines);
      await world.labelSession(agent.id, path);
      return (world, agent, path);
    }

    /// The compaction lines of [chatId]'s newest page.
    Future<List<(CompactionCause?, int?, int?)>> compactionsIn(
      CompactionWorld world,
      int chatId,
    ) async => [
      for (final item in (await world.streams.page(chatId)).items)
        if (item.kind == ChatItemKind.compaction)
          (item.compactionCause, item.contextBefore, item.contextAfter),
    ];

    // The probe's compaction line is at 07:24:40.303, its /compact typed
    // at 07:24:35.219.
    final compactedAt = DateTime.utc(2026, 11, 8, 7, 24, 40, 303);

    group(
      'Given a Claude chat whose transcript is the compacted probe\'s, with no record of a /compact the server sent,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, agent, _) = await chatOf(
            fixtureLines('claude/compacted.jsonl'),
          );
        });

        test(
          'when its page is read, '
          'then its compaction line is yours, with the context before and after it.',
          () async {
            expect(await compactionsIn(world, agent.chatId), [
              (CompactionCause.you, 47224, 8033),
            ]);
          },
        );
      },
    );

    group(
      'Given a Claude chat whose transcript is the compacted probe\'s, and the server\'s record of an idle /compact 5 seconds before its compaction line,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, agent, _) = await chatOf(
            fixtureLines('claude/compacted.jsonl'),
          );
          await world.recordCompaction(
            agent.chatId,
            CompactionCause.idle,
            compactedAt.subtract(const Duration(seconds: 5)),
          );
        });

        test(
          'when its page is read, '
          'then its compaction line is the idle rule\'s.',
          () async {
            expect(await compactionsIn(world, agent.chatId), [
              (CompactionCause.idle, 47224, 8033),
            ]);
          },
        );
      },
    );

    group(
      'Given a Claude chat whose transcript is the compacted probe\'s, and the server\'s records of a pause\'s /compact 16 minutes before its compaction line and an idle one a minute after it,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, agent, _) = await chatOf(
            fixtureLines('claude/compacted.jsonl'),
          );
          await world.recordCompaction(
            agent.chatId,
            CompactionCause.pause,
            compactedAt.subtract(const Duration(minutes: 16)),
          );
          await world.recordCompaction(
            agent.chatId,
            CompactionCause.idle,
            compactedAt.add(const Duration(minutes: 1)),
          );
        });

        test(
          'when its page is read, '
          'then its compaction line is yours: neither record is its own.',
          () async {
            expect(await compactionsIn(world, agent.chatId), [
              (CompactionCause.you, 47224, 8033),
            ]);
          },
        );
      },
    );

    group(
      'Given another chat\'s record of an idle /compact 5 seconds before a Claude chat\'s compaction line,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, agent, _) = await chatOf(
            fixtureLines('claude/compacted.jsonl'),
          );
          final other = await world.launch();
          await world.recordCompaction(
            other.chatId,
            CompactionCause.idle,
            compactedAt.subtract(const Duration(seconds: 5)),
          );
        });

        test(
          'when the Claude chat\'s page is read, '
          'then its compaction line is yours.',
          () async {
            expect(await compactionsIn(world, agent.chatId), [
              (CompactionCause.you, 47224, 8033),
            ]);
          },
        );
      },
    );

    group(
      'Given a Claude chat whose context Claude compacted on its own, its window full,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          final at = DateTime.utc(2026, 11, 8, 7);
          (world, agent, _) = await chatOf([
            claudePrompt('p1', 'Go on.', at),
            claudeCompaction(
              'c1',
              at.add(const Duration(seconds: 30)),
              trigger: 'auto',
              before: 167000,
              after: 12000,
            ),
            claudeReply(
              'r1',
              'Done.',
              at.add(const Duration(seconds: 40)),
              tokens: 14000,
            ),
          ]);
        });

        test(
          'when its page is read, '
          'then its compaction line is the full window\'s.',
          () async {
            expect(await compactionsIn(world, agent.chatId), [
              (CompactionCause.fullWindow, 167000, 12000),
            ]);
          },
        );
      },
    );

    group('Given a Codex chat whose transcript is the compacted probe\'s,', () {
      late CompactionWorld world;
      late AgentView agent;

      setUpAll(() async {
        (world, agent, _) = await chatOf(
          fixtureLines('codex/compacted.jsonl'),
          kind: AgentKind.codex,
        );
      });

      test(
        'when its page is read, '
        'then its compaction line is the full window\'s, its context before it the last token count\'s, and none after.',
        () async {
          expect(await compactionsIn(world, agent.chatId), [
            (CompactionCause.fullWindow, 23048, null),
          ]);
        },
      );
    });

    group(
      'Given a watched Claude chat, and the server\'s record of an idle /compact,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        late List<ChatEvent> events;
        final at = DateTime.utc(2026, 11, 8, 8);

        setUpAll(() async {
          (world, agent, path) = await chatOf([
            claudePrompt('p1', 'Write it.', at),
            claudeReply(
              'r1',
              'Written.',
              at.add(const Duration(seconds: 10)),
              tokens: 140000,
            ),
            claudeTurnEnd('e1', at.add(const Duration(seconds: 11))),
          ]);
          events = [];
          final watching = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watching.cancel);
          await until(() => events.isNotEmpty);
          await world.recordCompaction(
            agent.chatId,
            CompactionCause.idle,
            at.add(const Duration(minutes: 50, seconds: 11)),
          );
        });

        group('when its compaction line comes,', () {
          late List<ChatItem> lines;

          setUpAll(() async {
            await appendLines(path, [
              claudePrompt(
                'p2',
                '/compact',
                at.add(const Duration(minutes: 50, seconds: 11)),
              ),
              claudeCompaction(
                'c2',
                at.add(const Duration(minutes: 51)),
                trigger: 'manual',
                before: 141000,
                after: 9000,
              ),
            ]);
            await until(
              () => events.any(
                (event) => (event.items ?? []).any((item) => item.id == 'c2'),
              ),
            );
            lines = [
              for (final event in events)
                for (final item in event.items ?? <ChatItem>[])
                  if (item.kind == ChatItemKind.compaction) item,
            ];
          });

          test(
            'then the stream brings it as the idle rule\'s, with the context before and after it.',
            () {
              expect(
                [
                  for (final line in lines)
                    (
                      line.id,
                      line.compactionCause,
                      line.contextBefore,
                      line.contextAfter,
                    ),
                ],
                [('c2', CompactionCause.idle, 141000, 9000)],
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
