import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project_kept.dart';
import 'package:ruddr_flutter/src/shell/project_kept.dart';
import 'package:ruddr_flutter/src/shell/project_numbers.dart'
    show projectPagesWaitingProvider;
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'chat_pages_test.dart' show headingsAndRows, kestrelsOtherPages;
import 'projects_rail_test.dart' show projectView;

// A project's pages from its kept list (S173): the fold of its others
// under a chat's Pages, Projects' Pages count and an archived chat's own
// list read the project's one stream, archived chats' pages too, with no
// page's own view read, whole as the list comes, and whole while the
// pages' rows are on their way, as after a reconnect. A page a live chat
// model holds counts and lists before the kept list comes, as Projects
// first opens kestrel, and after a reconnect, whatever the list last told;
// and the kept list's own row, never the global list of the pages' rows,
// says whether a page it holds alone was dropped.

/// kestrel's pages, as [KestrelPages.backend] has them, Where things stand's
/// thread [stateThread], with Design pages, which holds the decisions page
/// and Where things stand, archived, and a server slow to read each page's
/// own view, until the test ends.
FakeBackend archivedDesignPages({AgentPageView? stateThread}) {
  final held = Completer<void>();
  addTearDown(() => held.isCompleted ? null : held.complete());
  return KestrelPages.backend(stateThread: stateThread)
    ..chats = [
      for (final chat in DecisionsPage.chats)
        chat.id == PagesPage.chat.id
            ? chat.copyWith(archivedAt: DateTime(2026, 11, 6, 9))
            : chat,
    ]
    ..pageViewHeld = held.future;
}

/// What Projects' Pages counts, as its row draws it; none while it draws
/// none.
String? projectsPagesCount(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: projectView('Pages'), matching: find.byType(Text)),
  ))
    if (text.data != 'Pages') text.data,
].firstOrNull;

/// The rail as the window's tests drive it.
RailViews railOf(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(RuddrApp)),
).read(railProvider.notifier);

