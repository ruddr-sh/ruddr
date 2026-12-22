import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/link_lines.dart';

/// An artifact's chip from Claude's frame-links (S105): Claude writes one
/// during each publish of an artifact, between the publish's call and its
/// result, with no uuid, and each draws the artifact's chip where it went
/// by, under an id of its own, so none moves however its chat is read; its
/// publishes' own lines stay as they were. The transcripts are made up,
/// their frame-links from the keys the owner's records show.
void main() {
  withServerpod(
    'An artifact\'s chip from Claude\'s frame-link',
    (builder, _) {
      DateTime at(int minute) => DateTime.utc(2026, 11, 14, 9, minute);
      const chart = 'https://claude.ai/artifact/5e6f7a8b';
      const file = '/work/demo/sync_times.html';

      group(
        'Given a Claude chat whose agent published an artifact, with Claude\'s frame-link of it, which carries no uuid, between the publish\'s call and its result, and a frame-link with no address before them,',
        () {
          late ChatWorld world;
          late int chatId;

          setUpAll(() async {
            world = await ChatWorld.start(builder);
            final agent = await world.launch();
            chatId = agent.chatId;
            final path = '${(await scratchFolder()).path}/one.jsonl';
            final publish = claudePublish(
              'toolu_chart',
              url: chart,
              title: 'Sync times',
              path: file,
              seq: 1,
              at: at(10),
            );
            await writeLines(path, [
              claudePrompt('ask', 'Chart the sync times', at(0)),
              claudeArtifactCount(count: 0, session: 'one', at: at(5)),
              publish.first,
              claudeFrameLink(
                url: chart,
                title: 'Sync times',
                path: file,
                count: 1,
                session: 'one',
                at: at(10),
              ),
              publish.last,
            ]);
            await world.labelSession(agent.id, sessionId: 'one', path: path);
          });

          group('when its page is read,', () {
            late ChatPage page;

            setUpAll(() async {
              page = await world.streams.page(chatId);
            });

            test(
              'then it holds the artifact\'s chip once, with its address, title and file.',
              () {
                expect(
                  [
                    for (final item in page.items)
                      if (item.kind == ChatItemKind.artifact)
                        (
                          item.artifactUrl,
                          item.artifactTitle,
                          item.artifactPath,
                        ),
                  ],
                  [(chart, 'Sync times', file)],
                );
              },
            );

            test(
              'then the publish\'s call and result stay as they were, with the chip between them.',
              () {
                expect(
                  [
                    for (final item in page.items)
                      (item.kind, item.toolCallId, item.artifactUrl),
                  ],
                  [
                    (ChatItemKind.userText, null, null),
                    (ChatItemKind.toolCall, 'toolu_chart', null),
                    (ChatItemKind.artifact, null, chart),
                    (ChatItemKind.toolResult, 'toolu_chart', chart),
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat whose agent published one artifact twice, each publish with Claude\'s frame-link of it, the second retitled,',
        () {
          late ChatWorld world;
          late int chatId;

          setUpAll(() async {
            world = await ChatWorld.start(builder);
            final agent = await world.launch();
            chatId = agent.chatId;
            final path = '${(await scratchFolder()).path}/twice.jsonl';
            final first = claudePublish(
              'toolu_one',
              url: chart,
              title: 'Sync times',
              path: file,
              seq: 1,
              at: at(10),
            );
            final second = claudePublish(
              'toolu_two',
              url: chart,
              title: 'Sync times by batch',
              path: file,
              seq: 2,
              at: at(20),
            );
            await writeLines(path, [
              claudePrompt('ask', 'Chart the sync times', at(0)),
              first.first,
              claudeFrameLink(
                url: chart,
                title: 'Sync times',
                path: file,
                count: 1,
                session: 'twice',
                at: at(10),
              ),
              first.last,
              claudePrompt('split', 'Split them by batch', at(15)),
              second.first,
              claudeFrameLink(
                url: chart,
                title: 'Sync times by batch',
                path: file,
                count: 1,
                session: 'twice',
                at: at(20),
              ),
              second.last,
            ]);
            await world.labelSession(agent.id, sessionId: 'twice', path: path);
          });

          group('when its page is read,', () {
            late ChatPage page;

            setUpAll(() async {
              page = await world.streams.page(chatId);
            });

            test(
              'then it holds a chip at each publish, each with its own frame-link\'s title and time.',
              () {
                expect(
                  [
                    for (final item in page.items)
                      if (item.kind == ChatItemKind.artifact ||
                          item.kind == ChatItemKind.toolCall)
                        (
                          item.kind,
                          item.toolCallId,
                          item.artifactTitle,
                          item.at,
                        ),
                  ],
                  [
                    (ChatItemKind.toolCall, 'toolu_one', null, at(10)),
                    (ChatItemKind.artifact, null, 'Sync times', at(10)),
                    (ChatItemKind.toolCall, 'toolu_two', null, at(20)),
                    (
                      ChatItemKind.artifact,
                      null,
                      'Sync times by batch',
                      at(20),
                    ),
                  ],
                );
              },
            );

            test('then each chip has an id of its own.', () {
              final ids = [
                for (final item in page.items)
                  if (item.kind == ChatItemKind.artifact) item.id,
              ];

              expect((ids.length, ids.toSet().length), (2, 2));
            });

            test(
              'then both publishes\' calls and results stay as they were.',
              () {
                expect(
                  [
                    for (final item in page.items)
                      if (item.kind == ChatItemKind.toolCall ||
                          item.kind == ChatItemKind.toolResult)
                        (item.kind, item.toolCallId, item.artifactTitle),
                  ],
                  [
                    (ChatItemKind.toolCall, 'toolu_one', null),
                    (ChatItemKind.toolResult, 'toolu_one', 'Sync times'),
                    (ChatItemKind.toolCall, 'toolu_two', null),
                    (
                      ChatItemKind.toolResult,
                      'toolu_two',
                      'Sync times by batch',
                    ),
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat whose agent published one artifact twice, each publish with Claude\'s frame-link of it, four long replies between them, on a server whose pages read 512-byte windows, at least 3 items each,',
        () {
          late ChatWorld world;
          late int chatId;

          setUpAll(() async {
            world = await ChatWorld.start(
              builder,
              pager: (adapter) =>
                  TranscriptPager(adapter: adapter, window: 512, minItems: 3),
            );
            final agent = await world.launch();
            chatId = agent.chatId;
            final path = '${(await scratchFolder()).path}/apart.jsonl';
            final first = claudePublish(
              'toolu_one',
              url: chart,
              title: 'Sync times',
              path: file,
              seq: 1,
              at: at(10),
            );
            final second = claudePublish(
              'toolu_two',
              url: chart,
              title: 'Sync times',
              path: file,
              seq: 2,
              at: at(30),
            );
            await writeLines(path, [
              claudePrompt('ask', 'Chart the sync times', at(0)),
              first.first,
              claudeFrameLink(
                url: chart,
                title: 'Sync times',
                path: file,
                count: 1,
                session: 'apart',
                at: at(10),
              ),
              first.last,
              for (var reply = 1; reply <= 4; reply++)
                claudeReply(
                  'reply-$reply',
                  'Batch $reply: ${'the sync took longer with each batch. ' * 12}',
                  at(10 + reply),
                  tokens: 30000,
                ),
              second.first,
              claudeFrameLink(
                url: chart,
                title: 'Sync times',
                path: file,
                count: 1,
                session: 'apart',
                at: at(30),
              ),
              second.last,
            ]);
            await world.labelSession(agent.id, sessionId: 'apart', path: path);
          });

          group('when its pages are read, from its newest to its start,', () {
            late List<ChatPage> pages;

            setUpAll(() async {
              pages = [await world.streams.page(chatId)];
              while (pages.last.before != null) {
                pages.add(
                  await world.streams.page(chatId, before: pages.last.before),
                );
              }
            });

            test(
              'then two of them hold a chip each, under ids no other page holds.',
              () {
                final chips = [
                  for (final page in pages)
                    [
                      for (final item in page.items)
                        if (item.kind == ChatItemKind.artifact) item.id,
                    ],
                ].where((ids) => ids.isNotEmpty).toList();

                expect(
                  (chips.length, chips.expand((ids) => ids).toSet().length),
                  (2, 2),
                );
              },
            );
          });
        },
      );

      group(
        'Given a watched Claude chat whose agent published an artifact, with Claude\'s frame-link of it, then four long replies, on a server whose pages read 512-byte windows, at least 3 items each, its newest page read,',
        () {
          late ChatWorld world;
          late int chatId;
          late String path;
          late ChatPage newest;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await ChatWorld.start(
              builder,
              pager: (adapter) =>
                  TranscriptPager(adapter: adapter, window: 512, minItems: 3),
            );
            final agent = await world.launch();
            chatId = agent.chatId;
            path = '${(await scratchFolder()).path}/live.jsonl';
            final first = claudePublish(
              'toolu_one',
              url: chart,
              title: 'Sync times',
              path: file,
              seq: 1,
              at: at(10),
            );
            await writeLines(path, [
              claudePrompt('ask', 'Chart the sync times', at(0)),
              first.first,
              claudeFrameLink(
                url: chart,
                title: 'Sync times',
                path: file,
                count: 1,
                session: 'live',
                at: at(10),
              ),
              first.last,
              for (var reply = 1; reply <= 4; reply++)
                claudeReply(
                  'reply-$reply',
                  'Batch $reply: ${'the sync took longer with each batch. ' * 12}',
                  at(10 + reply),
                  tokens: 30000,
                ),
            ]);
            await world.labelSession(agent.id, sessionId: 'live', path: path);
            // Held by its chat before it's watched (L508).
            await world.holdsTranscript(chatId, path);
            newest = await world.streams.page(chatId);
            events = [];
            final watching = world.streams.watch(chatId).listen(events.add);
            addTearDown(watching.cancel);
            await until(() => events.isNotEmpty);
          });

          group(
            'when its agent publishes it again, retitled, with its frame-link, and its older pages are read on from its newest page,',
            () {
              late List<ChatItem> streamed;
              late List<String> taken;
              late List<ChatItem> older;
              late ChatPage again;

              setUpAll(() async {
                final second = claudePublish(
                  'toolu_two',
                  url: chart,
                  title: 'Sync times by batch',
                  path: file,
                  seq: 2,
                  at: at(20),
                );
                await appendLines(path, [
                  second.first,
                  claudeFrameLink(
                    url: chart,
                    title: 'Sync times by batch',
                    path: file,
                    count: 1,
                    session: 'live',
                    at: at(20),
                  ),
                  second.last,
                ]);
                await until(
                  () => events.any(
                    (event) => (event.items ?? []).any(
                      (item) => item.id == 'toolu_two-result',
                    ),
                  ),
                );
                streamed = [
                  for (final event in events)
                    for (final item in event.items ?? <ChatItem>[])
                      if (item.kind == ChatItemKind.artifact) item,
                ];
                taken = [for (final event in events) ...?event.removedIds];
                older = [];
                for (var before = newest.before; before != null;) {
                  final page = await world.streams.page(chatId, before: before);
                  older.insertAll(0, page.items);
                  before = page.before;
                }
                again = await world.streams.page(chatId);
              });

              test(
                'then the stream brings the second publish\'s chip, with its new title, and takes no chip away.',
                () {
                  expect(
                    [
                      [
                        for (final item in streamed)
                          (item.artifactTitle, item.at),
                      ],
                      [
                        for (final item in streamed)
                          if (taken.contains(item.id)) item.id,
                      ],
                    ],
                    [
                      [('Sync times by batch', at(20))],
                      <String>[],
                    ],
                  );
                },
              );

              test(
                'then the older pages hold the first publish\'s chip alone, under an id other than the stream\'s chip\'s.',
                () {
                  expect(
                    [
                      for (final item in older)
                        if (item.kind == ChatItemKind.artifact)
                          (
                            item.artifactTitle,
                            item.at,
                            item.id == streamed.single.id,
                          ),
                    ],
                    [('Sync times', at(10), false)],
                  );
                },
              );

              test(
                'then its newest page holds the second publish\'s chip under the id the stream gave it.',
                () {
                  expect(
                    [
                      for (final item in again.items)
                        if (item.kind == ChatItemKind.artifact) item.id,
                    ],
                    [streamed.single.id],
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
