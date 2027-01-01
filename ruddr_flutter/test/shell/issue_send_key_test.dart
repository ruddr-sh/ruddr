import 'dart:async';

import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/issues.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageId, PageNotes;
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueBox, IssueHeadline;
import 'package:ruddr_flutter/src/shell/issue_view.dart' show IssueBar;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show BoxSwitch;

import '../support/app.dart' show ctrlEnter;
import '../support/fixtures.dart';
import '../support/issue_beside.dart';
import '../support/issue_threads.dart';
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show phoneStack;
import '../support/phone_issues.dart' show startOnIssuesPhone, tapIssueRow;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart' show inIssue, issueGlance;
import '../support/repository_door.dart' show harborForked;
import '../support/way_back.dart' show desktopShows;

// Ctrl+Enter sends the notes that wait on an issue (A754; decisions.md,
// *Ctrl+Enter sends them*), as Send notes' tip in its bar says: with the issue
// in its list's place, and beside its chat. The glance has no Send notes: the
// key is its box's own there.

/// harbor-dev/harbor, the source of your fork, harbor-owner/harbor.
const _source = 'harbor-dev/harbor';
const _fork = 'harbor-owner/harbor';

/// Gives harbor's issue [number] to Release notes on [backend], and leaves your
/// note [words] on its post waiting for Send notes: that issue's page.
Future<PageId> _noteWaitsOn(
  FakeBackend backend,
  int number,
  String words,
) async {
  await backend.giveIssue(
    MadeUp.harbor.id,
    number,
    HarborAsk.releaseNotes.id,
    'Work on it.',
  );
  final page = await backend.openIssue(MadeUp.harbor.id, number);
  await backend.setPageNotes(page.id, PageNotes.together);
  await backend.noteOnPage(
    page.id,
    version: 1,
    path: 'post',
    text: 'post',
    address: '',
    words: words,
  );
  return page.id;
}

/// Send notes while a note waits, in the issue's bar or folded under its ⋯, as
/// it is where the bar is narrow.
Finder get _sendNotes => find.descendant(
  of: find.byType(IssueBar),
  matching: find.text('Send notes', skipOffstage: false),
  skipOffstage: false,
);

/// harbor's issues, #5983 read, which says that PR #5602 closes it.
FakeBackend _closedByPull() => HarborIssues.backend()
  ..tellIssue(
    MadeUp.harbor.id,
    HarborIssues.glanceOf(HarborIssues.poolTimeout),
  );

