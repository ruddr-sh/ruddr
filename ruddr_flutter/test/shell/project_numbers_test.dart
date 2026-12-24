import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/project_terminals.dart' show rowDotted;
import '../support/work_fixtures.dart';
import 'chat_pages_test.dart' show headingsAndRows;
import 'project_code_test.dart' show workListed;
import 'project_kept_pages_test.dart' show archivedDesignPages, railOf;

// The numbers a project's views show in the rail (A440): the server's
// (S621), each what its view's list counts, so that going to Projects reads
// none of the lists; a view's own list is read as it opens, and followed no
// more as you leave it. A server from before the numbers has its lists read
// and counted, as before.

/// kestrel, with [thread] on Where things stand, the decisions page's P9
/// waiting on you, its work [rows], and Brief's terminal, which printed at
/// 14:06 and you haven't looked at since [unseen].
FakeBackend kestrel({
  required AgentPageView thread,
  required List<WorkRow> rows,
  required bool unseen,
}) => archivedDesignPages(stateThread: thread)
  ..tellWork(Projects.kestrel.id, rows)
  ..addChatTerminal(
    ChatTerminal(
      address: 't-watch',
      chat: DecisionsPage.brief.id,
      name: 'flutter run',
      startedAt: DateTime(2026, 11, 6, 13, 58),
      printedAt: DateTime(2026, 11, 6, 14, 6),
      unseen: unseen,
    ),
  );

/// Tells on [backend] that Where things stand's agent replied to you, that a
/// row of kestrel's work waits on you, and that a terminal of Brief's
/// printed at 14:12.
void tellMoreWaits(FakeBackend backend) => backend
  ..tellPage(KestrelPages.state.id, KestrelPages.stateReplied)
  ..tellWork(Projects.kestrel.id, CodeWork.rows)
  ..addChatTerminal(
    ChatTerminal(
      address: 't-test',
      chat: DecisionsPage.brief.id,
      name: 'dart test',
      startedAt: DateTime(2026, 11, 6, 14, 10),
      printedAt: DateTime(2026, 11, 6, 14, 12),
      unseen: true,
    ),
  );

/// What the rail says of kestrel: its Pages' count and its Code's, and
/// whether its Terminals is dotted; on the phone, from the frame its views
/// come in with no height yet.
({int pages, int code, bool? printed}) railSays(WidgetTester tester) {
  final views = {
    for (final row in tester.widgetList<ProjectViewRow>(
      find.byType(ProjectViewRow, skipOffstage: false),
    ))
      row.label: row,
  };
  return (
    pages: views['Pages']!.count,
    code: views['Code']!.count,
    printed: views['Terminals']!.dot,
  );
}

/// How often each of kestrel's lists was read on [backend]: its pages, its
/// work and its terminals.
({int pages, int work, int terminals}) listsRead(FakeBackend backend) => (
  pages: _ofKestrel(backend.artifactsWatched),
  work: _ofKestrel(backend.watchedWork),
  terminals: _ofKestrel(backend.projectTerminalsWatched),
);

/// How many follow each of kestrel's lists now on [backend]: its pages, its
/// work and its terminals.
({int pages, int work, int terminals}) listsFollowed(FakeBackend backend) => (
  pages: _ofKestrel(backend.artifactsFollowed),
  work: _ofKestrel(backend.workFollowed),
  terminals: _ofKestrel(backend.projectTerminalsFollowed),
);

/// How many of [projects] are kestrel.
int _ofKestrel(List<ProjectId> projects) =>
    projects.where((each) => each == Projects.kestrel.id).length;

/// Starts the app on [backend] on Retry fix, a chat of pebble_sync's, with
/// the rail on Chats: no chat of kestrel's, whose doors read its lists.
Future<void> startOnRetryFix(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(DateTime(2026, 11, 6, 14, 31)),
    overrides: [pageWebProvider.overrideWithValue(FakePageWeb())],
  );
  await showChat(tester, ChatState.retryFix.id);
}

