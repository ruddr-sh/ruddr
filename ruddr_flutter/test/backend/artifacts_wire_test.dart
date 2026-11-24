import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/links.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart' show backendOver;

// A chat's artifacts from the server for its Pages (S113; pages/p2 A):
// whether its row's record holds one, which gives it the door with no
// page; each artifact's picture, light or dark; and a project's artifacts,
// each naming its chat, watched: a snapshot, then a chat's change, whole,
// opened again at once by Try now (S171).

/// Sync time by batch size's address, made up.
const syncBatch = 'https://claude.ai/code/artifact/sync-batch';

void main() {
  test("Given Retry fix's row saying its record holds an artifact, "
      'when the app maps it, '
      'then the chat holds artifacts.', () {
    final chat = chatOf(retryFixRow().copyWith(hasArtifacts: true));

    expect(chat.hasArtifacts, isTrue);
  });

  test("Given Retry fix's row from a server that hasn't read its record, "
      'when the app maps it, '
      'then the chat holds none.', () {
    final chat = chatOf(retryFixRow());

    expect(chat.hasArtifacts, isFalse);
  });

  group("Given the server watching pebble_sync's artifacts,", () {
    late FakeApi api;
    late Heard<List<ArtifactLink>> artifacts;

    /// Sync time by batch size, Sync performance's, at 13:12 on Nov 6.
    final syncTimes = wire.ArtifactLink(
      url: syncBatch,
      title: 'Sync time by batch size',
      at: DateTime.utc(2026, 11, 6, 13, 12),
      path: 'sync-batch.html',
      version: 3,
      chatId: 40,
    );

    /// Backoff timings, Retry fix's, at 17:00 on Nov 4.
    final backoff = wire.ArtifactLink(
      url: 'https://claude.ai/code/artifact/timings',
      title: 'Backoff timings',
      at: DateTime.utc(2026, 11, 4, 17),
      path: 'timings.html',
      version: 1,
      chatId: 1,
    );

    setUp(() async {
      api = FakeApi();
      artifacts = Heard(
        backendOver(
          api,
        ).watchProjectKept(const ProjectId(5)).map((kept) => kept.artifacts),
      );
      await pumpEventQueue();
    });

    test(
      "when its snapshot comes, with Sync time by batch size, Sync performance's, Backoff timings, Retry fix's, and one whose address isn't on the web, "
      'then each names its chat, the one not on the web left out.',
      () async {
        api.artifactsStreams[5]!.last.add(
          wire.ArtifactsEvent(
            kind: wire.ArtifactsEventKind.snapshot,
            artifacts: [
              syncTimes,
              wire.ArtifactLink(
                url: 'claude.ai/code/artifact/bare',
                title: 'An address with no scheme',
                at: DateTime.utc(2026, 11, 5, 18),
                chatId: 40,
              ),
              backoff,
            ],
          ),
        );

        expect(await artifacts.next, [
          ArtifactLink(
            url: Uri.parse(syncBatch),
            title: 'Sync time by batch size',
            at: DateTime.utc(2026, 11, 6, 13, 12),
            path: 'sync-batch.html',
            version: 3,
            chat: const ChatId(40),
          ),
          ArtifactLink(
            url: Uri.parse('https://claude.ai/code/artifact/timings'),
            title: 'Backoff timings',
            at: DateTime.utc(2026, 11, 4, 17),
            path: 'timings.html',
            version: 1,
            chat: const ChatId(1),
          ),
        ]);
      },
    );

    test(
      "when Sync performance's change comes after its snapshot of both, Uploads on a slow network at 09:40 on Nov 7 beside Sync time by batch size, "
      "then the app has Sync performance's two, the newest first, then Retry fix's, as they were.",
      () async {
        api.artifactsStreams[5]!.last
          ..add(
            wire.ArtifactsEvent(
              kind: wire.ArtifactsEventKind.snapshot,
              artifacts: [syncTimes, backoff],
            ),
          )
          ..add(
            wire.ArtifactsEvent(
              kind: wire.ArtifactsEventKind.changed,
              chatId: 40,
              artifacts: [
                wire.ArtifactLink(
                  url: 'https://claude.ai/code/artifact/slow-network',
                  title: 'Uploads on a slow network',
                  at: DateTime.utc(2026, 11, 7, 9, 40),
                  chatId: 40,
                ),
                syncTimes,
              ],
            ),
          );
        await artifacts.next;
        final shown = await artifacts.next;

        expect(
          [for (final artifact in shown) (artifact.title, artifact.chat)],
          [
            ('Uploads on a slow network', const ChatId(40)),
            ('Sync time by batch size', const ChatId(40)),
            ('Backoff timings', const ChatId(1)),
          ],
        );
      },
    );

    test("when Retry fix's change comes after its snapshot of both, with none, "
        "then the app has Sync performance's alone.", () async {
      api.artifactsStreams[5]!.last
        ..add(
          wire.ArtifactsEvent(
            kind: wire.ArtifactsEventKind.snapshot,
            artifacts: [syncTimes, backoff],
          ),
        )
        ..add(
          wire.ArtifactsEvent(
            kind: wire.ArtifactsEventKind.changed,
            chatId: 1,
            artifacts: [],
          ),
        );
      await artifacts.next;
      final shown = await artifacts.next;

      expect(
        [for (final artifact in shown) artifact.title],
        ['Sync time by batch size'],
      );
    });
  });

  testWidgets(
    "Given pebble_sync's artifacts watched, their stream dropped, and the app waiting 4 s before it opens it again, "
    'when you press Try now, '
    'then the watch opens again at once.',
    (tester) async {
      final api = FakeApi();
      final backend = ServerBackend(
        api,
        wait: (_) => const Duration(seconds: 4),
      );
      final watch = backend.watchProjectKept(const ProjectId(5)).listen((_) {});
      addTearDown(watch.cancel);
      await tester.pump();
      await api.artifactsStreams[5]!.last.close();
      await tester.pump();

      backend.reach.tryNow();
      await tester.pump();

      expect(api.artifactsStreams[5], hasLength(2));
    },
  );

  group(
    "Given Sync time by batch size, Sync performance's, pictured dark on the server,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..artifactPictures[(40, syncBatch, true)] = ByteData.sublistView(
            Uint8List.fromList(const [0x52, 0x49, 0x46, 0x46]),
          );
      });

      test(
        'when the app asks for its dark picture, '
        'then it has its bytes, asked for by its chat and its address.',
        () async {
          final bytes = await backendOver(
            api,
          ).artifactPicture(const ChatId(40), Uri.parse(syncBatch), dark: true);

          expect(bytes, [0x52, 0x49, 0x46, 0x46]);
          expect(api.calls.last, ['artifactPicture', 40, syncBatch, true]);
        },
      );

      test('when the app asks for its light picture, '
          'then it has none, as for one whose file has gone.', () async {
        final bytes = await backendOver(
          api,
        ).artifactPicture(const ChatId(40), Uri.parse(syncBatch), dark: false);

        expect(bytes, isNull);
      });
    },
  );
}
