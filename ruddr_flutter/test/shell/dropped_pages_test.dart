import 'package:flutter/widgets.dart' show Container;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';

import '../support/app.dart' show deliver;
import '../support/decision_panel.dart' show foldShown, wordsIn;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'chat_pages_test.dart' show headingsAndRows, kestrelsOtherPages;

// A page its agent dropped, opened by mistake (S83's app half, A72): it
// leaves its chat's pages and its project's, its line in the chat names it
// and the questions it took along, a panel open on it says so and takes no
// notes, and `ruddr page open` brings it back to the lists with its own
// line.

/// When the pages' agents drop them, before the pages' tests' 14:24.
final at1422 = DateTime(2026, 11, 6, 14, 22);

/// The line in the chat or the page's panel that says [what].
Finder lineSaying(String what) => find.widgetWithText(InfoLineRow, what);

void main() {
  group(
    "Given Design pages holding the decisions page, with P9 open, and Where things stand, and Brief holding kestrel's Projects page, Design pages' Pages open,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = KestrelPages.backend();
        web = FakePageWeb();
      });

      testWidgets('when its agent drops Where things stand at 14:22, '
          'then the list no longer has it.', (tester) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);

        agentDrops(backend, KestrelPages.state, withdrew: const [], at: at1422);
        await deliver(tester);
        await settle(tester);

        expect(headingsAndRows(tester), [
          'WAITING ON YOU',
          'Decisions page · v2 · 1 question',
          "kestrel's other pages",
        ]);
      });

      testWidgets("when Brief's agent drops kestrel's Projects page at 14:22, "
          "then the list folds no other pages of kestrel's.", (tester) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);

        agentDrops(
          backend,
          KestrelPages.projects,
          withdrew: const [],
          at: at1422,
        );
        await deliver(tester);
        await settle(tester);

        expect(kestrelsOtherPages, findsNothing);
      });

      testWidgets(
        'when its agent drops the decisions page, withdrawing P9, and Where things stand, at 14:22, '
        'then its header has no Pages.',
        (tester) async {
          await startWithPage(tester, backend, web);
          await openPages(tester);

          agentDrops(
            backend,
            KestrelPages.decisions,
            withdrew: const ['p9'],
            at: at1422,
          );
          agentDrops(
            backend,
            KestrelPages.state,
            withdrew: const [],
            at: at1422,
          );
          await deliver(tester);
          await settle(tester);

          expect(pagesButton, findsNothing);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' Pages open, Where things stand dropped by its agent at 14:22, "
    'when its agent brings it back with page open at 14:23, '
    'then the list has it again, under Answered.',
    (tester) async {
      final backend = KestrelPages.backend();
      agentDrops(backend, KestrelPages.state, withdrew: const [], at: at1422);
      await startWithPage(tester, backend, FakePageWeb());
      await openPages(tester);

      agentBringsBack(
        backend,
        KestrelPages.state,
        at: DateTime(2026, 11, 6, 14, 23),
      );
      await deliver(tester);
      await settle(tester);

      expect(headingsAndRows(tester), [
        'WAITING ON YOU',
        'Decisions page · v2 · 1 question',
        'ANSWERED',
        'Where things stand · v2 · 2 threads wait on Design pages',
        "kestrel's other pages",
      ]);
    },
  );

  testWidgets(
    "Given Design pages' thread with the line of its agent's drop of the decisions page at 14:22, which withdrew P9, "
    'when Design pages shows, '
    'then the line says the decisions page was dropped, and that it withdrew P9.',
    (tester) async {
      final backend = KestrelPages.backend(
        lines: [
          PageLine(
            id: 'page:1:drop',
            at: at1422,
            page: PagesPage.id,
            entry: PageEntry(
              kind: PageEntryKind.drop,
              at: at1422,
              opened: const ['p9'],
            ),
          ),
        ],
      );

      await startWithPage(tester, backend, FakePageWeb());

      expect(wordsIn(tester, lineSaying('Dropped Decisions page')), [
        'Dropped Decisions page',
        'withdrew P9',
      ]);
    },
  );

  testWidgets(
    "Given Design pages' thread with the line of its agent bringing the decisions page back at 14:23, "
    'when Design pages shows, '
    'then the line says the decisions page is back.',
    (tester) async {
      final backend = KestrelPages.backend(
        lines: [
          PageLine(
            id: 'page:1:back',
            at: DateTime(2026, 11, 6, 14, 23),
            page: PagesPage.id,
            entry: PageEntry(
              kind: PageEntryKind.back,
              at: DateTime(2026, 11, 6, 14, 23),
            ),
          ),
        ],
      );

      await startWithPage(tester, backend, FakePageWeb());

      expect(lineSaying('Restored Decisions page'), findsOneWidget);
    },
  );

  group('Given the decisions page, with P9 open, open in the side panel,', () {
    late FakeBackend backend;

    setUp(() => backend = KestrelPages.backend());

    Future<void> dropIt(WidgetTester tester) async {
      agentDrops(
        backend,
        KestrelPages.decisions,
        withdrew: const ['p9'],
        at: at1422,
      );
      await deliver(tester);
      await letPageSettle(tester);
    }

    testWidgets(
      'when its agent drops it at 14:22, withdrawing P9, '
      'then the panel still shows it, saying it was dropped at 14:22 and withdrew P9.',
      (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPageIn(tester);

        await dropIt(tester);

        expect(wordsIn(tester, inPage(lineSaying('Dropped'))), [
          'Dropped',
          'withdrew P9',
          '14:22',
        ]);
      },
    );

    testWidgets('when its agent drops it at 14:22, withdrawing P9, '
        'then its bar has no Note.', (tester) async {
      await startWithPage(tester, backend, FakePageWeb());
      await openPageIn(tester);

      await dropIt(tester);

      expect(noteButton, findsNothing);
    });

    testWidgets('when its agent drops it at 14:22, withdrawing P9, '
        'then midway the line over the page is opening in.', (tester) async {
      await startWithPage(tester, backend, FakePageWeb());
      await openPageIn(tester);

      agentDrops(
        backend,
        KestrelPages.decisions,
        withdrew: const ['p9'],
        at: at1422,
      );
      await deliver(tester);
      await tester.pump(midMotion);

      final line = inPage(lineSaying('Dropped'));
      expect(
        foldShown(tester, line),
        inExclusiveRange(
          0,
          tester
              .getSize(
                find.ancestor(of: line, matching: find.byType(Container)).last,
              )
              .height,
        ),
      );
    });
  });
}
