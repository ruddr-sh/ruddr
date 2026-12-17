import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/phone/live_page_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart' show ChatDoor;

import '../shell/artifacts_in_pages_test.dart'
    show
        artifactPicturesShown,
        livePagesOf,
        pebbleSyncsOthers,
        rowSaying,
        showPebbleSyncsPages;
import '../support/app.dart';
import '../support/artifact_fixtures.dart';
import '../support/pages.dart';
import 'page_screen_test.dart' show listPagesFromAppBar;

// Artifacts in Pages on the phone (pages/p2 A; design page 15's round 2,
// its phone; live/p4 B): the desktop's, in the style the phone keeps; a
// tap opening an artifact as a live page, as every link does.

/// Starts the app on the phone on [backend], with Sync performance open.
Future<void> showSyncPerformanceOnPhone(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web,
) async {
  await startPhoneWithPage(tester, backend, web);
  await showChat(tester, Artifacts.syncPerformance.id);
}

void main() {
  group(
    "Given Sync performance, whose agent made five artifacts and no page, among pebble_sync's chats, on the phone,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = Artifacts.backend();
        web = siteWeb();
      });

      testWidgets('when it shows, '
          'then its doors have Pages, its icon counting none (L436).', (
        tester,
      ) async {
        await showSyncPerformanceOnPhone(tester, backend, web);

        expect(
          (
            waiting: tester.widget<ChatDoor>(pagesButton).waiting,
            words: tester
                .widgetList<Text>(
                  find.descendant(of: pagesButton, matching: find.byType(Text)),
                )
                .length,
          ),
          (waiting: 0, words: 0),
        );
      });

      testWidgets(
        'when Pages is tapped, '
        "then its screen lists its five artifacts alone, the newest first, and pebble_sync's other pages and artifacts folded after them, counting four.",
        (tester) async {
          await showSyncPerformanceOnPhone(tester, backend, web);

          await listPagesFromAppBar(tester);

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
        "when Pages is tapped and pebble_sync's other pages and artifacts opened, "
        "then Retry fix's two artifacts come under its name, then Batch uploads' page and its artifact under its.",
        (tester) async {
          await showSyncPerformanceOnPhone(tester, backend, web);
          await listPagesFromAppBar(tester);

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

      testWidgets('when Pages is tapped and Sync time by batch size tapped, '
          'then it opens as a live page on its own screen, at its address.', (
        tester,
      ) async {
        await showSyncPerformanceOnPhone(tester, backend, web);
        await listPagesFromAppBar(tester);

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

        expect(
          (
            screen: find.byType(LivePageScreen).evaluate().length,
            loads: web.shownSite.loads.join(', '),
          ),
          (screen: 1, loads: '${Artifacts.syncs.first.url}'),
        );
      });
    },
  );

  group(
    "Given Sync performance's five artifacts, Conflicts by table's file gone, and the phone's Pages in pictures,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = Artifacts.backend()..pagesStyles[true] = PagesStyle.pictures;
      });

      testWidgets(
        'when Pages is tapped, '
        "then each artifact's row is led by its light picture, and Conflicts by table's by its mark on a plain tile.",
        (tester) async {
          await showSyncPerformanceOnPhone(tester, backend, FakePageWeb());

          await listPagesFromAppBar(tester);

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
        'when Pages is tapped, '
        "then Sync time by batch size's row is its line alone, v3 after its title and its time, with no file under them.",
        (tester) async {
          await showSyncPerformanceOnPhone(tester, backend, FakePageWeb());

          await listPagesFromAppBar(tester);

          expect(pagesListed(tester).take(5), [
            'ARTIFACTS',
            '5',
            'Sync time by batch size · v3',
            '10:12',
            'Uploads on a slow network · v2',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given pebble_sync's chats with their artifacts, and Projects open on pebble_sync on the phone, "
    'when Pages is tapped in its views and Sync time by batch size tapped, '
    "then it opens among Sync performance's live pages, the chat that made it.",
    (tester) async {
      await startPhoneWithPage(tester, Artifacts.backend(), siteWeb());
      await showPebbleSyncsPages(tester, page: null);

      await tester.tap(rowSaying('Sync time by batch size · v3'));
      await letPageSettle(tester);

      expect(livePagesOf(tester, Artifacts.syncPerformance.id), [
        Artifacts.syncs.first.url,
      ]);
    },
  );

  testWidgets(
    "Given Sync performance's five artifacts, and the phone's Pages a gallery, "
    'when Pages is tapped, '
    "then each artifact's tile says its title and its time, then its version and claude.ai.",
    (tester) async {
      final backend = Artifacts.backend()
        ..pagesStyles[true] = PagesStyle.gallery;
      await showSyncPerformanceOnPhone(tester, backend, FakePageWeb());

      await listPagesFromAppBar(tester);

      expect(pagesListed(tester).take(5), [
        'ARTIFACTS',
        '5',
        'Sync time by batch size',
        '10:12',
        'v3 · claude.ai',
      ]);
    },
  );
}