void main() {
  group(
    "Given kestrel with two pages, a row of its work and a terminal's print waiting on you, and Retry fix, a chat of pebble_sync's, open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = kestrel(
          thread: KestrelPages.stateReplied,
          rows: CodeWork.rows,
          unseen: true,
        ),
      );

      testWidgets('when you go to kestrel in Projects, '
          'then its Pages counts 2, its Code 1, and its Terminals is dotted.', (
        tester,
      ) async {
        await startOnRetryFix(tester, backend);

        await showProject(tester, Projects.kestrel.id);

        expect(railSays(tester), (pages: 2, code: 1, printed: true));
      });

      testWidgets(
        'when you go to kestrel in Projects and back to Chats, ten times, '
        "then none of kestrel's lists was read.",
        (tester) async {
          await startOnRetryFix(tester, backend);

          for (var way = 0; way < 10; way++) {
            await showProject(tester, Projects.kestrel.id);
            railOf(tester).showChats();
            await letPageSettle(tester);
          }

          expect(listsRead(backend), (pages: 0, work: 0, terminals: 0));
        },
      );

      testWidgets("when you open kestrel's Pages, "
          'then it lists as many pages waiting on you as the rail counts.', (
        tester,
      ) async {
        await startOnRetryFix(tester, backend);

        await showProject(tester, Projects.kestrel.id, page: ProjectPage.pages);
        await letPageSettle(tester);

        final waiting = headingsAndRows(
          tester,
        ).skip(1).takeWhile((text) => text.contains(' · v'));
        expect(
          [
            headingsAndRows(tester).first,
            waiting.length,
            railSays(tester).pages,
          ],
          ['WAITING ON YOU', 2, 2],
        );
      });

      testWidgets("when you open kestrel's Terminals, "
          "then flutter run's row is dotted, as the rail's Terminals is.", (
        tester,
      ) async {
        await startOnRetryFix(tester, backend);

        await showProject(
          tester,
          Projects.kestrel.id,
          page: ProjectPage.terminals,
        );
        await letPageSettle(tester);

        expect(
          [rowDotted(tester, 'flutter run'), railSays(tester).printed],
          [true, true],
        );
      });

      testWidgets(
        "when you open kestrel's Pages and then its Notes, "
        "then the pages' list was read as Pages opened, and is followed no more.",
        (tester) async {
          await startOnRetryFix(tester, backend);

          await showProject(
            tester,
            Projects.kestrel.id,
            page: ProjectPage.pages,
          );
          await letPageSettle(tester);
          final open = listsFollowed(backend).pages;
          await showProject(
            tester,
            Projects.kestrel.id,
            page: ProjectPage.notes,
          );
          await letPageSettle(tester);

          expect([open, listsFollowed(backend).pages], [1, 0]);
        },
      );

      testWidgets("when you open kestrel's Code and then its Notes, "
          "then its work was read as Code opened, and is followed no more.", (
        tester,
      ) async {
        await startOnRetryFix(tester, backend);

        await showProject(tester, Projects.kestrel.id, page: ProjectPage.code);
        await letPageSettle(tester);
        final open = listsFollowed(backend).work;
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
        await letPageSettle(tester);

        expect([open, listsFollowed(backend).work], [1, 0]);
      });

      testWidgets(
        "when you open kestrel's Terminals and then its Notes, "
        "then its terminals were read as Terminals opened, and are followed no more.",
        (tester) async {
          await startOnRetryFix(tester, backend);

          await showProject(
            tester,
            Projects.kestrel.id,
            page: ProjectPage.terminals,
          );
          await letPageSettle(tester);
          final open = listsFollowed(backend).terminals;
          await showProject(
            tester,
            Projects.kestrel.id,
            page: ProjectPage.notes,
          );
          await letPageSettle(tester);

          expect([open, listsFollowed(backend).terminals], [1, 0]);
        },
      );
    },
  );

  testWidgets("Given kestrel's work, Optimizer's row of it waiting on you, "
      'when you open its Code, '
      'then it lists as many rows waiting on you as the rail counts.', (
    tester,
  ) async {
    await startOnKestrel(tester, CodeWork.backend());

    await showProject(tester, Projects.kestrel.id, page: ProjectPage.code);
    await letPageSettle(tester);

    expect(
      [workListed(tester).first, railSays(tester).code],
      ['WAITING ON YOU 1', 1],
    );
  });

  group(
    'Given kestrel with one page waiting on you, none of its work and no print, shown in Projects,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = kestrel(
          thread: KestrelPages.stateView,
          rows: const [],
          unseen: false,
        ),
      );

      testWidgets(
        "when Where things stand's agent replies to you, a row of its work comes to wait on you, and its terminal prints, "
        'then its Pages counts 2, its Code 1, and its Terminals is dotted, with none of its lists read.',
        (tester) async {
          await startOnRetryFix(tester, backend);
          await showProject(tester, Projects.kestrel.id);
          final before = railSays(tester);

          tellMoreWaits(backend);
          await deliver(tester);
          await letPageSettle(tester);

          expect(
            [before, railSays(tester), listsRead(backend)],
            [
              (pages: 1, code: 0, printed: false),
              (pages: 2, code: 1, printed: true),
              (pages: 0, work: 0, terminals: 0),
            ],
          );
        },
      );
    },
  );

  testWidgets(
    'Given Chats, where you came back from kestrel in Projects, with one page of its waiting on you, none of its work and no print, '
    "when Where things stand's agent replies to you, a row of its work comes to wait on you, its terminal prints, and you then go to Projects, "
    'then its first frame counts 2 on Pages and 1 on Code, its Terminals dotted.',
    (tester) async {
      final backend = kestrel(
        thread: KestrelPages.stateView,
        rows: const [],
        unseen: false,
      );
      await startOnRetryFix(tester, backend);
      await showProject(tester, Projects.kestrel.id);
      final left = railSays(tester);
      railOf(tester).showChats();
      await letPageSettle(tester);

      tellMoreWaits(backend);
      await deliver(tester);
      await letPageSettle(tester);
      railOf(tester).openProject(Projects.kestrel.id);
      await tester.pump();

      expect(
        [left, railSays(tester)],
        [
          (pages: 1, code: 0, printed: false),
          (pages: 2, code: 1, printed: true),
        ],
      );
    },
  );

  group(
    "Given kestrel with two pages, a row of its work and a terminal's print waiting on you, on a server from before it counted a project's numbers,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = kestrel(
          thread: KestrelPages.stateReplied,
          rows: CodeWork.rows,
          unseen: true,
        )..countsNumbers = false,
      );

      testWidgets(
        'when you go to kestrel in Projects, '
        'then its Pages counts 2, its Code 1, and its Terminals is dotted, each from its list.',
        (tester) async {
          await startOnRetryFix(tester, backend);

          await showProject(tester, Projects.kestrel.id);
          await letPageSettle(tester);

          expect(
            [railSays(tester), listsRead(backend)],
            [
              (pages: 2, code: 1, printed: true),
              (pages: 1, work: 1, terminals: 1),
            ],
          );
        },
      );
    },
  );
}
