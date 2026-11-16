import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/links.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/fake_api.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart' show backendOver;

// A chat's artifacts from the server for its Pages (S113; pages/p2 A):
// whether its row's record holds one, which gives it the door with no
// page; each artifact's picture, light or dark; and a project's artifacts,
// each naming its chat.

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

  group(
    "Given pebble_sync's artifacts on the server, Sync time by batch size Sync performance's, Backoff timings Retry fix's, and one whose address isn't on the web,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..projectArtifactsOf[5] = [
            wire.ArtifactLink(
              url: syncBatch,
              title: 'Sync time by batch size',
              at: DateTime.utc(2026, 11, 6, 13, 12),
              path: 'sync-batch.html',
              version: 3,
              chatId: 40,
            ),
            wire.ArtifactLink(
              url: 'claude.ai/code/artifact/bare',
              title: 'An address with no scheme',
              at: DateTime.utc(2026, 11, 5, 18),
              chatId: 40,
            ),
            wire.ArtifactLink(
              url: 'https://claude.ai/code/artifact/timings',
              title: 'Backoff timings',
              at: DateTime.utc(2026, 11, 4, 17),
              path: 'timings.html',
              version: 1,
              chatId: 1,
            ),
          ];
      });

      test(
        "when the app lists pebble_sync's artifacts, "
        'then each names its chat, the one not on the web left out.',
        () async {
          final artifacts = await backendOver(
            api,
          ).projectArtifacts(const ProjectId(5));

          expect(artifacts, [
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
