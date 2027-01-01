import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart'
    show DecisionBlock, DecisionView;
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/model/thread.dart'
    show AgentMessage, DecisionCard;
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueClosedBy;
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../support/app.dart';
import '../phone/phone_line_test.dart' show withALinkInP13;
import '../support/calls.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_find.dart' show openChatFind;
import '../support/code_cursor.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show inPanel;
import '../support/decisions_view.dart';
import '../support/fixtures.dart';
import '../support/files_fixtures.dart' show CodeFiles, filesCode;
import '../support/focus.dart' show inRowsCard, restOnRow;
import '../support/handed_view.dart';
import '../support/issues.dart';
import '../support/keys.dart' show findTip;
import '../support/named_files.dart';
import '../support/nested_code.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/phone_decision.dart' show tapAndSettle;
import '../support/reviews.dart' show startWithReview;
import '../support/routines.dart';
import '../support/routines_fixtures.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/threads.dart' show iconNamed;
import '../support/way_back.dart';
import '../support/work_fixtures.dart';
import 'call_notifications_test.dart' show callIn, screenCheck;
import 'code_blame_test.dart' show a152Of;
import 'code_door_test.dart' show openCodeDoor;
import 'decision_origin_test.dart'
    show p8ThenP10, pickP8FromDecisions, showDesignPages;
import 'decision_passing_test.dart' show answerWith, p8A, p10A;
import 'files_cursor_test.dart' show showNestedFile;
import 'new_page_test.dart' show pressCtrlT;
import 'project_code_test.dart' show heldOnce, openCode, workName, workRow;
import 'up_one_level_test.dart'
    show
        decisionBack,
        openFromItsCard,
        openP8FromItsCard,
        openThePageFromItsCard;

// Every way to open something on the desktop, a test each, and where Escape
// takes you from it, pressed until it changes nothing (navigation.md, *One
// history holds where you came from*; A520). The phone's are in
// test/phone/way_back_test.dart.

/// Opens the history of the decision beside the chat, and leaves it by
/// Escape, waiting out what each moves.
Future<void> lookAtItsHistory(WidgetTester tester) async {
  await tester.tap(inPanel(findTip('History')));
  await letPageSettle(tester);
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await letPageSettle(tester);
}

