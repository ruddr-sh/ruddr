import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart' show ProjectList;
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/status_bar.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/side_lines.dart';
import 'projects_rail_test.dart' show showView;
import 'side_panel_test.dart' show openDesignPages, showP8;

// A181: going between Chats and Projects glides smoothly again. The glide
// builds and paints only what moves: what a view leaves out stays built,
// still and out of sight, costing nothing, and comes back as it stood; the
// list builds as what it lists changes, never as the room around it does,
// nor as its rows' projects fade; and the open chat's view stands as it was
// when it's told you saw it, its body as its team writes.

/// The rail's row of the chat named [name], in sight or kept out of it.
Finder keptRow(String name) => find.descendant(
  of: find.byType(Rail),
  matching: find.byWidgetPredicate(
    (widget) => widget is ChatRow && widget.chat.name == name,
    skipOffstage: false,
  ),
  skipOffstage: false,
);

/// Larch's Overview in the chat area, in sight or kept out of it.
final keptOverview = find.byType(ProjectPageView, skipOffstage: false);

/// Chats' lenses in the rail, in sight or kept out of it.
final keptLenses = find.byType(LensTabs, skipOffstage: false);

/// Tells [backend] that [chat] wrote each of [lines], [apart] from the
/// next, and lets each reach the window.
Future<void> writeLines(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat, {
  required List<String> lines,
  required Duration apart,
}) async {
  for (final line in lines) {
    backend.chats = [
      for (final each in backend.chats)
        each.id == chat
            ? each.copyWith(latest: line, latestAt: ChatState.drawnAt)
            : each,
    ];
    await tester.pump(apart);
  }
}

