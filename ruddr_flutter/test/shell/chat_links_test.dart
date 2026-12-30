import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/links.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import '../support/fixtures.dart';
import 'package:ruddr_flutter/src/shell/chat_pages.dart'
    show ListedRow, PagesFind;
import 'package:ruddr_flutter/src/shell/list_groups.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show OnItsWayFace, onItsWayAfter;
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyph;

import '../support/app.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart' show heardOf;
import '../support/threads.dart' show restOn;
import '../support/keys.dart' show findTip;

// The chat's Pages after its pages (live.md, *The chat's Pages*; design
// page 19's `links`; live/p3 A; L118): its artifacts, then every link that
// went by in the chat, once each, the newest first, local ones marked; each
// group showing its first five and folding the rest under "N more", but
// Waiting on you, which never folds; resting on a link puts × in place of
// its time, which removes it from Pages until it goes by in the chat again.

/// What the chat's Pages shows, in its order: each group's heading and
/// count, each row's first line, and each fold's row.
List<String> shown(WidgetTester tester) => [
  for (final widget in tester.widgetList(
    find.descendant(
      of: pagesList,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is ListSection || widget is ListedRow || widget is GroupRow,
      ),
    ),
  ))
    switch (widget) {
      ListSection(:final name, :final count) => '${name.toUpperCase()} $count',
      ListedRow(:final title, meta: final meta?) => '$title · $meta',
      ListedRow(:final title) => title,
      GroupRow(:final label) => label,
      _ => '',
    },
];

/// The rows the Links group shows, by their first lines, in order.
List<String> linksShown(WidgetTester tester) {
  final all = shown(tester);
  return all
      .skip(all.indexWhere((each) => each.startsWith('LINKS')) + 1)
      .toList();
}

/// The face where the chat's artifacts and links will come, while they're
/// read.
Finder get linksFace =>
    find.descendant(of: pagesList, matching: find.byType(OnItsWayFace));

/// What it says.
List<String?> linksFaceSays(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: linksFace, matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan?.toPlainText(),
];

/// The row of the link shown as [address] in the chat's Pages.
Finder linkRow(String address) => find.descendant(
  of: pagesList,
  matching: find.byWidgetPredicate(
    (widget) => widget is ListedRow && widget.title == address,
  ),
);

/// Clicks Links' "2 more", the list's last, once it's scrolled into sight
/// under Find, and waits out what it opens.
Future<void> clickLinksMore(WidgetTester tester) async {
  final more = find
      .descendant(of: pagesList, matching: find.text('2 more'))
      .last;
  await tester.ensureVisible(more);
  await letPageSettle(tester);
  await tester.tap(more);
  await letPageSettle(tester);
}

/// Design pages' artifacts, seven, the newest first, as Claude's publishes
/// left them; the titles and files made up.
final artifacts = [
  ArtifactLink(
    url: Uri.parse('https://claude.ai/code/artifact/a7'),
    at: DateTime(2026, 11, 6, 10, 12),
    title: 'Sync time by batch size',
    path: 'charts/batch_sizes.html',
    version: 3,
  ),
  ArtifactLink(
    url: Uri.parse('https://claude.ai/code/artifact/a6'),
    at: DateTime(2026, 11, 6, 9, 40),
    title: 'Upload queue depth',
    path: 'charts/queue_depth.html',
    version: 1,
  ),
  ArtifactLink(
    url: Uri.parse('https://claude.ai/code/artifact/a5'),
    at: DateTime(2026, 11, 5, 17, 2),
    title: 'Retry backoff',
    path: 'charts/backoff.html',
    version: 2,
  ),
  ArtifactLink(
    url: Uri.parse('https://claude.ai/code/artifact/a4'),
    at: DateTime(2026, 11, 5, 11, 30),
    title: 'Conflicts by table',
    path: 'charts/conflicts.html',
    version: 1,
  ),
  ArtifactLink(
    url: Uri.parse('https://claude.ai/code/artifact/a3'),
    at: DateTime(2026, 11, 4, 16, 45),
    title: 'Where a sync spends its time',
    path: 'charts/phases.html',
    version: 1,
  ),
  ArtifactLink(
    url: Uri.parse('https://claude.ai/code/artifact/a2'),
    at: DateTime(2026, 11, 4, 10, 5),
    title: 'Batches by hour',
    path: 'charts/by_hour.html',
    version: 1,
  ),
  ArtifactLink(
    url: Uri.parse('https://claude.ai/code/artifact/a1'),
    at: DateTime(2026, 11, 3, 15, 20),
    title: 'Sync errors by day',
    path: 'charts/errors.html',
    version: 1,
  ),
];

