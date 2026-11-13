import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'image_paths_test.dart' show follow, imagesWorld, readyChatIn;
import 'support/fixtures.dart';

/// The folder S84's probe's images were in: chat 17's, under its own
/// scratch images folder.
const s84ProbeFolder = '/dev/shm/s84probe/images/17';

/// The lines of S84's probe's fixture, each image path in
/// [s84ProbeFolder] moved to [folder].
List<String> probeLinesIn(String folder) => [
  for (final line in fixtureLines('claude/typed_note_images.jsonl'))
    line.replaceAll(s84ProbeFolder, folder),
];

/// The server's typed note whose notes carried images (S84;
/// docs/probes/s84-probe.txt): Claude takes the paths' lines out, attaches
/// their images and writes its placeholders first, `[Image #1]`, then the
/// note, inside a paste's marks when it is long, at rest and queued alike.
/// Behind them it is still the server's typed note, never a message of
/// yours: it draws no bubble, and never shows queued.
void main() {
  withServerpod('A typed note with images', (builder, _) {
    group(
      'Given a Claude chat whose transcript is S84\'s probe\'s, five typed notes with images among two messages of yours, its images\' paths in the chat\'s folder,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          final String images;
          (world, images) = await imagesWorld(builder);
          agent = await world.launch();
          final path = '${(await scratchFolder()).path}/claude.jsonl';
          await writeLines(path, probeLinesIn('$images/${agent.chatId}'));
          await follow(world, agent.id, path);
        });

        test(
          'when its page is read, '
          'then its messages of yours are the two asking for `sleep 8` alone: none of the typed notes shows as yours.',
          () async {
            final items = (await world.streams.page(agent.chatId)).items;

            expect(
              [
                for (final item in items)
                  if (item.kind == ChatItemKind.userText) item.text,
              ],
              [
                'Run `sleep 8` with the Bash tool, then reply with the word done.',
                'Run `sleep 8` with the Bash tool, then reply with the word done.',
              ],
            );
          },
        );
      },
    );

    group(
      'Given a live Claude chat whose transcript is S84\'s probe\'s up to the enqueue of the short typed note it took mid-turn, which Claude still holds queued,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          final String images;
          (world, images) = await imagesWorld(builder);
          agent = await readyChatIn(world);
          final path = '${(await scratchFolder()).path}/claude.jsonl';
          // Its line 84 is that enqueue.
          await writeLines(
            path,
            probeLinesIn('$images/${agent.chatId}').take(84),
          );
          await follow(world, agent.id, path);
        });

        test(
          'when the app opens its watch, '
          'then its first event shows nothing queued.',
          () async {
            final first = await world.streams.watch(agent.chatId).first;

            expect(first.items!.where((item) => item.queued), isEmpty);
          },
        );
      },
    );

    group(
      'Given a live Claude chat whose transcript is S84\'s probe\'s up to the enqueue of the long typed note it took mid-turn, inside a paste\'s marks, which Claude still holds queued,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          final String images;
          (world, images) = await imagesWorld(builder);
          agent = await readyChatIn(world);
          final path = '${(await scratchFolder()).path}/claude.jsonl';
          // Its line 112 is that enqueue.
          await writeLines(
            path,
            probeLinesIn('$images/${agent.chatId}').take(112),
          );
          await follow(world, agent.id, path);
        });

        test(
          'when the app opens its watch, '
          'then its first event shows nothing queued.',
          () async {
            final first = await world.streams.watch(agent.chatId).first;

            expect(first.items!.where((item) => item.queued), isEmpty);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
