import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/keys.dart' show tipSays;
import '../support/phone.dart' show setWindowSize;

/// The Overview's row of the agent named [name] in its tree: a chat's name,
/// or a member's in its team.
Finder treeRow(String name) => find.byWidgetPredicate(
  (widget) =>
      widget is TreeRow &&
      (widget.coordinator == null
              ? widget.chat.name
              : teamNameOf(widget.chat, widget.coordinator)) ==
          name,
);

/// The names in the Overview's tree, top to bottom: each chat's, and each
/// member's in its team.
List<String> treeNames(WidgetTester tester) => [
  for (final row in tester.widgetList<TreeRow>(find.byType(TreeRow)))
    switch (row.coordinator) {
      final coordinator? => teamNameOf(row.chat, coordinator),
      null => row.chat.name,
    },
];

/// Finds [text] in [row].
/// The + in the Overview's head that opens New chat.
final overviewPlus = find.descendant(
  of: find.byType(ProjectPageView),
  matching: find.byType(OverviewNewChat),
);

Finder inRow(Finder row, String text) =>
    find.descendant(of: row, matching: find.text(text));

/// How much of the row of [name] in the Overview's tree shows as it opens
/// in or folds away.
double treeRowShown(WidgetTester tester, String name) => tester
    .getSize(
      find
          .ancestor(
            of: treeRow(name),
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    )
    .height;

void main() {
  group("Given field_notebook's three chats and their teams at 14:31,", () {
    testWidgets(
      'when its Overview shows, '
      "then Contagens's row reads Claude, done, its status, 168k, and warm 12 min, compacts in 2.",
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ProjectState.chats),
          clock: drawingClock(ProjectState.drawnAt),
        );

        await showProject(tester, Projects.fieldNotebook.id);

        final row = treeRow('Contagens');
        expect(inRow(row, 'Contagens · Claude'), findsOneWidget);
        expect(inRow(row, 'done'), findsOneWidget);
        expect(inRow(row, 'Round 3 of the review is up'), findsOneWidget);
        expect(inRow(row, '168k'), findsOneWidget);
        expect(inRow(row, 'warm 12 min, compacts in 2'), findsOneWidget);
      },
    );

    testWidgets(
      'when its Overview shows, '
      "then Contagens's implementer reads Codex, working, its status, 96k, and an unknown cache.",
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ProjectState.chats),
          clock: drawingClock(ProjectState.drawnAt),
        );

        await showProject(tester, Projects.fieldNotebook.id);

        final row = find.byWidgetPredicate(
          (widget) =>
              widget is TreeRow &&
              widget.chat.id == ProjectState.implementer.id,
        );
        expect(inRow(row, 'implementer · Codex'), findsOneWidget);
        expect(inRow(row, 'working'), findsOneWidget);
        expect(inRow(row, "Applying round 3's decisions"), findsOneWidget);
        expect(inRow(row, '96k'), findsOneWidget);
        expect(inRow(row, 'unknown'), findsOneWidget);
      },
    );

    testWidgets(
      'when its Overview shows, '
      'then the reviewer, at work an hour within its last turn, reads warm 60 min.',
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ProjectState.chats),
          clock: drawingClock(ProjectState.drawnAt),
        );

        await showProject(tester, Projects.fieldNotebook.id);

        expect(inRow(treeRow('reviewer'), 'warm 60 min'), findsOneWidget);
      },
    );

    testWidgets('when its Overview shows, '
        'then Cadernos reads cold since 13:10.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ProjectState.chats),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      expect(inRow(treeRow('Cadernos'), 'cold since 13:10'), findsOneWidget);
    });
  });

  testWidgets("Given field_notebook's three chats and their teams at 14:31, "
      "Contagens at 168k on a model Claude's settings give no window, "
      'when its Overview shows, '
      "then Contagens's row reads 168k.", (tester) async {
    setDesktopDrawingSize(tester);
    final noWindow = ProjectState.contagens.copyWith(
      context: const AgentContext(tokens: 168000),
    );
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [
          for (final chat in ProjectState.chats)
            chat.id == noWindow.id ? noWindow : chat,
        ],
      ),
      clock: drawingClock(ProjectState.drawnAt),
    );

    await showProject(tester, Projects.fieldNotebook.id);

    expect(inRow(treeRow('Contagens'), '168k'), findsOneWidget);
  });

  group("Given field_notebook's three chats and their teams at 14:31, "
      'in the narrowest window the desktop takes,', () {
    testWidgets('when its Overview shows, '
        'then every row fits its width.', (tester) async {
      setWindowSize(tester, const Size(FormFactor.desktopFrom, 800));
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ProjectState.chats),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      expect(tester.takeException(), isNull);
    });

    testWidgets('when its Overview shows, '
        "then Contagens's row reads its name and its status only.", (
      tester,
    ) async {
      setWindowSize(tester, const Size(FormFactor.desktopFrom, 800));
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ProjectState.chats),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      final row = treeRow('Contagens');
      expect(inRow(row, 'Contagens · Claude'), findsOneWidget);
      expect(inRow(row, 'Round 3 of the review is up'), findsOneWidget);
      expect(inRow(row, 'done'), findsNothing);
      expect(inRow(row, '168k'), findsNothing);
      expect(inRow(row, 'warm 12 min, compacts in 2'), findsNothing);
    });

    testWidgets('when its Overview shows, '
        "then Contagens's name gives way to its status, cut short.", (
      tester,
    ) async {
      setWindowSize(tester, const Size(FormFactor.desktopFrom, 800));
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ProjectState.chats),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      expect(
        tester
            .renderObject<RenderParagraph>(
              inRow(treeRow('Contagens'), 'Contagens · Claude'),
            )
            .didExceedMaxLines,
        isTrue,
      );
    });
  });

  testWidgets(
    "Given field_notebook's three chats and their teams at 14:31, in a window 900 wide, "
    'when its Overview shows, '
    "then the cache goes first: Contagens's row reads done and 168k, and no cache.",
    (tester) async {
      setWindowSize(tester, const Size(900, 800));
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ProjectState.chats),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      final row = treeRow('Contagens');
      expect(inRow(row, 'done'), findsOneWidget);
      expect(inRow(row, '168k'), findsOneWidget);
      expect(inRow(row, 'warm 12 min, compacts in 2'), findsNothing);
    },
  );

  testWidgets(
    "Given field_notebook's three chats and their teams at 14:31, in a window 780 wide, "
    'when its Overview shows, '
    "then the context goes next: Contagens's row reads done, and no context.",
    (tester) async {
      setWindowSize(tester, const Size(780, 800));
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ProjectState.chats),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      final row = treeRow('Contagens');
      expect(inRow(row, 'done'), findsOneWidget);
      expect(inRow(row, '168k'), findsNothing);
    },
  );

  testWidgets(
    "Given field_notebook's three chats and their teams at 14:31, in a window 748 wide, "
    'when its Overview shows, '
    "then hc's word goes next, the context staying gone: Contagens's row reads neither done nor 168k.",
    (tester) async {
      setWindowSize(tester, const Size(748, 800));
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ProjectState.chats),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      final row = treeRow('Contagens');
      expect(inRow(row, 'Contagens · Claude'), findsOneWidget);
      expect(inRow(row, 'Round 3 of the review is up'), findsOneWidget);
      expect(inRow(row, 'done'), findsNothing);
      expect(inRow(row, '168k'), findsNothing);
    },
  );

  testWidgets(
    "Given field_notebook's three chats and their teams, Cadernos's implementer gone before it wrote anything, its row saying it had a terminal this window never saw, "
    'when its Overview shows, '
    "then the implementer's row reads ended.",
    (tester) async {
      final gone = TeamState.member(
        id: 64,
        name: 'implementer',
        of: ChatState.cadernos,
        kind: AgentKind.codex,
        seed: 'aauk',
      ).copyWith(hadTerminal: true);
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            for (final chat in ProjectState.chats)
              chat.id == gone.id ? gone : chat,
          ],
        ),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      final row = find.byWidgetPredicate(
        (widget) => widget is TreeRow && widget.chat.id == gone.id,
      );
      expect(inRow(row, 'ended'), findsOneWidget);
    },
  );

  testWidgets(
    "Given field_notebook's three chats, listed by the server oldest first, and their teams, "
    'when its Overview shows, '
    'then its tree lists the chats by activity, each with its members under it, the oldest first.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [...ProjectState.chats.reversed]),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      expect(treeNames(tester), [
        'Observações',
        'prototyper',
        'Contagens',
        'implementer',
        'reviewer',
        'Cadernos',
        'implementer',
      ]);
    },
  );

  group(
    "Given field_notebook's three chats and their teams at 14:31, its Overview open in Projects,",
    () {
      testWidgets(
        'when three minutes pass, past the compaction the server timed for 14:33, '
        'then Contagens reads warm 9 min, with no compaction due.',
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(
            tester,
            backend: FakeBackend(chats: ProjectState.chats),
            clock: drawingClock(ProjectState.drawnAt),
          );
          await showProject(tester, Projects.fieldNotebook.id);

          await tester.pump(const Duration(minutes: 3));

          expect(inRow(treeRow('Contagens'), 'warm 9 min'), findsOneWidget);
        },
      );

      testWidgets("when you click Contagens's implementer, "
          "then the implementer's chat opens.", (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ProjectState.chats),
          frame: FakeFrame(),
          clock: drawingClock(ProjectState.drawnAt),
        );
        await showProject(tester, Projects.fieldNotebook.id);

        await tester.tap(
          find.byWidgetPredicate(
            (widget) =>
                widget is TreeRow &&
                widget.chat.id == ProjectState.implementer.id,
          ),
        );
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();

        expect(find.byType(ProjectPageView), findsNothing);
        expect(
          find.descendant(
            of: find.byType(ChatArea),
            // Its box, by its name (L232).
            matching: find.text('Message implementer…'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when you click its + for New chat, '
          'then a new chat opens in field_notebook.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ProjectState.chats),
          clock: drawingClock(ProjectState.drawnAt),
        );
        await showProject(tester, Projects.fieldNotebook.id);

        await tester.tap(overviewPlus);
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();

        expect(
          find.widgetWithText(HeaderChip, 'field_notebook'),
          findsOneWidget,
        );
      });

      testWidgets('when the pointer rests on its + for New chat, '
          'then its tip says New chat, naming Ctrl+N.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ProjectState.chats),
          clock: drawingClock(ProjectState.drawnAt),
        );
        await showProject(tester, Projects.fieldNotebook.id);

        final pointer = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        addTearDown(pointer.removePointer);
        await pointer.addPointer(location: Offset.zero);
        await pointer.moveTo(tester.getCenter(overviewPlus));
        await settle(tester);

        expect(
          tipSays(
            find.descendant(
              of: overviewPlus,
              matching: find.byType(IconButtonGhost),
            ),
            'New chat',
            keys: 'Ctrl+N',
          ),
          findsOneWidget,
        );
      });

      testWidgets('when a new chat of field_notebook comes, '
          'then midway its row opens in at the top of the tree.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(chats: ProjectState.chats);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(ProjectState.drawnAt),
        );
        await showProject(tester, Projects.fieldNotebook.id);

        backend.chats = [
          Chat(
            id: const ChatId(70),
            name: 'Metas',
            project: Projects.fieldNotebook.name,
            projectId: Projects.fieldNotebook.id,
            palette: Projects.fieldNotebook.palette,
            folder: Projects.fieldNotebook.folder,
            agentId: 't70',
            latest: 'Starting on the goals screen.',
            latestAt: ProjectState.drawnAt,
            seed: 'a2mt',
          ),
          ...ProjectState.chats,
        ];
        await deliver(tester);
        await tester.pump(midMotion);
        final opening = treeRowShown(tester, 'Metas');
        await tester.pump(motionLimit);

        expect(treeNames(tester).first, 'Metas');
        expect(opening, inExclusiveRange(0, treeRowShown(tester, 'Metas')));
      });
    },
  );

  testWidgets(
    'Given field_notebook in /home/you/code/field_notebook, with three chats and four members, '
    'when its Overview shows, '
    'then its header reads 3 chats · 7 agents · ~/code/field_notebook.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ProjectState.chats,
          projects: [
            for (final project in Projects.all)
              project.id == Projects.fieldNotebook.id
                  ? const Project(
                      id: ProjectId(2),
                      name: 'field_notebook',
                      folder: '/home/you/code/field_notebook',
                      palette: ProjectPalette.green,
                    )
                  : project,
          ],
        ),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      expect(
        find.descendant(
          of: find.byType(ProjectPageView),
          matching: find.text(
            '3 chats · 7 agents · ~/code/field_notebook',
          ),
        ),
        findsOneWidget,
      );
    },
  );

  test('Given a folder in your home, '
      'when the Overview writes it, '
      'then your home reads ~.', () {
    final folder = homeShortened('/home/you/code/herdr');

    expect(folder, '~/code/herdr');
  });

  test('Given your home itself, '
      'when the Overview writes it, '
      'then it reads ~.', () {
    final folder = homeShortened('/home/you');

    expect(folder, '~');
  });

  test('Given a folder outside any home, '
      'when the Overview writes it, '
      'then it reads as it is.', () {
    final folder = homeShortened('/srv/homework/herdr');

    expect(folder, '/srv/homework/herdr');
  });

  test('Given a project with one chat of one agent, '
      'when its Overview counts them, '
      'then it says 1 chat · 1 agent.', () {
    final summary = overviewSummary(
      chats: 1,
      agents: 1,
      folder: '/home/you/code/herdr',
    );

    expect(summary, '1 chat · 1 agent · ~/code/herdr');
  });
}