/// The demo app's address, which `flutter run` printed.
const demo = 'http://localhost:5173/';

/// The pull request's address, which the agent linked.
const pullRequest = 'https://github.com/acme/pebble_sync/pull/203';

/// The links that went by in Design pages, seven, the newest first: two
/// that `flutter run` printed, local, and five in its messages.
final links = [
  ChatLink(
    url: demo,
    at: DateTime(2026, 11, 6, 14, 18),
    title: 'Sync demo',
    from: 'flutter run -d web-server --web-port 5173',
    local: true,
  ),
  ChatLink(
    url: 'http://localhost:9100/',
    at: DateTime(2026, 11, 6, 14, 17),
    title: 'DevTools',
    from: 'flutter run -d web-server --web-port 5173',
    local: true,
  ),
  ChatLink(
    url: pullRequest,
    at: DateTime(2026, 11, 6, 14, 2),
    title: 'Retry the chip on the last error',
  ),
  ChatLink(
    url: 'https://docs.flutter.dev/testing',
    at: DateTime(2026, 11, 6, 13, 55),
    title: 'Testing Flutter apps',
  ),
  ChatLink(
    url: 'https://pub.dev/packages/drift',
    at: DateTime(2026, 11, 6, 11, 40),
    title: 'drift',
  ),
  ChatLink(
    url: 'https://drift.simonbinder.eu/docs/transactions/',
    at: DateTime(2026, 11, 6, 11, 20),
  ),
  ChatLink(
    url: 'https://sqlite.org/isolation.html',
    at: DateTime(2026, 11, 6, 10, 5),
  ),
];

/// Page [n] of Design pages', `design/p<n>/index.html`, at v1, seen,
/// going together, as [row] has it otherwise.
AgentPage pageNumbered(int n, {required AgentPage row}) => AgentPage(
  id: PageId(100 + n),
  project: Projects.kestrel.id,
  topic: 'page-$n',
  chat: PagesPage.chat.id,
  file: 'design/p$n/index.html',
  latestVersion: 1,
  openedAt: DateTime(2026, 11, 6, 9, n),
  seenVersion: 1,
  notes: row.notes,
  sentUpTo: row.sentUpTo,
  watchedUpTo: row.watchedUpTo,
);

/// A window tall enough for all that Design pages' Pages lists, which builds
/// the rows in sight alone (A711).
const tallWindow = Size(1280, 1300);

