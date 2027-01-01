import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/decision_history_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/project_screen.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart' show openChatIdProvider;
import 'package:ruddr_flutter/src/shell/project_decisions.dart'
    show ProjectDecisions;
import 'package:ruddr_flutter/src/shell/project_work.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../phone/menus_test.dart' show chooseInSheet, openDecisionMenu;
import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/decision_fixtures.dart';
import '../support/files_fixtures.dart' show showFiles;
import '../support/fixtures.dart' show Projects;
import '../support/pages.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor;
import 'project_code_test.dart' show openCode, workName, workRow;
import 'reopen_view_test.dart' show clickReopen;
import 'review_code_test.dart' show lensHeads;

// Reopen hands over the rail's view as it stands (A255; shell.md, *One side
// panel*): the project open in Projects, the view of it the chat area
// shows, what its Code shows, and that view's panel with what it holds, a
// review given the window included, beside each chat's panel.

void main() {
  readsSemantics();

  group("Given kestrel's work, in a desktop window with another build installed,", () {
    late FakeBackend backend;
    late FakeInstall install;

    setUp(() {
      backend = CodeWork.backend();
      install = FakeInstall(build: 'b2');
    });

    /// Starts the app on kestrel's Overview, in a window running build b1.
    Future<void> startIt(WidgetTester tester) => startOnKestrel(
      tester,
      backend,
      frame: FakeFrame(),
      overrides: runningBuild('b1', install: install),
    );

    /// Clicks Reopen, and starts the app as it asked, on the same server.
    Future<void> reopenIt(WidgetTester tester) async {
      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );
    }

    testWidgets(
      "when Design pages' row is clicked in kestrel's Code, Reopen is clicked and the app it starts comes up, "
      "then kestrel's Code shows, Design pages' review given the window over it (A255).",
      (tester) async {
        await startIt(tester);
        await openCode(tester);
        await tester.tap(workName('Design pages'));
        await letPageSettle(tester);

        await reopenIt(tester);

        final container = containerOf(tester);
        final panel = container.read(sidePanelProvider);
        expect(
          (
            project: container.read(openPageProvider)?.$1.id,
            view: container.read(openPageProvider)?.$2,
            review: panel.code.review,
            expanded: panel.expanded,
            shown: theReview.evaluate().length,
          ),
          (
            project: Projects.kestrel.id,
            view: ProjectPage.code,
            review: ReviewPage.id,
            expanded: true,
            shown: 1,
          ),
        );
      },
    );

    testWidgets(
      "when Brief's Code door, its work's row and the panel's Expand are clicked, Reopen is clicked, the app it starts comes up, and the panel's Collapse is clicked, "
      'then Brief shows again, the review docked in its Code door beside it (A255).',
      (tester) async {
        await startIt(tester);
        await openCodeDoor(tester, CodeWork.brief.id);
        await tester.tap(workRow('Brief'));
        await letPageSettle(tester);
        await tester.tap(find.bySemanticsLabel('Expand'));
        await letPageSettle(tester);
        await reopenIt(tester);

        await tester.tap(find.bySemanticsLabel('Collapse'));
        await letPageSettle(tester);

        final container = containerOf(tester);
        final panel = container.read(sidePanelProvider);
        expect(
          (
            view: container.read(openPageProvider),
            owner: container.read(panelOwnerProvider),
            door: panel.code.of,
            review: panel.reviewPageShown,
            expanded: panel.expanded,
            shown: theReview.evaluate().length,
          ),
          (
            view: null,
            owner: CodeWork.brief.id,
            door: CodeWork.brief.id,
            review: CodeWork.briefReview,
            expanded: false,
            shown: 1,
          ),
        );
      },
    );

    testWidgets(
      "when kestrel's Code is switched to its Files, Reopen is clicked and the app it starts comes up, "
      "then kestrel's Code shows its Files (A255).",
      (tester) async {
        await startIt(tester);
        await openCode(tester);
        await showFiles(tester);

        await reopenIt(tester);

        final container = containerOf(tester);
        expect(
          (
            view: container.read(openPageProvider)?.$2,
            shows: container.read(codeShowsProvider(Projects.kestrel.id)),
          ),
          (view: ProjectPage.code, shows: CodeShows.files),
        );
      },
    );
  });

  group(
    "Given kestrel's work, its second commit landed since your review of Design pages' work, in a desktop window with another build installed,",
    () {
      late FakeBackend backend;
      late FakeInstall install;

      setUp(() {
        backend = CodeWork.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(
              seenHead: ReviewPage.first,
              since: [ReviewPage.second],
            ),
          ),
        );
        install = FakeInstall(build: 'b2');
      });

      testWidgets(
        "when Design pages' row is clicked in kestrel's Code, Since your review is clicked on its review's bar, Reopen is clicked and the app it starts comes up, "
        'then the code shows the changes the commit since touched, in both files (A255).',
        (tester) async {
          await startOnKestrel(
            tester,
            backend,
            frame: FakeFrame(),
            overrides: runningBuild('b1', install: install),
          );
          await openCode(tester);
          await tester.tap(workName('Design pages'));
          await letPageSettle(tester);
          await tester.tap(sinceLens);
          await letPageSettle(tester);

          final args = await clickReopen(tester, install);
          await startReopened(
            tester,
            args,
            backend: backend,
            frame: FakeFrame(),
            web: FakePageWeb(),
          );

          expect(lensHeads(tester), [
            '${ReviewPage.picker} 2 changes',
            '${ReviewPage.pickerTest} 1 change',
          ]);
        },
      );
    },
  );

  group(
    'Given the decisions of the card state, in a desktop window with another build installed,',
    () {
      late FakeBackend backend;
      late FakeInstall install;

      setUp(() {
        backend = DecisionsPage.backend();
        install = FakeInstall(build: 'b2');
      });

      /// Starts the app with Design pages open, in a window running build
      /// b1.
      Future<void> startIt(WidgetTester tester) => startWithPage(
        tester,
        backend,
        FakePageWeb(),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );

      /// Clicks Reopen, and starts the app as it asked, on the same server.
      Future<void> reopenIt(WidgetTester tester) async {
        final args = await clickReopen(tester, install);
        await startReopened(
          tester,
          args,
          backend: backend,
          frame: FakeFrame(),
          web: FakePageWeb(),
        );
      }

      testWidgets(
        "when P8's row is clicked in kestrel's Decisions, Reopen is clicked and the app it starts comes up, "
        "then kestrel's Decisions shows, P8 in its panel (A255).",
        (tester) async {
          await startIt(tester);
          await showProject(
            tester,
            Projects.kestrel.id,
            page: ProjectPage.decisions,
          );
          await tester.tap(
            find.descendant(
              of: find.byType(ProjectDecisions),
              matching: find.text('P8'),
            ),
          );
          await letPageSettle(tester);

          await reopenIt(tester);

          final container = containerOf(tester);
          expect(
            (
              project: container.read(openPageProvider)?.$1.id,
              view: container.read(openPageProvider)?.$2,
              shown: find.byType(ProjectDecisions).evaluate().length,
              decision: container.read(sidePanelProvider).decision,
            ),
            (
              project: Projects.kestrel.id,
              view: ProjectPage.decisions,
              shown: 1,
              decision: DecisionsPage.p8.id,
            ),
          );
        },
      );

      testWidgets(
        "when P8 is opened beside Design pages, kestrel's Decisions is opened in Projects, Reopen is clicked, the app it starts comes up, and Design pages is opened, "
        "then P8 stands in Design pages' panel again (A60).",
        (tester) async {
          await startIt(tester);
          openDecision(tester, DecisionsPage.p8.id);
          await letPageSettle(tester);
          await showProject(
            tester,
            Projects.kestrel.id,
            page: ProjectPage.decisions,
          );
          await reopenIt(tester);

          await showChat(tester, DecisionsPage.designPages.id);

          final panel = containerOf(tester).read(sidePanelProvider);
          expect(
            (open: panel.open, decision: panel.decision),
            (open: true, decision: DecisionsPage.p8.id),
          );
        },
      );

      testWidgets(
        "when kestrel is opened in Projects and Brief from its chats, Reopen is clicked and the app it starts comes up, "
        'then the rail stands in Projects on kestrel, Brief open (A255).',
        (tester) async {
          await startIt(tester);
          await showProject(tester, Projects.kestrel.id, page: null);
          await showChat(tester, DecisionsPage.brief.id);

          await reopenIt(tester);

          final container = containerOf(tester);
          expect(
            (
              rail: container.read(railProvider).view,
              project: container.read(openProjectProvider)?.id,
              chat: container.read(openChatIdProvider),
            ),
            (
              rail: RailView.projects,
              project: Projects.kestrel.id,
              chat: DecisionsPage.brief.id,
            ),
          );
        },
      );
    },
  );

  group(
    'Given the decisions of the card state, in a narrow desktop window with another build installed,',
    () {
      late FakeBackend backend;
      late FakeInstall install;

      setUp(() {
        backend = DecisionsPage.backend();
        install = FakeInstall(build: 'b2');
      });

      testWidgets(
        "when P8's row is clicked in kestrel's Decisions, Reopen is clicked and the app it starts comes up, "
        "then P8 shows on its own screen over kestrel's Decisions (A255).",
        (tester) async {
          setWindowSize(tester, const Size(590, 900));
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            onPhone: false,
            overrides: runningBuild('b1', install: install),
          );
          await readDecisions(tester);
          await showProject(
            tester,
            Projects.kestrel.id,
            page: ProjectPage.decisions,
          );
          await tester.tap(
            find.descendant(
              of: find.byType(ProjectDecisions),
              matching: find.text('P8'),
            ),
          );
          await letPageSettle(tester);

          final args = await clickReopen(tester, install);
          await startReopened(
            tester,
            args,
            backend: backend,
            frame: FakeFrame(),
            web: FakePageWeb(),
            onPhone: false,
          );

          // The screen under the decision is out of sight, as it was before
          // Reopen (PhonePage).
          expect(
            (
              under: [
                for (final each
                    in find
                        .byType(ProjectScreen, skipOffstage: false)
                        .evaluate())
                  (each.widget as ProjectScreen).page,
              ].join(', '),
              decision: [
                for (final each in find.byType(DecisionScreen).evaluate())
                  (each.widget as DecisionScreen).id,
              ].join(', '),
            ),
            (
              under: '${ProjectPage.decisions}',
              decision: '${DecisionsPage.p8.id}',
            ),
          );
        },
      );
    },
  );

  group(
    'Given the decisions of the card state, P8 patched to v2, in a narrow desktop window with another build installed,',
    () {
      late FakeBackend backend;
      late FakeInstall install;

      setUp(() {
        backend = DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(latestVersion: 2, seenVersion: 2),
          ),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
          versions: DecisionsPage.p8Versions,
        );
        install = FakeInstall(build: 'b2');
      });

      /// Starts the app in a window 590 wide, the phone's frame, running
      /// build b1, and opens P8 from kestrel's Decisions, on its own screen.
      Future<void> openP8(WidgetTester tester) async {
        setWindowSize(tester, const Size(590, 900));
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          onPhone: false,
          overrides: runningBuild('b1', install: install),
        );
        await readDecisions(tester);
        await showProject(
          tester,
          Projects.kestrel.id,
          page: ProjectPage.decisions,
        );
        await tester.tap(
          find.descendant(
            of: find.byType(ProjectDecisions),
            matching: find.text('P8'),
          ),
        );
        await letPageSettle(tester);
      }

      /// Clicks Reopen, and starts the app as it asked, on the same server,
      /// in the same window.
      Future<void> reopenIt(WidgetTester tester) async {
        final args = await clickReopen(tester, install);
        await startReopened(
          tester,
          args,
          backend: backend,
          frame: FakeFrame(),
          web: FakePageWeb(),
          onPhone: false,
        );
      }

      testWidgets(
        "when P8's row is clicked in kestrel's Decisions, History is chosen in its ⋮, Reopen is clicked and the app it starts comes up, "
        "then P8's history shows over P8 (A255).",
        (tester) async {
          await openP8(tester);
          await openDecisionMenu(tester);
          await chooseInSheet(tester, 'History');

          await reopenIt(tester);

          expect(
            (
              history: [
                for (final each
                    in find.byType(DecisionHistoryScreen).evaluate())
                  (each.widget as DecisionHistoryScreen).id,
              ].join(', '),
              // Out of sight under it.
              under: [
                for (final each
                    in find
                        .byType(DecisionScreen, skipOffstage: false)
                        .evaluate())
                  (each.widget as DecisionScreen).id,
              ].join(', '),
            ),
            (
              history: '${DecisionsPage.p8.id}',
              under: '${DecisionsPage.p8.id}',
            ),
          );
        },
      );

      testWidgets(
        "when P8's row is clicked in kestrel's Decisions, History is chosen in its ⋮, v1's Show is clicked, Reopen is clicked and the app it starts comes up, "
        "then v1 shows over P8's history (A255).",
        (tester) async {
          await openP8(tester);
          await openDecisionMenu(tester);
          await chooseInSheet(tester, 'History');
          await tester.tap(find.bySemanticsLabel('Show v1'));
          await letPageSettle(tester);

          await reopenIt(tester);

          expect(
            (
              version: [
                for (final each
                    in find.byType(DecisionVersionScreen).evaluate())
                  '${(each.widget as DecisionVersionScreen).id} '
                      'v${(each.widget as DecisionVersionScreen).version}',
              ].join(', '),
              // Out of sight under it.
              history: find
                  .byType(DecisionHistoryScreen, skipOffstage: false)
                  .evaluate()
                  .length,
            ),
            (version: '${DecisionsPage.p8.id} v1', history: 1),
          );
        },
      );
    },
  );
}