void main() {
  testWidgets(
    'Given the chats of five projects and their teams in a desktop window, none open, '
    'when you click Projects, '
    'then the list of chats builds once, as its view changes, '
    "and not again as Chats' lenses fold away above it.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));

      final builds = await buildsOf<ChatList>(
        () => showView(tester, 'Projects'),
      );

      expect(builds, 1);
    },
  );

  testWidgets(
    'Given the chats of five projects and their teams in a desktop window, none open, '
    'when you click Projects, '
    'then the projects at its foot build once, '
    'and not again as the views above them open (A580).',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));

      final builds = await buildsOf<ProjectList>(
        () => showView(tester, 'Projects'),
      );

      expect(builds, 1);
    },
  );

  testWidgets(
    'Given the chats of five projects and their teams in a desktop window, none open, '
    'when you click Projects, '
    'then the status bar paints nothing as the list glides (A210).',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));

      final work = await workUnder(
        find.byType(StatusBar),
        () => showView(tester, 'Projects'),
      );

      expect(work.painted, 0);
    },
  );

  group('Given the chats of five projects and their teams in a desktop window, Search open, '
      'and Projects shown once,', () {
    testWidgets(
      'when you click Chats, '
      "then Chats' lenses come back as they stood, nothing in them made anew.",
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
        await showChat(tester, ChatState.search.id);
        await showView(tester, 'Projects');

        final work = await workUnder(
          keptLenses,
          () => showView(tester, 'Chats'),
        );

        expect(work.made, 0);
      },
    );

    testWidgets(
      'when you click Chats, '
      "then Retry fix's row comes back as it stood, nothing in it made anew.",
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
        await showChat(tester, ChatState.search.id);
        await showView(tester, 'Projects');

        final work = await workUnder(
          keptRow('Retry fix'),
          () => showView(tester, 'Chats'),
        );

        expect(work.made, 0);
      },
    );

    testWidgets('when you click Chats, '
        "then Search's row alone builds, selected again, "
        'and the rows that come back build nothing.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
      await showChat(tester, ChatState.search.id);
      await showView(tester, 'Projects');

      final rows = await builtOf<ChatRow>(() => showView(tester, 'Chats'));

      expect([for (final row in rows) row.chat.name], ['Search']);
    });

    testWidgets(
      'when Retry fix, of Pebble Sync, writes three lines 600 ms apart, '
      "then Larch's Overview builds nothing.",
      (tester) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(chats: TeamState.atRest);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await showView(tester, 'Projects');

        final builds = await buildsUnder<ProjectOverview>(
          () => writeLines(
            tester,
            backend,
            ChatState.retryFix.id,
            lines: ['Retrying the sync.', 'Synced 3 of 5.', 'All synced.'],
            apart: const Duration(milliseconds: 600),
          ),
        );

        expect(builds, 0);
      },
    );

    testWidgets(
      'when Retry fix writes three lines 600 ms apart, '
      'then its row, kept out of the list, builds, lays out and paints nothing.',
      (tester) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(chats: TeamState.atRest);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await showView(tester, 'Projects');

        final work = await workUnder(
          keptRow('Retry fix'),
          () => writeLines(
            tester,
            backend,
            ChatState.retryFix.id,
            lines: ['Retrying the sync.', 'Synced 3 of 5.', 'All synced.'],
            apart: const Duration(milliseconds: 600),
          ),
        );

        expect((work.built, work.laidOut, work.painted), (0, 0, 0));
      },
    );

    testWidgets("when you drag the rail's line 50 px, widening the rail, "
        "then Retry fix's row, kept out of the list, lays out nothing.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: TeamState.atRest),
        frame: FakeFrame(),
      );
      await showChat(tester, ChatState.search.id);
      await showView(tester, 'Projects');
      final narrow = tester.getSize(find.byType(Rail)).width;

      final work = await workUnder(
        keptRow('Retry fix'),
        () => dragMouse(tester, railLineOf(tester), 50),
      );

      expect(
        (tester.getSize(find.byType(Rail)).width > narrow, work.laidOut),
        (true, 0),
      );
    });

    testWidgets(
      'when Retry fix writes three lines 600 ms apart, '
      "then Chats' lenses, kept out of sight, build, lay out and paint nothing.",
      (tester) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(chats: TeamState.atRest);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await showView(tester, 'Projects');

        final work = await workUnder(
          keptLenses,
          () => writeLines(
            tester,
            backend,
            ChatState.retryFix.id,
            lines: ['Retrying the sync.', 'Synced 3 of 5.', 'All synced.'],
            apart: const Duration(milliseconds: 600),
          ),
        );

        expect((work.built, work.laidOut, work.painted), (0, 0, 0));
      },
    );
  });

  group(
    'Given the chats of five projects and their teams in a desktop window, Search open, '
    'and Projects shown once and Chats again,',
    () {
      testWidgets(
        'when you click Projects, '
        "then Larch's Overview comes back as it stood, nothing in it made anew.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
          await showChat(tester, ChatState.search.id);
          await showView(tester, 'Projects');
          await showView(tester, 'Chats');

          final work = await workUnder(
            keptOverview,
            () => showView(tester, 'Projects'),
          );

          expect(work.made, 0);
        },
      );

      testWidgets('when you click Projects, '
          "then Larch's Overview builds none of its chats' rows again.", (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
        await showChat(tester, ChatState.search.id);
        await showView(tester, 'Projects');
        await showView(tester, 'Chats');

        final builds = await buildsUnder<TreeRow>(
          () => showView(tester, 'Projects'),
        );

        expect(builds, 0);
      });

      testWidgets("when you drag the rail's line 50 px, narrowing the chat, "
          "then Larch's Overview, kept out of sight, lays out nothing.", (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: TeamState.atRest),
          frame: FakeFrame(),
        );
        await showChat(tester, ChatState.search.id);
        await showView(tester, 'Projects');
        await showView(tester, 'Chats');
        final wide = chatOf(tester).width;

        final work = await workUnder(
          keptOverview,
          () => dragMouse(tester, railLineOf(tester), 50),
        );

        expect((chatOf(tester).width < wide, work.laidOut), (true, 0));
      });

      testWidgets(
        "when Search's prototyper writes three lines 600 ms apart, "
        "then Larch's Overview, kept out of sight, builds, lays out and paints nothing.",
        (tester) async {
          setDesktopDrawingSize(tester);
          final backend = FakeBackend(chats: TeamState.atRest);
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.search.id);
          await showView(tester, 'Projects');
          await showView(tester, 'Chats');

          final work = await workUnder(
            keptOverview,
            () => writeLines(
              tester,
              backend,
              TeamState.prototyper.id,
              lines: ['Drawing A.', 'Drawing B.', 'Both drawn.'],
              apart: const Duration(milliseconds: 600),
            ),
          );

          expect((work.built, work.laidOut, work.painted), (0, 0, 0));
        },
      );
    },
  );

  group(
    'Given the chats of five projects and their teams in a desktop window, Search open,',
    () {
      testWidgets(
        'when you click Projects, '
        "then Search's row alone builds, as Larch's Overview takes its selection, "
        'and the rows whose projects leave their names build nothing.',
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
          await showChat(tester, ChatState.search.id);

          final rows = await builtOf<ChatRow>(
            () => showView(tester, 'Projects'),
          );

          expect([for (final row in rows) row.chat.name], ['Search']);
        },
      );

      testWidgets("when Search's prototyper writes three lines 600 ms apart, "
          "then Search's body, which draws none of its team, builds nothing.", (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(chats: TeamState.atRest);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);

        final builds = await buildsOf<ChatBody>(
          () => writeLines(
            tester,
            backend,
            TeamState.prototyper.id,
            lines: ['Drawing A.', 'Drawing B.', 'Both drawn.'],
            apart: const Duration(milliseconds: 600),
          ),
        );

        expect(builds, 0);
      });

      testWidgets('when the server tells you saw Search, '
          "then nothing in Search's thread builds.", (tester) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(chats: TeamState.atRest);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);

        final work = await workUnder(find.byType(ThreadView), () async {
          await backend.seeChat(ChatState.search.id, shows: true);
          await deliver(tester);
        });

        expect(work.built, 0);
      });

      testWidgets('when the server tells you saw Search, '
          "then Search's row builds nothing.", (tester) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(chats: TeamState.atRest);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);

        final work = await workUnder(keptRow('Search'), () async {
          await backend.seeChat(ChatState.search.id, shows: true);
          await deliver(tester);
        });

        expect(work.built, 0);
      });
    },
  );

  testWidgets(
    "Given Design pages' decision P8 docked beside its chat in Chats, and Projects on kestrel's Overview, "
    'when you click Chats, '
    "then kestrel's Overview fades out as it stood, building nothing as the chat takes its room back with P8.",
    (tester) async {
      await openDesignPages(tester, width: 1700);
      await showP8(tester);
      final besideP8 = chatOf(tester).width;
      await showView(tester, 'Projects');
      final inProjects = chatOf(tester).width;

      final work = await workUnder(
        find.byType(ProjectOverview, skipOffstage: false),
        () => showView(tester, 'Chats'),
      );

      expect(
        (inProjects > besideP8, chatOf(tester).width, work.built),
        (true, besideP8, 0),
      );
    },
  );

  testWidgets(
    "Given the chats of five projects and their teams in a desktop window, Search's prototyper at work, "
    'when the server tells you saw the prototyper, '
    "then Search's row, which shows the prototyper at work, builds nothing.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final working = TeamState.prototyper.copyWith(
        state: AgentState.working,
        machineAtWork: true,
      );
      final backend = FakeBackend(
        chats: [
          for (final chat in TeamState.atRest)
            chat.id == working.id ? working : chat,
        ],
      );
      await pumpApp(tester, backend: backend);

      final rows = await builtOf<ChatRow>(() async {
        await backend.seeChat(working.id, shows: true);
        await deliver(tester);
      });

      expect(
        (
          tester
              .widget<TeamAvatars>(
                find.descendant(
                  of: keptRow('Search'),
                  matching: find.byType(TeamAvatars, skipOffstage: false),
                  skipOffstage: false,
                ),
              )
              .members
              .contains(working.id),
          [for (final row in rows) row.chat.name].contains('Search'),
        ),
        (true, false),
      );
    },
  );
}
