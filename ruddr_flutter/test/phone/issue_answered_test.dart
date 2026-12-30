import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show issuePagesProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/page.dart' show AgentPage;
import 'package:ruddr_flutter/src/phone/push.dart' show pushProvider;
import 'package:ruddr_flutter/src/shell/answered_bar.dart' show AnsweredChip;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayFace;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePane;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/reopen.dart' show reopenArgs;

import '../support/answered.dart';
import '../support/app.dart';
import '../support/calls.dart';
import '../support/fixtures.dart';
import '../support/issue_answered.dart';
import '../support/issue_threads.dart' show number;
import '../support/issues.dart';
import '../support/motion.dart' show drawnShareOf;
import '../support/pages.dart' show FakePageWeb;
import '../support/phone.dart';
import '../support/phone_issues.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/semantics.dart';
import '../support/way_back.dart' show backToHome, phoneShows;

// An answer on an issue opens the issue on the phone too, on its own screen
// over its chat (A751; github.md, *Issues on the phone*), and Back goes to
// the chat.

/// The answer's words, in the sheet your note's thread comes up in.
Finder answerInSheet(String words) => find.descendant(
  of: threadsSheet,
  matching: find.textContaining(words, findRichText: true),
);

/// Waits out what opening the issue moves, one after the other: its screen
/// over the chat, the sheet once your note is read, and the thread in it, down
/// to its foot.
Future<void> letIssueOpen(WidgetTester tester) async {
  await waitOutMotion(tester);
  await waitOutMotion(tester);
  await waitOutMotion(tester);
}

/// What stands on the phone, one over the other.
String stackOf(WidgetTester tester) => phoneStack(tester).join(' > ');

