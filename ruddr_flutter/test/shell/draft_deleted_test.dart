import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/notes_state.dart'
    show noteToastProvider;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show NoteCard, PendingReply;
import 'package:ruddr_flutter/src/widgets/toast.dart' show ToastBody;

import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'issue_glance_test.dart' show clickInGlance, pendingWords;
import 'review_github_comment_test.dart' show inPending, pendingIn;
import 'review_github_threads_test.dart' show gitHubCard, openGitHubThread;

// What you wrote for GitHub and delete before you post it (A670): wherever
// you delete it, the toast says what it was over its first line, and its Undo
// brings it back. A row under Unposted is held in project_unposted_test.

/// What the toast that stands says, its head and its line; null for none.
String? toastSays(WidgetTester tester) {
  final body = find.byType(ToastBody);
  if (body.evaluate().isEmpty) return null;
  final ToastBody(:head, :line) = tester.widget(body);
  return '${(head as Text).data}: ${(line! as Text).data}';
}

/// The note in tvaldez's thread on GitHub that asked for a reply, and the
/// reply its agent drafted, [words].
List<PageEntry> replyDrafted(String words) => [
  PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 23, 11),
    id: 'n4',
    note: 'n4',
    words: '',
    path: '${ReviewPage.picker}:42-43',
    github: 501,
    asksDraft: true,
  ),
  PageEntry(
    kind: PageEntryKind.draft,
    at: DateTime(2026, 11, 23, 11, 2),
    id: 'n5',
    note: 'n4',
    words: words,
  ),
];

