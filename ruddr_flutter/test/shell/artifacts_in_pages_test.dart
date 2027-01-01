import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/links.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/chat_pages.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/artifact_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';
import 'projects_rail_test.dart' show projectView;

// Artifacts in Pages (pages/p2 A; design page 15's round 2,
// design/gallery/round2.html; S113): a chat whose agent made artifacts and
// no page has Pages, counting none, as an artifact never waits; its
// artifacts in each style, a row its version and its file, a picture in
// your theme, one whose file has gone its mark on a plain tile, a tile its
// version and claude.ai; the project's other chats' under each chat's name
// in the fold at the list's foot, and every chat's at the foot of the
// project's Pages, as the server tells each chat's change, never asked
// again for a new line (S171).

/// The artifacts' pictures the list of pages shows.
Finder get artifactPictures =>
    find.descendant(of: pagesList, matching: find.byType(ArtifactPicture));

/// What each artifact's picture shows, in the list's order: its picture,
/// by its address's last part and its theme, as `sync-batch light`;
/// `plain` for its mark on a plain tile; `none` while nothing came.
List<String> artifactPicturesShown(WidgetTester tester) => [
  for (final picture in tester.widgetList<ArtifactPicture>(artifactPictures))
    switch ((
      tester
          .widgetList<Image>(
            find.descendant(
              of: find.byWidget(picture),
              matching: find.byType(Image),
            ),
          )
          .firstOrNull,
      find
          .descendant(
            of: find.byWidget(picture),
            matching: findGlyph(Glyphs.web),
          )
          .evaluate()
          .isNotEmpty,
    )) {
      (
        Image(image: ResizeImage(imageProvider: MemoryImage(:final bytes))),
        _,
      ) =>
        [
              for (final (themed, theme) in [
                (Artifacts.light, 'light'),
                (Artifacts.dark, 'dark'),
              ])
                for (final MapEntry(key: (_, url, _), :value) in themed.entries)
                  if (identical(value, bytes))
                    '${url.pathSegments.last} $theme',
            ].firstOrNull ??
            'another picture',
      (_, true) => 'plain',
      _ => 'none',
    },
];

/// pebble_sync's other pages and artifacts' row, in a chat's Pages.
Finder get pebbleSyncsOthers => find.descendant(
  of: pagesList,
  matching: find.text("pebble_sync's other pages and artifacts"),
);

/// Chat [chat]'s live pages, by address, in order.
List<Uri> livePagesOf(WidgetTester tester, ChatId chat) => [
  for (final page in ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(livePagesProvider).of(chat))
    page.url,
];

/// The row or tile in the list of pages that says [title].
Finder rowSaying(String title) => find.descendant(
  of: pagesList,
  matching: find.text(title, findRichText: true),
);

/// Opens pebble_sync's Pages from Projects, on the desktop or the phone,
/// and waits out what that moves.
Future<void> showPebbleSyncsPages(
  WidgetTester tester, {
  ProjectPage? page = ProjectPage.overview,
}) async {
  await showProject(tester, Projects.pebbleSync.id, page: page);
  await tester.tap(projectView('Pages'));
  await letPageSettle(tester);
}

/// Starts the app on [backend] and [web] on the desktop, and shows Sync
/// performance.
Future<void> showSyncPerformance(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web,
) async {
  await startWithPage(tester, backend, web);
  await showChat(tester, Artifacts.syncPerformance.id);
}

