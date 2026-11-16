import 'dart:typed_data';

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/links.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import 'fixtures.dart';
import 'page_fixtures.dart';
import 'pictured_fixtures.dart';

/// Artifacts in Pages, as page 15's round 2 draws them
/// (`design/gallery/round2.html`): Design pages' seven, this repository's
/// own design pages 1 to 7 as its agent published them on claude.ai; and
/// pebble_sync's, made up: Sync performance's five and no page, Retry
/// fix's two, and Batch uploads' page and artifact. Of these, Conflicts by
/// table's file and Batch sizes compared's have gone, and every other
/// artifact is pictured light and dark. The addresses are made up.
abstract final class Artifacts {
  /// Sync performance, whose agent made artifacts and no page.
  static final syncPerformance = Chat(
    id: const ChatId(40),
    name: 'Sync performance',
    project: Projects.pebbleSync.name,
    projectId: Projects.pebbleSync.id,
    palette: Projects.pebbleSync.palette,
    folder: '~/code/pebble_sync',
    latest: 'Batches of 500 sync in a third of the time.',
    latestAt: DateTime(2026, 11, 6, 10, 12),
    seed: 'a5yx',
    hasArtifacts: true,
  );

  /// Batch uploads, which holds a page and an artifact.
  static final batchUploads = Chat(
    id: const ChatId(41),
    name: 'Batch uploads',
    project: Projects.pebbleSync.name,
    projectId: Projects.pebbleSync.id,
    palette: Projects.pebbleSync.palette,
    folder: '~/code/pebble_sync',
    latest: 'The queue drains in order now.',
    latestAt: DateTime(2026, 11, 4, 9, 0),
    seed: 'a3bu',
    hasArtifacts: true,
  );

  /// An artifact published as [path] at [version], at [at], titled
  /// [title], at a made-up address named [name].
  static ArtifactLink _artifact(
    String name,
    String title,
    int version,
    String path,
    DateTime at,
  ) => ArtifactLink(
    url: Uri.parse('https://claude.ai/code/artifact/$name'),
    at: at,
    title: title,
    path: path,
    version: version,
  );

  /// Design pages', the newest first.
  static final avatars = _artifact(
    'avatars',
    'Avatar motion',
    6,
    'design/avatars/index.html',
    DateTime(2026, 11, 5, 15, 0),
  );
  static final designPages = [
    avatars,
    _artifact(
      'chat',
      'Chat bubbles and lines',
      17,
      'design/chat/index.html',
      DateTime(2026, 11, 5, 11, 0),
    ),
    _artifact(
      'quiet',
      'Quiet chats',
      4,
      'design/quiet/index.html',
      DateTime(2026, 11, 4, 17, 0),
    ),
    _artifact(
      'review',
      'Review and pairing',
      5,
      'design/review/index.html',
      DateTime(2026, 11, 4, 10, 0),
    ),
    _artifact(
      'github',
      'GitHub',
      7,
      'design/github/index.html',
      DateTime(2026, 11, 3, 16, 0),
    ),
    _artifact(
      'decisions',
      'Decisions',
      5,
      'design/decisions/index.html',
      DateTime(2026, 11, 3, 11, 0),
    ),
    _artifact(
      'shell',
      'Shell',
      25,
      'design/shell/index.html',
      DateTime(2026, 11, 2, 15, 0),
    ),
  ];

  /// Sync performance's, the newest first; Conflicts by table's file gone.
  static final conflicts = _artifact(
    'conflicts',
    'Conflicts by table',
    1,
    'conflicts.html',
    DateTime(2026, 11, 4, 11, 30),
  );
  static final syncs = [
    _artifact(
      'sync-batch',
      'Sync time by batch size',
      3,
      'sync-batch.html',
      DateTime(2026, 11, 6, 10, 12),
    ),
    _artifact(
      'slow-network',
      'Uploads on a slow network',
      2,
      'slow-network.html',
      DateTime(2026, 11, 6, 9, 40),
    ),
    _artifact(
      'sync-phases',
      'Where a sync spends its time',
      1,
      'sync-phases.html',
      DateTime(2026, 11, 5, 16, 20),
    ),
    conflicts,
    _artifact(
      'backoff',
      'Retry backoff, before and after',
      2,
      'backoff.html',
      DateTime(2026, 11, 3, 15, 5),
    ),
  ];

  /// Retry fix's, the newest first.
  static final retries = [
    _artifact(
      'timings',
      'Backoff timings',
      1,
      'timings.html',
      DateTime(2026, 11, 4, 14, 0),
    ),
    _artifact(
      'retry-states',
      'Retry states',
      2,
      'retry-states.html',
      DateTime(2026, 11, 3, 12, 0),
    ),
  ];

  /// Batch uploads' artifact, its file gone.
  static final batchSizes = _artifact(
    'batch-sizes',
    'Batch sizes compared',
    2,
    'batch-sizes.html',
    DateTime(2026, 11, 2, 10, 0),
  );

  /// Batch uploads' page, at v4, settled.
  static final uploadQueue = AgentPage(
    id: const PageId(60),
    project: Projects.pebbleSync.id,
    topic: 'upload-queue',
    chat: batchUploads.id,
    file: 'docs/upload-queue.html',
    latestVersion: 4,
    openedAt: DateTime(2026, 11, 4, 9, 0),
    title: 'Upload queue',
  );

  /// Every artifact of a chat, by its chat.
  static final byChat = {
    PagesPage.chat.id: designPages,
    syncPerformance.id: syncs,
    ChatState.retryFix.id: retries,
    batchUploads.id: [batchSizes],
  };

  /// Each artifact pictured but those whose file has gone, light or
  /// [dark], by its chat and address.
  static Map<(ChatId, Uri, bool), Uint8List> pictures({required bool dark}) => {
    for (final MapEntry(key: chat, value: artifacts) in byChat.entries)
      for (final (index, artifact) in artifacts.indexed)
        if (artifact != conflicts && artifact != batchSizes)
          (chat, artifact.url, dark): pictureOf(
            dark: dark,
            seed: chat.value + index,
          ),
  };

  /// The light pictures and the dark, as [Artifacts.backend] sets them.
  static final light = pictures(dark: false);
  static final dark = pictures(dark: true);

  /// [Pictured]'s backend, with Sync performance and Batch uploads among
  /// its chats, Upload queue among its pages, and every chat's artifacts
  /// in [byChat], pictured as [light] and [dark] have them, each chat's row
  /// saying it holds them.
  static FakeBackend backend() {
    final backend = Pictured.backend();
    backend
      ..chats = [
        for (final chat in backend.chats)
          byChat.containsKey(chat.id)
              ? chat.copyWith(hasArtifacts: true)
              : chat,
        syncPerformance,
        batchUploads,
      ]
      ..agentPages = [...backend.agentPages, uploadQueue]
      ..publishPage(
        uploadQueue.id,
        AgentPageView(
          page: uploadQueue.id,
          version: uploadQueue.latestVersion,
          file: uploadQueue.file,
        ),
      );
    for (final MapEntry(key: chat, value: artifacts) in byChat.entries) {
      backend.chatLinks[chat] = ChatLinks(artifacts: artifacts);
    }
    backend.artifactPictures
      ..addAll(light)
      ..addAll(dark);
    return backend;
  }
}
