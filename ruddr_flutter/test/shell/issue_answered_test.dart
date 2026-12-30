import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart'
    show Refused, issuePagesProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show AgentPage;
import 'package:ruddr_flutter/src/model/project.dart' show Project;
import 'package:ruddr_flutter/src/shell/answered_bar.dart' show AnsweredChip;
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show BackButtonGhost;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueTalk;
import 'package:ruddr_flutter/src/shell/issue_view.dart' show IssueBar;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayFace;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePane;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart' show reopenArgs;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/answered.dart';
import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/issue_answered.dart';
import '../support/issue_threads.dart';
import '../support/issues.dart';
import '../support/keys.dart' show findTip;
import '../support/links.dart';
import '../support/motion.dart';
import '../support/pages.dart' show FakePageWeb;
import '../support/phone_issues.dart' show longLocalDatabase;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart';
import '../support/review_lists.dart' show tipOf;
import '../support/way_back.dart' show desktopShows;

// An answer on an issue opens the issue, from its chat (A751; github.md, *An
// issue, opened*): whatever leads there, the chat's chip, your note's line or
// what the last window kept, never a page's pane, which an issue has no file
// for.

/// ‹, in the issue's bar.
Finder get issueBack => find.descendant(
  of: find.byType(IssueBar),
  matching: find.byType(BackButtonGhost),
);

