import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewCommit;

import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/fixtures.dart';
import '../support/pages.dart' hide viewOf;
import '../support/phone.dart' show setWindowSize;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'issue_view_test.dart'
    show commentCard, issueScroll, viewOf, wholeIn, withComments;
import 'review_staged_test.dart' show commitRowInView, lensesAsked, shaOf;
import 'review_threads_stand_test.dart'
    show readsOf, sentBackend, takeCodeToCardFoot;
import 'review_outdated_test.dart' show clickRowInThreads;
import 'seen_in_front_test.dart' show issueComes, issueSeenTo;

// What a list shows is seen as it shows, whatever brought it into view
// (L572): your scroll, the list following its foot, or its room growing.
// An issue's comments, a review card's replies and a review's commits are
// each read so.

/// [issue] with a comment numbered 79000 that GitHub lists between its
/// first and its second.
IssueGlance withOneAfterTheFirst(IssueGlance issue) => IssueGlance(
  number: issue.number,
  title: issue.title,
  labels: issue.labels,
  url: issue.url,
  post: issue.post,
  comments: [
    issue.comments.first,
    IssueComment(
      id: 79000,
      login: 'ferrylane',
      at: issue.comments.first.at.add(const Duration(hours: 1)),
      body: 'A thought that lands above.',
    ),
    ...issue.comments.skip(1),
  ],
  login: issue.login,
);

/// Makes the window [by] taller, and lets what it moves stand.
Future<void> growWindow(WidgetTester tester, {required double by}) async {
  final size = tester.view.physicalSize;
  setWindowSize(tester, Size(size.width, size.height + by));
  await waitOutMotion(tester);
}

void main() {
  group(
    "Given harbor's #3410 with twenty comments, longer than its room, your place at its last, open in the PRs' place at its foot, Ruddr in front,",
    () {
      late FakeBackend backend;
      late FakeFrame frame;

      setUp(() {
        backend = backendWith([issueSeenTo(20, count: 20)]);
        frame = FakeFrame();
      });

      Future<void> showIssue(WidgetTester tester) async {
        await startOnHarbor(tester, backend, frame: frame);
        await clickBadge(tester, 3410);
        await clickInPlace(tester);
      }

      testWidgets('when a comment lands, '
          'then it stands whole in view, and the server hears it seen.', (
        tester,
      ) async {
        await showIssue(tester);

        await issueComes(tester, backend, issueSeenTo(20, count: 21));

        expect(
          (
            whole: wholeIn(tester, commentCard(21), viewOf(tester)),
            seen: [
              for (final (_, _, id) in backend.issuePlacesSent) id,
            ].join(', '),
          ),
          (whole: true, seen: '78021'),
        );
      });

      testWidgets('and a comment landed while another app was in front, '
          "when Ruddr's window takes the focus, "
          'then the server hears it seen.', (tester) async {
        await showIssue(tester);
        frame.focused.value = false;
        await deliver(tester);
        await issueComes(tester, backend, issueSeenTo(20, count: 21));

        frame.focused.value = true;
        await deliver(tester);
        await waitOutMotion(tester);

        expect(backend.issuePlacesSent, [(MadeUp.harbor.id, 3410, 78021)]);
      });

      testWidgets('when a comment lands above what you read, '
          'then the server hears nothing seen.', (tester) async {
        await showIssue(tester);

        await issueComes(
          tester,
          backend,
          withOneAfterTheFirst(
            withComments(20),
          ).seenTo(withComments(20).comments.last),
        );

        expect(backend.issuePlacesSent, isEmpty);
      });

      testWidgets('scrolled 400 pixels up from it, '
          'when a comment lands under what shows, '
          'then the server hears nothing seen.', (tester) async {
        await showIssue(tester);
        final scroll = issueScroll(tester).position;
        scroll.jumpTo(scroll.pixels - 400);
        await waitOutMotion(tester);

        await issueComes(tester, backend, issueSeenTo(20, count: 21));

        expect(backend.issuePlacesSent, isEmpty);
      });

      testWidgets(
        'scrolled 400 pixels up from it, and a comment landed under what shows, '
        'when the window grows until it shows, '
        'then the server hears it seen.',
        (tester) async {
          await showIssue(tester);
          final scroll = issueScroll(tester).position;
          scroll.jumpTo(scroll.pixels - 400);
          await waitOutMotion(tester);
          await issueComes(tester, backend, issueSeenTo(20, count: 21));

          await growWindow(tester, by: 700);

          expect(backend.issuePlacesSent, [(MadeUp.harbor.id, 3410, 78021)]);
        },
      );
    },
  );

  group(
    "Given a review given the window, your note on lines 42 to 43 in words longer than its card holds, its agent's reply read, you out of its thread,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = sentBackend([
          PageEntry(
            kind: PageEntryKind.note,
            at: ReviewPage.note.at,
            id: 'n1',
            note: 'n1',
            words: List.filled(
              160,
              'The picker keeps the model you pick until you pick another.',
            ).join(' '),
            path: ReviewPage.note.path,
            text: ReviewPage.note.text,
            address: ReviewPage.note.address,
          ),
          ReviewPage.reply,
          PageEntry(
            kind: PageEntryKind.read,
            at: DateTime(2026, 11, 6, 13, 56),
            note: 'n1',
            upTo: 2,
          ),
        ]);
      });

      Future<Finder> standOutOfIt(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await clickRowInThreads(tester, 'Lines 42–43  picker.dart');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);
        return noteCardOf('n1');
      }

      testWidgets("its card at its foot, when its agent's next reply comes, "
          "then your note's thread is read.", (tester) async {
        final card = await standOutOfIt(tester);
        await takeCodeToCardFoot(tester, card);

        backend.replyInPageNote(ReviewPage.id, 'n1', 'Kept once, in v2.');
        await letPageSettle(tester);

        expect(
          (
            foot:
                tester.getRect(card).bottom <=
                tester.getRect(reviewPill).top + .5,
            reads: readsOf(backend),
          ),
          (foot: true, reads: 'n1'),
        );
      });
    },
  );

  group(
    'Given a review sent in stages, of 40 commits, its list turned to Commits, the server holding the lenses it reads,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            for (var n = 1; n <= 40; n++)
              addedFile('lib/f$n.dart', 'f$n', ['f$n();'], by: shaOf(n)),
          ],
          commits: [
            for (var n = 1; n <= 40; n++)
              ReviewCommit(
                sha: shaOf(n),
                subject: 'feat: Add f$n',
                author: 'app-implementer',
                at: DateTime.utc(2026, 11, 28, 9, n),
                files: ['lib/f$n.dart'],
                changes: ['f$n'],
              ),
          ],
        );
      });

      testWidgets(
        'when the window grows, '
        'then each commit whose row it brings into view has its lens asked.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewLensesWait.add(held.future);
          await startWithReview(tester, backend, size: desktopDrawing);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          bool shows(int n) => commitRowInView(tester, 'Add f$n');
          final before = [
            for (var n = 1; n <= 40; n++)
              if (shows(n)) n,
          ];

          await growWindow(tester, by: 300);

          final asked = lensesAsked(backend);
          final brought = [
            for (var n = 1; n <= 40; n++)
              if (shows(n) && !before.contains(n)) n,
          ];
          expect(
            (
              brought: brought.isNotEmpty,
              unasked: [
                for (final n in brought)
                  if (!asked.contains(shaOf(n))) n,
              ].join(', '),
            ),
            (brought: true, unasked: ''),
          );
        },
      );
    },
  );
}
