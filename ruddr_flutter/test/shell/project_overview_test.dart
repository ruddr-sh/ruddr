import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/routine.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart' show overviewArchivedFoot, overviewRowOf;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/overview.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/routines.dart' show letRoutines, overviewRoutine;
import '../support/thread_news.dart' show workAtLine;
import '../support/wire_fixtures.dart';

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
  group(
    'Given Contagens at 14:31, at rest since 14:05 on Opus 5.6 at max, its headline "Two units left" from before its last words, "Ready for you to look at.", '
    'and its team: implementer at work since 14:19 on GPT-6.2 Sol at xhigh, on S80 "The picker follows the pointer", '
    'and reviewer at rest since 11:31, on S79 "A unit has a name", which it reviews,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [
            ProjectState.contagens.copyWith(
              runsOn: const RunsOn('Opus 5.6', 'max'),
              headline: 'Two units left',
              turnOverAt: DateTime(2026, 11, 6, 14, 5),
            ),
            ProjectState.implementer.copyWith(
              runsOn: const RunsOn('GPT-6.2 Sol', 'xhigh'),
              unit: const ChatUnit('S80', 'The picker follows the pointer'),
              turnSince: DateTime(2026, 11, 6, 14, 19),
            ),
            ProjectState.reviewer.copyWith(
              state: AgentState.idle,
              word: 'done',
              runsOn: const RunsOn('Opus 5.6', 'high'),
              unit: const ChatUnit('S79', 'A unit has a name', reviews: true),
              turnOverAt: DateTime(2026, 11, 6, 11, 31),
            ),
          ],
        );
      });

      testWidgets(
        'when its Overview shows, '
        'then each row says its name, what it runs on, its state, what it is on and for how long, and no context nor cache.',
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(ProjectState.drawnAt),
          );

          await showProject(tester, Projects.fieldNotebook.id);

          expect(
            [
              for (final name in ['Contagens', 'implementer', 'reviewer'])
                rowTexts(tester, name),
            ],
            [
              [
                'Contagens',
                'Opus 5.6 · max',
                'done',
                'Two units left',
                '26 min',
              ],
              [
                'implementer',
                'GPT-6.2 Sol · xhigh',
                'working',
                'S80  The picker follows the pointer',
                '12 min',
              ],
              [
                'reviewer',
                'Opus 5.6 · high',
                'done',
                'S79  Reviews: A unit has a name',
                '3 h',
              ],
            ],
          );
        },
      );

      testWidgets('when three minutes pass as its Overview shows, '
          'then the implementer, at work, reads 15 min.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(ProjectState.drawnAt),
        );
        await showProject(tester, Projects.fieldNotebook.id);

        await tester.pump(const Duration(minutes: 3));

        expect(rowTexts(tester, 'implementer').last, '15 min');
      });

      testWidgets('when S80 lands as its Overview shows, '
          'then the implementer, with no unit in hand, reads its last words.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(ProjectState.drawnAt),
        );
        await showProject(tester, Projects.fieldNotebook.id);

        backend.chats = [
          for (final chat in backend.chats)
            chat.id == ProjectState.implementer.id
                ? chat.copyWith(unit: null, latest: 'S80 is in.')
                : chat,
        ];
        await deliver(tester);

        expect(rowTexts(tester, 'implementer')[3], 'S80 is in.');
      });

      testWidgets('when its Overview shows in a window 900 wide, '
          'then what each runs on goes first, for how long staying.', (
        tester,
      ) async {
        setWindowSize(tester, const Size(900, 800));
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(ProjectState.drawnAt),
        );

        await showProject(tester, Projects.fieldNotebook.id);

        expect(rowTexts(tester, 'implementer'), [
          'implementer',
          'working',
          'S80  The picker follows the pointer',
          '12 min',
        ]);
      });

      testWidgets('when its Overview shows in a window 780 wide, '
          'then for how long goes next, its state staying.', (tester) async {
        setWindowSize(tester, const Size(780, 800));
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(ProjectState.drawnAt),
        );

        await showProject(tester, Projects.fieldNotebook.id);

        expect(rowTexts(tester, 'implementer'), [
          'implementer',
          'working',
          'S80  The picker follows the pointer',
        ]);
      });

      testWidgets('when its Overview shows in the narrowest window, '
          'then each row is its name and what it is on.', (tester) async {
        setWindowSize(tester, const Size(FormFactor.desktopFrom, 800));
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(ProjectState.drawnAt),
        );

        await showProject(tester, Projects.fieldNotebook.id);

        expect(rowTexts(tester, 'implementer'), [
          'implementer',
          'S80  The picker follows the pointer',
        ]);
      });
    },
  );

  group(
    "Given Contagens's team of 26, and navigator out of Main's week until Saturday at 20:55, and app-reviewer, with one login alone, out of its limit until then, both on GPT-6.2 Sol at xhigh for 16 hours,",
    () {
      const waits = "Waits for Main's week · resumes Sat 20:56";
      const ranOut = "Codex's usage limit ran out · resumes Sat 20:55";
      late FakeBackend backend;

      setUp(() {
        backend = teamOf26();
      });

      testWidgets(
        'when its Overview shows in a window 1280 wide, '
        'then why each stopped and when it goes on stand whole, beside its model.',
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(ProjectState.drawnAt),
          );

          await showProject(tester, Projects.fieldNotebook.id);

          expect(
            [
              rowTexts(tester, 'navigator'),
              rowTexts(tester, 'app-reviewer'),
              isCut(tester, 'navigator', waits),
              isCut(tester, 'app-reviewer', ranOut),
            ],
            [
              ['navigator', 'GPT-6.2 Sol · xhigh', 'waits', waits, '16 h'],
              ['app-reviewer', 'GPT-6.2 Sol · xhigh', 'error', ranOut, '16 h'],
              false,
              false,
            ],
          );
        },
      );

      testWidgets(
        'when its Overview shows in a window 1100 wide, '
        'then why each stopped and when it goes on stand whole, beside its model.',
        (tester) async {
          setWindowSize(tester, const Size(1100, 800));
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(ProjectState.drawnAt),
          );

          await showProject(tester, Projects.fieldNotebook.id);

          expect(
            [
              rowTexts(tester, 'navigator'),
              rowTexts(tester, 'app-reviewer'),
              isCut(tester, 'navigator', waits),
              isCut(tester, 'app-reviewer', ranOut),
            ],
            [
              ['navigator', 'GPT-6.2 Sol · xhigh', 'waits', waits, '16 h'],
              ['app-reviewer', 'GPT-6.2 Sol · xhigh', 'error', ranOut, '16 h'],
              false,
              false,
            ],
          );
        },
      );

      testWidgets(
        'when its Overview shows in a window 1080 wide, '
        'then why each stopped and when it goes on stand whole, with no model beside them.',
        (tester) async {
          setWindowSize(tester, const Size(1080, 800));
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(ProjectState.drawnAt),
          );

          await showProject(tester, Projects.fieldNotebook.id);

          expect(
            [
              rowTexts(tester, 'navigator'),
              rowTexts(tester, 'app-reviewer'),
              isCut(tester, 'navigator', waits),
              isCut(tester, 'app-reviewer', ranOut),
            ],
            [
              ['navigator', 'waits', waits, '16 h'],
              ['app-reviewer', 'error', ranOut, '16 h'],
              false,
              false,
            ],
          );
        },
      );

      testWidgets(
        'when its Overview shows in a window 1060 wide, '
        'then why each stopped and when it goes on stand whole, with no model beside them.',
        (tester) async {
          setWindowSize(tester, const Size(1060, 800));
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(ProjectState.drawnAt),
          );

          await showProject(tester, Projects.fieldNotebook.id);

          expect(
            [
              rowTexts(tester, 'navigator'),
              rowTexts(tester, 'app-reviewer'),
              isCut(tester, 'navigator', waits),
              isCut(tester, 'app-reviewer', ranOut),
            ],
            [
              ['navigator', 'waits', waits, '16 h'],
              ['app-reviewer', 'error', ranOut, '16 h'],
              false,
              false,
            ],
          );
        },
      );

      testWidgets(
        'when its Overview shows in a window 1000 wide, '
        'then why each stopped and when it goes on stand whole, with no model beside them.',
        (tester) async {
          setWindowSize(tester, const Size(1000, 800));
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(ProjectState.drawnAt),
          );

          await showProject(tester, Projects.fieldNotebook.id);

          expect(
            [
              rowTexts(tester, 'navigator'),
              rowTexts(tester, 'app-reviewer'),
              isCut(tester, 'navigator', waits),
              isCut(tester, 'app-reviewer', ranOut),
            ],
            [
              ['navigator', 'waits', waits, '16 h'],
              ['app-reviewer', 'error', ranOut, '16 h'],
              false,
              false,
            ],
          );
        },
      );

      testWidgets('when its Overview shows, '
          "then navigator's words are all in one type, Main's name too.", (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(ProjectState.drawnAt),
        );

        await showProject(tester, Projects.fieldNotebook.id);

        expect(rowPieces(tester, 'navigator'), contains(waits));
      });
    },
  );

  testWidgets(
    'Given Contagens with no headline and no unit, its last words "Ready for you to look at.", '
    'when its Overview shows, '
    'then its row reads its last words.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ProjectState.chats),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      expect(
        rowTexts(tester, 'Contagens'),
        contains('Ready for you to look at.'),
      );
    },
  );

  testWidgets(
    "Given Contagens's reviewer on S79, out of Main's week since 09:31, which resets on Saturday at 20:55, "
    'when its Overview shows on Friday at 14:31, '
    'then its row says what it waits for and when it goes on, in place of S79, and that it has for 5 hours.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            ProjectState.contagens,
            ProjectState.implementer,
            ProjectState.reviewer.copyWith(
              state: AgentState.idle,
              word: 'error',
              runsOn: const RunsOn('Opus 5.6', 'high'),
              unit: const ChatUnit('S79', 'A unit has a name', reviews: true),
              turnSince: null,
              turnOverAt: DateTime(2026, 11, 6, 13, 31),
              interruption: Interruption(
                cause: InterruptionCause.usageLimit,
                since: DateTime(2026, 11, 6, 9, 31),
                window: UsageWindowKind.week,
                waitsFor: LimitWait.itsReset,
                waitsOn: 'Main',
                waitsWindow: UsageWindowKind.week,
                nextTryAt: DateTime(2026, 11, 7, 20, 56),
              ),
            ),
          ],
        ),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      expect(rowTexts(tester, 'reviewer'), [
        'reviewer',
        'Opus 5.6 · high',
        'waits',
        "Waits for Main's week · resumes Sat 20:56",
        '5 h',
      ]);
    },
  );

  testWidgets(
    "Given a Codex chat whose account's windows the machine can't read, hc's word for it error, as the server's row tells it: its usage limit ran out at 13:31, resets on Saturday at 20:55, and names nothing it waits for, "
    'when its Overview shows on Friday at 14:31, '
    'then its row says why it stopped and when it goes on, beside error, and for how long.',
    (tester) async {
      setDesktopDrawingSize(tester);
      final row =
          retryFixRow(
            kind: wire.AgentKind.codex,
            status: wire.AgentStatusView(
              state: wire.AgentState.error,
              word: 'error',
              since: DateTime(2026, 11, 6, 13, 31).toUtc(),
            ),
          ).copyWith(
            projectId: Projects.fieldNotebook.id.value,
            runsOn: wire.RunsOn(model: 'GPT-6.2 Sol', effort: 'xhigh'),
            lastTurnEndedAt: DateTime(2026, 11, 6, 9).toUtc(),
            turnOverAt: DateTime(2026, 11, 6, 13, 31).toUtc(),
            interruption: wire.Interruption(
              cause: wire.InterruptionCause.usageLimit,
              since: DateTime(2026, 11, 6, 13, 31).toUtc(),
              lastAt: DateTime(2026, 11, 6, 13, 31).toUtc(),
              attempt: 0,
              resetsAt: DateTime(2026, 11, 7, 20, 55).toUtc(),
              nextTryAt: DateTime(2026, 11, 7, 20, 56).toUtc(),
            ),
          );
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [chatOf(row, project: Projects.fieldNotebook)],
        ),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      expect(rowTexts(tester, 'Retry fix'), [
        'Retry fix',
        'GPT-6.2 Sol · xhigh',
        'error',
        "Codex's usage limit ran out · resumes Sat 20:56",
        '1 h',
      ]);
    },
  );

  testWidgets(
    'Given Contagens paused at 14:01, its last turn over at 11:31, '
    'and its team at 14:31: implementer waiting since 14:28 on an Allow? in the turn after one over at 09:31, '
    'and reviewer stopped on an error at 14:11, '
    'when its Overview shows, '
    'then each row says for how long it has been so: 30 min, 3 min and 20 min.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            ProjectState.contagens.copyWith(
              agentId: null,
              pausedAt: DateTime(2026, 11, 6, 14, 1),
              turnOverAt: DateTime(2026, 11, 6, 11, 31),
            ),
            ProjectState.implementer.copyWith(
              state: AgentState.idle,
              word: 'blocked',
              turnOverAt: DateTime(2026, 11, 6, 9, 31),
              approvals: [
                Approval(
                  id: 'picker-tests',
                  summary: 'flutter test test/picker_test.dart',
                  requestedAt: DateTime(2026, 11, 6, 14, 28),
                  tool: 'Bash',
                ),
              ],
            ),
            ProjectState.reviewer.copyWith(
              state: AgentState.stopped,
              stop: AgentStop.error,
              word: 'error',
              since: DateTime(2026, 11, 6, 14, 11),
              turnOverAt: DateTime(2026, 11, 6, 9, 31),
            ),
          ],
        ),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      expect(
        [
          for (final name in ['Contagens', 'implementer', 'reviewer'])
            (rowTexts(tester, name)[2], rowTexts(tester, name).last),
        ],
        [('paused', '30 min'), ('blocked', '3 min'), ('error', '20 min')],
      );
    },
  );

  testWidgets(
    'Given Contagens with no headline and no unit, its last words "Waiting on chat 7.", and chat 7, Cadernos, '
    'when its Overview shows, '
    'then its row names Cadernos, as its row in Chats does.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            ProjectState.contagens.copyWith(latest: 'Waiting on chat 7.'),
            ProjectState.implementer,
            ProjectState.reviewer,
            ProjectState.cadernos,
          ],
        ),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      expect(rowTexts(tester, 'Contagens'), contains('Waiting on @Cadernos.'));
    },
  );

  testWidgets(
    'Given a chat with no team named "The picker, its keys and its tip, once more from the start", '
    'when its Overview shows, '
    'then its one row says its name whole.',
    (tester) async {
      setDesktopDrawingSize(tester);
      final chat = ChatState.contagens.copyWith(
        name: 'The picker, its keys and its tip, once more from the start',
      );
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [chat]),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      expect(treeNames(tester), [chat.name]);
      expect(
        tester
            .renderObject<RenderParagraph>(inRow(treeRow(chat.name), chat.name))
            .didExceedMaxLines,
        isFalse,
      );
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

      testWidgets("when a line of Cadernos's agent comes, "
          "then Contagens's row builds nothing (A691).", (tester) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(chats: ProjectState.chats);
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: drawingClock(ProjectState.drawnAt),
        );
        await showProject(tester, Projects.fieldNotebook.id);

        final work = await workAtLine(
          tester,
          treeRow('Contagens'),
          backend,
          ProjectState.cadernos.id,
          'Runs the tests',
        );

        expect(
          (
            built: work.built,
            told: rowTexts(tester, 'Cadernos').contains('Runs the tests'),
          ),
          (built: 0, told: true),
        );
      });

      testWidgets("when a line of Contagens's agent comes, "
          "then its implementer's row builds nothing (A691).", (tester) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(chats: ProjectState.chats);
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: drawingClock(ProjectState.drawnAt),
        );
        await showProject(tester, Projects.fieldNotebook.id);

        final work = await workAtLine(
          tester,
          find.byWidgetPredicate(
            (widget) =>
                widget is TreeRow &&
                widget.chat.id == ProjectState.implementer.id,
          ),
          backend,
          ProjectState.contagens.id,
          'Runs the tests',
        );

        expect(work.built, 0);
      });

      testWidgets("and a routine of Contagens's, "
          "when a line of Cadernos's agent comes, "
          "then the routine's row builds nothing (A691).", (tester) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(
          chats: ProjectState.chats,
          routines: [
            Routine(
              id: const RoutineId(1),
              chat: ProjectState.contagens.id,
              name: 'The slow tests',
              instructions: 'Runs the slow tests.',
              runs: 'Every day at 02:00',
              nextAt: DateTime(2026, 11, 7, 2),
            ),
          ],
        );
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: drawingClock(ProjectState.drawnAt),
        );
        await showProject(tester, Projects.fieldNotebook.id);
        await letRoutines(tester);

        final work = await workAtLine(
          tester,
          overviewRoutine('The slow tests'),
          backend,
          ProjectState.cadernos.id,
          'Runs the tests',
        );

        expect(work.built, 0);
      });

      testWidgets('and Contagens archived, its Archived opened, '
          "when a line of Cadernos's agent comes, "
          "then Contagens's row there builds nothing (A691).", (tester) async {
        setDesktopDrawingSize(tester);
        final backend = FakeBackend(
          chats: [
            for (final chat in ProjectState.chats)
              chat.id == ProjectState.contagens.id
                  ? chat.copyWith(archivedAt: ProjectState.drawnAt)
                  : chat,
          ],
        );
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: drawingClock(ProjectState.drawnAt),
        );
        await showProject(tester, Projects.fieldNotebook.id);
        await tester.tap(overviewArchivedFoot);
        await settle(tester);

        final work = await workAtLine(
          tester,
          overviewRowOf('Contagens'),
          backend,
          ProjectState.cadernos.id,
          'Runs the tests',
        );

        expect(work.built, 0);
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
          matching: find.text('3 chats · 7 agents · ~/code/field_notebook'),
        ),
        findsOneWidget,
      );
    },
  );

  test('Given a folder in your home, '
      'when the Overview writes it, '
      'then your home reads ~.', () {
    final folder = homeShortened('/home/you/code/kestrel');

    expect(folder, '~/code/kestrel');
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
    final folder = homeShortened('/srv/homework/kestrel');

    expect(folder, '/srv/homework/kestrel');
  });

  test('Given a project with one chat of one agent, '
      'when its Overview counts them, '
      'then it says 1 chat · 1 agent.', () {
    final summary = overviewSummary(
      chats: 1,
      agents: 1,
      folder: '/home/you/code/kestrel',
    );

    expect(summary, '1 chat · 1 agent · ~/code/kestrel');
  });
}
