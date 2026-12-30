import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show askNote, typedNote;
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/compaction_world.dart'
    show claudeImagePrompt, claudeImageSources, claudePopAll, claudePrompt;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/picture_ids.dart';
import 'support/fixtures.dart';
import 'support/held_reads.dart';

/// The folder probe 17's images were in: chat 17's, under its scratch
/// images folder.
const probeFolder = '/dev/shm/s72probe/images/17';

/// The folder S78's probe's images were in: chat 17's too, under its own
/// scratch images folder.
const s78ProbeFolder = '/dev/shm/s78probe/images/17';

/// The folder S369's probe's images were in: chat 17's too, under its own
/// scratch images folder.
const s369ProbeFolder = '/dev/shm/s369probe/images/17';

/// The lines of the probe fixture [name], each image path in [probeFolder],
/// [s78ProbeFolder] or [s369ProbeFolder] moved to [folder], and each of
/// [sent], a [png] the test sent as it was in the probe, when and by its name,
/// under the id it's kept by now ([saved]).
List<String> linesIn(
  String name,
  String folder, {
  List<(String at, String name)> sent = const [],
}) => [
  for (final line in fixtureLines(name))
    sent.fold(
      line
          .replaceAll(probeFolder, folder)
          .replaceAll(s78ProbeFolder, folder)
          .replaceAll(s369ProbeFolder, folder),
      (line, each) =>
          line.replaceAll('${each.$1}-${each.$2}', saved(each.$1, each.$2)),
    ),
];

/// The id [png], sent as [name], is kept by, come [at].
String saved(String at, String name) =>
    pictureId(at, name, Uint8List.sublistView(png));

/// Your note with an image on a review, as Claude's line keeps it.
const noteWithImage =
    'pr-harbor-11 note n1 on lib/dock.dart:1 · “Too long” · '
    "[image 1] is this message's image 1";

/// S78's three short paragraphs (docs/probes/s78-probe.txt), a blank line
/// between each.
const shortParagraphs =
    'Reply with one word: the main color of this image.\n'
    '\n'
    'It is a small square of one color.\n'
    '\n'
    'Answer with the color alone.';

/// A paragraph of S78's probe's long message (docs/probes/s78-probe.txt),
/// which the message holds five times.
const filler =
    'This paragraph is filler for a probe of how a message of several '
    'paragraphs comes back after it is sent. It asks for nothing and needs '
    'no answer of its own. ';

/// The first bytes of a PNG: what the server knows one by.
final png = ByteData.sublistView(
  Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1]),
);

/// A chat world whose images are kept in a scratch folder's `images`, by a
/// store whose clock reads [now]: returns it and that folder. Each message
/// queued in it is one Ruddr typed (S220), as each test's own message is,
/// though the probes' lines it writes after date them by the probe's clock.
/// A message with images holds its agent's lane a second at most, where
/// the server holds it 10 s for its line: each test writes its transcript
/// once its send is done, so the hold always runs out (S447).
Future<(ChatWorld, String)> imagesWorld(
  TestSessionBuilder builder, {
  DateTime Function()? now,
}) async {
  final images = '${(await scratchFolder()).path}/images';
  final world = await ChatWorld.start(
    builder,
    images: ChatImages(directory: images, now: now),
    typedByRuddr: typedThroughHcIn,
    pasteHold: const Duration(seconds: 1),
  );
  return (world, images);
}

/// Launches a Claude chat and reports it ready, idle, as hc does.
Future<AgentView> readyChatIn(ChatWorld world) async {
  final agent = await world.launch();
  world.terminals.status(agent.id, 'idle');
  await until(
    () => world.agents.agents[agent.id]?.status?.state == AgentState.idle,
  );
  return agent;
}

/// [agentId]'s transcript, at [path], labelled as its session's.
Future<void> follow(ChatWorld world, String agentId, String path) =>
    world.labelSession(agentId, sessionId: 's72-probe', path: path);

/// What item [id] of [items] shows, its newest: its text, then its images.
List<Object?> shown(List<ChatItem> items, String id) {
  final item = items.lastWhere((item) => item.id == id);
  return [item.text, item.images];
}

/// The items of [events], in order.
List<ChatItem> itemsOf(List<ChatEvent> events) => [
  for (final event in events) ...?event.items,
];

/// Claude's line queueing your message [prompt], one image's placeholder
/// and its words, at [at] (SPEC §9.4).
String enqueueLine(String prompt, DateTime at) => jsonEncode({
  'type': 'queue-operation',
  'operation': 'enqueue',
  'timestamp': at.toIso8601String(),
  'content': prompt,
});

/// Claude's line taking [prompt] from its queue mid-turn at [at], as
/// delivery [id].
String removeLine(String prompt, DateTime at, String id) => jsonEncode({
  'type': 'queue-operation',
  'operation': 'remove',
  'timestamp': at.toIso8601String(),
  'content': prompt,
  'deliveryId': id,
});

/// Claude's line for [prompt] with its image, sent at [at] and taken
/// mid-turn as delivery [id]: no path anywhere (probe 17).
String takenLine(String id, String prompt, DateTime at) => jsonEncode({
  'type': 'attachment',
  'uuid': 'line-$id',
  'timestamp': at.toIso8601String(),
  'attachment': {
    'type': 'queued_command',
    'prompt': [
      {'type': 'text', 'text': prompt},
      {'type': 'image'},
    ],
    'delivery_id': id,
    'commandMode': 'prompt',
  },
});

/// Has [world]'s chat [chatId]'s agent typed [name] alone.
Future<void> sendAlone(ChatWorld world, int chatId, String name) =>
    world.agents.sendToChat(
      chatId,
      '',
      images: [ChatImage(name: name, bytes: png)],
    );