void main() {
  readsSemantics();

  group(
    'Given PR #212\'s review given the window, and your reply "It keeps nothing.", then "Ask it to.", waiting in tvaldez\'s thread, opened,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: replyDrafted('It keeps nothing.\n\nAsk it to.'),
        ),
      );

      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await openGitHubThread(tester);
      }

      Future<void> delete(WidgetTester tester) async {
        await tester.tap(
          inPending(gitHubCard, find.bySemanticsLabel('Delete')),
        );
        await letPageSettle(tester);
      }

      testWidgets('when its Delete is clicked, '
          'then it goes, the toast saying so over its first line (A670).', (
        tester,
      ) async {
        await open(tester);

        await delete(tester);

        expect(
          (
            waiting: pendingIn(gitHubCard).evaluate().length,
            toast: toastSays(tester),
          ),
          (waiting: 0, toast: 'Reply deleted: It keeps nothing.'),
        );
      });

      testWidgets("when its Delete is clicked, then the toast's Undo, "
          'then it waits there again, and the toast goes (A670).', (
        tester,
      ) async {
        await open(tester);
        await delete(tester);

        await tester.tap(find.text('Undo'));
        await letPageSettle(tester);

        expect(
          (
            words: inPending(
              gitHubCard,
              find.textContaining('Ask it to.', findRichText: true),
            ).evaluate().length,
            toast: toastSays(tester),
          ),
          (words: 1, toast: null),
        );
      });

      testWidgets('when its Delete is clicked, the server older than the app, '
          'then it goes, with no toast to undo it by (A670).', (tester) async {
        backend.lacks.add('unposted.dropDraft');
        await open(tester);

        await delete(tester);

        expect(
          (
            waiting: pendingIn(gitHubCard).evaluate().length,
            toast: toastSays(tester),
          ),
          (waiting: 0, toast: null),
        );
      });

      testWidgets('when its Delete is clicked and the server refuses it, '
          'then it waits still, and the toast says why (A670).', (
        tester,
      ) async {
        backend.unpostedRefusal = 'the review is being posted';
        await open(tester);

        await delete(tester);
        final reported = tester.takeException();

        expect(
          (
            waiting: pendingIn(gitHubCard).evaluate().length,
            said: find.text('the review is being posted').evaluate().length,
            reported: reported is Refused,
          ),
          (waiting: 1, said: 1, reported: true),
        );
      });
    },
  );

  group(
    "Given PR #212's review given the window, and the comment its agent drafted on the picker's lines 42 to 43, in your note's thread, opened,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
        ),
      );

      Finder draft() => inReviewCode(find.byType(PendingReply));

      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await openWhole(tester, inReviewCode(find.byType(NoteCard)));
      }

      Future<void> delete(WidgetTester tester) async {
        await tester.tap(
          find.descendant(
            of: draft(),
            matching: find.bySemanticsLabel('Delete'),
          ),
        );
        await letPageSettle(tester);
      }

      testWidgets('when its Delete is clicked, '
          'then it goes, the toast saying so over its first line (A670).', (
        tester,
      ) async {
        await open(tester);

        await delete(tester);

        expect(
          (waiting: draft().evaluate().length, toast: toastSays(tester)),
          (
            waiting: 0,
            toast: 'Comment deleted: ${PullReview.lineDrafted.words}',
          ),
        );
      });

      testWidgets("when its Delete is clicked, then the toast's Undo, "
          'then it waits there again, and the toast goes (A670).', (
        tester,
      ) async {
        await open(tester);
        await delete(tester);

        await tester.tap(find.text('Undo'));
        await letPageSettle(tester);

        expect(
          (waiting: draft().evaluate().length, toast: toastSays(tester)),
          (waiting: 1, toast: null),
        );
      });
    },
  );

  group('Given #3410 at a glance, your reply to it waiting for Post,', () {
    late FakeBackend backend;

    setUp(
      () => backend = backendWith([
        HarborPulls.glances[3410]!.replied(yourReply),
      ]),
    );

    testWidgets('when its Delete is clicked, '
        'then it goes, the toast saying so over its first line (A670).', (
      tester,
    ) async {
      await startOnHarbor(tester, backend, window: tallWindow);
      await clickBadge(tester, 3410);

      await clickInGlance(tester, 'Delete');

      expect(
        (waiting: pendingWords(tester), toast: toastSays(tester)),
        (waiting: null, toast: 'Reply deleted: ${yourReply.words}'),
      );
    });

    testWidgets("when its Delete is clicked, then the toast's Undo, "
        'then it waits there again (A670).', (tester) async {
      await startOnHarbor(tester, backend, window: tallWindow);
      await clickBadge(tester, 3410);
      await clickInGlance(tester, 'Delete');

      await tester.tap(find.text('Undo'));
      await settle(tester);

      expect(pendingWords(tester), yourReply.words);
    });
  });

  group(
    "Given a draft you deleted, its toast up, and the server out of reach since,",
    () {
      late _Unreached backend;
      late ProviderContainer window;

      setUp(() async {
        backend = _Unreached();
        window = ProviderContainer.test(
          overrides: [backendProvider.overrideWithValue(backend)],
        )..listen(noteToastProvider, (_, _) {});
        await window
            .read(noteToastProvider.notifier)
            .deleteUnposted(
              (_) async => 'what it took',
              said: 'Comment deleted',
              line: 'Moor it at the pier.',
            );
        backend.away = true;
      });

      test('when you press its Undo, and the server is back, '
          'then what it took is brought back (A670).', () async {
        window.read(noteToastProvider.notifier).undoUnposted('what it took');
        await pumpEventQueue();
        final before = [...backend.unpostedRestored];

        backend.away = false;
        backend.reach.heardAgain.value++;
        await pumpEventQueue();

        expect(
          (before: before.length, after: backend.unpostedRestored.join()),
          (before: 0, after: 'what it took'),
        );
      });
    },
  );
}

/// A server that nothing reaches while it's [away].
class _Unreached extends FakeBackend {
  var away = false;

  @override
  Future<void> restoreUnposted(String dropped) async {
    if (away) throw const OutOfReach();
    await super.restoreUnposted(dropped);
  }
}
