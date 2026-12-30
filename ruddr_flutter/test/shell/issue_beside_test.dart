import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueButton;
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PanelKind, sidePanelProvider;
import 'package:ruddr_flutter/src/shell/issue_view.dart'
    show IssueBar, IssueChatButton, IssueView;
import 'package:ruddr_flutter/src/shell/rail_state.dart'
    show ProjectPage, railProvider;

import '../phone/issue_answered_test.dart'
    show answerInSheet, letIssueOpen, stackOf;
import '../support/answered.dart';
import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/fixtures.dart';
import '../support/issue_answered.dart';
import '../support/issue_beside.dart';
import '../support/issue_card.dart';
import '../support/issue_threads.dart' show inMargin, number, threadsInHead;
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/pages.dart'
    show FakePageWeb, doorTo, letPageSettle, startReopened;
import '../support/phone.dart' show phoneDrawing, phoneStack, setWindowSize;
import '../support/phone_issues.dart' show goBack;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart' show HarborAsk, pullReview;
import '../support/pull_requests.dart' show buttonIn, inIssue, issueView;
import '../support/semantics.dart';
import '../support/way_back.dart' show desktopShows, escapeToTheEnd;
import 'call_toast_test.dart' show callIn, toastOpen;
import 'chat_doors_test.dart' show doorRead;
import 'reopen_view_test.dart' show clickReopen;

// An issue opens beside its chat (A752; github.md, *An issue, opened*): from
// its card, from an answer's chip and from your note's line, it's the issue's
// own view in the side panel, whose bar is the panel's head, as a page, a
// decision and a review open there; ⤢ gives it the window, and from Issues it
// still opens in the list's place.

/// Release notes' page, the one its Pages lists.
AgentPage _tidePage() => AgentPage(
  id: const PageId(61),
  project: MadeUp.harbor.id,
  topic: 'tide-notes',
  chat: HarborAsk.releaseNotes.id,
  file: 'docs/tide-notes.md',
  latestVersion: 1,
  openedAt: HarborIssues.ago(const Duration(hours: 2)),
  title: 'Tide notes',
);