/// A message's images read back (S72, probe 17): the chat shows the
/// chat's own images a message of yours carried, by their ids, after its
/// words. Claude attaches an image from a path on a line of its own and
/// records its path on its next line when it takes the message at rest,
/// and nowhere when it takes it mid-turn, where the server's note of what
/// it typed tells them; Codex keeps a path among the words and opens it
/// itself, or attaches one pasted alone with its path. An image that isn't
/// the chat's own stays `[image]`.
///
/// And the words of a message with images come back as its agent got them
/// (S78; docs/probes/s78-probe.txt): Claude's without its placeholders,
/// which it writes at the start; Codex's as typed. A stand-in for A66's
/// numbered token stays where it stands in both, as do words of yours that
/// hold a placeholder's text. Claude's paste drops every blank line of a
/// message it attaches an image from, as S78's recordings, typed before
/// S369, show; since S369, each blank line goes into Claude holding a
/// zero-width space, which its paste keeps and its line drops, so the
/// message comes back with its blank lines (docs/probes/s369-probe.md).
void main() {
  withServerpod('Images read back', (builder, _) {
    group(
      'Given a Claude chat whose transcript is probe 17\'s, its images\' paths in the chat\'s folder,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          final String images;
          (world, images) = await imagesWorld(builder);
          agent = await world.launch();
          final path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(
            path,
            linesIn('claude/image_paths.jsonl', '$images/${agent.chatId}'),
          );
          await follow(world, agent.id, path);
        });

        group('when its page is read,', () {
          late List<ChatItem> items;

          setUpAll(() async {
            items = (await world.streams.page(agent.chatId)).items;
          });

          test(
            'then the message with words and an image shows the words and that image.',
            () {
              expect(shown(items, 'beffd05f-37f7-4e68-ad4f-5ee54b2cf85f'), [
                'Reply with one word: the main color of this image.',
                ['20261111T160000.000Z-claude-blue.png'],
              ]);
            },
          );

          test('then the image sent alone shows that image with no words.', () {
            expect(shown(items, 'ee3d7e1f-a9ab-4025-a542-029f834faaa6'), [
              '',
              ['20261111T160100.000Z-claude-green.png'],
            ]);
          });

          test(
            'then the message with two images shows its words and both, in order.',
            () {
              expect(shown(items, '4414ccef-da05-45bc-aff8-df3cf317a2f8'), [
                'Reply with two words: the main colors of these images, in order.',
                [
                  '20261111T160200.000Z-claude-yellow.png',
                  '20261111T160300.000Z-claude-purple.png',
                ],
              ]);
            },
          );
        });
      },
    );

    group('Given a watched Claude chat, its images kept in a folder,', () {
      late String path;
      late String images;
      late int chatId;
      late List<ChatEvent> events;

      setUpAll(() async {
        final ChatWorld world;
        (world, images) = await imagesWorld(builder);
        final agent = await world.launch();
        chatId = agent.chatId;
        path = '${(await scratchFolder()).path}/claude.jsonl';
        await writeLines(path, []);
        await follow(world, agent.id, path);
        events = [];
        final watch = world.streams.watch(chatId).listen(events.add);
        addTearDown(watch.cancel);
        await until(() => events.isNotEmpty);
      });

      group(
        'when its transcript records probe 17\'s message with an image, then, later, the line naming its path,',
        () {
          setUpAll(() async {
            final lines = linesIn(
              'claude/image_paths.jsonl',
              '$images/$chatId',
            );
            await appendLines(path, lines.take(8));
            await until(
              () =>
                  itemsOf(
                    events,
                  ).any(
                    (item) => item.id == 'beffd05f-37f7-4e68-ad4f-5ee54b2cf85f',
                  ),
            );
            await appendLines(path, lines.skip(8).take(8));
            await until(
              () => itemsOf(events).any(
                (item) =>
                    item.id == 'beffd05f-37f7-4e68-ad4f-5ee54b2cf85f' &&
                    item.images != null,
              ),
            );
          });

          test(
            'then the stream sends the message again, showing its words and its image.',
            () {
              expect(
                shown(itemsOf(events), 'beffd05f-37f7-4e68-ad4f-5ee54b2cf85f'),
                [
                  'Reply with one word: the main color of this image.',
                  ['20261111T160000.000Z-claude-blue.png'],
                ],
              );
            },
          );
        },
      );
    });

    group(
      'Given a watched Claude chat its agent was typed probe 17\'s two mid-turn messages into, '
      '"Reply with one word: the main color of this image." with blue.png at 16:05:20.000 '
      'and green.png alone at 16:05:20.050, both before Claude took either, '
      'and whose transcript then recorded Claude queueing and taking both, as the watch saw,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          var now = DateTime.utc(2026, 11, 11, 16, 5, 20);
          (world, _) = await imagesWorld(builder, now: () => now);
          agent = await readyChatIn(world);
          final path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(path, []);
          await follow(world, agent.id, path);
          final events = <ChatEvent>[];
          final watch = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty);
          await world.agents.sendToChat(
            agent.chatId,
            'Reply with one word: the main color of this image.',
            images: [ChatImage(name: 'blue.png', bytes: png)],
          );
          now = DateTime.utc(2026, 11, 11, 16, 5, 20, 50);
          await world.agents.sendToChat(
            agent.chatId,
            '',
            images: [ChatImage(name: 'green.png', bytes: png)],
          );
          await appendLines(
            path,
            fixtureLines('claude/image_paths_mid_turn.jsonl'),
          );
          await until(
            () => itemsOf(
              events,
            ).any((item) => item.id == '1c807c28-3d13-4cef-a272-5d222fc2e704'),
          );
        });

        group('when its page is read,', () {
          late List<ChatItem> items;

          setUpAll(() async {
            items = (await world.streams.page(agent.chatId)).items;
          });

          test(
            'then the message with words and an image shows the words and blue.png.',
            () {
              expect(shown(items, '37df2826-2393-41bf-a65c-8d9d07590e0b'), [
                'Reply with one word: the main color of this image.',
                [saved('20261111T160520.000Z', 'blue.png')],
              ]);
            },
          );

          test('then the image sent alone shows green.png, with no words.', () {
            expect(shown(items, '1c807c28-3d13-4cef-a272-5d222fc2e704'), [
              '',
              [saved('20261111T160520.050Z', 'green.png')],
            ]);
          });
        });
      },
    );

    group(
      'Given a live Claude chat its agent was typed "Reply with one word: the main color of this image." with blue.png, '
      'which Claude still holds queued, as probe 17\'s mid-turn transcript records up to that message\'s enqueue,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, _) = await imagesWorld(
            builder,
            now: () => DateTime.utc(2026, 11, 11, 16, 5, 20, 100),
          );
          agent = await readyChatIn(world);
          await world.agents.sendToChat(
            agent.chatId,
            'Reply with one word: the main color of this image.',
            images: [ChatImage(name: 'blue.png', bytes: png)],
          );
          final path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(
            path,
            fixtureLines('claude/image_paths_mid_turn.jsonl').take(39),
          );
          await follow(world, agent.id, path);
        });

        group('when the app opens its watch,', () {
          late ChatEvent first;

          setUpAll(() async {
            first = await untilDone(
              world.streams.watch(agent.chatId).first,
              'the chat\'s first event',
            );
          });

          test(
            'then its first event\'s queued message shows its words and blue.png.',
            () {
              final queued = first.items!.singleWhere((item) => item.queued);

              expect(
                [queued.text, queued.images],
                [
                  'Reply with one word: the main color of this image.',
                  [saved('20261111T160520.100Z', 'blue.png')],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a watched Claude chat at work, its images\' store\'s clock at 16:10:00.000,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late List<ChatEvent> events;
        late DateTime now;

        setUpAll(() async {
          now = DateTime.utc(2026, 11, 11, 16, 10);
          (world, _) = await imagesWorld(builder, now: () => now);
          agent = await readyChatIn(world);
          world.terminals.status(agent.id, 'working');
          path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(path, []);
          await follow(world, agent.id, path);
          events = [];
          final watch = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty);
        });

        group(
          'when its agent is typed first.png alone, then, at 16:10:00.020, second.png alone, '
          'and Claude queues both, at 16:10:00.060 and 16:10:00.080,',
          () {
            setUpAll(() async {
              await sendAlone(world, agent.chatId, 'first.png');
              now = DateTime.utc(2026, 11, 11, 16, 10, 0, 20);
              await sendAlone(world, agent.chatId, 'second.png');
              await appendLines(path, [
                enqueueLine(
                  '[Image #1]',
                  DateTime.utc(2026, 11, 11, 16, 10, 0, 60),
                ),
                enqueueLine(
                  '[Image #1]',
                  DateTime.utc(2026, 11, 11, 16, 10, 0, 80),
                ),
              ]);
              await until(
                () => itemsOf(events).where((item) => item.queued).length == 2,
              );
            });

            test(
              'then its queued messages show first.png, then second.png.',
              () {
                expect(
                  [
                    for (final item in itemsOf(events))
                      if (item.queued) item.images,
                  ],
                  [
                    [saved('20261111T161000.000Z', 'first.png')],
                    [saved('20261111T161000.020Z', 'second.png')],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat at work whose agent was typed first.png alone, then second.png alone, as Ruddr\'s server stopped, and Claude queued both and took each mid-turn while it was away,',
      () {
        late ChatWorld before;
        late String images;
        late AgentView agent;

        setUpAll(() async {
          var now = DateTime.utc(2026, 11, 11, 16, 10);
          (before, images) = await imagesWorld(builder, now: () => now);
          agent = await readyChatIn(before);
          before.terminals.status(agent.id, 'working');
          final path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(path, [
            claudePrompt('quay', 'Check the quay.', now),
          ]);
          await follow(before, agent.id, path);
          await until(
            () => before.list.follows(agent.chatId),
            what: 'its tail following its transcript',
          );
          await sendAlone(before, agent.chatId, 'first.png');
          now = DateTime.utc(2026, 11, 11, 16, 10, 0, 20);
          await sendAlone(before, agent.chatId, 'second.png');
          await before.close();
          final takenAt = DateTime.utc(2026, 11, 11, 16, 10, 20);
          await appendLines(path, [
            enqueueLine(
              '[Image #1]',
              DateTime.utc(2026, 11, 11, 16, 10, 0, 60),
            ),
            enqueueLine(
              '[Image #1]',
              DateTime.utc(2026, 11, 11, 16, 10, 0, 80),
            ),
            removeLine('[Image #1]', takenAt, 'first-taken'),
            takenLine('first-taken', '[Image #1]', takenAt),
            removeLine('[Image #1]', takenAt, 'second-taken'),
            takenLine('second-taken', '[Image #1]', takenAt),
          ]);
        });

        test(
          'when the server starts again and follows its transcript, and its page is read, '
          'then the first it took shows first.png, the second second.png (S919).',
          () async {
            final again = await ChatWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              images: ChatImages(
                directory: images,
                now: () => DateTime.utc(2026, 11, 11, 16, 11),
              ),
              typedByRuddr: typedThroughHcIn,
              pasteHold: const Duration(seconds: 1),
            );
            await until(
              () => again.list.follows(agent.chatId),
              what: 'its tail following its transcript again',
            );
            final page = await again.streams.page(agent.chatId);

            expect(
              [
                shown(page.items, 'first-taken').last,
                shown(page.items, 'second-taken').last,
              ],
              [
                [saved('20261111T161000.000Z', 'first.png')],
                [saved('20261111T161000.020Z', 'second.png')],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a watched Claude chat at work whose agent was typed first.png alone, which Claude queued and Up pulled back, then second.png alone, which Claude queued,',
      () {
        final queuedAt = DateTime.utc(2026, 11, 11, 16, 10, 0, 60);
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late List<ChatEvent> events;

        setUpAll(() async {
          var now = DateTime.utc(2026, 11, 11, 16, 10);
          (world, _) = await imagesWorld(builder, now: () => now);
          agent = await readyChatIn(world);
          world.terminals.status(agent.id, 'working');
          path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(path, []);
          await follow(world, agent.id, path);
          events = [];
          final watch = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty, what: 'its chat watched');
          await sendAlone(world, agent.chatId, 'first.png');
          await appendLines(path, [
            enqueueLine(
              '[Image #1]',
              DateTime.utc(2026, 11, 11, 16, 10, 0, 30),
            ),
            claudePopAll(
              '[Image #1]',
              DateTime.utc(2026, 11, 11, 16, 10, 0, 40),
            ),
          ]);
          now = DateTime.utc(2026, 11, 11, 16, 10, 0, 50);
          await sendAlone(world, agent.chatId, 'second.png');
          await appendLines(path, [enqueueLine('[Image #1]', queuedAt)]);
          await until(
            () => itemsOf(events).any(
              (item) => item.queued && item.at.isAtSameMomentAs(queuedAt),
            ),
            what: 'second.png queued',
          );
        });

        test(
          'when Claude takes it mid-turn, '
          'then its line shows second.png (S919).',
          () async {
            final takenAt = DateTime.utc(2026, 11, 11, 16, 10, 20);
            await appendLines(path, [
              removeLine('[Image #1]', takenAt, 'second-taken'),
              takenLine('second-taken', '[Image #1]', takenAt),
            ]);
            await until(
              () => itemsOf(events).any((item) => item.id == 'second-taken'),
              what: 'the line Claude took it with',
            );

            expect(shown(itemsOf(events), 'second-taken').last, [
              saved('20261111T161000.050Z', 'second.png'),
            ]);
          },
        );
      },
    );

    group(
      'Given a watched Claude chat at work whose agent was typed first.png alone at 16:10:00.000, '
      'then second.png alone at 16:10:00.020, both queued by Claude,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late List<ChatEvent> events;

        setUpAll(() async {
          var now = DateTime.utc(2026, 11, 11, 16, 10);
          (world, _) = await imagesWorld(builder, now: () => now);
          agent = await readyChatIn(world);
          world.terminals.status(agent.id, 'working');
          path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(path, []);
          await follow(world, agent.id, path);
          events = [];
          final watch = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty);
          await sendAlone(world, agent.chatId, 'first.png');
          now = DateTime.utc(2026, 11, 11, 16, 10, 0, 20);
          await sendAlone(world, agent.chatId, 'second.png');
          await appendLines(path, [
            enqueueLine(
              '[Image #1]',
              DateTime.utc(2026, 11, 11, 16, 10, 0, 60),
            ),
            enqueueLine(
              '[Image #1]',
              DateTime.utc(2026, 11, 11, 16, 10, 0, 80),
            ),
          ]);
          await until(
            () => itemsOf(events).where((item) => item.queued).length == 2,
          );
        });

        group('when Claude takes both mid-turn, and its page is read,', () {
          late List<ChatItem> page;

          setUpAll(() async {
            await appendLines(path, [
              removeLine(
                '[Image #1]',
                DateTime.utc(2026, 11, 11, 16, 10, 20),
                'first-taken',
              ),
              takenLine(
                'first-taken',
                '[Image #1]',
                DateTime.utc(2026, 11, 11, 16, 10, 0, 30),
              ),
              removeLine(
                '[Image #1]',
                DateTime.utc(2026, 11, 11, 16, 10, 21),
                'second-taken',
              ),
              takenLine(
                'second-taken',
                '[Image #1]',
                DateTime.utc(2026, 11, 11, 16, 10, 0, 50),
              ),
            ]);
            await until(
              () => itemsOf(events).any((item) => item.id == 'second-taken'),
            );
            page = (await world.streams.page(agent.chatId)).items;
          });

          test(
            'then the stream shows the first it took with first.png, the second with second.png.',
            () {
              expect(
                [
                  shown(itemsOf(events), 'first-taken'),
                  shown(itemsOf(events), 'second-taken'),
                ],
                [
                  [
                    '',
                    [saved('20261111T161000.000Z', 'first.png')],
                  ],
                  [
                    '',
                    [saved('20261111T161000.020Z', 'second.png')],
                  ],
                ],
              );
            },
          );

          test(
            'then the page shows the first it took with first.png, the second with second.png.',
            () {
              expect(
                [shown(page, 'first-taken'), shown(page, 'second-taken')],
                [
                  [
                    '',
                    [saved('20261111T161000.000Z', 'first.png')],
                  ],
                  [
                    '',
                    [saved('20261111T161000.020Z', 'second.png')],
                  ],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a Claude chat at work whose transcript two more of the server\'s tails follow, the second\'s reads waiting until let go, '
      'and whose agent was typed first.png alone at 16:10:00.000, then second.png alone at 16:10:00.020,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late List<ChatItem> firstTail;
        late List<ChatItem> secondTail;
        late Completer<void> waiting;
        late Completer<void> letGo;

        setUpAll(() async {
          var now = DateTime.utc(2026, 11, 11, 16, 10);
          (world, _) = await imagesWorld(builder, now: () => now);
          agent = await readyChatIn(world);
          world.terminals.status(agent.id, 'working');
          path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(path, []);
          await follow(world, agent.id, path);
          final first = (await world.transcripts.follow(agent.chatId))!;
          firstTail = [];
          final firstReads = first.events.listen((event) {
            if (event is TailItems) firstTail.addAll(event.items);
          });
          addTearDown(() async {
            await firstReads.cancel();
            await first.close();
          });
          waiting = Completer();
          letGo = Completer();
          addTearDown(() {
            if (!letGo.isCompleted) letGo.complete();
          });
          final second = await followHeld(
            world,
            agent.chatId,
            path,
            held: () {
              if (!waiting.isCompleted) waiting.complete();
            },
            release: () => letGo.future,
          );
          secondTail = [];
          final secondReads = second.events.listen((event) {
            if (event is TailItems) secondTail.addAll(event.items);
          });
          addTearDown(() async {
            await secondReads.cancel();
            await second.close();
          });
          await sendAlone(world, agent.chatId, 'first.png');
          now = DateTime.utc(2026, 11, 11, 16, 10, 0, 20);
          await sendAlone(world, agent.chatId, 'second.png');
        });

        group(
          'when Claude queues and takes the first, which the first tail reads while the second waits, '
          'then queues and takes the second, and the page is read,',
          () {
            late List<ChatItem> page;

            setUpAll(() async {
              await appendLines(path, [
                enqueueLine(
                  '[Image #1]',
                  DateTime.utc(2026, 11, 11, 16, 10, 0, 60),
                ),
                removeLine(
                  '[Image #1]',
                  DateTime.utc(2026, 11, 11, 16, 10, 20),
                  'first-taken',
                ),
                takenLine(
                  'first-taken',
                  '[Image #1]',
                  DateTime.utc(2026, 11, 11, 16, 10, 0, 30),
                ),
              ]);
              await untilDone(waiting.future, 'the second tail\'s read');
              await until(
                () => firstTail.any((item) => item.id == 'first-taken'),
              );
              letGo.complete();
              await until(
                () => secondTail.any((item) => item.id == 'first-taken'),
              );
              await appendLines(path, [
                enqueueLine(
                  '[Image #1]',
                  DateTime.utc(2026, 11, 11, 16, 10, 0, 80),
                ),
                removeLine(
                  '[Image #1]',
                  DateTime.utc(2026, 11, 11, 16, 10, 21),
                  'second-taken',
                ),
                takenLine(
                  'second-taken',
                  '[Image #1]',
                  DateTime.utc(2026, 11, 11, 16, 10, 0, 50),
                ),
              ]);
              await until(
                () => [firstTail, secondTail].every(
                  (items) => items.any((item) => item.id == 'second-taken'),
                ),
              );
              page = (await world.streams.page(agent.chatId)).items;
            });

            test(
              'then the first tail shows the second it took with second.png.',
              () {
                expect(shown(firstTail, 'second-taken'), [
                  '',
                  [saved('20261111T161000.020Z', 'second.png')],
                ]);
              },
            );

            test(
              'then the second tail shows the second it took with second.png.',
              () {
                expect(shown(secondTail, 'second-taken'), [
                  '',
                  [saved('20261111T161000.020Z', 'second.png')],
                ]);
              },
            );

            test(
              'then the page shows the first it took with first.png, the second with second.png.',
              () {
                expect(
                  [shown(page, 'first-taken'), shown(page, 'second-taken')],
                  [
                    [
                      '',
                      [saved('20261111T161000.000Z', 'first.png')],
                    ],
                    [
                      '',
                      [saved('20261111T161000.020Z', 'second.png')],
                    ],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a watched Claude chat at work, its images kept in a folder,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String images;
        late String path;
        late List<ChatEvent> events;

        setUpAll(() async {
          (world, images) = await imagesWorld(
            builder,
            now: () => DateTime.utc(2026, 11, 11, 16, 10),
          );
          agent = await readyChatIn(world);
          world.terminals.status(agent.id, 'working');
          path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(path, []);
          await follow(world, agent.id, path);
          events = [];
          final watch = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty);
        });

        group(
          'when its agent is typed "Describe this receipt." with receipt.png, which Claude queues, then takes mid-turn, '
          'and the files the server keeps beside the chat\'s images are read,',
          () {
            late List<String> kept;

            setUpAll(() async {
              await world.agents.sendToChat(
                agent.chatId,
                'Describe this receipt.',
                images: [ChatImage(name: 'receipt.png', bytes: png)],
              );
              await appendLines(path, [
                enqueueLine(
                  '[Image #1]Describe this receipt.',
                  DateTime.utc(2026, 11, 11, 16, 10, 0, 30),
                ),
              ]);
              await until(() => itemsOf(events).any((item) => item.queued));
              await appendLines(path, [
                removeLine(
                  '[Image #1]Describe this receipt.',
                  DateTime.utc(2026, 11, 11, 16, 10, 20),
                  'receipt-taken',
                ),
                takenLine(
                  'receipt-taken',
                  '[Image #1]Describe this receipt.',
                  DateTime.utc(2026, 11, 11, 16, 10, 0, 10),
                ),
              ]);
              await until(
                () => itemsOf(events).any((item) => item.id == 'receipt-taken'),
              );
              kept = [
                for (final file in Directory(
                  images,
                ).listSync().whereType<File>())
                  file.readAsStringSync(),
              ];
            });

            test('then some are there, and none holds its words.', () {
              expect(
                [
                  kept.isNotEmpty,
                  kept.any((text) => text.contains('Describe this receipt.')),
                ],
                [true, false],
              );
            });
          },
        );
      },
    );

    group(
      'Given a watched Claude chat whose agent was typed "Reply with one word: the main color of this image." with claude-blue.png at 16:00:00, '
      'which Claude took at rest, naming its path, as probe 17\'s transcript records,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late List<ChatEvent> events;
        late DateTime now;

        setUpAll(() async {
          now = DateTime.utc(2026, 11, 11, 16);
          final String images;
          (world, images) = await imagesWorld(builder, now: () => now);
          agent = await readyChatIn(world);
          path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(path, []);
          await follow(world, agent.id, path);
          events = [];
          final watch = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty);
          await world.agents.sendToChat(
            agent.chatId,
            'Reply with one word: the main color of this image.',
            images: [ChatImage(name: 'claude-blue.png', bytes: png)],
          );
          await appendLines(
            path,
            linesIn(
              'claude/image_paths.jsonl',
              '$images/${agent.chatId}',
              sent: [('20261111T160000.000Z', 'claude-blue.png')],
            ).take(16),
          );
          await until(
            () => itemsOf(events).any(
              (item) =>
                  item.id == 'beffd05f-37f7-4e68-ad4f-5ee54b2cf85f' &&
                  item.images != null,
            ),
          );
        });

        group(
          'when its agent is typed green.png alone at 16:00:30, which Claude queues at work,',
          () {
            setUpAll(() async {
              world.terminals.status(agent.id, 'working');
              now = DateTime.utc(2026, 11, 11, 16, 0, 30);
              await sendAlone(world, agent.chatId, 'green.png');
              await appendLines(path, [
                enqueueLine(
                  '[Image #1]',
                  DateTime.utc(2026, 11, 11, 16, 0, 30, 30),
                ),
              ]);
              await until(() => itemsOf(events).any((item) => item.queued));
            });

            test('then the queued message shows green.png.', () {
              expect(
                itemsOf(events).singleWhere((item) => item.queued).images,
                [saved('20261111T160030.000Z', 'green.png')],
              );
            });
          },
        );
      },
    );

    group(
      'Given a Claude chat whose transcript is probe 17\'s mid-turn one, its agent typed no image,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, _) = await imagesWorld(builder);
          agent = await world.launch();
          final path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(
            path,
            fixtureLines('claude/image_paths_mid_turn.jsonl'),
          );
          await follow(world, agent.id, path);
        });

        group('when its page is read,', () {
          late List<ChatItem> items;

          setUpAll(() async {
            items = (await world.streams.page(agent.chatId)).items;
          });

          test(
            'then the message with an image shows its words, then [image].',
            () {
              expect(shown(items, '37df2826-2393-41bf-a65c-8d9d07590e0b'), [
                'Reply with one word: the main color of this image.\n[image]',
                null,
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a Codex chat whose transcript is probe 17\'s, its images\' paths in the chat\'s folder,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          final String images;
          (world, images) = await imagesWorld(builder);
          agent = await world.launch(kind: AgentKind.codex);
          final path = '${(await scratchFolder()).path}/codex.jsonl';
          await writeLines(
            path,
            linesIn('codex/image_paths.jsonl', '$images/${agent.chatId}'),
          );
          await follow(world, agent.id, path);
        });

        group('when its page is read,', () {
          late List<ChatItem> items;

          setUpAll(() async {
            items = (await world.streams.page(agent.chatId)).items;
          });

          test(
            'then the message with words and an image\'s path shows the words and that image.',
            () {
              expect(shown(items, '01a1cb55-6f28-79f3-9ecd-2d1f6ac5c320'), [
                'Reply with one word: the main color of this image.',
                ['20261111T160400.000Z-codex-blue.png'],
              ]);
            },
          );

          test(
            'then the image Codex attached from its path alone shows that image with no words.',
            () {
              expect(shown(items, '01a1cb55-8df6-7570-a163-10cbcdc0505f'), [
                '',
                ['20261111T160500.000Z-codex-green.png'],
              ]);
            },
          );

          test(
            'then the message with two images\' paths shows its words and both, in order.',
            () {
              expect(shown(items, '01a1cb55-a273-7d70-a892-0f07d37a7b29'), [
                'Reply with two words: the main colors of these images, in order.',
                [
                  '20261111T160600.000Z-codex-yellow.png',
                  '20261111T160700.000Z-codex-purple.png',
                ],
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a Codex chat whose transcript is probe 17\'s mid-turn one, its images\' paths in the chat\'s folder,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          final String images;
          (world, images) = await imagesWorld(builder);
          agent = await world.launch(kind: AgentKind.codex);
          final path = '${(await scratchFolder()).path}/codex.jsonl';
          await writeLines(
            path,
            linesIn(
              'codex/image_paths_mid_turn.jsonl',
              '$images/${agent.chatId}',
            ),
          );
          await follow(world, agent.id, path);
        });

        group('when its page is read,', () {
          late List<ChatItem> items;

          setUpAll(() async {
            items = (await world.streams.page(agent.chatId)).items;
          });

          test(
            'then the message it took mid-turn with words and an image\'s path shows the words and that image.',
            () {
              expect(shown(items, '01a1cb5c-1f36-7270-8df5-f14a7bc55276'), [
                'Reply with one word: the main color of this image.',
                ['20261111T160200.000Z-codex-mid-blue.png'],
              ]);
            },
          );

          test(
            'then the image it attached mid-turn from its path alone shows that image with no words.',
            () {
              expect(shown(items, '01a1cb5c-6bb0-7df3-99c5-7b9b543e63b4'), [
                '',
                ['20261111T160300.000Z-codex-mid-green.png'],
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a Codex chat whose transcript is probe 17\'s, its images\' paths in another chat\'s folder,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String other;

        setUpAll(() async {
          final String images;
          (world, images) = await imagesWorld(builder);
          agent = await world.launch(kind: AgentKind.codex);
          other = '$images/${agent.chatId + 1}';
          final path = '${(await scratchFolder()).path}/codex.jsonl';
          await writeLines(path, linesIn('codex/image_paths.jsonl', other));
          await follow(world, agent.id, path);
        });

        group('when its page is read,', () {
          late List<ChatItem> items;

          setUpAll(() async {
            items = (await world.streams.page(agent.chatId)).items;
          });

          test(
            'then the message with words and an image\'s path keeps that path among its words, and shows no image.',
            () {
              expect(shown(items, '01a1cb55-6f28-79f3-9ecd-2d1f6ac5c320'), [
                'Reply with one word: the main color of this image.\n'
                    '$other/20261111T160400.000Z-codex-blue.png',
                null,
              ]);
            },
          );

          test(
            'then the image Codex attached from its path alone shows [image].',
            () {
              expect(shown(items, '01a1cb55-8df6-7570-a163-10cbcdc0505f'), [
                '[image]',
                null,
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a Claude chat whose transcript is S78\'s probe\'s, its images\' paths in the chat\'s folder,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          final String images;
          (world, images) = await imagesWorld(builder);
          agent = await world.launch();
          final path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(
            path,
            linesIn('claude/image_paragraphs.jsonl', '$images/${agent.chatId}'),
          );
          await follow(world, agent.id, path);
        });

        group('when its page is read,', () {
          late List<ChatItem> items;

          setUpAll(() async {
            items = (await world.streams.page(agent.chatId)).items;
          });

          test(
            'then the three short paragraphs it took at rest show as its agent got them, with no blank line between them, and their image.',
            () {
              expect(shown(items, '9d6b538e-f027-4510-a2c4-8e8a98e4df74'), [
                'Reply with one word: the main color of this image.\n'
                    'It is a small square of one color.\n'
                    'Answer with the color alone.',
                ['20261111T160000.000Z-claude-blue.png'],
              ]);
            },
          );

          test(
            'then the five long paragraphs it took at rest show as its agent got them, [picture 1] where it stood, and their image.',
            () {
              expect(shown(items, '57ea5a52-0e55-408d-8b25-9821bfc5b62e'), [
                'Reply with one word: the main color of this image.\n'
                    '$filler$filler\n'
                    'The picture [picture 1] is a small square of one color. '
                    '$filler\n'
                    '$filler$filler\n'
                    'Answer with the color alone.',
                ['20261111T160100.000Z-claude-green.png'],
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a watched Claude chat its agent was typed S78\'s probe\'s three short paragraphs with yellow.png at 03:40:18.000, then its five long ones with purple.png at 03:40:34.600, and whose transcript then recorded the probe\'s session, Claude queueing and taking each mid-turn, as the watch saw,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          var now = DateTime.utc(2026, 11, 12, 3, 40, 18);
          (world, _) = await imagesWorld(builder, now: () => now);
          agent = await readyChatIn(world);
          final path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(path, []);
          await follow(world, agent.id, path);
          final events = <ChatEvent>[];
          final watch = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty);
          await world.agents.sendToChat(
            agent.chatId,
            'Reply with one word: the main color of this image.\n'
            '\n'
            'It is a small square of one color.\n'
            '\n'
            'Answer with the color alone.',
            images: [ChatImage(name: 'yellow.png', bytes: png)],
          );
          now = DateTime.utc(2026, 11, 12, 3, 40, 34, 600);
          await world.agents.sendToChat(
            agent.chatId,
            'Reply with one word: the main color of this image.\n'
            '\n'
            '$filler$filler\n'
            '\n'
            'The picture [picture 1] is a small square of one color. $filler\n'
            '\n'
            '$filler$filler\n'
            '\n'
            'Answer with the color alone.',
            images: [ChatImage(name: 'purple.png', bytes: png)],
          );
          await appendLines(
            path,
            fixtureLines('claude/image_paragraphs.jsonl'),
          );
          await until(
            () => itemsOf(
              events,
            ).any((item) => item.id == 'd6d05521-a740-430f-965b-ebe4f4835c9d'),
          );
        });

        group('when its page is read,', () {
          late List<ChatItem> items;

          setUpAll(() async {
            items = (await world.streams.page(agent.chatId)).items;
          });

          test(
            'then the three short paragraphs it took mid-turn show as its agent got them, with no blank line between them, and yellow.png.',
            () {
              expect(shown(items, '74150e08-cd75-4cba-9fc6-7aeac6398f6e'), [
                'Reply with one word: the main color of this image.\n'
                    'It is a small square of one color.\n'
                    'Answer with the color alone.',
                [saved('20261112T034018.000Z', 'yellow.png')],
              ]);
            },
          );

          test(
            'then the five long paragraphs it took mid-turn show as its agent got them, [picture 1] where it stood, and purple.png.',
            () {
              expect(shown(items, 'd6d05521-a740-430f-965b-ebe4f4835c9d'), [
                'Reply with one word: the main color of this image.\n'
                    '$filler$filler\n'
                    'The picture [picture 1] is a small square of one color. '
                    '$filler\n'
                    '$filler$filler\n'
                    'Answer with the color alone.',
                [saved('20261112T034034.600Z', 'purple.png')],
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a live Claude chat its agent was typed S78\'s probe\'s five long paragraphs with purple.png at 03:40:34.600, which Claude still holds queued, as the probe\'s transcript records up to that message\'s enqueue,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, _) = await imagesWorld(
            builder,
            now: () => DateTime.utc(2026, 11, 12, 3, 40, 34, 600),
          );
          agent = await readyChatIn(world);
          final path = '${(await scratchFolder()).path}/claude.jsonl';
          final lines = fixtureLines('claude/image_paragraphs.jsonl');
          await writeLines(path, lines.take(89));
          await follow(world, agent.id, path);
          await world.readThrough(agent.chatId, path);
          await world.agents.sendToChat(
            agent.chatId,
            'Reply with one word: the main color of this image.\n'
            '\n'
            '$filler$filler\n'
            '\n'
            'The picture [picture 1] is a small square of one color. $filler\n'
            '\n'
            '$filler$filler\n'
            '\n'
            'Answer with the color alone.',
            images: [ChatImage(name: 'purple.png', bytes: png)],
          );
          await appendLines(path, [lines[89]]);
          await world.readThrough(agent.chatId, path);
        });

        group('when the app opens its watch,', () {
          late ChatEvent first;

          setUpAll(() async {
            first = await untilDone(
              world.streams.watch(agent.chatId).first,
              'the chat\'s first event',
            );
          });

          test(
            'then its first event\'s queued message shows the long paragraphs as its agent got them, [picture 1] where it stood, and purple.png.',
            () {
              final queued = first.items!.singleWhere((item) => item.queued);

              expect(
                [queued.text, queued.images],
                [
                  'Reply with one word: the main color of this image.\n'
                      '$filler$filler\n'
                      'The picture [picture 1] is a small square of one '
                      'color. $filler\n'
                      '$filler$filler\n'
                      'Answer with the color alone.',
                  [saved('20261112T034034.600Z', 'purple.png')],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a Claude chat whose transcript is S78\'s second probe\'s, its images\' paths in the chat\'s folder,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          final String images;
          (world, images) = await imagesWorld(builder);
          agent = await world.launch();
          final path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(
            path,
            linesIn('claude/image_typings.jsonl', '$images/${agent.chatId}'),
          );
          await follow(world, agent.id, path);
        });

        group('when its page is read,', () {
          late List<ChatItem> items;

          setUpAll(() async {
            items = (await world.streams.page(agent.chatId)).items;
          });

          test(
            'then the three paragraphs sent with no image keep their blank lines.',
            () {
              expect(shown(items, 'cfbd3665-ec7f-4ead-95d1-299c982fbde1'), [
                'Reply with one word: hello.\n'
                    '\n'
                    'It is a small square of one color.\n'
                    '\n'
                    'Answer with the color alone.',
                null,
              ]);
            },
          );

          test(
            'then the three paragraphs sent after their image\'s path show as its agent got them, with no blank line between them, and that image.',
            () {
              expect(shown(items, '89d9a7f1-d876-486e-94bb-81e7db2dd831'), [
                'Reply with one word: the main color of this image.\n'
                    'It is a small square of one color.\n'
                    'Answer with the color alone.',
                ['20261111T160000.000Z-claude-2-blue.png'],
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a review\'s ask as its box came, your note there with dock.png, that Claude took at rest with your "Look at the graph" with graph.png, joined in its box after it,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          final String images;
          (world, images) = await imagesWorld(builder);
          agent = await world.launch();
          final path = '${(await scratchFolder()).path}/claude.jsonl';
          final folder = '$images/${agent.chatId}';
          final at = DateTime.utc(2026, 11, 11, 16, 10);
          await writeLines(path, [
            claudeImagePrompt(
              'both',
              '[Image #1]${askNote(noteWithImage)}[Image #2]Look at the graph',
              at,
              images: 2,
              prompt: 'p1',
            ),
            claudeImageSources(
              'sources',
              [
                '$folder/${saved('20261111T160900.000Z', 'dock.png')}',
                '$folder/${saved('20261111T160930.000Z', 'graph.png')}',
              ],
              at,
              prompt: 'p1',
            ),
          ]);
          await follow(world, agent.id, path);
        });

        test(
          'when its page is read, '
          'then your message shows graph.png alone (S918).',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(shown(page.items, 'both'), [
              'Look at the graph',
              [saved('20261111T160930.000Z', 'graph.png')],
            ]);
          },
        );
      },
    );

    group(
      'Given a Claude chat whose agent was typed a step that quotes "[Image #7]", then a review\'s ask as its box came, your note there with dock.png, then your "Look at the graph" with graph.png, joined in its box,',
      () {
        const step = 'unit S1 is yours · compare it with [Image #7]';
        late ChatWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          final at = DateTime.utc(2026, 11, 11, 16, 10);
          final String images;
          (world, images) = await imagesWorld(builder, now: () => at);
          agent = await readyChatIn(world);
          path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(path, []);
          await follow(world, agent.id, path);
          final dock = ChatImages(directory: images, now: () => at).save(
            agent.chatId,
            [ChatImage(name: 'dock.png', bytes: png)],
          ).single;
          await world.agents.typeFor(agent.chatId, typedNote([step]));
          await world.agents.sendToChat(
            agent.chatId,
            '',
            after: askNote('$noteWithImage\n$dock'),
          );
          await world.agents.sendToChat(
            agent.chatId,
            'Look at the graph',
            images: [ChatImage(name: 'graph.png', bytes: png)],
          );
        });

        test(
          'when Claude takes them as one message, whose images no line of its names, and its page is read, '
          'then your message shows graph.png alone (S919).',
          () async {
            await appendLines(path, [
              claudeImagePrompt(
                'both',
                '${typedNote([step])}'
                    '[Image #1]${askNote(noteWithImage)}'
                    '[Image #2]Look at the graph',
                DateTime.utc(2026, 11, 11, 16, 10, 1),
                images: 2,
                prompt: 'p1',
              ),
            ]);
            final page = await world.streams.page(agent.chatId);

            expect(shown(page.items, 'both'), [
              'Look at the graph',
              [saved('20261111T161000.000Z', 'graph.png')],
            ]);
          },
        );
      },
    );

    group(
      'Given a watched Claude chat at work whose agent was asked "[Image #2] is too dark" of a review, your note there with an image,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late List<ChatEvent> events;

        setUpAll(() async {
          (world, _) = await imagesWorld(builder);
          agent = await readyChatIn(world);
          world.terminals.status(agent.id, 'working');
          path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(path, []);
          await follow(world, agent.id, path);
          events = [];
          final watch = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty, what: 'its chat watched');
        });

        test(
          'when Claude queues it, its placeholder first, '
          'then its queued message shows "[Image #2] is too dark", as you wrote it, and no image (S918).',
          () async {
            await appendLines(path, [
              enqueueLine(
                '[Image #1][Image #2] is too dark\n${askNote(noteWithImage)}',
                DateTime.utc(2026, 11, 11, 16, 10),
              ),
            ]);
            await until(
              () => itemsOf(events).any((item) => item.queued),
              what: 'its queued message',
            );
            final item = itemsOf(events).lastWhere((item) => item.queued);

            expect([item.text, item.images], ['[Image #2] is too dark', null]);
          },
        );
      },
    );

    group(
      'Given a watched Claude chat at work whose agent was typed "Compare it with [Image #2] from yesterday." with first.png at 16:10:00.000,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late List<ChatEvent> events;

        setUpAll(() async {
          (world, _) = await imagesWorld(
            builder,
            now: () => DateTime.utc(2026, 11, 11, 16, 10),
          );
          agent = await readyChatIn(world);
          world.terminals.status(agent.id, 'working');
          path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(path, []);
          await follow(world, agent.id, path);
          events = [];
          final watch = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty);
          await world.agents.sendToChat(
            agent.chatId,
            'Compare it with [Image #2] from yesterday.',
            images: [ChatImage(name: 'first.png', bytes: png)],
          );
        });

        group(
          'when Claude queues it, its placeholder first, and then takes it mid-turn,',
          () {
            late List<Object?> queued;

            setUpAll(() async {
              const recorded =
                  '[Image #1]Compare it with [Image #2] from yesterday.';
              await appendLines(path, [
                enqueueLine(
                  recorded,
                  DateTime.utc(2026, 11, 11, 16, 10, 0, 60),
                ),
              ]);
              await until(() => itemsOf(events).any((item) => item.queued));
              final item = itemsOf(events).lastWhere((item) => item.queued);
              queued = [item.text, item.images];
              await appendLines(path, [
                removeLine(
                  recorded,
                  DateTime.utc(2026, 11, 11, 16, 10, 20),
                  'compare-taken',
                ),
                takenLine(
                  'compare-taken',
                  recorded,
                  DateTime.utc(2026, 11, 11, 16, 10, 0, 30),
                ),
              ]);
              await until(
                () => itemsOf(events).any((item) => item.id == 'compare-taken'),
              );
            });

            test(
              'then its queued message showed its words with [Image #2] kept, and first.png.',
              () {
                expect(queued, [
                  'Compare it with [Image #2] from yesterday.',
                  [saved('20261111T161000.000Z', 'first.png')],
                ]);
              },
            );

            test(
              'then the line Claude drew it as shows its words with [Image #2] kept, and first.png.',
              () {
                expect(shown(itemsOf(events), 'compare-taken'), [
                  'Compare it with [Image #2] from yesterday.',
                  [saved('20261111T161000.000Z', 'first.png')],
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Codex chat whose transcript is S78\'s probe\'s, its images\' paths in the chat\'s folder,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          final String images;
          (world, images) = await imagesWorld(builder);
          agent = await world.launch(kind: AgentKind.codex);
          final path = '${(await scratchFolder()).path}/codex.jsonl';
          await writeLines(
            path,
            linesIn('codex/image_paragraphs.jsonl', '$images/${agent.chatId}'),
          );
          await follow(world, agent.id, path);
        });

        group('when its page is read,', () {
          late List<ChatItem> items;

          setUpAll(() async {
            items = (await world.streams.page(agent.chatId)).items;
          });

          test(
            'then the five long paragraphs it took at rest show as typed, their blank lines and [picture 1] kept, and their image.',
            () {
              expect(shown(items, '01a1cdd8-86eb-73c0-9a12-55cb69622af3'), [
                'Reply with one word: the main color of this image.\n'
                    '\n'
                    '$filler$filler\n'
                    '\n'
                    'The picture [picture 1] is a small square of one color. '
                    '$filler\n'
                    '\n'
                    '$filler$filler\n'
                    '\n'
                    'Answer with the color alone.',
                ['20261111T160500.000Z-codex-green.png'],
              ]);
            },
          );

          test(
            'then the five long paragraphs it took mid-turn show as typed, their blank lines and [picture 1] kept, and their image.',
            () {
              expect(shown(items, '01a1cdd8-e0c4-7f03-91d8-32b766fa325c'), [
                'Reply with one word: the main color of this image.\n'
                    '\n'
                    '$filler$filler\n'
                    '\n'
                    'The picture [picture 1] is a small square of one color. '
                    '$filler\n'
                    '\n'
                    '$filler$filler\n'
                    '\n'
                    'Answer with the color alone.',
                ['20261111T160700.000Z-codex-mid-purple.png'],
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a watched Claude chat at rest, its transcript followed,',
      () {
        late ChatWorld world;
        late String images;
        late AgentView agent;
        late List<ChatEvent> events;
        late DateTime now;
        late String path;

        setUpAll(() async {
          now = DateTime.utc(2026, 12, 7, 23, 5, 10, 847);
          (world, images) = await imagesWorld(builder, now: () => now);
          agent = await readyChatIn(world);
          path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(path, []);
          await follow(world, agent.id, path);
          events = <ChatEvent>[];
          final watch = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty);
        });

        group(
          'when you send S78\'s three short paragraphs with f1-blue.png at 23:05:10.847, its five long ones with f2-green.png at 23:05:13.176, the three short alone at 23:05:15.400, and, while its agent works, the three short with f4-red.png at 23:05:19.800, and its transcript then records S369\'s probe\'s session, the last taken mid-turn,',
          () {
            setUpAll(() async {
              await world.agents.sendToChat(
                agent.chatId,
                shortParagraphs,
                images: [ChatImage(name: 'f1-blue.png', bytes: png)],
              );
              now = DateTime.utc(2026, 12, 7, 23, 5, 13, 176);
              await world.agents.sendToChat(
                agent.chatId,
                'Reply with one word: the main color of this image.\n'
                '\n'
                '$filler$filler\n'
                '\n'
                'The picture [picture 1] is a small square of one color. '
                '$filler\n'
                '\n'
                '$filler$filler\n'
                '\n'
                'Answer with the color alone.',
                images: [ChatImage(name: 'f2-green.png', bytes: png)],
              );
              now = DateTime.utc(2026, 12, 7, 23, 5, 15, 400);
              await world.agents.sendToChat(agent.chatId, shortParagraphs);
              now = DateTime.utc(2026, 12, 7, 23, 5, 19, 800);
              await world.report(agent.id, 'working');
              await world.agents.sendToChat(
                agent.chatId,
                shortParagraphs,
                images: [ChatImage(name: 'f4-red.png', bytes: png)],
              );
              await appendLines(
                path,
                linesIn(
                  'claude/image_blank_lines.jsonl',
                  '$images/${agent.chatId}',
                  sent: [
                    ('20261207T230510.847Z', 'f1-blue.png'),
                    ('20261207T230513.176Z', 'f2-green.png'),
                    ('20261207T230519.800Z', 'f4-red.png'),
                  ],
                ),
              );
              await until(
                () => itemsOf(events).any(
                  (item) => item.id == '60ba7634-0960-49f0-b2b3-bb7f770bd545',
                ),
              );
            });

            test(
              'then each blank line of each went in holding a zero-width space, and each image\'s path on a line of its own after its words.',
              () {
                const blank = '\u200B';
                final shortTyped =
                    'Reply with one word: the main color of this image.\n'
                    '$blank\n'
                    'It is a small square of one color.\n'
                    '$blank\n'
                    'Answer with the color alone.';

                expect(world.typedInto(agent.id), [
                  '$shortTyped\n'
                      '$images/${agent.chatId}/'
                      '${saved('20261207T230510.847Z', 'f1-blue.png')}',
                  'Reply with one word: the main color of this image.\n'
                      '$blank\n'
                      '$filler$filler\n'
                      '$blank\n'
                      'The picture [picture 1] is a small square of one color. '
                      '$filler\n'
                      '$blank\n'
                      '$filler$filler\n'
                      '$blank\n'
                      'Answer with the color alone.\n'
                      '$images/${agent.chatId}/'
                      '${saved('20261207T230513.176Z', 'f2-green.png')}',
                  shortTyped,
                  '$shortTyped\n'
                      '$images/${agent.chatId}/'
                      '${saved('20261207T230519.800Z', 'f4-red.png')}',
                ]);
              },
            );

            group('and its page is read,', () {
              late List<ChatItem> items;

              setUpAll(() async {
                items = (await world.streams.page(agent.chatId)).items;
              });

              test(
                'then the three short paragraphs it took at rest show with their blank lines, as its agent got them, and f1-blue.png.',
                () {
                  expect(shown(items, 'f5303c55-2f94-472a-8dfc-0bd52db0a605'), [
                    shortParagraphs,
                    [saved('20261207T230510.847Z', 'f1-blue.png')],
                  ]);
                },
              );

              test(
                'then the five long paragraphs show with their blank lines, [picture 1] where it stood, and f2-green.png.',
                () {
                  expect(shown(items, 'd813c4c8-437d-4600-bd0b-ca367d7d3bcb'), [
                    'Reply with one word: the main color of this image.\n'
                        '\n'
                        '$filler$filler\n'
                        '\n'
                        'The picture [picture 1] is a small square of one color. '
                        '$filler\n'
                        '\n'
                        '$filler$filler\n'
                        '\n'
                        'Answer with the color alone.',
                    [saved('20261207T230513.176Z', 'f2-green.png')],
                  ]);
                },
              );

              test(
                'then the three short paragraphs with no image show as you wrote them.',
                () {
                  expect(shown(items, 'd9a0093f-b649-4f84-a1ae-94e49f4f1e21'), [
                    shortParagraphs,
                    null,
                  ]);
                },
              );

              test(
                'then the three short paragraphs it took mid-turn show with their blank lines, and f4-red.png.',
                () {
                  expect(shown(items, '60ba7634-0960-49f0-b2b3-bb7f770bd545'), [
                    shortParagraphs,
                    [saved('20261207T230519.800Z', 'f4-red.png')],
                  ]);
                },
              );
            });
          },
        );
      },
    );

    group('Given a Claude chat at rest,', () {
      late ChatWorld world;
      late AgentView agent;

      setUpAll(() async {
        (world, _) = await imagesWorld(builder);
        agent = await readyChatIn(world);
      });

      test(
        'when you send a text example whose line between two others holds two spaces, '
        'then it goes in with those two spaces, a zero-width space after them, which Claude\'s line drops (S369).',
        () async {
          await world.agents.sendToChat(
            agent.chatId,
            'Explain the bytes in this example:\n'
            '```text\n'
            'first\n'
            '  \n'
            'second\n'
            '```',
          );

          expect(world.typedInto(agent.id), [
            'Explain the bytes in this example:\n'
                '```text\n'
                'first\n'
                '  \u200B\n'
                'second\n'
                '```',
          ]);
        },
      );
    });

    group(
      'Given a Codex chat at rest,',
      () {
        late ChatWorld world;
        late String images;
        late AgentView agent;

        setUpAll(() async {
          (world, images) = await imagesWorld(
            builder,
            now: () => DateTime.utc(2026, 12, 7, 23, 5, 10, 847),
          );
          agent = await world.launch(kind: AgentKind.codex);
          await world.report(agent.id, 'idle');
        });

        test(
          'when you send S78\'s three short paragraphs with f1-blue.png, '
          'then they go in as you wrote them, and the image\'s path on a line of its own after them.',
          () async {
            await world.agents.sendToChat(
              agent.chatId,
              shortParagraphs,
              images: [ChatImage(name: 'f1-blue.png', bytes: png)],
            );

            expect(world.typedInto(agent.id), [
              '$shortParagraphs\n'
                  '$images/${agent.chatId}/${saved('20261207T230510.847Z', 'f1-blue.png')}',
            ]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