void main() {
  testWidgets("Given P8's card in Design pages' chat, "
      'when its Open decision is clicked and Escape pressed to the end, '
      'then you go back to the chat.', (tester) async {
    await startWithPage(
      tester,
      KestrelPages.backend(lines: [DecisionsPage.p8Card]),
      FakePageWeb(),
    );
    await openP8FromItsCard(tester);

    final way = await escapeToTheEnd(tester);

    expect(way, ['P8 beside Design pages', 'Design pages']);
  });

  testWidgets("Given Design pages' Decisions listed beside its chat, "
      'when P8 is picked there and Escape pressed to the end, '
      'then you go back to the list, then the chat.', (tester) async {
    await startWithPage(tester, KestrelPages.backend(), FakePageWeb());
    await pickP8FromDecisions(tester);

    final way = await escapeToTheEnd(tester);

    expect(way, [
      'P8 beside Design pages',
      "Design pages' Decisions beside Design pages",
      'Design pages',
    ]);
  });

  testWidgets("Given Design pages' Decisions listed beside P8's card, "
      "when the card's Open decision is clicked and Escape pressed to the end, "
      'then you go back to the chat, past the list.', (tester) async {
    await startWithPage(
      tester,
      KestrelPages.backend(lines: [DecisionsPage.p8Card]),
      FakePageWeb(),
    );
    await goThrough(tester, PanelKind.decisions);
    await openP8FromItsCard(tester);

    final way = await escapeToTheEnd(tester);

    expect(way, ['P8 beside Design pages', 'Design pages']);
  });

  testWidgets("Given kestrel's Decisions, "
      'when P8 is picked there and Escape pressed to the end, '
      'then you go back to the view.', (tester) async {
    await showDecisionsView(
      tester,
      DecisionsPage.backend(),
      Projects.kestrel.id,
    );
    await tester.tap(inView(find.text('P8')));
    await letPageSettle(tester);

    final way = await escapeToTheEnd(tester);

    expect(way, ["P8 beside kestrel's Decisions", "kestrel's Decisions"]);
  });

  testWidgets("Given Search's chat behind another app, "
      "when the notification of Observações's check is clicked and Escape pressed to the end, "
      "then you go back to the check's own chat.", (tester) async {
    final backend = callsBackend();
    final notifications = FakeNotifications();
    await startOnSearch(
      tester,
      backend,
      frame: FakeFrame(focused: false),
      notifications: notifications,
    );
    await callIn(tester, backend, screenCheck);
    notifications.open(screenCheck);
    await letPageSettle(tester);

    final way = await escapeToTheEnd(tester);

    expect(way, ['C1 beside Observações', 'Observações']);
  });

  testWidgets(
    "Given Triage's chat, and P8 on the card beside Design pages' row, "
    'when P8 is clicked there and Escape pressed to the end, '
    "then you go back to P8's own chat.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(decisions: [DecisionsPage.p8]),
      );
      await readDecisions(tester);
      await showChat(tester, ChatState.triage.id);
      await restOnRow(tester, 'Design pages');
      await tester.tap(inRowsCard(find.text(DecisionsPage.p8Question)));
      await letPageSettle(tester);

      final way = await escapeToTheEnd(tester);

      expect(way, ['P8 beside Design pages', 'Design pages']);
    },
  );

  testWidgets(
    'Given Sync v2, its state open under its header, Batch uploads waiting on your batch size, '
    'when the wait is clicked and Escape pressed to the end, '
    'then you go back to the chat.',
    (tester) async {
      await showStatePage(
        tester,
        StatePage.backend(chats: StatePage.alone),
        StatePage.syncV2.id,
      );
      await openState(tester);
      await tester.tap(
        inState(
          find.textContaining('500 or 1000 per batch?', findRichText: true),
        ),
      );
      await letPageSettle(tester);

      final way = await escapeToTheEnd(tester);

      expect(way, ['P1 beside Sync v2', 'Sync v2']);
    },
  );

  testWidgets(
    "Given kestrel's Decisions, P9 there a question of Design pages' page, "
    'when P9 is picked and Escape pressed to the end, '
    "then you go back to the page's threads, the page, then the view.",
    (tester) async {
      await startWithPage(tester, KestrelPages.backend(), FakePageWeb());
      await showProject(
        tester,
        Projects.kestrel.id,
        page: ProjectPage.decisions,
      );
      await tester.tap(inView(find.text(PagesPage.p9Question)));
      await letPageSettle(tester);

      final way = await escapeToTheEnd(tester);

      expect(way, [
        "P9 on Decisions page beside kestrel's Decisions",
        "Decisions page's threads beside kestrel's Decisions",
        "Decisions page beside kestrel's Decisions",
        "kestrel's Decisions",
      ]);
    },
  );

  testWidgets("Given Design pages' Pages listed beside its chat, "
      'when Where things stand is picked there and Escape pressed to the end, '
      'then you go back to the list, then the chat.', (tester) async {
    await startWithPage(tester, KestrelPages.backend(), FakePageWeb());
    await openPages(tester);
    await tester.tap(
      find.descendant(
        of: pagesList,
        matching: find.textContaining('Where things stand · '),
      ),
    );
    await letPageSettle(tester);

    final way = await escapeToTheEnd(tester);

    expect(way, [
      'Where things stand beside Design pages',
      "Design pages' Pages beside Design pages",
      'Design pages',
    ]);
  });

  testWidgets(
    "Given the decisions page's card in Design pages' chat, P9 waiting on you on it, "
    'when its Open page is clicked and Escape pressed to the end, '
    "then you go back to the page's threads, the page, then the chat.",
    (tester) async {
      await startWithPage(tester, KestrelPages.backend(), FakePageWeb());
      await openThePageFromItsCard(tester);

      final way = await escapeToTheEnd(tester);

      expect(way, [
        'P9 on Decisions page beside Design pages',
        "Decisions page's threads beside Design pages",
        'Decisions page beside Design pages',
        'Design pages',
      ]);
    },
  );

  testWidgets(
    "Given Triage's chat, and P9, a question on Design pages' page, on the card beside its row, "
    'when P9 is clicked there and Escape pressed to the end, '
    "then you go back to the page's threads, the page, then its chat.",
    (tester) async {
      await startWithPage(
        tester,
        KestrelPages.backend(
          p9: PagesPage.p9.copyWith(openedAt: DateTime(2026, 11, 6, 14, 40)),
        ),
        FakePageWeb(),
      );
      await showChat(tester, ChatState.triage.id);
      await restOnRow(tester, 'Design pages');
      await tester.tap(inRowsCard(find.text(PagesPage.p9Question)));
      await letPageSettle(tester);

      final way = await escapeToTheEnd(tester);

      expect(way, [
        'P9 on Decisions page beside Design pages',
        "Decisions page's threads beside Design pages",
        'Decisions page beside Design pages',
        'Design pages',
      ]);
    },
  );

  testWidgets("Given kestrel's Pages, "
      'when Where things stand is picked there and Escape pressed to the end, '
      'then you go back to the view.', (tester) async {
    await startWithPage(tester, KestrelPages.backend(), FakePageWeb());
    await showProject(tester, Projects.kestrel.id, page: ProjectPage.pages);
    await letPageSettle(tester);
    await tester.tap(
      find.descendant(
        of: pagesList,
        matching: find.textContaining('Where things stand · '),
      ),
    );
    await letPageSettle(tester);

    final way = await escapeToTheEnd(tester);

    expect(way, [
      "Where things stand beside kestrel's Pages",
      "kestrel's Pages",
    ]);
  });

  testWidgets("Given a link in Design pages' chat, "
      'when it is opened and Escape pressed to the end, '
      'then you go back to the chat.', (tester) async {
    await startWithPage(tester, KestrelPages.backend(), siteWeb());
    await openLink(tester, Uri.parse('https://example.com/a'));

    final way = await escapeToTheEnd(tester);

    expect(way, ['https://example.com/a beside Design pages', 'Design pages']);
  });

  testWidgets("Given kestrel's Code, "
      "when Design pages' work is clicked and Escape pressed to the end, "
      'then its review docks beside Code first, then you go back to Code.', (
    tester,
  ) async {
    await startOnKestrel(tester, CodeWork.backend());
    await openCode(tester);
    await tester.tap(workName('Design pages'));
    await letPageSettle(tester);

    final way = await escapeToTheEnd(tester);

    expect(way, [
      "a review, given the window, over kestrel's Code",
      "a review beside kestrel's Code",
      "kestrel's Code",
    ]);
  });

  testWidgets("Given Design pages' Code listed beside its chat, "
      'when its work is clicked there and Escape pressed to the end, '
      'then you go back to the list, then the chat.', (tester) async {
    await startOnKestrel(tester, CodeWork.backend());
    await openCodeDoor(tester, CodeWork.designPages.id);
    await tester.tap(workName('Design pages'));
    await letPageSettle(tester);

    final way = await escapeToTheEnd(tester);

    expect(way, [
      'a review beside Design pages',
      "Design pages' Code beside Design pages",
      'Design pages',
    ]);
  });

  testWidgets("Given harbor's PRs, "
      "when #5602's review is opened from its row and Escape pressed to the end, "
      'then you go back to the lane (A659).', (tester) async {
    await startOnHarbor(tester, HarborAsk.backend());
    await openPullFromRow(tester, 5602);
    await letPageSettle(tester);

    final way = await escapeToTheEnd(tester);

    expect(way, ["a review beside harbor's PRs", "harbor's PRs"]);
  });

  testWidgets(
    "Given an answer of Design pages' that names socket_path.dart and gateway.dart, "
    'when the one is clicked, then the other, and Escape pressed to the end, '
    'then you go back to socket_path.dart, then the chat.',
    (tester) async {
      await startOnKestrel(
        tester,
        NamedFilesPage.backend(),
        frame: FakeFrame(),
      );
      await showChat(tester, NamedFilesPage.chat);
      await letPageSettle(tester);
      await clickFileChip(tester, 'socket_path.dart:9');
      await letPageSettle(tester);
      await clickFileChip(tester, 'gateway.dart');
      await letPageSettle(tester);

      final way = await escapeToTheEnd(tester);

      expect(way, [
        'gateway.dart beside Design pages',
        'socket_path.dart beside Design pages',
        'Design pages',
      ]);
    },
  );

  testWidgets(
    "Given socket_path.dart and then gateway.dart open beside Design pages, each from an answer that names it, the chat's Find over them, "
    'when gateway.dart is clicked again and Escape pressed to the end, '
    'then you go back to socket_path.dart, then the chat.',
    (tester) async {
      await startOnKestrel(
        tester,
        NamedFilesPage.backend(),
        frame: FakeFrame(),
      );
      await showChat(tester, NamedFilesPage.chat);
      await letPageSettle(tester);
      await clickFileChip(tester, 'socket_path.dart:9');
      await letPageSettle(tester);
      await clickFileChip(tester, 'gateway.dart');
      await letPageSettle(tester);
      await openChatFind(tester);

      await clickFileChip(tester, 'gateway.dart');
      await letPageSettle(tester);
      final way = await escapeToTheEnd(tester);

      expect(way, [
        'gateway.dart beside Design pages',
        'socket_path.dart beside Design pages',
        'Design pages',
      ]);
    },
  );

  testWidgets(
    "Given Brief's chat, whose answer names gateway.dart, and its review, picked in its Code, still on its way, "
    'when gateway.dart is clicked, the server opens the review, and Escape is pressed to the end, '
    "then gateway.dart stays, then you go back to Brief's Code, then the chat.",
    (tester) async {
      final brief = CodeWork.brief.id;
      final (:backend, :opens) = heldOnce(
        on: CodeWork.backend(
          threads: {
            brief: [NamedFilesPage.answered],
          },
          worktrees: CodeFiles.worktrees,
          files: NamedFilesPage.files,
        )..filesNamedIn[brief] = NamedFilesPage.named,
      );
      await startOnKestrel(tester, backend);
      await openCodeDoor(tester, brief);
      await tester.tap(workRow('Brief'));
      await tester.pump();

      await clickFileChip(tester, 'gateway.dart');
      await letPageSettle(tester);
      opens.complete();
      await letPageSettle(tester);
      final way = await escapeToTheEnd(tester);

      expect(way, [
        'gateway.dart beside Brief',
        "Brief's Code beside Brief",
        'Brief',
      ]);
    },
  );

  group(
    "Given P8 open beside Design pages, picked from its Decisions, its words naming gateway.dart and an answer in the chat naming socket_path.dart,",
    () {
      late FakeBackend backend;
      late FakeHandedView kept;

      setUp(() {
        kept = FakeHandedView();
        backend = NamedFilesPage.backend(
          items: [
            AgentMessage(
              id: 'socket',
              at: DateTime(2026, 11, 6, 15, 32),
              messageId: 'socket',
              text: 'It throws in `socket_path.dart:9`.',
            ),
          ],
          decisions: [DecisionsPage.p8],
          views: {
            DecisionsPage.p8.id: DecisionView(
              version: 1,
              blocks: const [
                DecisionBlock(id: 'q', text: 'Where do captures open?'),
                DecisionBlock(id: 'ctx', text: 'See `gateway.dart`.'),
                DecisionBlock(id: 'A', title: 'Docked', text: 'In the panel.'),
              ],
            ),
          },
        );
      });

      Future<void> pickP8(WidgetTester tester) async {
        await startRuddr(tester, backend, kept: kept);
        await showChat(tester, NamedFilesPage.chat);
        await pickP8FromDecisions(tester);
      }

      testWidgets('when gateway.dart is clicked and Escape pressed to the end, '
          'then you go back to P8, the list, then the chat.', (tester) async {
        await pickP8(tester);
        await clickFileChip(tester, 'gateway.dart');
        await letPageSettle(tester);

        final way = await escapeToTheEnd(tester);

        expect(way, [
          'gateway.dart beside Design pages',
          'P8 beside Design pages',
          "Design pages' Decisions beside Design pages",
          'Design pages',
        ]);
      });

      testWidgets(
        'when gateway.dart is clicked, Ruddr closed and started again, and Escape pressed to the end, '
        'then you go back to P8, the list, then the chat.',
        (tester) async {
          await pickP8(tester);
          await clickFileChip(tester, 'gateway.dart');
          await letItRest(tester);
          await closeRuddr(tester);
          await startRuddr(tester, backend, kept: kept);

          final way = await escapeToTheEnd(tester);

          expect(way, [
            'gateway.dart beside Design pages',
            'P8 beside Design pages',
            "Design pages' Decisions beside Design pages",
            'Design pages',
          ]);
        },
      );

      testWidgets(
        'when P8 is given the window, gateway.dart clicked and Escape pressed to the end, '
        'then you go back to P8 as it stood, given the window, beside its chat, then to the list, then the chat.',
        (tester) async {
          await pickP8(tester);
          await tester.tap(iconNamed('Expand'));
          await letPageSettle(tester);
          await clickFileChip(tester, 'gateway.dart');
          await letPageSettle(tester);

          final way = await escapeToTheEnd(tester);

          expect(way, [
            'gateway.dart beside Design pages',
            'P8, given the window, over Design pages',
            'P8 beside Design pages',
            "Design pages' Decisions beside Design pages",
            'Design pages',
          ]);
        },
      );

      testWidgets(
        "when the chat's Find is opened over P8, socket_path.dart clicked and Escape pressed to the end, "
        'then you go back to P8, the list, then the chat.',
        (tester) async {
          await pickP8(tester);
          await openChatFind(tester);
          await clickFileChip(tester, 'socket_path.dart:9');
          await letPageSettle(tester);

          final way = await escapeToTheEnd(tester);

          expect(way, [
            'socket_path.dart beside Design pages',
            'P8 beside Design pages',
            "Design pages' Decisions beside Design pages",
            'Design pages',
          ]);
        },
      );
    },
  );

  testWidgets("Given Larch's Overview, The week's posts among its routines, "
      'when that routine is clicked and Escape pressed to the end, '
      'then you go back to its chat.', (tester) async {
    await startOnOverview(
      tester,
      RoutinesPage.backend(),
      project: Projects.larch.id,
      at: RoutinesPage.drawnAt,
    );
    await tester.tap(overviewRoutine("The week's posts"));
    await letRoutines(tester);

    final way = await escapeToTheEnd(tester);

    expect(way, ["The week's posts beside Marketing", 'Marketing']);
  });

  testWidgets("Given Marketing's routines listed beside its chat, "
      "when The week's posts is picked there and Escape pressed to the end, "
      'then you go back to the list, then the chat.', (tester) async {
    await startOnRoutines(
      tester,
      RoutinesPage.backend(),
      chat: RoutinesPage.marketing.id,
      at: RoutinesPage.drawnAt,
    );
    await openRoutines(tester);
    await clickRoutines(
      tester,
      find.descendant(
        of: routinesList,
        matching: find.text("The week's posts"),
      ),
    );

    final way = await escapeToTheEnd(tester);

    expect(way, [
      "The week's posts beside Marketing",
      "Marketing's routines beside Marketing",
      'Marketing',
    ]);
  });

  testWidgets(
    "Given P13 open from its card in Design pages' chat, a link in its context, "
    'when the link is clicked and Escape pressed to the end, '
    'then you go back to P13, then the chat.',
    (tester) async {
      await startWithPage(tester, withALinkInP13(), siteWeb());
      await showChat(tester, DecisionsPage.designPages.id);
      await openFromItsCard(tester);
      await tester.tapOnText(find.textRange.ofSubstring('the spec'));
      await letPageSettle(tester);

      final way = await escapeToTheEnd(tester);

      expect(way, [
        'https://example.com/spec beside Design pages',
        'P13 beside Design pages',
        'Design pages',
      ]);
    },
  );

  testWidgets("Given a review's card in Design pages' chat, "
      'when its Open review is clicked and Escape pressed to the end, '
      'then you go back to the chat.', (tester) async {
    await startWithReview(tester, ReviewPage.backend());
    await tester.tap(find.text('Open review'));
    await letPageSettle(tester);

    final way = await escapeToTheEnd(tester);

    expect(way, ['a review beside Design pages', 'Design pages']);
  });

  testWidgets(
    "Given a review picked in Design pages' Code, given the window by Expand, "
    'when Escape is pressed to the end, '
    "then it docks beside its chat, then you go back to the chat's Code, then the chat.",
    (tester) async {
      await startOnKestrel(tester, CodeWork.backend());
      await openCodeDoor(tester, CodeWork.designPages.id);
      await tester.tap(workName('Design pages'));
      await letPageSettle(tester);
      await tester.tap(iconNamed('Expand'));
      await letPageSettle(tester);

      final way = await escapeToTheEnd(tester);

      expect(way, [
        "a review, given the window, over kestrel's Code",
        'a review beside Design pages',
        "Design pages' Code beside Design pages",
        'Design pages',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's Files with the nested picker open, git blaming its line 3 to a commit Design pages' review holds, "
    "when the commit is opened from the line's card and Escape pressed to the end, "
    'then you go back to the Files, never to its Work.',
    (tester) async {
      await showNestedFile(
        tester,
        NestedCode.filesBackend(
          blame: NestedCode.blameAt(
            CodeWork.now,
            by: a152Of(CodeWork.designPages.id),
            held: true,
          ),
          teamReview: NestedCode.review(),
        ),
      );
      await clickWord(tester, filesCode, NestedCode.line(3), 'picked');
      await restClickedMouseOn(tester, blameEndIn(filesCode));
      await tapAndSettle(tester, blameHistoryButton);

      final way = await escapeToTheEnd(tester);

      expect(way, [
        "a review, given the window, over kestrel's Files",
        "a review beside kestrel's Files",
        "kestrel's Files",
      ]);
    },
  );

  testWidgets(
    "Given #5983 open in harbor's Issues, which PR #5602 closes, "
    "when #5602 is clicked in it and Escape pressed three times, "
    'then you go back from the review beside the issue to the issue, your cursor in its box, then out of the box, then to its list.',
    (tester) async {
      await startOnIssues(
        tester,
        HarborIssues.backend()..tellIssue(
          MadeUp.harbor.id,
          HarborIssues.glanceOf(HarborIssues.poolTimeout),
        ),
      );
      await showIssueTab(tester, IssueTab.community);
      await tapAndSettle(tester, issueRowTitle(5983));
      await tester.tap(find.byType(IssueClosedBy));
      await letPageSettle(tester);

      final way = await escapes(tester, 3);

      expect(way, [
        (shows: "a review beside #5983 in harbor's Issues", typing: false),
        (shows: "#5983 in harbor's Issues", typing: true),
        (shows: "#5983 in harbor's Issues", typing: false),
        (shows: "harbor's Issues", typing: false),
      ]);
    },
  );

  testWidgets("Given Design pages' Decisions listed beside its chat, "
      'when a new page is asked for by Ctrl+T and Escape pressed to the end, '
      'then you go back to the list, then the chat.', (tester) async {
    await startWithPage(tester, KestrelPages.backend(), FakePageWeb());
    await showChat(tester, DecisionsPage.designPages.id);
    await tester.tap(doorTo(PanelKind.decisions));
    await letPageSettle(tester);
    await pressCtrlT(tester);
    await letPageSettle(tester);

    final way = await escapeToTheEnd(tester);

    expect(way, [
      'pages beside Design pages',
      "Design pages' Decisions beside Design pages",
      'Design pages',
    ]);
  });

  group(
    "Given P8's card in Design pages' chat, P8 and then P10 waiting on you there,",
    () {
      late FakeBackend backend;

      setUp(() => backend = p8ThenP10());

      testWidgets(
        'when P8 is opened from its card, A answered and Escape pressed to the end, '
        'then you go back from P10 to the chat.',
        (tester) async {
          await showDesignPages(tester, backend);
          await openP8FromItsCard(tester);
          await answerWith(tester, title: p8A, option: 'A');

          final way = await escapeToTheEnd(tester);

          expect(way, ['P10 beside Design pages', 'Design pages']);
        },
      );

      testWidgets(
        'when P8 is picked from Decisions, A answered and Escape pressed to the end, '
        'then you go back from P10 to the list, then the chat.',
        (tester) async {
          await showDesignPages(tester, backend);
          await pickP8FromDecisions(tester);
          await answerWith(tester, title: p8A, option: 'A');

          final way = await escapeToTheEnd(tester);

          expect(way, [
            'P10 beside Design pages',
            "Design pages' Decisions beside Design pages",
            'Design pages',
          ]);
        },
      );

      testWidgets(
        'when P8 is opened from its card, and A answered there and on P10, the last, '
        'then you are back in the chat.',
        (tester) async {
          await showDesignPages(tester, backend);
          await openP8FromItsCard(tester);

          await answerWith(tester, title: p8A, option: 'A');
          await answerWith(tester, title: p10A, option: 'A');

          expect(desktopShows(tester), 'Design pages');
        },
      );

      testWidgets(
        'when P8 is picked from Decisions, and A answered there and on P10, the last, '
        'then you are back in the list.',
        (tester) async {
          await showDesignPages(tester, backend);
          await pickP8FromDecisions(tester);

          await answerWith(tester, title: p8A, option: 'A');
          await answerWith(tester, title: p10A, option: 'A');

          expect(
            desktopShows(tester),
            "Design pages' Decisions beside Design pages",
          );
        },
      );

      testWidgets(
        "when P8 is picked from Decisions, the chat's Find opened over it and Escape pressed to the end, "
        'then you go back to P8, to the list, then the chat.',
        (tester) async {
          await showDesignPages(tester, backend);
          await pickP8FromDecisions(tester);
          await openChatFind(tester);

          final way = await escapeToTheEnd(tester);

          expect(way, [
            "Design pages' Find beside Design pages",
            'P8 beside Design pages',
            "Design pages' Decisions beside Design pages",
            'Design pages',
          ]);
        },
      );

      testWidgets(
        'when P10 is picked from Decisions and A answered, P8 having come before it, '
        'then you are back in the list (L151).',
        (tester) async {
          await showDesignPages(tester, backend);
          await goThrough(tester, PanelKind.decisions);
          await tester.tap(
            find.descendant(
              of: find.byType(ChatDecisions),
              matching: find.text('P10'),
            ),
          );
          await letPageSettle(tester);

          await answerWith(tester, title: p10A, option: 'A');

          expect(
            desktopShows(tester),
            "Design pages' Decisions beside Design pages",
          );
        },
      );

      testWidgets("when P10 is picked in kestrel's Decisions and A answered, "
          'then P8 shows there, though it came before (L151).', (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);
        await tester.tap(inView(find.text('P10')));
        await letPageSettle(tester);

        await answerWith(tester, title: p10A, option: 'A');

        expect(desktopShows(tester), "P8 beside kestrel's Decisions");
      });

      testWidgets(
        'when P8 is picked from Decisions, A answered, Ruddr closed and started again, and Escape pressed to the end, '
        'then you go back from P10 to the list, then the chat.',
        (tester) async {
          final kept = FakeHandedView();
          await startRuddr(tester, backend, kept: kept);
          await showChat(tester, DecisionsPage.designPages.id);
          await pickP8FromDecisions(tester);
          await answerWith(tester, title: p8A, option: 'A');
          await letItRest(tester);
          await closeRuddr(tester);
          await startRuddr(tester, backend, kept: kept);

          final way = await escapeToTheEnd(tester);

          expect(way, [
            'P10 beside Design pages',
            "Design pages' Decisions beside Design pages",
            'Design pages',
          ]);
        },
      );
    },
  );

  testWidgets("Given P8 open beside Design pages, picked from its Decisions, "
      "when Triage's chat shows and then Design pages' again, "
      "then P8's back arrow still says Back to Decisions.", (tester) async {
    await startWithPage(tester, KestrelPages.backend(), FakePageWeb());
    await pickP8FromDecisions(tester);

    await showChat(tester, ChatState.triage.id);
    await showChat(tester, DecisionsPage.designPages.id);
    await letPageSettle(tester);

    expect(
      tester.widget<BackButtonGhost>(decisionBack).label,
      'Back to Decisions',
    );
  });

  group(
    "Given Design pages, P8, P17 and then P10 asked there, P10's card in its chat, P8 picked from its Decisions and answered with A, which shows P10,",
    () {
      Future<void> start(WidgetTester tester) async {
        final backend = DecisionsPage.backend(
          decisions: [
            DecisionsPage.p8,
            DecisionsPage.p17.copyWith(openedAt: DateTime(2026, 11, 6, 14, 36)),
            DecisionsPage.p10.copyWith(
              openedAt: DateTime(2026, 11, 6, 14, 40),
              latestVersion: 2,
            ),
          ],
          threads: {
            DecisionsPage.designPages.id: [
              DecisionCard(
                id: 'decision:10',
                at: DateTime(2026, 11, 6, 14, 40),
                decision: DecisionsPage.p10.id,
              ),
            ],
          },
          clock: Clock.fixed(DateTime(2026, 11, 6, 14, 41)),
        );
        await showDesignPages(tester, backend);
        await pickP8FromDecisions(tester);
        await answerWith(tester, title: p8A, option: 'A');
      }

      testWidgets(
        "when P10's history is opened and left, and P10 answered with A, "
        'then P17 shows, asked before P10 but after P8, which you began with (L151).',
        (tester) async {
          await start(tester);

          await lookAtItsHistory(tester);
          await answerWith(tester, title: p10A, option: 'A');

          expect(desktopShows(tester), 'P17 beside Design pages');
        },
      );

      testWidgets(
        "when P10's history is opened and left, P10 opened from its card, and answered with A, "
        'then its chat shows, P17 having been asked before the one you opened (L151).',
        (tester) async {
          await start(tester);

          await lookAtItsHistory(tester);
          await openFromItsCard(tester);
          await answerWith(tester, title: p10A, option: 'A');

          expect(desktopShows(tester), 'Design pages');
        },
      );

      testWidgets(
        "when Triage's chat shows and then Design pages' again, P10 is opened from its card, and answered with A, "
        'then its chat shows, P17 having been asked before the one you opened (L151).',
        (tester) async {
          await start(tester);

          await showChat(tester, ChatState.triage.id);
          await showChat(tester, DecisionsPage.designPages.id);
          await letPageSettle(tester);
          await openFromItsCard(tester);
          await answerWith(tester, title: p10A, option: 'A');

          expect(desktopShows(tester), 'Design pages');
        },
      );
    },
  );
}