void main() {
  readsSemantics();

  group("Given Release notes open from Chats, working on harbor's #6021,", () {
    late FakeBackend backend;

    setUp(
      () => backend = backendGiven(
        HarborIssues.cliFlag,
        worksOn: HarborAsk.releaseNotes.id,
      ),
    );

    testWidgets(
      "when its card's Open issue is clicked, "
      "then #6021 stands beside the chat, the chat's card still there (A752).",
      (tester) async {
        await startOnReleaseNotes(tester, backend);

        await clickOpenIssue(tester);

        expect(
          (
            shows: desktopShows(tester),
            issue: issueView.hitTestable().evaluate().length,
            card: openIssueButton.hitTestable().evaluate().length,
            title: inIssue(
              find.text(
                'The CLI forgets --berth on restart',
                findRichText: true,
              ),
            ).evaluate().isNotEmpty,
          ),
          (shows: '#6021 beside Release notes', issue: 1, card: 1, title: true),
        );
      },
    );

    testWidgets(
      "when its card's Open issue is clicked, "
      "then its bar holds ‹ to the chat, ⤢ and ✕, and neither Start nor the chat's face (A752).",
      (tester) async {
        await startOnReleaseNotes(tester, backend);

        await clickOpenIssue(tester);

        expect(
          (
            back: inIssueBar('Back to Release notes').evaluate().length,
            expand: inIssueBar('Expand').evaluate().length,
            close: inIssueBar('Close the panel').evaluate().length,
            start: inIssue(find.byType(StartIssueButton)).evaluate().length,
            chat: inIssue(find.byType(IssueChatButton)).evaluate().length,
          ),
          (back: 1, expand: 1, close: 1, start: 0, chat: 0),
        );
      },
    );

    testWidgets("when its card's Open issue is clicked, "
        'then its bar names it by its number, #6021 (A752).', (tester) async {
      await startOnReleaseNotes(tester, backend);

      await clickOpenIssue(tester);

      expect(barNames(tester), ['#6021']);
    });

    testWidgets("when its card's Open issue is clicked, "
        'then ⤢ and ✕ stand where the panel ends, ✕ last (A752).', (
      tester,
    ) async {
      await startOnReleaseNotes(tester, backend);

      await clickOpenIssue(tester);

      final (tools, expand, close) = (
        tester.getRect(inIssue(threadsInHead)),
        tester.getRect(inIssueBar('Expand')),
        tester.getRect(inIssueBar('Close the panel')),
      );
      final end = tester.getRect(issueView).right;
      expect(
        (
          afterTools: tools.right <= expand.left,
          // They touch, and the zoom rounds each edge by itself.
          closeLast: expand.right <= close.left + precisionErrorTolerance,
          inside: close.right <= end,
        ),
        (afterTools: true, closeLast: true, inside: true),
      );
    });

    testWidgets("when its card's Open issue is clicked, then the issue's ⤢, "
        'then the issue is given the window (A752).', (tester) async {
      await startOnReleaseNotes(tester, backend);
      await clickOpenIssue(tester);

      await clickInIssueBar(tester, 'Expand');

      expect(
        (
          shows: desktopShows(tester),
          card: openIssueButton.hitTestable().evaluate().length,
        ),
        (shows: '#6021, given the window, over Release notes', card: 0),
      );
    });

    testWidgets(
      "when its card's Open issue is clicked, the issue's ⤢, then its ‹, "
      'then it stands beside the chat again (A752).',
      (tester) async {
        await startOnReleaseNotes(tester, backend);
        await clickOpenIssue(tester);
        await clickInIssueBar(tester, 'Expand');

        await clickInIssueBar(tester, 'Back to Release notes');

        expect(desktopShows(tester), '#6021 beside Release notes');
      },
    );

    testWidgets("when its card's Open issue is clicked, then the issue's ‹, "
        'then the chat stands alone (A752).', (tester) async {
      await startOnReleaseNotes(tester, backend);
      await clickOpenIssue(tester);

      await clickInIssueBar(tester, 'Back to Release notes');

      expect(
        (shows: desktopShows(tester), issue: issueView.evaluate().length),
        (shows: 'Release notes', issue: 0),
      );
    });

    testWidgets("when its card's Open issue is clicked, then the issue's ✕, "
        'then the chat stands alone (A752).', (tester) async {
      await startOnReleaseNotes(tester, backend);
      await clickOpenIssue(tester);

      await clickInIssueBar(tester, 'Close the panel');

      expect(
        (shows: desktopShows(tester), issue: issueView.evaluate().length),
        (shows: 'Release notes', issue: 0),
      );
    });

    testWidgets(
      "when its card's Open issue is clicked, Threads in the issue's bar, and Escape pressed to the end, "
      'then its threads go first, then the issue, back to the chat (A752).',
      (tester) async {
        await startOnReleaseNotes(tester, backend);
        await clickOpenIssue(tester);
        await tester.tap(threadsInHead);
        await settle(tester);

        final way = await escapeToTheEnd(tester);

        expect(way, [
          "#6021's threads beside Release notes",
          '#6021 beside Release notes',
          'Release notes',
        ]);
      },
    );

    testWidgets(
      "when its card's Open issue is clicked, Threads in the issue's bar, another chat opened, and Release notes again, "
      'then the issue stands beside it as you left it, its threads open (A752).',
      (tester) async {
        await startOnReleaseNotes(tester, backend);
        await clickOpenIssue(tester);
        await tester.tap(threadsInHead);
        await settle(tester);

        await showChat(tester, MadeUp.docsPass.id);
        await settle(tester);
        final between = desktopShows(tester);
        await showChat(tester, HarborAsk.releaseNotes.id);
        await settle(tester);

        expect(
          (between: between, back: desktopShows(tester)),
          (
            between: MadeUp.docsPass.name,
            back: "#6021's threads beside Release notes",
          ),
        );
      },
    );

    testWidgets(
      "when its card's Open issue is clicked, and harbor reads harbor-owner/harbor from then on, "
      "then the issue goes, the other repository's #6021 being another, and the chat stands alone (A752).",
      (tester) async {
        await startOnReleaseNotes(tester, backend);
        await clickOpenIssue(tester);

        backend.pickedGitHub(MadeUp.harbor.id, 'harbor-owner/harbor');
        await settle(tester);

        expect(
          (shows: desktopShows(tester), issue: issueView.evaluate().length),
          (shows: 'Release notes', issue: 0),
        );
      },
    );

    testWidgets(
      "when its card's Open issue is clicked, and the window narrowed to the phone's frame, "
      "then the issue's screen stands over the chat (A752).",
      (tester) async {
        await startOnReleaseNotes(tester, backend);
        await clickOpenIssue(tester);

        setWindowSize(tester, phoneDrawing);
        await waitOutMotion(tester);

        expect(phoneStack(tester), ['Home', 'ChatScreen', 'IssueScreen']);
      },
    );

    testWidgets(
      "when its card's Open issue is clicked, the window narrowed to the phone's frame, and Back pressed, "
      'then the chat stands alone (A752).',
      (tester) async {
        await startOnReleaseNotes(tester, backend);
        await clickOpenIssue(tester);
        setWindowSize(tester, phoneDrawing);
        await waitOutMotion(tester);

        await goBack(tester);

        expect(phoneStack(tester), ['Home', 'ChatScreen']);
      },
    );

    testWidgets(
      "when its card's Open issue is clicked in a window 900 px wide, too narrow for the chat and the panel, "
      "then the issue takes the chat's place, its ‹ a way back to it (A752).",
      (tester) async {
        await startOnReleaseNotes(
          tester,
          backend,
          window: const Size(900, 800),
        );

        await clickOpenIssue(tester);
        final (issue, chat) = (
          issueView.hitTestable().evaluate().length,
          openIssueButton.hitTestable().evaluate().length,
        );
        await clickInIssueBar(tester, 'Back to Release notes');

        expect(
          (
            issue: issue,
            chat: chat,
            back: openIssueButton.hitTestable().evaluate().length,
          ),
          (issue: 1, chat: 0, back: 1),
        );
      },
    );

    testWidgets(
      "when the issue is given the window, and Open is clicked on a toast of Release notes' finished turn, "
      'then the chat shows, no issue over it (A752).',
      (tester) async {
        await startOnReleaseNotes(tester, backend);
        await clickOpenIssue(tester);
        await clickInIssueBar(tester, 'Expand');
        await callIn(
          tester,
          backend,
          Call(
            id: 45,
            item: CallItem(CallType.finished, HarborAsk.releaseNotes.id),
            at: HarborIssues.drawnAt,
            showAs: CallShow.toast,
            avatarSeed: HarborAsk.releaseNotes.avatarSeed,
            project: MadeUp.harbor.name,
          ),
        );

        await tester.tap(toastOpen);
        await settle(tester);

        expect(
          (
            shows: desktopShows(tester),
            box: find.byType(Composer).hitTestable().evaluate().length,
          ),
          (shows: 'Release notes', box: 1),
        );
      },
    );
  });

  group(
    "Given harbor's #6021, with twenty comments, open beside Release notes, which works on it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendGiven(
          HarborIssues.cliFlag,
          worksOn: HarborAsk.releaseNotes.id,
          comments: 20,
        ),
      );

      Future<void> start(WidgetTester tester) async {
        await startOnReleaseNotes(tester, backend);
        await clickOpenIssue(tester);
      }

      Finder inBar(String words) => find.descendant(
        of: find.byType(IssueBar),
        matching: find.text(words, findRichText: true),
      );

      testWidgets(
        'when it scrolls past its head, '
        'then its bar names it by its number, its title beside it, the number where it was (A752).',
        (tester) async {
          await start(tester);
          final before = tester.getRect(inBar('#6021'));

          await tester.drag(issueView, const Offset(0, -400));
          await settle(tester);

          expect(
            (
              names: barNames(tester).join(' / '),
              number: tester.getRect(inBar('#6021')),
            ),
            (
              names: '#6021 / The CLI forgets --berth on restart',
              number: before,
            ),
          );
        },
      );

      testWidgets('when it scrolls past its head, '
          "then the bar's buttons stand where they were (A752).", (
        tester,
      ) async {
        await start(tester);
        final before = tester.getRect(threadsInHead);

        await tester.drag(issueView, const Offset(0, -400));
        await settle(tester);

        expect(tester.getRect(threadsInHead), before);
      });

      testWidgets('when it scrolls past its head, '
          'then midway its title is fading in beside its number (A752).', (
        tester,
      ) async {
        await start(tester);

        await tester.drag(issueView, const Offset(0, -400));
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          opacityOf(tester, inBar('The CLI forgets --berth on restart')),
          inExclusiveRange(0, 1),
        );
      });

      testWidgets('when it scrolls past its head, and back to its top, '
          'then its bar names it by its number alone (A752).', (tester) async {
        await start(tester);
        await tester.drag(issueView, const Offset(0, -400));
        await settle(tester);

        await tester.drag(issueView, const Offset(0, 800));
        await settle(tester);

        expect(barNames(tester), ['#6021']);
      });
    },
  );

  group(
    "Given Release notes working on harbor's #6021, its Pages listing Tide notes in the side panel,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendGiven(
          HarborIssues.cliFlag,
          worksOn: HarborAsk.releaseNotes.id,
        );
        backend.agentPages = [...backend.agentPages, _tidePage()];
      });

      Future<void> start(WidgetTester tester) async {
        await startOnReleaseNotes(tester, backend);
        containerOf(
          tester,
        ).read(sidePanelProvider.notifier).listPages(HarborAsk.releaseNotes.id);
        await settle(tester);
      }

      testWidgets("when its card's Open issue is clicked, "
          'then Pages is no longer the door you are in (A752).', (
        tester,
      ) async {
        await start(tester);
        final before = doorRead(tester, PanelKind.pages).getSemanticsData();

        await clickOpenIssue(tester);

        expect(before, isSemantics(isSelected: true));
        expect(
          doorRead(tester, PanelKind.pages),
          isSemantics(isSelected: false),
        );
      });

      testWidgets("when its card's Open issue is clicked, "
          'then midway the issue is fading in over the list (A752).', (
        tester,
      ) async {
        await start(tester);

        await tester.tap(openIssueButton);
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          opacityOf(tester, find.byType(IssueView)),
          inExclusiveRange(0, 1),
        );
      });

      testWidgets("when its card's Open issue is clicked, then the Pages door, "
          "then the chat's pages show again, as you left them (A752).", (
        tester,
      ) async {
        await start(tester);
        await clickOpenIssue(tester);

        await tester.tap(doorTo(PanelKind.pages));
        await settle(tester);

        expect(
          desktopShows(tester),
          "Release notes' Pages beside Release notes",
        );
      });
    },
  );

  group(
    "Given Release notes with harbor's #6021's card, no chat working on the issue since,",
    () {
      late FakeBackend backend;

      setUp(() => backend = backendGiven(HarborIssues.cliFlag, worksOn: null));

      testWidgets(
        "when its card's Open issue is clicked, "
        "then its bar holds Start, where a first note's question who answers it opens (A752).",
        (tester) async {
          await startOnReleaseNotes(tester, backend);

          await clickOpenIssue(tester);

          expect(inIssue(find.byType(StartIssueButton)), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given Release notes working on harbor's #5983, which PR #5602 closes,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendGiven(
          HarborIssues.poolTimeout,
          worksOn: HarborAsk.releaseNotes.id,
        ),
      );

      testWidgets(
        "when its card's Open issue is clicked, Closed by #5602, then the review's ‹, "
        'then the review stood beside the chat in its place, and the issue is back there (A752).',
        (tester) async {
          await startOnReleaseNotes(tester, backend);
          await clickOpenIssue(tester);

          await tester.tap(
            inIssue(find.text('Closed by #5602', findRichText: true)),
          );
          await letPageSettle(tester);
          final review = desktopShows(tester);
          await tester.tap(buttonIn(pullReview, 'Back to #5983'));
          await settle(tester);

          expect(
            (review: review, back: desktopShows(tester)),
            (
              review: 'a review beside Release notes',
              back: '#5983 beside Release notes',
            ),
          );
        },
      );
    },
  );

  group(
    "Given Release notes working on harbor's #6150, your note Which berth hits it? on it answered Berth 12, on Windows alone.,",
    () {
      late FakeBackend backend;

      setUp(
        () async => backend = await backendAnswering(
          note: 'Which berth hits it?',
          answer: 'Berth 12, on Windows alone.',
        ),
      );

      Finder answer() => inMargin(
        find.textContaining('Berth 12, on Windows alone.', findRichText: true),
      );

      testWidgets(
        "when the answer's chip is clicked, and Escape pressed to the end, "
        'then you go up a level at a time, back to the chat (A752).',
        (tester) async {
          await startOnReleaseNotes(tester, backend);
          await tester.tap(chipNamed(issueCalled));
          await settle(tester);

          final way = await escapeToTheEnd(tester);

          expect(way, [
            'a thread on #6150 beside Release notes',
            "#6150's threads beside Release notes",
            '#6150 beside Release notes',
            'Release notes',
          ]);
        },
      );

      testWidgets(
        "when #6150 stands beside the chat with its threads away, and the answer's chip is clicked, "
        'then its thread opens there, the answer in sight (A752).',
        (tester) async {
          await startOnReleaseNotes(tester, backend);
          await clickOpenIssue(tester);
          final before = desktopShows(tester);

          await tester.tap(chipNamed(issueCalled));
          await settle(tester);

          expect(
            (
              before: before,
              shows: desktopShows(tester),
              answer: drawnShareOf(tester, answer()),
            ),
            (
              before: '#$number beside Release notes',
              shows: 'a thread on #6150 beside Release notes',
              answer: 1.0,
            ),
          );
        },
      );

      testWidgets(
        "when the answer's chip is clicked, and the window narrowed to the phone's frame, "
        "then your note's thread is up in the issue's sheet there (A752).",
        (tester) async {
          await startOnReleaseNotes(tester, backend);
          await tester.tap(chipNamed(issueCalled));
          await settle(tester);

          setWindowSize(tester, phoneDrawing);
          await letIssueOpen(tester);

          expect(
            (
              stack: stackOf(tester),
              answers: answerInSheet(
                'Berth 12, on Windows alone.',
              ).evaluate().length,
            ),
            (stack: 'Home > ChatScreen > IssueScreen', answers: 1),
          );
        },
      );

      testWidgets(
        "when the answer's chip is clicked, Threads put away, and the window narrowed to the phone's frame, "
        "then the issue's screen stands with your note's thread away still (A752).",
        (tester) async {
          await startOnReleaseNotes(tester, backend);
          await tester.tap(chipNamed(issueCalled));
          await settle(tester);
          await tester.tap(threadsInHead);
          await settle(tester);

          setWindowSize(tester, phoneDrawing);
          await letIssueOpen(tester);

          expect(
            (
              stack: stackOf(tester),
              answers: answerInSheet(
                'Berth 12, on Windows alone.',
              ).evaluate().length,
            ),
            (stack: 'Home > ChatScreen > IssueScreen', answers: 0),
          );
        },
      );

      testWidgets(
        "when the answer's chip is clicked, Escape goes up to the list of threads, and the window is narrowed to the phone's frame and widened again, "
        'then the list stands beside the issue as you left it (A752).',
        (tester) async {
          await startOnReleaseNotes(tester, backend);
          final wide = tester.view.physicalSize;
          await tester.tap(chipNamed(issueCalled));
          await settle(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(tester);

          setWindowSize(tester, phoneDrawing);
          await waitOutMotion(tester);
          setWindowSize(tester, wide);
          await waitOutMotion(tester);

          expect(desktopShows(tester), "#6150's threads beside Release notes");
        },
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 beside Release notes at your answered note, and another build installed, "
    'when Reopen is clicked and the app it starts comes up, '
    'then #6150 stands beside Release notes at that note, its ‹ to the chat (A752).',
    (tester) async {
      final backend = await backendAnswering(
        note: 'Which berth hits it?',
        answer: 'Berth 12, on Windows alone.',
      );
      final install = FakeInstall(build: 'b2');
      await startOnReleaseNotes(
        tester,
        backend,
        overrides: runningBuild('b1', install: install),
      );
      await tester.tap(chipNamed(issueCalled));
      await settle(tester);

      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );
      await settle(tester);

      expect(
        (
          shows: desktopShows(tester),
          back: inIssueBar('Back to Release notes').evaluate().length,
        ),
        (shows: 'a thread on #6150 beside Release notes', back: 1),
      );
    },
  );

  testWidgets("Given harbor's #6021 beside Release notes, "
      "when harbor's Issues are opened and #6021's row is clicked, "
      "then it opens in the list's place, its ‹ back to Issues (A752).", (
    tester,
  ) async {
    final backend = backendGiven(
      HarborIssues.cliFlag,
      worksOn: HarborAsk.releaseNotes.id,
    );
    await startOnReleaseNotes(tester, backend);
    await clickOpenIssue(tester);

    containerOf(tester)
        .read(railProvider.notifier)
        .openProjectPage(MadeUp.harbor.id, ProjectPage.issues);
    await settle(tester);
    await showIssueTab(tester, IssueTab.yours);
    await tester.tap(issueRow(HarborIssues.cliFlag.number));
    await settle(tester);

    expect(
      (
        shows: desktopShows(tester),
        back: inIssueBar('Back to Issues').evaluate().length,
      ),
      (shows: "#6021 in harbor's Issues", back: 1),
    );
  });
}