void main() {
  group(
    "Given Design pages, archived, holding the decisions page, at v2 with P9 open, and Where things stand, its v2 earlier, with your two notes open, a server slow to read each page's own view, "
    "and Brief's Pages open, kestrel's other pages open,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = archivedDesignPages();
      });

      testWidgets(
        "when Where things stand's agent replies in your first note, "
        "then its row in kestrel's other pages waits on you for one thread.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await showChat(tester, DecisionsPage.brief.id);
          await openPages(tester);
          await tester.tap(kestrelsOtherPages);
          await letPageSettle(tester);

          backend.tellPage(KestrelPages.state.id, KestrelPages.stateReplied);
          await deliver(tester);
          await letPageSettle(tester);

          expect(
            headingsAndRows(
              tester,
            ).skipWhile((text) => text != "kestrel's other pages"),
            [
              "kestrel's other pages",
              'Decisions page · v2 · 1 question',
              'Where things stand · v2 · 1 thread',
            ],
          );
        },
      );

      testWidgets("when Where things stand's agent replies in your first note, "
          "then no page's own view has been read.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await showChat(tester, DecisionsPage.brief.id);
        await openPages(tester);
        await tester.tap(kestrelsOtherPages);
        await letPageSettle(tester);

        backend.tellPage(KestrelPages.state.id, KestrelPages.stateReplied);
        await deliver(tester);
        await letPageSettle(tester);

        expect(backend.watchedPages, isEmpty);
      });
    },
  );

  group(
    "Given Design pages, archived, holding the decisions page, at v2 with P9 open, and Where things stand, its v2 earlier, with your two notes open, a server slow to read each page's own view, "
    "and kestrel's Pages shown in Projects,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = archivedDesignPages();
      });

      testWidgets(
        "when Where things stand's agent replies in your first note, "
        "then Projects' Pages counts both pages, the decisions page's and Where things stand's.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await showProject(
            tester,
            Projects.kestrel.id,
            page: ProjectPage.pages,
          );

          backend.tellPage(KestrelPages.state.id, KestrelPages.stateReplied);
          await deliver(tester);
          await letPageSettle(tester);

          expect(projectsPagesCount(tester), '2');
        },
      );
    },
  );

  testWidgets(
    "Given Design pages, archived, holding the decisions page, at v2 with P9 open, and Where things stand, its agent's reply the last word in your first note, a server slow to read each page's own view, kestrel shown once in Projects, and the chats shown since, "
    'when Projects opens kestrel again, '
    'then its Pages counts both pages in its first frame.',
    (tester) async {
      final backend = archivedDesignPages(
        stateThread: KestrelPages.stateReplied,
      );
      await startWithPage(tester, backend, FakePageWeb());
      await showProject(tester, Projects.kestrel.id);
      railOf(tester).showChats();
      await letPageSettle(tester);

      railOf(tester).openProject(Projects.kestrel.id);
      await tester.pump();

      expect(projectsPagesCount(tester), '2');
    },
  );

  group(
    "Given Design pages, archived, holding the decisions page, at v2 with P9 open, and Where things stand, its v2 earlier, with your two notes open, and a server slow to read each page's own view,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = archivedDesignPages();
      });

      testWidgets(
        "when Design pages' Pages is opened, "
        'then it lists the decisions page under Waiting on you and Where things stand under Answered, with their counts.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await openPages(tester);

          expect(headingsAndRows(tester), [
            'WAITING ON YOU',
            'Decisions page · v2 · 1 question',
            'ANSWERED',
            'Where things stand · v2 · 2 threads wait on Design pages',
            "kestrel's other pages",
          ]);
        },
      );

      testWidgets("when Design pages' Pages is opened, "
          "then no page's own view has been read.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        await openPages(tester);

        expect(backend.watchedPages, isEmpty);
      });
    },
  );

  // The pages' rows on their way, as after a reconnect, hide none of a
  // project's pages from its fold or its count.
  group(
    "Given Design pages holding the decisions page, at v2 with P9 open, and Where things stand, with your two notes open, and the server's list of the pages' rows on its way,",
    () {
      late FakeBackend backend;

      setUp(() {
        final rows = Completer<void>();
        addTearDown(() => rows.isCompleted ? null : rows.complete());
        backend = KestrelPages.backend()..pagesHeld = rows.future;
      });

      testWidgets(
        "when Brief's Pages is opened and kestrel's other pages opened, "
        "then they list Design pages' two pages.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await showChat(tester, DecisionsPage.brief.id);

          await openPages(tester);
          await tester.tap(kestrelsOtherPages);
          await letPageSettle(tester);

          expect(
            headingsAndRows(
              tester,
            ).skipWhile((text) => text != "kestrel's other pages"),
            [
              "kestrel's other pages",
              'Decisions page · v2 · 1 question',
              'Where things stand · v2 · 2 threads wait on Design pages',
            ],
          );
        },
      );

      testWidgets('when kestrel is shown in Projects, '
          'then its Pages counts the decisions page.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        await showProject(tester, Projects.kestrel.id);

        expect(projectsPagesCount(tester), '1');
      });
    },
  );

  group(
    "Given Design pages holding the decisions page, at v2 with P9 open, and Where things stand, its agent's reply the last word in your first note, both in Design pages' live model, and a server slow to send kestrel's kept list,",
    () {
      late FakeBackend backend;

      setUp(() {
        final kept = Completer<void>();
        addTearDown(() => kept.isCompleted ? null : kept.complete());
        backend = KestrelPages.backend(stateThread: KestrelPages.stateReplied)
          ..keptHeld = kept.future;
      });

      testWidgets('when Projects opens kestrel for the first time, '
          'then its Pages counts both pages in its first frame.', (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());

        railOf(tester).openProject(Projects.kestrel.id);
        await tester.pump();

        expect(projectsPagesCount(tester), '2');
      });
    },
  );

  group(
    "Given kestrel's kept list told with Design pages' decisions page alone, at v2 with P9 open, as Projects showed kestrel, the chats shown since, "
    "and Where things stand, its agent's reply the last word in your first note, in Design pages' model since the models came again after a lost connection, the kept list slow to come again,",
    () {
      late FakeBackend backend;
      late List<AgentPage> pages;
      late Future<void> keptAgain;

      setUp(() {
        final kept = Completer<void>();
        addTearDown(() => kept.isCompleted ? null : kept.complete());
        keptAgain = kept.future;
        backend = KestrelPages.backend(stateThread: KestrelPages.stateReplied);
        pages = backend.agentPages;
        backend.agentPages = [
          for (final page in pages)
            if (page.id != KestrelPages.state.id) page,
        ];
      });

      testWidgets('when Projects opens kestrel again, '
          'then its Pages counts both pages in its first frame.', (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        await showProject(tester, Projects.kestrel.id);
        railOf(tester).showChats();
        await letPageSettle(tester);
        backend
          ..keptHeld = keptAgain
          ..agentPages = pages;
        await backend.dropModels();
        await deliver(tester);

        railOf(tester).openProject(Projects.kestrel.id);
        await tester.pump();

        expect(projectsPagesCount(tester), '2');
      });

      testWidgets(
        "when Brief's Pages is opened and kestrel's other pages opened, "
        'then they list Where things stand, waiting on you for one thread, after the decisions page.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await showProject(tester, Projects.kestrel.id);
          railOf(tester).showChats();
          await letPageSettle(tester);
          backend
            ..keptHeld = keptAgain
            ..agentPages = pages;
          await backend.dropModels();
          await deliver(tester);

          await showChat(tester, DecisionsPage.brief.id);
          await openPages(tester);
          await tester.tap(kestrelsOtherPages);
          await letPageSettle(tester);

          expect(
            headingsAndRows(
              tester,
            ).skipWhile((text) => text != "kestrel's other pages"),
            [
              "kestrel's other pages",
              'Decisions page · v2 · 1 question',
              'Where things stand · v2 · 1 thread',
            ],
          );
        },
      );
    },
  );

  test(
    "Given Design pages, archived, holding the decisions page, at v2 with P9 open, and Where things stand, its agent's reply the last word in your first note, "
    "and the window's list of the pages' rows still saying Where things stand's agent dropped it, as it stood before its agent brought it back, "
    'and a server from before it counted a project\'s numbers, '
    "when kestrel's kept list comes, holding it, "
    "then Projects' Pages counts both pages.",
    () async {
      final backend = archivedDesignPages(
        stateThread: KestrelPages.stateReplied,
      )..countsNumbers = false;
      final container = ProviderContainer(
        overrides: [
          backendProvider.overrideWithValue(backend),
          agentPagesProvider.overrideWith(
            (_) => Stream.value([
              for (final page in backend.agentPages)
                page.id == KestrelPages.state.id
                    ? page.copyWith(
                        droppedAt: () => DateTime.utc(2026, 11, 6, 14, 14),
                      )
                    : page,
            ]),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(agentPagesProvider, (_, _) {});
      await container.read(agentPagesProvider.future);
      final count = container.listen(
        projectPagesWaitingProvider(Projects.kestrel.id),
        (_, _) {},
      );
      final kept = Completer<ProjectKept>();
      container.listen(projectKeptProvider(Projects.kestrel.id), (_, now) {
        if (now.value case final told? when !kept.isCompleted) {
          kept.complete(told);
        }
      }, fireImmediately: true);

      await kept.future;

      expect(count.read(), 2);
    },
  );
}