void main() {
  group(
    "Given harbor's #6150 given to Release notes, your note Which berth hits it? on it answered Berth 12, on Windows alone., and Release notes open from Chats,",
    () {
      late FakeBackend backend;

      setUp(
        () async => backend = await backendAnswering(
          note: 'Which berth hits it?',
          answer: 'Berth 12, on Windows alone.',
        ),
      );

      Future<void> start(WidgetTester tester) async {
        await startOnIssues(tester, backend);
        containerOf(tester).read(railProvider.notifier).showChats();
        await showChat(tester, HarborAsk.releaseNotes.id);
      }

      testWidgets(
        "when the answer's chip is clicked, "
        'then #6150 stands beside the chat on your note, no page there (A752).',
        (tester) async {
          await start(tester);

          await tester.tap(chipNamed(issueCalled));
          await settle(tester);

          expect(
            (
              shows: desktopShows(tester),
              issue: issueView.evaluate().length,
              panes: find.byType(PagePane).evaluate().length,
            ),
            (
              shows: 'a thread on #6150 beside Release notes',
              issue: 1,
              panes: 0,
            ),
          );
        },
      );

      testWidgets(
        "when the answer's chip is clicked, "
        "then your note's thread is open in the margin, the answer in sight (A751).",
        (tester) async {
          await start(tester);

          await tester.tap(chipNamed(issueCalled));
          await settle(tester);

          expect(
            drawnShareOf(
              tester,
              inMargin(
                find.textContaining(
                  'Berth 12, on Windows alone.',
                  findRichText: true,
                ),
              ),
            ),
            1,
          );
        },
      );

      testWidgets(
        "when the answer's chip is clicked, then the issue's ‹, "
        'then the chat is back, the rail in Chats as it was, the answer read (A751).',
        (tester) async {
          await start(tester);
          await tester.tap(chipNamed(issueCalled));
          await settle(tester);
          final back = tipOf(tester, issueBack);

          await tester.tap(issueBack);
          await settle(tester);

          expect(
            (
              back: back,
              shows: desktopShows(tester),
              rail: containerOf(tester).read(railProvider).view,
              chips: chipsOf(tester).join(', '),
            ),
            (
              back: 'Back to Release notes',
              shows: 'Release notes',
              rail: RailView.chats,
              chips: '',
            ),
          );
        },
      );

      testWidgets(
        "when your note's line in the chat is clicked on what it names, "
        'then #6150 stands beside the chat on your note (A752).',
        (tester) async {
          await start(tester);

          await tester.tap(noteLine);
          await settle(tester);

          expect(
            (
              shows: desktopShows(tester),
              thread: inMargin(
                find.textContaining(
                  'Berth 12, on Windows alone.',
                  findRichText: true,
                ),
              ).evaluate().length,
            ),
            (shows: 'a thread on #6150 beside Release notes', thread: 1),
          );
        },
      );
    },
  );

  group(
    "Given harbor's #6150, thirty comments longer, given to Release notes, your note Which berth hits it? on the last of them answered Berth 12, on Windows alone., and eight more of your notes on those before it,",
    () {
      late FakeBackend backend;

      setUp(
        () async => backend = await backendAnswering(
          issue: longLocalDatabase(30),
          path: 'comment-62030',
          note: 'Which berth hits it?',
          answer: 'Berth 12, on Windows alone.',
          others: const {
            'comment-62022': 'Is 22 on Windows?',
            'comment-62023': 'Is 23 on Windows?',
            'comment-62024': 'Is 24 on Windows?',
            'comment-62025': 'Is 25 on Windows?',
            'comment-62026': 'Is 26 on Windows?',
            'comment-62027': 'Is 27 on Windows?',
            'comment-62028': 'Is 28 on Windows?',
            'comment-62029': 'Is 29 on Windows?',
          },
        ),
      );

      testWidgets(
        "when the answer's chip is clicked in Release notes, "
        'then the comment your note is on and the answer are both in sight (A751).',
        (tester) async {
          await startOnIssues(tester, backend);
          await showChat(tester, HarborAsk.releaseNotes.id);

          await tester.tap(chipNamed(issueCalled));
          await settle(tester);

          expect(
            (
              comment: drawnShareOf(
                tester,
                find.descendant(
                  of: find.byType(IssueTalk),
                  matching: find.text(
                    'Berth 30 fails the same way here.',
                    findRichText: true,
                  ),
                ),
              ),
              answer: drawnShareOf(
                tester,
                inMargin(
                  find.textContaining(
                    'Berth 12, on Windows alone.',
                    findRichText: true,
                  ),
                ),
              ),
            ),
            (comment: 1, answer: 1),
          );
        },
      );
    },
  );

  group(
    "Given harbor's #6150, thirty comments longer, opened by the chip of the answer to your note on the last of them, the server's read of its notes still on its way,",
    () {
      late FakeBackend backend;
      late Completer<void> notes;

      setUp(() async {
        // Sync, as it is made outside the test's clock: it hands on as it
        // completes.
        notes = Completer.sync();
        addTearDown(() => notes.isCompleted ? null : notes.complete());
        backend = await backendAnswering(
          issue: longLocalDatabase(30),
          path: 'comment-62030',
          note: 'Which berth hits it?',
          answer: 'Berth 12, on Windows alone.',
        );
        backend.pageViewHeld = notes.future;
      });

      /// The comment your note is on, where the issue has laid it out.
      Finder noted() => find.descendant(
        of: find.byType(IssueTalk),
        matching: find.text(
          'Berth 30 fails the same way here.',
          findRichText: true,
        ),
      );

      Future<void> openByChip(WidgetTester tester) async {
        await startOnIssues(tester, backend);
        await showChat(tester, HarborAsk.releaseNotes.id);
        await tester.tap(chipNamed(issueCalled));
        await waitOutMotion(tester);
      }

      /// The notes come, and what that moves is waited out.
      Future<void> notesCome(WidgetTester tester) async {
        notes.complete();
        await waitOutMotion(tester);
        await waitOutMotion(tester);
      }

      testWidgets('when Threads is put away, and the notes come, '
          'then the issue stays where it opened (A751).', (tester) async {
        await openByChip(tester);
        final before = noted().evaluate().length;

        await tester.tap(threadsInHead);
        await waitOutMotion(tester);
        await notesCome(tester);

        expect((before, noted().evaluate().length), (0, 0));
      });

      testWidgets(
        'when Escape leaves the thread for the list of them, and the notes come, '
        'then the issue stays where it opened (A751).',
        (tester) async {
          await openByChip(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await waitOutMotion(tester);
          await notesCome(tester);

          expect(
            (shows: desktopShows(tester), comments: noted().evaluate().length),
            (shows: "#6150's threads beside Release notes", comments: 0),
          );
        },
      );

      testWidgets(
        "when the mouse's wheel turns down a notch over the issue, and the notes come, "
        'then the issue stays where you scrolled it (A751).',
        (tester) async {
          await openByChip(tester);

          await turnWheel(
            tester,
            tester.getCenter(find.byType(IssueTalk)),
            100,
          );
          await waitOutMotion(tester);
          await notesCome(tester);

          expect(noted().evaluate().length, 0);
        },
      );
    },
  );

  group(
    "Given Release notes with an answer on harbor's #6150, and the server's list of the issues you opened still on its way,",
    () {
      late FakeBackend backend;
      late StreamController<List<AgentPage>> issues;

      setUp(() async {
        backend = await backendAnswering(
          note: 'Which berth hits it?',
          answer: 'Berth 12, on Windows alone.',
        );
        issues = StreamController();
        addTearDown(issues.close);
      });

      /// Opens Release notes and clicks its answer's chip, before the list
      /// comes.
      Future<void> clickChipEarly(WidgetTester tester) async {
        await startOnIssues(
          tester,
          backend,
          overrides: [
            issuePagesProvider.overrideWith((_) => issues.stream),
            pageWebProvider.overrideWithValue(FakePageWeb()),
          ],
        );
        await showChat(tester, HarborAsk.releaseNotes.id);
        await tester.tap(find.byType(AnsweredChip));
        await waitOutMotion(tester);
      }

      testWidgets(
        "when the answer's chip is clicked, and a second passes, "
        "then the panel shows the app's waiting face, nothing of a page (A751).",
        (tester) async {
          await clickChipEarly(tester);

          await tester.pump(const Duration(seconds: 1));

          expect(
            (
              panes: find.byType(PagePane).evaluate().length,
              faces: find.byType(OnItsWayFace).evaluate().length,
            ),
            (panes: 0, faces: 1),
          );
        },
      );

      testWidgets(
        "when the answer's chip is clicked, and the list comes, "
        'then #6150 stands beside the chat on your note, the answer in sight, by that one click (A752).',
        (tester) async {
          await clickChipEarly(tester);

          issues.add([await backend.openIssue(MadeUp.harbor.id, number)]);
          await settle(tester);

          expect(
            (
              shows: desktopShows(tester),
              panes: find.byType(PagePane).evaluate().length,
              answer: drawnShareOf(
                tester,
                inMargin(
                  find.textContaining(
                    'Berth 12, on Windows alone.',
                    findRichText: true,
                  ),
                ),
              ),
            ),
            (
              shows: 'a thread on #6150 beside Release notes',
              panes: 0,
              answer: 1,
            ),
          );
        },
      );

      testWidgets(
        "when the answer's chip is clicked, what it opened is closed, and the list comes, "
        'then the chat stays, no issue opening by itself (A751).',
        (tester) async {
          await clickChipEarly(tester);
          containerOf(tester).read(sidePanelProvider.notifier).close();
          await waitOutMotion(tester);

          issues.add([await backend.openIssue(MadeUp.harbor.id, number)]);
          await settle(tester);

          expect(desktopShows(tester), 'Release notes');
        },
      );
    },
  );

  group(
    "Given Release notes with an answer on harbor's #6150, and a list of the issues you opened from before you opened #6150,",
    () {
      late FakeBackend backend;
      late Completer<void> read;

      setUp(() async {
        // Sync, as it is made outside the test's clock: it hands on as it
        // completes.
        read = Completer.sync();
        addTearDown(() => read.isCompleted ? null : read.complete());
        backend = await backendAnswering(
          note: 'Which berth hits it?',
          answer: 'Berth 12, on Windows alone.',
        );
        backend
          ..issuePagesBefore = const []
          ..pagesAgainHeld = read.future;
      });

      testWidgets(
        "when the answer's chip is clicked, a second passes and the list read since comes, "
        'then the waiting face stood meanwhile, nothing of a page, and #6150 stands beside the chat on your note (A752).',
        (tester) async {
          await startOnIssues(
            tester,
            backend,
            overrides: [pageWebProvider.overrideWithValue(FakePageWeb())],
          );
          await showChat(tester, HarborAsk.releaseNotes.id);
          await tester.tap(find.byType(AnsweredChip));
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          final meanwhile = (
            panes: find.byType(PagePane).evaluate().length,
            faces: find.byType(OnItsWayFace).evaluate().length,
            reads: backend.pagesReadAgain,
          );

          read.complete();
          await waitOutMotion(tester);

          expect(
            (meanwhile: meanwhile, shows: desktopShows(tester)),
            (
              meanwhile: (panes: 0, faces: 1, reads: 1),
              shows: 'a thread on #6150 beside Release notes',
            ),
          );
        },
      );
    },
  );

  group(
    "Given Release notes with an answer on harbor's #6150, and a server that refuses the list of the issues you opened,",
    () {
      late FakeBackend backend;
      late AgentPage row;
      late bool refuses;

      setUp(() async {
        backend = await backendAnswering(
          note: 'Which berth hits it?',
          answer: 'Berth 12, on Windows alone.',
        );
        row = await backend.openIssue(MadeUp.harbor.id, number);
        refuses = true;
      });

      Future<void> clickChipRefused(WidgetTester tester) async {
        await startOnIssues(
          tester,
          backend,
          overrides: [
            issuePagesProvider.overrideWith(
              (_) => refuses
                  ? Stream.error(
                      const Refused('The list is locked.', passes: true),
                    )
                  : Stream.value([row]),
            ),
          ],
        );
        await showChat(tester, HarborAsk.releaseNotes.id);
        await tester.tap(find.byType(AnsweredChip));
        await waitOutMotion(tester);
      }

      testWidgets(
        "when the answer's chip is clicked, "
        "then its place says that the page couldn't be read, with Try again, nothing of a page there (A751).",
        (tester) async {
          await clickChipRefused(tester);

          expect(
            (
              says: find.text("Couldn't read the page").evaluate().length,
              again: findTip('Try again').evaluate().length,
              panes: find.byType(PagePane).evaluate().length,
            ),
            (says: 1, again: 1, panes: 0),
          );
        },
      );

      testWidgets(
        "when the answer's chip is clicked, the server lists them again, and Try again is clicked, "
        'then #6150 stands beside the chat on your note (A752).',
        (tester) async {
          await clickChipRefused(tester);

          refuses = false;
          await tester.tap(find.text("Couldn't read the page"));
          await settle(tester);

          expect(
            desktopShows(tester),
            'a thread on #6150 beside Release notes',
          );
        },
      );
    },
  );

  group(
    "Given a window that kept Release notes with #6150's page in its side panel, on your answered note, and a server that lists the issues before its agents' pages,",
    () {
      late FakeBackend backend;
      late List<String> kept;

      setUp(() async {
        backend = await backendAnswering(
          note: 'Which berth hits it?',
          answer: 'Berth 12, on Windows alone.',
        );
        backend.pagesHeld = Completer<void>().future;
        kept = reopenArgs(
          chat: HarborAsk.releaseNotes.id,
          panel: SidePanel(
            agentPage: issuePage,
            kind: PanelKind.pages,
            pageShows: const PageNoteShows('n1'),
          ),
        );
      });

      testWidgets(
        'when Ruddr starts again, '
        "then #6150 stands beside the chat on your note, its ‹ to the chat, no page's pane there (A752).",
        (tester) async {
          setDesktopDrawingSize(tester);

          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            clock: drawingClock(HarborIssues.drawnAt),
            overrides: [
              pageWebProvider.overrideWithValue(FakePageWeb()),
              ...startedWith(kept),
            ],
          );
          await waitOutMotion(tester);
          await waitOutMotion(tester);

          expect(
            (
              shows: desktopShows(tester),
              back: tipOf(tester, issueBack),
              panes: find.byType(PagePane).evaluate().length,
            ),
            (
              shows: 'a thread on #6150 beside Release notes',
              back: 'Back to Release notes',
              panes: 0,
            ),
          );
        },
      );
    },
  );

  group(
    "Given Release notes with an answer on harbor-dev/harbor's #6150, and harbor reading harbor-owner/harbor since,",
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() async {
        links = OpenedLinks();
        backend = await backendAnswering(
          note: 'Which berth hits it?',
          answer: 'Berth 12, on Windows alone.',
        );
        backend.projects = [
          for (final each in backend.projects)
            each.id == MadeUp.harbor.id
                ? Project(
                    id: each.id,
                    name: each.name,
                    folder: each.folder,
                    palette: each.palette,
                    gitHub: 'harbor-owner/harbor',
                  )
                : each,
        ];
      });

      testWidgets(
        "when the answer's chip is clicked, "
        "then harbor-dev/harbor's #6150 opens on GitHub, the chat staying (A751).",
        (tester) async {
          await startOnIssues(tester, backend, overrides: [links.override]);
          await showChat(tester, HarborAsk.releaseNotes.id);

          await tester.tap(chipNamed('harbor-dev/harbor$issueCalled'));
          await settle(tester);

          expect(
            (shows: desktopShows(tester), opened: links.opened.single),
            (
              shows: 'Release notes',
              opened: (
                Uri.parse('https://github.com/harbor-dev/harbor/issues/6150'),
                LaunchMode.externalApplication,
              ),
            ),
          );
        },
      );
    },
  );
}
