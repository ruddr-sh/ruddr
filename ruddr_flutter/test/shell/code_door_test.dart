import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show CustomScrollView, Offset;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/files.dart' show FilesWorktree;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewGroup;
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/chat_models.dart'
    show chatModelsProvider;
import 'package:ruddr_flutter/src/shell/open_chat.dart' show openChatIdProvider;
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show BackButtonGhost;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListSection;
import 'package:ruddr_flutter/src/shell/files_state.dart'
    show filesWorktreesProvider;
import 'package:ruddr_flutter/src/widgets/chips.dart' show HeaderChip;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePane;
import 'package:ruddr_flutter/src/shell/project_work.dart' show CodeShows;
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/reopen.dart'
    show reopenArgs, startViewOf;
import 'package:ruddr_flutter/src/shell/side_panel.dart'
    show SidePanelView, WindowBody;

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/captures.dart' show desktopDrawing;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart' show Projects;
import '../support/keys.dart';
import '../support/list_find.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'chat_doors_test.dart' show doorRead;
import 'project_code_test.dart' show codeWork, workListed, workRow;
import 'window_keys_test.dart' show clickComposer;

// A Code door on each chat (A156; review.md, *Round 4*, Where a review
// opens): beside Pages, Decisions and Threads once the chat has work in its
// project's Code, counting its work that waits on you, with Ctrl+4; it
// opens the chat's work in the side panel as Code's Work lists it for this
// chat, a row opening its review there, ‹ back to the work, and its
// worktree's files; Expand gives the review the window in the project's
// Code. A review is never a page: its work's row opens it in the door, and
// one held as a page moves there; it lands in its chat's panel, its chat
// shown or not (A132). The review's list's button at its head's
// left shows the list or folds it, given the window too.

/// The chat's Code door.
Finder get codeDoor => doorTo(PanelKind.code);

/// The review's ‹, back to the chat's code, which lists its work.
Finder get backToWork => inReview(
  find.byWidgetPredicate(
    (widget) => widget is BackButtonGhost && widget.label == 'Back to Code',
  ),
);

/// Opens chat [chat]'s Code door, and waits out what that moves.
Future<void> openCodeDoor(WidgetTester tester, ChatId chat) async {
  await showChat(tester, chat);
  await tester.tap(codeDoor);
  await letPageSettle(tester);
}

/// The side panel's Files, in its Code door's switch, and what [finder]
/// finds in the panel.
Finder inPanel(Finder finder) =>
    find.descendant(of: find.byType(SidePanelView), matching: finder);
Finder get doorsFiles => inPanel(find.text('Files'));