void main() {
  group("Given Design pages' agent with seven artifacts published and seven links gone by, two of them local, "
      'Design pages on the desktop,', () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = PagesPage.backend()
        ..chatLinks[PagesPage.chat.id] = ChatLinks(
          artifacts: artifacts,
          links: links,
        );
      web = siteWeb();
    });

    testWidgets(
      'when Pages is clicked, '
      'then after its page it lists the newest five artifacts and the newest five links, '
      'each the rest folded under 2 more, the local ones marked.',
      (tester) async {
        await startWithPage(tester, backend, web, size: tallWindow);

        await openPages(tester);

        expect(shown(tester), [
          'SETTLED 1',
          'Decisions page · v1',
          'ARTIFACTS 7',
          'Sync time by batch size · v3',
          'Upload queue depth · v1',
          'Retry backoff · v2',
          'Conflicts by table · v1',
          'Where a sync spends its time · v1',
          '2 more',
          'LINKS 7',
          'localhost:5173 · local',
          'localhost:9100 · local',
          'github.com/acme/pebble_sync/pull/203',
          'docs.flutter.dev/testing',
          'pub.dev/packages/drift',
          '2 more',
        ]);
      },
    );

    testWidgets("when Pages is clicked and then Links' 2 more, "
        "then the demo's row says its title and the command that printed it under its address, "
        'and an untitled link its address whole.', (tester) async {
      await startWithPage(tester, backend, web, size: tallWindow);
      await openPages(tester);
      await clickLinksMore(tester);

      expect(
        (
          demo: find
              .descendant(
                of: linkRow('localhost:5173'),
                matching: find.text(
                  'Sync demo, from flutter run -d web-server --web-port 5173',
                ),
              )
              .evaluate()
              .length,
          untitled: find
              .descendant(
                of: linkRow('sqlite.org/isolation.html'),
                matching: find.text('https://sqlite.org/isolation.html'),
              )
              .evaluate()
              .length,
        ),
        (demo: 1, untitled: 1),
      );
    });

    testWidgets("when Pages is clicked and then Links' 2 more, "
        'then the two older links show under it.', (tester) async {
      await startWithPage(tester, backend, web, size: tallWindow);
      await openPages(tester);

      await clickLinksMore(tester);

      expect(linksShown(tester), [
        'localhost:5173 · local',
        'localhost:9100 · local',
        'github.com/acme/pebble_sync/pull/203',
        'docs.flutter.dev/testing',
        'pub.dev/packages/drift',
        '2 more',
        'drift.simonbinder.eu/docs/transactions/',
        'sqlite.org/isolation.html',
      ]);
    });

    testWidgets(
      'when Pages is clicked and the pull request goes by in the chat again, '
      'then Links lists it once, first, at its new time.',
      (tester) async {
        await startWithPage(tester, backend, web, size: tallWindow);
        await openPages(tester);

        backend.linkGoesBy(
          PagesPage.chat.id,
          ChatLink(
            url: pullRequest,
            at: DateTime(2026, 11, 6, 14, 23),
            title: 'Retry the chip on the last error',
          ),
        );
        await letPageSettle(tester);

        expect(linksShown(tester), [
          'github.com/acme/pebble_sync/pull/203',
          'localhost:5173 · local',
          'localhost:9100 · local',
          'docs.flutter.dev/testing',
          'pub.dev/packages/drift',
          '2 more',
        ]);
        expect(
          find.descendant(
            of: linkRow('github.com/acme/pebble_sync/pull/203'),
            matching: find.text('14:23'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when Pages is clicked and the pointer rests on the pull request's row, "
      'then × stands in place of its time, its tip Remove from Pages.',
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);

        await restOn(tester, linkRow('github.com/acme/pebble_sync/pull/203'));

        expect(
          (
            remove: find
                .descendant(
                  of: linkRow('github.com/acme/pebble_sync/pull/203'),
                  matching: findTip('Remove from Pages'),
                )
                .hitTestable()
                .evaluate()
                .length,
            time: find
                .descendant(
                  of: linkRow('github.com/acme/pebble_sync/pull/203'),
                  matching: find.text('14:02'),
                )
                .hitTestable()
                .evaluate()
                .length,
          ),
          (remove: 1, time: 0),
        );
      },
    );

    testWidgets(
      "when Pages is clicked and the pointer rests on the pull request's row, "
      'then a screen reader hears its × once, by its name.',
      (tester) async {
        final reader = tester.ensureSemantics();
        await startWithPage(tester, backend, web);
        await openPages(tester);

        await restOn(tester, linkRow('github.com/acme/pebble_sync/pull/203'));

        expect(
          heardOf(
            tester,
            find.descendant(
              of: findTip('Remove from Pages'),
              matching: find.byType(Glyph),
            ),
          ),
          (name: 'Remove from Pages', tip: '', off: false),
        );
        reader.dispose();
      },
    );

    testWidgets("when Pages is clicked and the pull request's × is clicked, "
        'then the pull request leaves Links, which the server is told.', (
      tester,
    ) async {
      await startWithPage(tester, backend, web, size: tallWindow);
      await openPages(tester);
      await restOn(tester, linkRow('github.com/acme/pebble_sync/pull/203'));

      await tester.tap(findTip('Remove from Pages'));
      await letPageSettle(tester);

      expect(linksShown(tester), [
        'localhost:5173 · local',
        'localhost:9100 · local',
        'docs.flutter.dev/testing',
        'pub.dev/packages/drift',
        'drift.simonbinder.eu/docs/transactions/',
        '1 more',
      ]);
      expect(backend.linksRemoved, [(PagesPage.chat.id, pullRequest)]);
    });

    testWidgets(
      "when Pages is clicked, the pull request's × is clicked, and the pull request goes by in the chat again, "
      'then Links lists it again, first.',
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);
        await restOn(tester, linkRow('github.com/acme/pebble_sync/pull/203'));
        await tester.tap(findTip('Remove from Pages'));
        await letPageSettle(tester);

        backend.linkGoesBy(
          PagesPage.chat.id,
          ChatLink(url: pullRequest, at: DateTime(2026, 11, 6, 14, 23)),
        );
        await letPageSettle(tester);

        expect(
          linksShown(tester).first,
          'github.com/acme/pebble_sync/pull/203',
        );
      },
    );

    testWidgets("when Pages is clicked and then the demo's row, "
        'then the demo opens as a live page at its address.', (tester) async {
      await startWithPage(tester, backend, web);
      await openPages(tester);

      await tester.tap(linkRow('localhost:5173'));
      await letPageSettle(tester);

      expect(web.shownSite.loads, [Uri.parse(demo)]);
    });

    testWidgets('when Pages is clicked and then the newest artifact, '
        'then it opens as a live page at its address.', (tester) async {
      await startWithPage(tester, backend, web);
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

      expect(web.shownSite.loads, [artifacts.first.url]);
    });
  });

  group(
    'Given Design pages holding six pages with notes waiting to be sent and six settled, '
    'Design pages on the desktop,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend();
        final waiting = [
          for (var n = 1; n <= 6; n++) pageNumbered(n, row: PagesPage.together),
        ];
        final settled = [
          for (var n = 7; n <= 12; n++) pageNumbered(n, row: PagesPage.atOnce),
        ];
        backend.agentPages = [...waiting, ...settled];
        for (final page in waiting) {
          backend.tellPage(
            page.id,
            AgentPageView(
              page: page.id,
              version: 1,
              file: page.file,
              thread: PagesPage.v1Waiting.thread,
            ),
          );
        }
        for (final page in settled) {
          backend.tellPage(
            page.id,
            AgentPageView(page: page.id, version: 1, file: page.file),
          );
        }
      });

      testWidgets(
        'when Pages is clicked, '
        'then Waiting on you lists all six, and Settled its newest five, the sixth folded under 1 more.',
        (tester) async {
          await startWithPage(tester, backend, siteWeb());

          await openPages(tester);

          expect(shown(tester), [
            'WAITING ON YOU 6',
            'Page 6 · v1 · 2 notes to send',
            'Page 5 · v1 · 2 notes to send',
            'Page 4 · v1 · 2 notes to send',
            'Page 3 · v1 · 2 notes to send',
            'Page 2 · v1 · 2 notes to send',
            'Page 1 · v1 · 2 notes to send',
            'SETTLED 6',
            'Page 12 · v1',
            'Page 11 · v1',
            'Page 10 · v1',
            'Page 9 · v1',
            'Page 8 · v1',
            '1 more',
          ]);
        },
      );
    },
  );

  group(
    "Given Design pages with a page, an artifact and a link, on the desktop, its links' read held,",
    () {
      late FakeBackend backend;
      late Completer<void> held;

      setUp(() {
        backend = PagesPage.backend()
          ..chatLinks[PagesPage.chat.id] = ChatLinks(
            artifacts: artifacts.take(1).toList(),
            links: links.take(1).toList(),
          );
      });

      Future<void> open(WidgetTester tester) async {
        held = Completer<void>();
        addTearDown(() => held.isCompleted ? null : held.complete());
        backend.linksHeld = held.future;
        await startWithPage(tester, backend, siteWeb());
        await tester.tap(pagesButton);
        // Its list comes once the server says its style and its pages.
        await deliver(tester);
        await tester.pump();
      }

      testWidgets(
        'when Pages is clicked, and just less than half a second passes, '
        'then its page is listed, with no face under it.',
        (tester) async {
          await open(tester);

          await tester.pump(onItsWayAfter - const Duration(milliseconds: 1));

          expect(shown(tester), ['SETTLED 1', 'Decisions page · v1']);
          expect(linksFaceSays(tester), isEmpty);
        },
      );

      testWidgets(
        'when Pages is clicked, and half a second passes, '
        "then under its page, the chat's agent's face says that its links are being read.",
        (tester) async {
          await open(tester);

          await tester.pump(onItsWayAfter);
          await letPageSettle(tester);

          expect(shown(tester), ['SETTLED 1', 'Decisions page · v1']);
          expect(linksFaceSays(tester), ['Reading the links…']);
          expect(
            tester.getRect(linksFace).top,
            greaterThan(
              tester
                  .getRect(
                    find.descendant(
                      of: pagesList,
                      matching: find.byType(ListedRow),
                    ),
                  )
                  .bottom,
            ),
          );
        },
      );

      testWidgets('when Pages is clicked, half a second passes, and they come, '
          'then they are listed in the place of the face.', (tester) async {
        await open(tester);
        await tester.pump(onItsWayAfter);
        await letPageSettle(tester);

        held.complete();
        await deliver(tester);
        await letPageSettle(tester);

        expect(shown(tester), [
          'SETTLED 1',
          'Decisions page · v1',
          'ARTIFACTS 1',
          'Sync time by batch size · v3',
          'LINKS 1',
          'localhost:5173 · local',
        ]);
        expect(linksFaceSays(tester), isEmpty);
      });

      testWidgets(
        'when Pages is clicked, half a second passes, and they come, '
        "then the face rises as it fades, and they rise in under it, within motion.md's limit.",
        (tester) async {
          await open(tester);
          await tester.pump(onItsWayAfter);
          await letPageSettle(tester);
          final stood = tester.getRect(linksFace).top;

          held.complete();
          await deliver(tester);
          await tester.pump(midMotion);
          final halfway = (
            face: tester.getRect(linksFace).top < stood,
            links: opacityOf(tester, linkRow('localhost:5173')),
          );
          await tester.pump(motionLimit);

          expect(halfway.face, isTrue);
          expect(halfway.links, inExclusiveRange(0, 1));
          expect(linksFace, findsNothing);
          expect(opacityOf(tester, linkRow('localhost:5173')), 1);
        },
      );

      testWidgets(
        'when Pages is clicked, half a second passes, and the server says it has none to give, '
        'then its page stands alone, the face gone.',
        (tester) async {
          await open(tester);
          await tester.pump(onItsWayAfter);

          held.completeError(const Refused('No chat 3.'));
          await deliver(tester);
          await letPageSettle(tester);

          expect(shown(tester), ['SETTLED 1', 'Decisions page · v1']);
          expect(linksFace, findsNothing);
        },
      );

      testWidgets(
        'when Pages is clicked and Find looks for "zebra", '
        'then it counts nothing found while they are being read, and 0 found once they came.',
        (tester) async {
          await open(tester);
          await tester.pump(onItsWayAfter);
          await letPageSettle(tester);
          int counts() => find.textContaining('0 found').evaluate().length;

          await tester.enterText(
            find.descendant(
              of: find.byType(PagesFind),
              matching: find.byType(EditableText),
            ),
            'zebra',
          );
          await letPageSettle(tester);
          final reading = counts();
          held.complete();
          await deliver(tester);
          await letPageSettle(tester);

          expect((reading: reading, came: counts()), (reading: 0, came: 1));
        },
      );
    },
  );

  testWidgets(
    "Given Design pages with a page and a link, on the desktop, its server lost as its links are read, "
    'when the server is reached again, '
    'then its link is listed.',
    (tester) async {
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      final backend = PagesPage.backend()
        ..chatLinks[PagesPage.chat.id] = ChatLinks(
          links: links.take(1).toList(),
        )
        ..linksHeld = held.future;
      await startWithPage(tester, backend, siteWeb());
      await tester.tap(pagesButton);
      await tester.pump();
      losePageActs(backend);
      held.completeError(TimeoutException('lost'));
      await deliver(tester);
      await letPageSettle(tester);

      backend.linksHeld = null;
      takePageActsAgain(backend);
      await deliver(tester);
      await letPageSettle(tester);

      expect(linksShown(tester), ['localhost:5173 · local']);
    },
  );
}
