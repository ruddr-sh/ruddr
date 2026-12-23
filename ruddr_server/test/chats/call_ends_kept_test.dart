import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd, claudeWork;
import 'support/model_world.dart';

/// A call's end reaches it wherever it's held, and inserts it nowhere
/// (S279): one on an older page of a chat's kept turn runs no more once
/// that page is read again, and neither the chat's models nor its stream
/// tell it again, as neither holds it.
void main() {
  withServerpod(
    'A call\'s end, wherever it\'s held',
    (builder, _) {
      group(
        'Given a working Claude chat, its pages two items at least, read in windows of 256 bytes, scanning 300 bytes at most, whose record holds your message "Run the check.", its Bash call running, and its replies "Progress 0." to "Progress 5.", its turn kept, the call on an older page, and the app watching its models and its stream,',
        () {
          late ModelWorld world;
          late AgentView agent;
          late String path;
          late String cursor;
          late ModelStream models;
          late List<ChatEvent> stream;

          setUpAll(() async {
            world = await ModelWorld.start(
              builder,
              pager: (adapter) => TranscriptPager(
                adapter: adapter,
                minItems: 2,
                window: 256,
                firstWindow: 256,
                maxScan: 300,
              ),
            );
            final chats = world.chats;
            agent = await chats.launch(kind: AgentKind.claude);
            chats.terminals.status(agent.id, 'working');
            path = await chats.recordFor(agent, [
              claudePrompt(
                'p1',
                'Run the check.',
                DateTime.utc(2026, 12, 2, 9),
              ),
              claudeWork(
                'call-1',
                DateTime.utc(2026, 12, 2, 9, 1),
                size: 5,
              ).first,
              for (final (index, word) in [
                'Progress 0.',
                'Progress 1.',
                'Progress 2.',
                'Progress 3.',
                'Progress 4.',
                'Progress 5.',
              ].indexed)
                claudeReply(
                  'r$index',
                  word,
                  DateTime.utc(2026, 12, 2, 9, index + 2),
                  tokens: 1000 + index,
                ),
            ], session: 'call-ends');
            await until(
              () =>
                  chats.list.rowOf(agent.chatId)?.latestMessage ==
                  'Progress 5.',
              what: 'its rail read the record',
            );
            var page = await chats.streams.page(agent.chatId);
            while (page.before != null) {
              final before = page.before!;
              page = await chats.streams.page(agent.chatId, before: before);
              if (page.items.any((item) => item.toolCallId == 'call-1')) {
                cursor = before;
              }
            }
            models = world.watch();
            await models.modelOf(agent.chatId);
            stream = <ChatEvent>[];
            final watching = chats.streams
                .watch(agent.chatId)
                .listen(stream.add);
            addTearDown(watching.cancel);
            // Its stream begun, so it tells what its transcript records next:
            // a watch's tail starts where the chat's tail stands (S563).
            await until(
              () => stream.any((event) => event.kind == ChatEventKind.resync),
              what: 'its resync',
            );
          });

          group(
            'when its turn ends without a result, the watchers receive its next reply "Noted.", and the app reads the older page,',
            () {
              late List<ChatItem> told;
              late ChatPage kept;
              late ChatPage fresh;

              setUpAll(() async {
                final from = models.after(agent.chatId).length;
                await appendLines(path, [
                  claudeTurnEnd('end', DateTime.utc(2026, 12, 2, 9, 8)),
                ]);
                await until(
                  () => stream.any(
                    (event) => event.kind == ChatEventKind.turnFinished,
                  ),
                  what: 'its turn\'s end told',
                );
                await appendLines(path, [
                  claudeReply(
                    'noted',
                    'Noted.',
                    DateTime.utc(2026, 12, 2, 9, 9),
                    tokens: 1010,
                  ),
                ]);
                bool notes(Iterable<ChatItem> items) =>
                    items.any((item) => item.id == 'noted');
                await until(
                  () =>
                      notes([
                        for (final event in stream) ...?event.items,
                      ]) &&
                      notes([
                        for (final event
                            in models.after(agent.chatId).skip(from))
                          ...?event.items,
                      ]),
                  what: 'both told "Noted."',
                );
                told = [
                  for (final event in stream) ...?event.items,
                  for (final event in models.after(agent.chatId).skip(from))
                    ...?event.items,
                ];
                kept = await world.chats.streams.page(
                  agent.chatId,
                  before: cursor,
                );
                world.chats.transcripts.keepsNewest = (_) => false;
                fresh = await world.chats.streams.page(
                  agent.chatId,
                  before: cursor,
                );
              });

              test(
                'then its Bash call runs no more there, as on the page read from its transcript now.',
                () {
                  bool? running(ChatPage page) => page.items
                      .where((item) => item.toolCallId == 'call-1')
                      .singleOrNull
                      ?.running;

                  expect([running(kept), running(fresh)], [false, false]);
                },
              );

              test(
                'then neither its models nor its stream told the call again.',
                () {
                  expect(
                    [
                      for (final item in told)
                        if (item.toolCallId == 'call-1') item.id,
                    ],
                    isEmpty,
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a working Antigravity chat whose newest page was kept empty, then S259\'s probe conversation, its call of `touch denied.txt` you denied on its dialog, which no step ends, and the turns after it, read by its rail as agy wrote it,',
        () {
          late ModelWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await ModelWorld.start(builder);
            final chats = world.chats;
            agent = await chats.launch(kind: AgentKind.antigravity);
            chats.terminals.status(agent.id, 'working');
            final steps = Kit.named(
              'antigravity',
            ).lines('transcripts/probe.jsonl').toList();
            final path = await chats.recordFor(
              agent,
              const [],
              session: 'c0ffee00-0000-4000-8000-000000000279',
            );
            await chats.streams.page(agent.chatId);
            await appendLines(path, steps);
            final reply = [
              for (final item in (await const TranscriptPager(
                adapter: AntigravityAdapter(),
              ).page([TranscriptFile(key: 'probe', path: path)])).items)
                if (item.kind == ChatItemKind.assistantText) item.text,
            ].last;
            await until(
              () => chats.list.rowOf(agent.chatId)?.latestMessage == reply,
              what: 'its rail read the probe',
            );
          });

          group(
            'when the app reads its newest page from the cache and from the transcript,',
            () {
              late ChatPage kept;
              late ChatPage fresh;

              setUpAll(() async {
                kept = await world.chats.streams.page(agent.chatId);
                world.chats.transcripts.keepsNewest = (_) => false;
                fresh = await world.chats.streams.page(agent.chatId);
              });

              test('then both hold the same items, each as the other.', () {
                expect(
                  [for (final item in kept.items) (item.id, item.running)],
                  [for (final item in fresh.items) (item.id, item.running)],
                );
              });

              test(
                'then its call of `touch denied.txt` runs in neither.',
                () {
                  expect(
                    [
                      for (final page in [kept, fresh])
                        for (final item in page.items)
                          if (item.toolSummary == 'touch denied.txt')
                            item.running,
                    ],
                    [false, false],
                  );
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