void main() {
  group(
    "Given Sync performance, whose agent made five artifacts and no page, among pebble_sync's chats, on the desktop,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = Artifacts.backend();
        web = siteWeb();
      });

      testWidgets(
        'when it shows, '
        'then its header has its Pages door, named in its tip, counting none (newchat/p1 A).',
        (tester) async {
          await showSyncPerformance(tester, backend, web);

          expect(doorTipOf(PanelKind.pages, 'Pages'), findsOneWidget);
          expect([
            for (final text in tester.widgetList<Text>(
              find.descendant(of: pagesButton, matching: find.byType(Text)),
            ))
              text.data,
          ], isEmpty);
        },
      );

      testWidgets(
        'when Pages is clicked, '
        "then it lists its five artifacts alone, the newest first, each its version and its file, and pebble_sync's other pages and artifacts folded after them, counting four.",
        (tester) async {
          await showSyncPerformance(tester, backend, web);

          await openPages(tester);

          expect(pagesListed(tester), [
            'ARTIFACTS',
            '5',
            'Sync time by batch size · v3',
            '10:12',
            'sync-batch.html',
            'Uploads on a slow network · v2',
            '09:40',
            'slow-network.html',
            'Where a sync spends its time · v1',
            'Yesterday',
            'sync-phases.html',
            'Conflicts by table · v1',
            'Nov 4',
            'conflicts.html',
            'Retry backoff, before and after · v2',
            'Nov 3',
            'backoff.html',
            "pebble_sync's other pages and artifacts",
            '4',
          ]);
        },
      );

      testWidgets(
        "when Pages is clicked and pebble_sync's other pages and artifacts opened, "
        "then Retry fix's two artifacts come under its name, then Batch uploads' page and its artifact under its.",
        (tester) async {
          await showSyncPerformance(tester, backend, web);
          await openPages(tester);

          await tester.tap(pebbleSyncsOthers);
          await letPageSettle(tester);

          expect(pagesListed(tester).skip(17), [
            "pebble_sync's other pages and artifacts",
            '4',
            'Retry fix',
            '2',
            'Backoff timings · v1',
            'Nov 4',
            'timings.html',
            'Retry states · v2',
            'Nov 3',
            'retry-states.html',
            'Batch uploads',
            '2',
            'Upload queue · v4',
            'Nov 4',
            'docs/upload-queue.html',
            'Batch sizes compared · v2',
            'Nov 2',
            'batch-sizes.html',
          ]);
        },
      );

      testWidgets('when Pages is clicked and Sync time by batch size picked, '
          'then it opens as a live page at its address.', (tester) async {
        await showSyncPerformance(tester, backend, web);
        await openPages(tester);

        await tester.tap(
          find.descendant(
            of: pagesList,
            matching: find.text(
              'Sync time by batch size · v3',
              findRichText: true,
            ),
          ),
        );
        await letPageSettle(tester);

        expect(web.shownSite.loads, [Artifacts.syncs.first.url]);
      });

      testWidgets(
        "when Pages is clicked, pebble_sync's other pages and artifacts opened and Backoff timings picked, "
        "then it opens among Retry fix's live pages, the chat that made it, and none of Sync performance's.",
        (tester) async {
          await showSyncPerformance(tester, backend, web);
          await openPages(tester);
          await tester.tap(pebbleSyncsOthers);
          await letPageSettle(tester);

          await tester.ensureVisible(rowSaying('Backoff timings · v1'));
          await tester.tap(rowSaying('Backoff timings · v1'));
          await letPageSettle(tester);

          expect(livePagesOf(tester, ChatState.retryFix.id), [
            Artifacts.retries.first.url,
          ]);
          expect(livePagesOf(tester, Artifacts.syncPerformance.id), isEmpty);
        },
      );
    },
  );

  group(
    "Given Sync performance's five artifacts, Conflicts by table's file gone, and Pages in pictures on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = Artifacts.backend()..pagesStyles[false] = PagesStyle.pictures;
      });

      testWidgets(
        'when Pages is clicked, '
        "then each artifact's row is led by its light picture, and Conflicts by table's by its mark on a plain tile.",
        (tester) async {
          await showSyncPerformance(tester, backend, FakePageWeb());

          await openPages(tester);

          expect(artifactPicturesShown(tester), [
            'sync-batch light',
            'slow-network light',
            'sync-phases light',
            'plain',
            'backoff light',
          ]);
        },
      );

      testWidgets(
        'when Pages is clicked, '
        "then Sync time by batch size's row says v3 after its title, its time, and the file it was published from under them.",
        (tester) async {
          await showSyncPerformance(tester, backend, FakePageWeb());

          await openPages(tester);

          expect(pagesListed(tester).take(5), [
            'ARTIFACTS',
            '5',
            'Sync time by batch size · v3',
            '10:12',
            'sync-batch.html',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given Sync performance's five artifacts, Conflicts by table's file gone, and Pages in pictures on the desktop in the dark theme, "
    'when Pages is clicked, '
    "then each artifact's row is led by its dark picture, and Conflicts by table's by its mark on a plain tile.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = Artifacts.backend()
        ..pagesStyles[false] = PagesStyle.pictures;
      await showSyncPerformance(tester, backend, FakePageWeb());

      await openPages(tester);

      expect(artifactPicturesShown(tester), [
        'sync-batch dark',
        'slow-network dark',
        'sync-phases dark',
        'plain',
        'backoff dark',
      ]);
    },
  );

  group(
    "Given Sync performance's five artifacts, Conflicts by table's file gone, and Pages a gallery on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = Artifacts.backend()..pagesStyles[false] = PagesStyle.gallery;
      });

      testWidgets(
        'when Pages is clicked, '
        "then each artifact's tile says its title and when it was last published, then its version and claude.ai.",
        (tester) async {
          await showSyncPerformance(tester, backend, FakePageWeb());

          await openPages(tester);

          expect(pagesListed(tester).take(8), [
            'ARTIFACTS',
            '5',
            'Sync time by batch size',
            '10:12',
            'v3 · claude.ai',
            'Uploads on a slow network',
            '09:40',
            'v2 · claude.ai',
          ]);
        },
      );

      testWidgets(
        'when Pages is clicked, '
        "then each artifact's tile shows its light picture, and Conflicts by table's its mark on a plain tile.",
        (tester) async {
          await showSyncPerformance(tester, backend, FakePageWeb());

          await openPages(tester);

          expect(artifactPicturesShown(tester), [
            'sync-batch light',
            'slow-network light',
            'sync-phases light',
            'plain',
            'backoff light',
          ]);
        },
      );
    },
  );

  group(
    "Given Sync performance's five artifacts, Pages in pictures on the desktop, and the server picturing them only as they are first asked for,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = Artifacts.backend()
          ..pagesStyles[false] = PagesStyle.pictures
          ..picturesWait = true;
      });

      testWidgets(
        'when Pages is clicked and the pictures come, '
        "then halfway through their coming, Sync time by batch size's shows in part.",
        (tester) async {
          await showSyncPerformance(tester, backend, FakePageWeb());
          await openPages(tester);
          final before = artifactPicturesShown(tester).first;

          backend.picture();
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final coming = opacityOf(
            tester,
            find.descendant(
              of: artifactPictures.first,
              matching: find.byType(Image),
            ),
          );

          expect(
            (before: before, inPart: coming > 0 && coming < 1),
            (before: 'none', inPart: true),
          );
        },
      );

      testWidgets('when Pages is clicked and the pictures come, '
          "then by motion.md's limit Sync time by batch size's shows whole.", (
        tester,
      ) async {
        await showSyncPerformance(tester, backend, FakePageWeb());
        await openPages(tester);

        // The frame they come in, and the one their fade starts in.
        backend.picture();
        await tester.pump();
        await tester.pump();
        final moved = await settle(tester);

        expect(
          (
            inTime: moved <= motionLimit,
            shown: opacityOf(
              tester,
              find.descendant(
                of: artifactPictures.first,
                matching: find.byType(Image),
              ),
            ),
          ),
          (inTime: true, shown: 1.0),
        );
      });
    },
  );

  testWidgets(
    "Given reduced motion, Sync performance's five artifacts, Pages in pictures on the desktop, and the server picturing them only as they are first asked for, "
    'when Pages is clicked and the pictures come, '
    "then Sync time by batch size's shows whole at once.",
    (tester) async {
      setReducedMotion(tester);
      final backend = Artifacts.backend()
        ..pagesStyles[false] = PagesStyle.pictures
        ..picturesWait = true;
      await showSyncPerformance(tester, backend, FakePageWeb());
      await openPages(tester);

      backend.picture();
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(
        opacityOf(
          tester,
          find.descendant(
            of: artifactPictures.first,
            matching: find.byType(Image),
          ),
        ),
        1.0,
      );
    },
  );

  testWidgets(
    "Given pebble_sync's chats with their artifacts, and Batch uploads holding Upload queue, Projects open on pebble_sync's Overview on the desktop, "
    'when Pages is clicked in its views, '
    "then Upload queue stands under Settled, naming its chat, and every chat's artifacts at the foot under its name, the chat with the newest first.",
    (tester) async {
      await startWithPage(tester, Artifacts.backend(), FakePageWeb());
      await showProject(tester, Projects.pebbleSync.id);

      await tester.tap(projectView('Pages'));
      await letPageSettle(tester);

      expect(pagesListed(tester), [
        'SETTLED',
        '1',
        'Upload queue · v4 · Batch uploads',
        'Nov 4',
        'docs/upload-queue.html',
        'ARTIFACTS',
        '8',
        'Sync performance',
        '5',
        'Sync time by batch size · v3',
        '10:12',
        'sync-batch.html',
        'Uploads on a slow network · v2',
        '09:40',
        'slow-network.html',
        'Where a sync spends its time · v1',
        'Yesterday',
        'sync-phases.html',
        'Conflicts by table · v1',
        'Nov 4',
        'conflicts.html',
        'Retry backoff, before and after · v2',
        'Nov 3',
        'backoff.html',
        'Retry fix',
        '2',
        'Backoff timings · v1',
        'Nov 4',
        'timings.html',
        'Retry states · v2',
        'Nov 3',
        'retry-states.html',
        'Batch uploads',
        '1',
        'Batch sizes compared · v2',
        'Nov 2',
        'batch-sizes.html',
      ]);
    },
  );

  group(
    "Given pebble_sync's chats with their artifacts, Design pages shown before, and Projects open on pebble_sync's Overview on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() => backend = Artifacts.backend());

      testWidgets(
        'when Pages is clicked in its views and Sync time by batch size picked, '
        "then it opens among Sync performance's live pages, the chat that made it, and none of Design pages'.",
        (tester) async {
          await startWithPage(tester, backend, siteWeb());
          await showPebbleSyncsPages(tester);

          await tester.tap(rowSaying('Sync time by batch size · v3'));
          await letPageSettle(tester);

          expect(livePagesOf(tester, Artifacts.syncPerformance.id), [
            Artifacts.syncs.first.url,
          ]);
          expect(livePagesOf(tester, PagesPage.chat.id), isEmpty);
        },
      );

      testWidgets(
        'when Pages is clicked in its views and Batch uploads deleted, '
        'then its artifact leaves the Artifacts part with its name, though Batch uploads was not the newest of the chats.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await showPebbleSyncsPages(tester);

          await backend.deleteChat(Artifacts.batchUploads.id);
          await deliver(tester);
          await settle(tester);

          expect(pagesListed(tester).skipWhile((text) => text != 'ARTIFACTS'), [
            'ARTIFACTS',
            '7',
            'Sync performance',
            '5',
            'Sync time by batch size · v3',
            '10:12',
            'sync-batch.html',
            'Uploads on a slow network · v2',
            '09:40',
            'slow-network.html',
            'Where a sync spends its time · v1',
            'Yesterday',
            'sync-phases.html',
            'Conflicts by table · v1',
            'Nov 4',
            'conflicts.html',
            'Retry backoff, before and after · v2',
            'Nov 3',
            'backoff.html',
            'Retry fix',
            '2',
            'Backoff timings · v1',
            'Nov 4',
            'timings.html',
            'Retry states · v2',
            'Nov 3',
            'retry-states.html',
          ]);
        },
      );
    },
  );

  group(
    "Given pebble_sync's chats with their artifacts, and pebble_sync's Pages open from Projects on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() => backend = Artifacts.backend());

      testWidgets(
        "when the server tells Retry fix's new artifact, Retry budget, v1, from yesterday at 18:00, newer than its two, and no chat's row changes, "
        "then it heads Retry fix's part, which counts three.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await showPebbleSyncsPages(tester);

          backend.chatLinks[ChatState.retryFix.id] = ChatLinks(
            artifacts: [
              ArtifactLink(
                url: Uri.parse('https://claude.ai/code/artifact/retry-budget'),
                at: DateTime(2026, 11, 5, 18),
                title: 'Retry budget',
                path: 'retry-budget.html',
                version: 1,
              ),
              ...Artifacts.retries,
            ],
          );
          backend.tellArtifacts(Projects.pebbleSync.id);
          await deliver(tester);
          await settle(tester);

          expect(
            pagesListed(
              tester,
            ).skipWhile((text) => text != 'Retry fix').take(5).toList(),
            [
              'Retry fix',
              '3',
              'Retry budget · v1',
              'Yesterday',
              'retry-budget.html',
            ],
          );
        },
      );

      testWidgets(
        'when Retry fix\'s agent writes a new line, with no link, '
        "then the app asks for pebble_sync's artifacts no more: its watch stands as it was.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await showPebbleSyncsPages(tester);
          final watched = [...backend.artifactsWatched];

          backend.chats = [
            for (final chat in backend.chats)
              chat.id == ChatState.retryFix.id
                  ? chat.copyWith(
                      latest: 'The backoff caps at a minute now.',
                      latestAt: DateTime(2026, 11, 6, 10, 30),
                    )
                  : chat,
          ];
          await deliver(tester);
          await settle(tester);

          expect(backend.artifactsWatched, watched);
        },
      );
    },
  );

  testWidgets(
    "Given pebble_sync's chats with their artifacts but Batch uploads, which isn't in the app yet, and Projects open on pebble_sync's Overview on the desktop, "
    "when Pages is clicked in its views and Batch uploads comes in, its latest older than the other chats', "
    'then its artifact joins the Artifacts part under its name, last.',
    (tester) async {
      final backend = Artifacts.backend();
      backend
        ..chats = [
          for (final chat in backend.chats)
            if (chat.id != Artifacts.batchUploads.id) chat,
        ]
        ..agentPages = [
          for (final page in backend.agentPages)
            if (page.chat != Artifacts.batchUploads.id) page,
        ];
      await startWithPage(tester, backend, FakePageWeb());
      await showPebbleSyncsPages(tester);

      backend.chats = [...backend.chats, Artifacts.batchUploads];
      await deliver(tester);
      await settle(tester);

      expect(pagesListed(tester).skipWhile((text) => text != 'ARTIFACTS'), [
        'ARTIFACTS',
        '8',
        'Sync performance',
        '5',
        'Sync time by batch size · v3',
        '10:12',
        'sync-batch.html',
        'Uploads on a slow network · v2',
        '09:40',
        'slow-network.html',
        'Where a sync spends its time · v1',
        'Yesterday',
        'sync-phases.html',
        'Conflicts by table · v1',
        'Nov 4',
        'conflicts.html',
        'Retry backoff, before and after · v2',
        'Nov 3',
        'backoff.html',
        'Retry fix',
        '2',
        'Backoff timings · v1',
        'Nov 4',
        'timings.html',
        'Retry states · v2',
        'Nov 3',
        'retry-states.html',
        'Batch uploads',
        '1',
        'Batch sizes compared · v2',
        'Nov 2',
        'batch-sizes.html',
      ]);
    },
  );
}