/// Clicks the Code door's Files, and waits out what that moves.
Future<void> showDoorsFiles(WidgetTester tester) async {
  await tester.tap(doorsFiles);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given kestrel's work: Optimizer's waiting on you, Brief's to review, and app-implementer with none, kestrel's worktrees and their files, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );

      testWidgets('when Optimizer shows, '
          'then its Code door reads Code, 1 waits on you.', (tester) async {
        await startOnKestrel(tester, backend);

        await showChat(tester, CodeWork.optimizer.id);

        expect(doorRead(tester, PanelKind.code).label, 'Code, 1 waits on you');
      });

      testWidgets(
        'when Brief shows, '
        'then its Code door reads Code, nothing of its work waiting on you.',
        (tester) async {
          await startOnKestrel(tester, backend);

          await showChat(tester, CodeWork.brief.id);

          expect(doorRead(tester, PanelKind.code).label, 'Code');
        },
      );

      testWidgets('when app-implementer shows, '
          'then it has no Code door.', (tester) async {
        await startOnKestrel(tester, backend);

        await showChat(tester, CodeWork.implementer.id);

        expect(codeDoor, findsNothing);
      });

      testWidgets(
        "when app-implementer shows and its first change comes to kestrel's Work, "
        'then its Code door stands, reading Code, nothing of it waiting on you.',
        (tester) async {
          await startOnKestrel(tester, backend);
          await showChat(tester, CodeWork.implementer.id);

          backend.tellWork(Projects.kestrel.id, [
            ...CodeWork.rows,
            WorkRow(
              key: 'chat:${CodeWork.implementer.id.value}',
              kind: WorkKind.chat,
              chat: CodeWork.implementer.id,
              faces: [CodeWork.implementer.id],
              folders: const [
                WorkFolder(
                  name: 'kestrel',
                  branch: 'projects',
                  uncommitted: true,
                ),
              ],
              files: 1,
              added: 3,
              at: DateTime(2026, 11, 19, 15, 50),
              group: ReviewGroup.toReview,
            ),
          ]);
          await deliver(tester);
          await letPageSettle(tester);

          expect(doorRead(tester, PanelKind.code).label, 'Code');
        },
      );

      // Its agent's name cut short as the panel's room has it, before why
      // it waits, which always shows (A202).
      testWidgets("when Optimizer's Code door is clicked, "
          "then the side panel's Code lists Optimizer's work alone.", (
        tester,
      ) async {
        await startOnKestrel(tester, backend);

        await openCodeDoor(tester, CodeWork.optimizer.id);

        expect(workListed(tester), [
          'WAITING ON YOU 1',
          allOf(
            startsWith('Optimizer / '),
            endsWith(
              ' · asks you to check its work / kestrel-optimizer · measure-tokens / kestrel · not committed / 4 files · +219 −1 / 15:40',
            ),
          ),
        ]);
      });

      testWidgets("when Optimizer's Code door is clicked twice, "
          'then the side panel closes (A793).', (tester) async {
        await startOnKestrel(tester, backend);

        await openCodeDoor(tester, CodeWork.optimizer.id);
        await goThrough(tester, PanelKind.code);

        expect(find.byType(SidePanelView), findsNothing);
      });

      testWidgets(
        "when Optimizer's Code door and Files are clicked and then the door again, "
        'then the side panel closes (A793).',
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.optimizer.id);
          await showDoorsFiles(tester);

          await goThrough(tester, PanelKind.code);

          expect(find.byType(SidePanelView), findsNothing);
        },
      );

      testWidgets('when Brief shows and Ctrl 4 is pressed, '
          "then the side panel's Code lists Brief's work alone.", (
        tester,
      ) async {
        await startOnKestrel(tester, backend);
        await showChat(tester, CodeWork.brief.id);

        await pressKey(tester, LogicalKeyboardKey.digit4, ctrl: true);
        await letPageSettle(tester);

        expect(workListed(tester), [
          'TO REVIEW 1',
          'Brief / Claude / kestrel · not committed / 2 files · +14 −3 / 14:20',
        ]);
      });

      testWidgets(
        "when Optimizer's Code door and then Files are clicked, "
        "then the door's tree lists kestrel-optimizer's files, the worktree Optimizer works in.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.optimizer.id);

          await showDoorsFiles(tester);

          expect(filesRows(tester), ['ruddr_server']);
        },
      );

      testWidgets(
        "when Optimizer's Code door, Files, and the tree's way to socket_path.dart are clicked, "
        "then the door's code reads kestrel-optimizer's socket_path.dart.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.optimizer.id);
          await showDoorsFiles(tester);

          await openInTree(tester, ['ruddr_server', 'socket_path.dart']);

          expect(
            filesLineText('String hcSocketPath() => "/tmp/hc.sock";'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when kestrel's Code shows its Files, Optimizer's Code door shows its own, and kestrel's Code shows again, "
        "then kestrel's Files still read kestrel on projects, its main worktree.",
        (tester) async {
          await startOnKestrel(tester, backend);

          await showProject(
            tester,
            Projects.kestrel.id,
            page: ProjectPage.code,
          );
          await showFiles(tester);
          await openCodeDoor(tester, CodeWork.optimizer.id);
          await showDoorsFiles(tester);
          await showProject(
            tester,
            Projects.kestrel.id,
            page: ProjectPage.code,
          );
          await letPageSettle(tester);

          expect(
            tester.widget<HeaderChip>(worktreeChip).label,
            'kestrel · projects',
          );
        },
      );

      testWidgets(
        "when Brief's Code door and then its work's row are clicked, "
        "then the review of Brief's work stands in the door beside the chat, its ‹ back to the chat's Code.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.brief.id);

          await tester.tap(workRow('Brief'));
          await letPageSettle(tester);

          final panel = containerOf(tester).read(sidePanelProvider);
          expect(
            (
              kind: panel.kind,
              review: panel.code.review,
              expanded: panel.expanded,
              back: backToWork.evaluate().length,
            ),
            (
              kind: PanelKind.code,
              review: CodeWork.briefReview,
              expanded: false,
              back: 1,
            ),
          );
        },
      );

      testWidgets(
        "when Brief's Code door, its work's row and the review's ‹ are clicked, "
        "then the door lists Brief's work again, the review gone.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.brief.id);
          await tester.tap(workRow('Brief'));
          await letPageSettle(tester);

          await tester.tap(backToWork);
          await letPageSettle(tester);

          expect(
            (
              work: workListed(tester).join(' | '),
              review: theReview.evaluate().length,
            ),
            (
              work:
                  'TO REVIEW 1 | '
                  'Brief / Claude / kestrel · not committed / 2 files · +14 −3 / 14:20',
              review: 0,
            ),
          );
        },
      );

      testWidgets(
        "when Brief's Code door, its work's row and the panel's Expand are clicked, "
        "then the same review stands given the window in kestrel's Code.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.brief.id);
          await tester.tap(workRow('Brief'));
          await letPageSettle(tester);

          await tester.tap(find.bySemanticsLabel('Expand'));
          await letPageSettle(tester);

          final container = containerOf(tester);
          final panel = container.read(sidePanelProvider);
          expect(
            (
              view: container.read(openPageProvider)?.$2,
              review: panel.code.review,
              expanded: panel.expanded,
            ),
            (
              view: ProjectPage.code,
              review: CodeWork.briefReview,
              expanded: true,
            ),
          );
        },
      );

      testWidgets(
        "when Brief's Code door, its work's row, the panel's Expand and then its Collapse are clicked, "
        "then Brief shows again, the review docked in its Code door beside it.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.brief.id);
          await tester.tap(workRow('Brief'));
          await letPageSettle(tester);

          await tester.tap(find.bySemanticsLabel('Expand'));
          await letPageSettle(tester);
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
        "when Brief's Code door, its work's row, the panel's Expand, its ✕ and then its row in kestrel's Code are clicked, "
        'then the review stands given the window, its ‹ back to Code.',
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.brief.id);
          await tester.tap(workRow('Brief'));
          await letPageSettle(tester);

          await tester.tap(find.bySemanticsLabel('Expand'));
          await letPageSettle(tester);
          await tester.tap(find.bySemanticsLabel('Close the panel'));
          await letPageSettle(tester);
          await tester.tap(workRow('Brief'));
          await letPageSettle(tester);

          expect(
            (
              panel: tester.getRect(find.byType(SidePanelView)),
              back: find.bySemanticsLabel('Back to Code').evaluate().length,
            ),
            (panel: tester.getRect(find.byType(WindowBody)), back: 1),
          );
        },
      );

      testWidgets(
        "when Brief's Code door, its work's row, the panel's Expand and the review's ‹ twice are clicked, "
        "then Brief shows again, its door listing its work.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.brief.id);
          await tester.tap(workRow('Brief'));
          await letPageSettle(tester);

          await tester.tap(find.bySemanticsLabel('Expand'));
          await letPageSettle(tester);
          await tester.tap(backToWork);
          await letPageSettle(tester);
          await tester.tap(backToWork);
          await letPageSettle(tester);

          expect(
            (
              view: containerOf(tester).read(openPageProvider),
              work: workListed(tester).join(' | '),
            ),
            (
              view: null,
              work:
                  'TO REVIEW 1 | '
                  'Brief / Claude / kestrel · not committed / 2 files · +14 −3 / 14:20',
            ),
          );
        },
      );

      testWidgets(
        "when Optimizer's Code door, Files, the tree's way to socket_path.dart and the panel's Expand are clicked, "
        "then kestrel's Code reads kestrel-optimizer's socket_path.dart given the window, its picker on kestrel-optimizer.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.optimizer.id);
          await showDoorsFiles(tester);
          await openInTree(tester, ['ruddr_server', 'socket_path.dart']);

          await tester.tap(find.bySemanticsLabel('Expand'));
          await letPageSettle(tester);

          expect(
            (
              view: containerOf(tester).read(openPageProvider)?.$2,
              picker: tester.widget<HeaderChip>(worktreeChip).label,
              line: filesLineText(
                'String hcSocketPath() => "/tmp/hc.sock";',
              ).evaluate().length,
            ),
            (
              view: ProjectPage.code,
              picker: 'kestrel-optimizer · measure-tokens',
              line: 1,
            ),
          );
        },
      );

      testWidgets(
        "when Brief's Code door and then its panel's Expand are clicked, "
        "then kestrel's Code shows its Work given the window.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.brief.id);

          await tester.tap(find.bySemanticsLabel('Expand'));
          await letPageSettle(tester);

          expect(
            (
              view: containerOf(tester).read(openPageProvider)?.$2,
              work: workListed(tester).first,
            ),
            (view: ProjectPage.code, work: 'WAITING ON YOU 1'),
          );
        },
      );
    },
  );

  // A chat's review lands in its own panel, its chat shown or not (A132,
  // round 4's rule 1), from its Code door's row as from Code's. The
  // server's answer is held inside the tester's zone, where it can come
  // while the test runs.
  group(
    "Given kestrel's work: Optimizer's waiting on you, Brief's to review, and app-implementer with none, and a server slow to open Brief's review, on the desktop,",
    () {
      testWidgets(
        "when Brief's Code door and its work's row are clicked, Optimizer shown as the review is on its way, and the server opens it, "
        "then Optimizer's panel stays closed.",
        (tester) async {
          final opens = Completer<void>();
          addTearDown(() => opens.isCompleted ? null : opens.complete());
          final backend = CodeWork.backend()..reviewOpensWait.add(opens.future);
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.brief.id);
          await tester.tap(workRow('Brief'));
          await tester.pump();

          await showChat(tester, CodeWork.optimizer.id);
          opens.complete();
          await letPageSettle(tester);

          expect(containerOf(tester).read(sidePanelProvider).open, isFalse);
        },
      );

      testWidgets(
        "when Brief's Code door and its work's row are clicked, Optimizer shown as the review is on its way, the server opens it, and Brief shown again, "
        "then the review of Brief's work stands beside it.",
        (tester) async {
          final opens = Completer<void>();
          addTearDown(() => opens.isCompleted ? null : opens.complete());
          final backend = CodeWork.backend()..reviewOpensWait.add(opens.future);
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.brief.id);
          await tester.tap(workRow('Brief'));
          await tester.pump();

          await showChat(tester, CodeWork.optimizer.id);
          opens.complete();
          await letPageSettle(tester);
          await showChat(tester, CodeWork.brief.id);
          await letPageSettle(tester);

          expect(theReview, findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's work and its worktrees, whose first read fails, on the desktop, "
    "when Optimizer's Code door and Files are clicked, and the failure's words clicked to try again, "
    "then the door's tree lists kestrel-optimizer's files.",
    (tester) async {
      var reads = 0;
      await startOnKestrel(
        tester,
        CodeWork.backend(files: CodeFiles.files),
        overrides: [
          filesWorktreesProvider(Projects.kestrel.id).overrideWith((ref) async {
            if (reads++ == 0) throw StateError('No worktrees');
            return CodeFiles.worktrees;
          }),
        ],
      );
      await openCodeDoor(tester, CodeWork.optimizer.id);

      await showDoorsFiles(tester);
      await tester.tap(find.text("Couldn't read kestrel's files"));
      await letPageSettle(tester);

      expect(filesRows(tester), ['ruddr_server']);
    },
  );

  testWidgets(
    "Given kestrel's work and its worktrees, read only once let through, on the desktop, "
    "when Optimizer's Code door, Files and the panel's Expand are clicked, and then the worktrees are read, "
    "then kestrel's Code lists kestrel-optimizer's tree given the window, its picker on kestrel-optimizer.",
    (tester) async {
      final worktrees = Completer<List<FilesWorktree>>();
      await startOnKestrel(
        tester,
        CodeWork.backend(files: CodeFiles.files),
        overrides: [
          filesWorktreesProvider(
            Projects.kestrel.id,
          ).overrideWith((ref) => worktrees.future),
        ],
      );
      await openCodeDoor(tester, CodeWork.optimizer.id);

      await showDoorsFiles(tester);
      await tester.tap(find.bySemanticsLabel('Expand'));
      await letPageSettle(tester);
      worktrees.complete(CodeFiles.worktrees);
      await letPageSettle(tester);

      expect(
        (
          view: containerOf(tester).read(openPageProvider)?.$2,
          picker: tester.widget<HeaderChip>(worktreeChip).label,
          tree: filesRows(tester).join(' / '),
        ),
        (
          view: ProjectPage.code,
          picker: 'kestrel-optimizer · measure-tokens',
          tree: 'ruddr_server',
        ),
      );
    },
  );

  testWidgets(
    "Given a window of before A156 that handed over Design pages' review open as a page in its panel, "
    'when the window starts, '
    "then the review stands in Design pages' Code door, and no page in its place.",
    (tester) async {
      tester.view
        ..physicalSize = desktopDrawing
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await pumpApp(
        tester,
        backend: CodeWork.backend(),
        clock: drawingClock(CodeWork.now),
        overrides: [
          pageWebProvider.overrideWithValue(FakePageWeb()),
          ...startedWith([
            '--chat=${CodeWork.designPages.id.value}',
            '--panel=pages',
            '--page=${ReviewPage.id.value}',
          ]),
        ],
      );
      await letPageSettle(tester);

      final panel = containerOf(tester).read(sidePanelProvider);
      expect(
        (
          kind: panel.kind,
          review: panel.code.review,
          page: panel.agentPage,
          pane: find.byType(PagePane).evaluate().length,
        ),
        (kind: PanelKind.code, review: ReviewPage.id, page: null, pane: 0),
      );
    },
  );

  test(
    "Given Design pages' review open as a page in its panel, its row not told yet, and a server slow to list the pages, "
    "when Design pages' model tells its row, "
    "then the review stands in Design pages' Code door, and no page in its place.",
    () async {
      final backend = ReviewPage.backend()
        ..agentPages = []
        ..pagesHeld = Completer<void>().future;
      final window = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      window
        ..listen(chatModelsProvider, (_, _) {})
        ..listen(sidePanelProvider, (_, _) {});
      window.read(openChatIdProvider.notifier).open(ReviewPage.chat.id);
      await pumpEventQueue();
      window.read(sidePanelProvider.notifier).bringPage(ReviewPage.id);
      await pumpEventQueue();

      backend.agentPages = [ReviewPage.row];
      await pumpEventQueue();

      final panel = window.read(sidePanelProvider);
      expect(
        (kind: panel.kind, review: panel.code.review, page: panel.agentPage),
        (kind: PanelKind.code, review: ReviewPage.id, page: null),
      );
    },
  );

  test(
    "Given a chat's panel on its Code door on Files, holding the review of its work, your note n1 open beside it, "
    'when Reopen hands it over to the window it starts, '
    "then that window's panel holds the same door.",
    () {
      const panel = SidePanel(
        kind: PanelKind.code,
        code: CodeHeld(
          of: ChatId(9),
          shows: CodeShows.files,
          review: PageId(42),
          reviewShows: PageNoteShows('n1'),
          reviewThreads: true,
        ),
      );

      final started = startViewOf(
        reopenArgs(chat: const ChatId(9), panel: panel),
      ).panels.values.singleOrNull;

      expect(
        (kind: started?.kind, code: started?.code),
        (kind: PanelKind.code, code: panel.code),
      );
    },
  );

  group(
    "Given the picker's review given the window, its list beside its code,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets('when it opens, '
          'then the list stands beside the code, as tall as it.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        final list = tester.getRect(reviewList);
        final code = tester.getRect(reviewCode);
        expect(
          (beside: list.right <= code.left, foot: list.bottom == code.bottom),
          (beside: true, foot: true),
        );
      });

      testWidgets(
        "when the list's button is clicked, "
        'then midway the list is folding toward its button, the code widening.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          final before = tester.getRect(reviewCode).left;

          await tester.tap(listButton);
          await tester.pump();
          await tester.pump(midMotion);

          expect(
            tester.getRect(reviewCode).left,
            inExclusiveRange(tester.getRect(theReview).left, before),
          );
        },
      );

      testWidgets(
        "when the list's button is clicked, "
        "then within motion.md's limit the list is gone, the code from the review's left.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(listButton);
          final moved = await settle(tester);

          expect(
            (
              list: reviewList.evaluate().length,
              left:
                  tester.getRect(reviewCode).left ==
                  tester.getRect(theReview).left,
              inTime: moved <= motionLimit,
            ),
            (list: 0, left: true, inTime: true),
          );
        },
      );

      testWidgets("when the list's button is clicked twice, "
          'then the list stands beside the code again.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(listButton);
        await letPageSettle(tester);
        await tester.tap(listButton);
        await letPageSettle(tester);

        expect(
          tester.getRect(reviewList).right <= tester.getRect(reviewCode).left,
          isTrue,
        );
      });
    },
  );

  testWidgets(
    "Given the picker's review given the window, its list beside its code, and reduced motion, "
    "when the list's button is clicked, "
    'then the next frame shows the code alone, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);

      await tester.tap(listButton);
      await tester.pump();
      await tester.pump();

      expect(
        (list: reviewList.evaluate().length, moving: moving(tester)),
        (list: 0, moving: false),
      );
    },
  );

  group(
    "Given Design pages' work in kestrel, its own in kestrel-pages, its team's and its review of PR #77, Picker keeps its place, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          work: [
            CodeWork.designPagesWork,
            CodeWork.teamWork,
            CodeWork.designPagesPull,
          ],
        ),
      );

      testWidgets(
        'when its Code door opens, '
        'then its Find stands first, over To review and its three rows (doors/p1 A).',
        (tester) async {
          await startOnKestrel(tester, backend);

          await openCodeDoor(tester, CodeWork.designPages.id);

          expect(
            (
              listed: workListed(tester).first,
              above:
                  tester.getRect(findIn(inPanel(codeWork))).bottom <=
                  tester
                      .getRect(
                        find.descendant(
                          of: inPanel(codeWork),
                          matching: find.byType(ListSection),
                        ),
                      )
                      .top,
            ),
            (listed: 'TO REVIEW 3', above: true),
          );
        },
      );

      testWidgets(
        "when Picker keeps its place is typed in its Code door's Find, "
        "then its work holds the PR's row alone, under To review (doors/p1 A).",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.designPages.id);

          await typeInFind(tester, inPanel(codeWork), 'Picker keeps its place');

          expect(workListed(tester), [
            'TO REVIEW 1',
            'Picker keeps its place / rocket-sled · picker / 5 files · +60 −8 / 15:10',
          ]);
        },
      );

      testWidgets(
        "when kestrel-pages, its own work's folder, is typed in its Code door's Find, "
        'then its work holds its own row alone, under To review (doors/p1 A).',
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.designPages.id);

          await typeInFind(tester, inPanel(codeWork), 'kestrel-pages');

          expect(workListed(tester), [
            'TO REVIEW 1',
            'Design pages / Claude / kestrel-pages · pages / 3 files · +40 −2 / 15:30',
          ]);
        },
      );

      testWidgets(
        "when Picker keeps its place is typed in its Code door's Find, "
        'then its Find says 1 found.',
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCodeDoor(tester, CodeWork.designPages.id);

          await typeInFind(tester, inPanel(codeWork), 'Picker keeps its place');

          expect(foundSaid(tester, inPanel(codeWork)), '1 found');
        },
      );
    },
  );

  group(
    "Given Optimizer's work in kestrel, 24 PRs to review, its Code door open on the desktop, scrolled down past its Find,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CodeWork.backend(work: ManyWork.toReview(24)));

      testWidgets(
        "when Ctrl+F is pressed, the chat's composer clicked before it opened, "
        'then its Find takes the keys, as Ctrl+F finds in the list showing (doors/p1 A).',
        (tester) async {
          await startOnKestrel(tester, backend);
          await showChat(tester, CodeWork.optimizer.id);
          await clickComposer(tester);
          await openCodeDoor(tester, CodeWork.optimizer.id);
          await scrollWork(tester, const Offset(0, -1600));

          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await settle(tester);

          expect(findHasKeys(tester, inPanel(codeWork)), isTrue);
        },
      );

      testWidgets(
        "when Ctrl+F is pressed, the chat's composer clicked before it opened, "
        'then its Find scrolls back into sight.',
        (tester) async {
          await startOnKestrel(tester, backend);
          await showChat(tester, CodeWork.optimizer.id);
          await clickComposer(tester);
          await openCodeDoor(tester, CodeWork.optimizer.id);
          await scrollWork(tester, const Offset(0, -1600));

          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await settle(tester);

          expect(findIn(inPanel(codeWork)).hitTestable(), findsOneWidget);
        },
      );
    },
  );
}

/// Drags the side panel's Code Work by [by], and lets it come to rest.
Future<void> scrollWork(WidgetTester tester, Offset by) async {
  await tester.drag(
    find.descendant(
      of: inPanel(codeWork),
      matching: find.byType(CustomScrollView),
    ),
    by,
  );
  await settle(tester);
}