void main() {
  readsSemantics();

  group(
    "Given on the phone, harbor's #6150 given to Release notes, and your note Which berth hits it? on it answered Berth 12, on Windows alone.,",
    () {
      late FakeBackend backend;

      setUp(
        () async => backend = await backendAnswering(
          note: 'Which berth hits it?',
          answer: 'Berth 12, on Windows alone.',
        ),
      );

      Future<void> openChatOnPhone(WidgetTester tester) async {
        await startOnIssuesPhone(tester, backend, page: null);
        await showChat(tester, HarborAsk.releaseNotes.id);
      }

      testWidgets(
        "when the answer's chip is tapped, "
        "then the issue's screen stands over the chat, your note's thread up and the answer in sight (A751).",
        (tester) async {
          await openChatOnPhone(tester);

          await tester.tap(chipNamed(issueCalled));
          await letIssueOpen(tester);

          expect(
            (
              stack: stackOf(tester),
              answer: drawnShareOf(
                tester,
                answerInSheet('Berth 12, on Windows alone.'),
              ),
            ),
            (stack: 'Home > ChatScreen > IssueScreen', answer: 1),
          );
        },
      );

      testWidgets(
        "when your note's line in the chat is tapped on what it names, "
        "then the issue's screen stands over the chat, your note's thread up (A751).",
        (tester) async {
          await openChatOnPhone(tester);

          await tester.tap(noteLine);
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
        "when Release notes' Finished notification is tapped, then the answer's chip, "
        'then the issue shows over the chat, which stands over Home (A751).',
        (tester) async {
          final push = FakePush();
          await startOnIssuesPhone(
            tester,
            backend,
            page: null,
            overrides: [pushProvider.overrideWithValue(push)],
          );
          push.tap(CallItem(CallType.finished, HarborAsk.releaseNotes.id));
          // The tap is heard, then the chat's screen comes in.
          await waitOutMotion(tester);
          await waitOutMotion(tester);

          await tester.tap(chipNamed(issueCalled));
          await letIssueOpen(tester);

          expect(stackOf(tester), 'Home > ChatScreen > IssueScreen');
        },
      );

      testWidgets(
        "when the answer's chip is tapped and you go back until Home, "
        'then you pass the chat alone, never the list of issues (A751).',
        (tester) async {
          await openChatOnPhone(tester);
          await tester.tap(chipNamed(issueCalled));
          await waitOutMotion(tester);

          final way = await backToHome(tester);

          // Its thread and its list close over it first.
          expect(way.toSet().toList(), ['#6150', 'Release notes', 'Home']);
        },
      );

      testWidgets(
        "when the issue is open from its project's list, its chat opened from its foot and the answer's chip tapped there, "
        "then the issue is back on your note, the answer in sight (A751).",
        (tester) async {
          await openLocalDatabaseOnPhone(tester, backend);
          await tester.tap(find.bySemanticsLabel('Open Release notes'));
          await waitOutMotion(tester);

          await tester.tap(chipNamed(issueCalled));
          await letIssueOpen(tester);

          expect(
            (
              shows: phoneShows(tester),
              answer: drawnShareOf(
                tester,
                answerInSheet('Berth 12, on Windows alone.'),
              ),
            ),
            (shows: '#6150', answer: 1),
          );
        },
      );
    },
  );

  group(
    "Given on the phone, Release notes with an answer on harbor's #6150, and the server's list of the issues you opened still on its way,",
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

      /// Opens Release notes and taps its answer's chip, before the list comes.
      Future<void> tapChipEarly(WidgetTester tester) async {
        await startOnIssuesPhone(
          tester,
          backend,
          page: null,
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
        "when the answer's chip is tapped, and a second passes, "
        "then the app's waiting face stands over the chat, nothing of a page (A751).",
        (tester) async {
          await tapChipEarly(tester);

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
        "when the answer's chip is tapped, and the list comes, "
        "then the issue's screen stands over the chat alone, the answer in sight, by that one tap (A751).",
        (tester) async {
          await tapChipEarly(tester);

          issues.add([await backend.openIssue(MadeUp.harbor.id, number)]);
          await letIssueOpen(tester);

          expect(
            (
              stack: stackOf(tester),
              answer: drawnShareOf(
                tester,
                answerInSheet('Berth 12, on Windows alone.'),
              ),
            ),
            (stack: 'Home > ChatScreen > IssueScreen', answer: 1),
          );
        },
      );
    },
  );

  group(
    "Given on a phone that slept, Release notes with an answer on harbor's #6150, and its list of the issues you opened from before #6150 was, on the PC,",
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
        "when Release notes' Finished notification is tapped, then the answer's chip, a second passes and the list read since comes, "
        "then the waiting face stood meanwhile, nothing of a page, and the issue's screen stands over the chat (A751).",
        (tester) async {
          final push = FakePush();
          await startOnIssuesPhone(
            tester,
            backend,
            page: null,
            overrides: [
              pushProvider.overrideWithValue(push),
              pageWebProvider.overrideWithValue(FakePageWeb()),
            ],
          );
          push.tap(CallItem(CallType.finished, HarborAsk.releaseNotes.id));
          // The tap is heard, then the chat's screen comes in.
          await waitOutMotion(tester);
          await waitOutMotion(tester);
          await tester.tap(find.byType(AnsweredChip));
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          final meanwhile = (
            panes: find.byType(PagePane).evaluate().length,
            faces: find.byType(OnItsWayFace).evaluate().length,
            reads: backend.pagesReadAgain,
          );

          read.complete();
          await letIssueOpen(tester);

          expect(
            (meanwhile: meanwhile, stack: stackOf(tester)),
            (
              meanwhile: (panes: 0, faces: 1, reads: 1),
              stack: 'Home > ChatScreen > IssueScreen',
            ),
          );
        },
      );
    },
  );

  group(
    "Given a phone that kept Release notes with #6150's page over it, on your answered note, and a server that lists the issues before its agents' pages,",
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
        "then the issue's screen stands over the chat, no page's pane there (A751).",
        (tester) async {
          setWindowSize(tester, phoneDrawing);

          await pumpApp(
            tester,
            backend: backend,
            onPhone: true,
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
              stack: stackOf(tester),
              panes: find.byType(PagePane).evaluate().length,
            ),
            (stack: 'Home > ChatScreen > IssueScreen', panes: 0),
          );
        },
      );
    },
  );
}