void main() {
  group(
    "Given harbor's #6150, which Release notes works on, your note Which tide was it? on it waiting for Send notes,",
    () {
      late FakeBackend backend;

      setUp(() async {
        backend = HarborIssues.backend();
        await _noteWaitsOn(backend, number, 'Which tide was it?');
      });

      testWidgets(
        "when it's opened in its list's place and Ctrl+Enter is pressed, "
        'then Release notes is given the note, and Send notes goes (A754).',
        (tester) async {
          await openLocalDatabase(tester, backend);
          final before = _sendNotes.evaluate().length;

          await ctrlEnter(tester);
          await settle(tester);

          expect(
            (
              before: before,
              given: backend.notesSent.join(', '),
              after: _sendNotes.evaluate().length,
            ),
            (before: 1, given: '${FakeBackend.issuePageOf(number)}', after: 0),
          );
        },
      );

      testWidgets("when it's opened beside its chat and Ctrl+Enter is pressed, "
          'then Release notes is given the note, and Send notes goes (A754).', (
        tester,
      ) async {
        await startOnReleaseNotes(tester, backend);
        await clickOpenIssue(tester);
        final before = _sendNotes.evaluate().length;

        await ctrlEnter(tester);
        await settle(tester);

        expect(
          (
            before: before,
            given: backend.notesSent.join(', '),
            after: _sendNotes.evaluate().length,
          ),
          (before: 1, given: '${FakeBackend.issuePageOf(number)}', after: 0),
        );
      });

      testWidgets(
        "when it's opened beside its chat, its box clicked, and Ctrl+Enter pressed with nothing written, "
        'then the note waits still, the key being the box\'s (A754).',
        (tester) async {
          await startOnReleaseNotes(tester, backend);
          await clickOpenIssue(tester);
          await tester.tap(boxField);
          await settle(tester);

          await ctrlEnter(tester);
          await settle(tester);

          expect(
            (
              given: backend.notesSent.length,
              waits: _sendNotes.evaluate().length,
            ),
            (given: 0, waits: 1),
          );
        },
      );

      testWidgets("when it's opened at a glance and Ctrl+Enter is pressed, "
          'then nothing is sent, the glance having no Send notes (A754).', (
        tester,
      ) async {
        await glanceLocalDatabase(tester, backend);

        await ctrlEnter(tester);
        await settle(tester);

        expect(
          (
            glance: issueGlance.evaluate().length,
            given: backend.notesSent.length,
          ),
          (glance: 1, given: 0),
        );
      });

      testWidgets(
        "when it's opened at a glance, Say what the tide was. written in its box on Note, and Ctrl+Enter pressed, "
        'then the note goes to its page, as Send note sends it (A754).',
        (tester) async {
          await glanceLocalDatabase(tester, backend);
          await turnBoxTo(tester, BoxSwitch.noteLabel);
          await tester.enterText(
            find.descendant(
              of: find.descendant(
                of: issueGlance,
                matching: find.byType(IssueBox),
              ),
              matching: find.byType(EditableText),
            ),
            'Say what the tide was.',
          );
          await settle(tester);

          await ctrlEnter(tester);
          await settle(tester);

          expect(threadOf(backend).last.words, 'Say what the tide was.');
        },
      );
    },
  );

  group(
    "Given harbor's #5983 in its list's place, your note on it waiting for Send notes, and beside it the review of PR #5602, which closes it,",
    () {
      late FakeBackend backend;

      setUp(() async {
        backend = _closedByPull();
        await _noteWaitsOn(
          backend,
          HarborIssues.poolTimeout.number,
          'Which tide was it?',
        );
      });

      testWidgets(
        "when the review is opened from the issue in a window as narrow as the phone's, and Ctrl+Enter is pressed, "
        "then the issue's note waits still, the review's screen over it (A754).",
        (tester) async {
          await startOnIssuesPhone(tester, backend, onPhone: false);
          await showIssueTab(tester, IssueTab.community);
          await tapIssueRow(tester, HarborIssues.poolTimeout.number);
          await tester.tap(
            inIssue(find.text('Closed by #5602', findRichText: true)),
          );
          await waitOutMotion(tester);
          final shows = phoneStack(tester).last;

          await ctrlEnter(tester);
          await waitOutMotion(tester);

          expect(
            (shows: shows, given: backend.notesSent.length),
            (shows: 'ReviewScreen', given: 0),
          );
        },
      );

      testWidgets(
        'when the issue is clicked and Ctrl+Enter is pressed, '
        "then its chat is given the issue's note, the review staying (A754).",
        (tester) async {
          await startOnIssues(tester, backend);
          await showIssueTab(tester, IssueTab.community);
          await clickIssueRow(tester, HarborIssues.poolTimeout.number);
          await settle(tester);
          await tester.tap(
            inIssue(find.text('Closed by #5602', findRichText: true)),
          );
          await letPageSettle(tester);

          await tester.tap(inIssue(find.byType(IssueHeadline)));
          await settle(tester);
          await ctrlEnter(tester);
          await settle(tester);

          expect(
            (given: backend.notesSent.join(', '), shows: desktopShows(tester)),
            (
              given:
                  '${FakeBackend.issuePageOf(HarborIssues.poolTimeout.number)}',
              shows: "a review beside #5983 in harbor's Issues",
            ),
          );
        },
      );
    },
  );

  group(
    "Given harbor's #5983 in its list's place, your note on it waiting for Send notes, and the review of PR #5602, which closes it, on its way beside it, the server not answering yet,",
    () {
      late FakeBackend backend;

      setUp(() async {
        backend = _closedByPull()..pullOpensAfter = Completer<void>().future;
        await _noteWaitsOn(
          backend,
          HarborIssues.poolTimeout.number,
          'Which tide was it?',
        );
      });

      /// Opens #5983 from its row, then the review from Closed by.
      Future<void> askForReview(WidgetTester tester) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.community);
        await clickIssueRow(tester, HarborIssues.poolTimeout.number);
        await settle(tester);
        await tester.tap(
          inIssue(find.text('Closed by #5602', findRichText: true)),
        );
        await waitOutMotion(tester);
      }

      testWidgets(
        "when the review's waiting place is clicked and Ctrl+Enter is pressed, "
        "then nothing is sent, the issue's note waiting still (A754).",
        (tester) async {
          await askForReview(tester);
          await tester.pump(onItsWayAfter);
          await waitOutMotion(tester);

          await tester.tapAt(
            tester.getCenter(find.textContaining('Reading the review')),
          );
          await waitOutMotion(tester);
          await ctrlEnter(tester);
          await waitOutMotion(tester);

          expect(
            (
              given: backend.notesSent.length,
              waits: _sendNotes.evaluate().length,
            ),
            (given: 0, waits: 1),
          );
        },
      );

      testWidgets('when the issue is clicked and Ctrl+Enter is pressed, '
          "then its chat is given the issue's note (A754).", (tester) async {
        await askForReview(tester);

        await tester.tap(inIssue(find.byType(IssueHeadline)));
        await waitOutMotion(tester);
        await ctrlEnter(tester);
        await waitOutMotion(tester);

        expect(backend.notesSent, [
          FakeBackend.issuePageOf(HarborIssues.poolTimeout.number),
        ]);
      });
    },
  );

  group(
    'Given harbor reading your fork, harbor-owner/harbor, your note Which deck? waiting on its #6150, and your note Which tide was it? waiting still on the #6150 of harbor-dev/harbor, which it read before,',
    () {
      late FakeBackend backend;
      late PageId source;
      late PageId fork;

      setUp(() async {
        backend = HarborIssues.backend(
          harbor: harborForked(
            source: _source,
            fork: _fork,
            ghDefault: _fork,
            reads: _source,
          ),
          others: {
            _fork: [HarborIssues.localDatabase],
          },
        );
        source = await _noteWaitsOn(backend, number, 'Which tide was it?');
        backend.pickedGitHub(MadeUp.harbor.id, _fork);
        fork = await _noteWaitsOn(backend, number, 'Which deck?');
      });

      testWidgets(
        "when #6150 is opened in its list's place and Ctrl+Enter is pressed, "
        "then the fork's note is given, and the source's waits still (A754).",
        (tester) async {
          await openLocalDatabase(tester, backend);

          await ctrlEnter(tester);
          await settle(tester);

          expect(
            (given: backend.notesSent.join(', '), apart: source != fork),
            (given: '$fork', apart: true),
          );
        },
      );
    },
  );
}
