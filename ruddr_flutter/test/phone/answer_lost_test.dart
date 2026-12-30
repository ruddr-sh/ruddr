import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';

import '../shell/answer_lost_test.dart' show builds, loseNextAnswer;
import '../shell/page_notes_test.dart' show drawnAt;
import '../shell/review_github_comment_test.dart' show inPending;
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_cards.dart';
import 'review_github_threads_test.dart' show inSheetThread, sheetGitHubThread;

// A note whose answer is lost on the phone (A338): your words in a PR's
// thread on GitHub, in the review's sheet, stay on their way, dimmed, and
// show once as the server takes them, as on the desktop; a Comment there,
// its box empty while it's on its way, shows once as your reply (A347).

/// Opens PR #212's review on the phone, on [backend], with any other
/// [overrides], and tvaldez's thread on GitHub in its sheet, from its
/// list's Threads.
Future<void> openGitHubThreadOnPhone(
  WidgetTester tester,
  FakeBackend backend, {
  List<Override> overrides = const [],
}) async {
  await openReviewOnPhone(tester, backend, overrides: overrides);
  await tester.tap(threadsKey);
  await letPageSettle(tester);
  await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
  await letPageSettle(tester);
}

/// GitHub's card in the sheet, and your talk's.
Finder get _gitHubs => gitHubCardIn(sheetGitHubThread);
Finder get _talk => talkCardIn(sheetGitHubThread);

void main() {
  readsSemantics();

  group(
    "Given PR #212's review open on the phone, your talk with Design pages in tvaldez's thread on GitHub opened by Ask in its sheet, the server at the app's build, and the server's answer to the next words lost past the app's wait,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend());

      testWidgets('when "Say it keeps nothing" is written in its box and sent, '
          'then the words stand in the sheet, dimmed as on their way.', (
        tester,
      ) async {
        loseNextAnswer(backend);
        await openGitHubThreadOnPhone(
          tester,
          backend,
          overrides: builds(backend, app: 1300, server: 1300),
        );
        await askDesignPages(tester, sheetGitHubThread);

        await sendIn(tester, _talk, 'Say it keeps nothing');

        expect(
          drawnAt(
            tester,
            inSheetThread(
              find.textContaining('Say it keeps nothing', findRichText: true),
            ),
          ),
          PendingDim.dim,
        );
      });

      testWidgets(
        'when "Say it keeps nothing" is written in its box and sent, and the server then takes it, '
        'then the sheet shows the words once, the server holding your note begun with them once.',
        (tester) async {
          final takes = loseNextAnswer(backend);
          await openGitHubThreadOnPhone(
            tester,
            backend,
            overrides: builds(backend, app: 1300, server: 1300),
          );
          await askDesignPages(tester, sheetGitHubThread);

          await sendIn(tester, _talk, 'Say it keeps nothing');
          takes.complete();
          await letPageSettle(tester);

          expect(
            inSheetThread(
              find.textContaining('Say it keeps nothing', findRichText: true),
            ),
            findsOneWidget,
          );
          expect(
            [
              for (final (_, entry) in backend.pageNotes)
                (entry.kind, entry.words),
            ],
            [(PageEntryKind.note, 'Say it keeps nothing')],
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub in its sheet, the server at the app's build, and the server's answer to your next reply there lost past the app's wait,",
    () {
      late FakeBackend backend;
      late Completer<void> takes;

      setUp(() {
        backend = PullReview.backend();
        takes = loseNextAnswer(backend);
      });

      testWidgets(
        'when "It keeps nothing." is written in its box and sent, '
        'then your reply stands on its way in its place, nothing said not sent.',
        (tester) async {
          await openGitHubThreadOnPhone(
            tester,
            backend,
            overrides: builds(backend, app: 1300, server: 1300),
          );

          await sendIn(tester, _gitHubs, 'It keeps nothing.');

          expect(
            (
              boxes: fieldOf(_gitHubs).evaluate().length,
              reply: inPending(
                sheetGitHubThread,
                find.textContaining('It keeps nothing.', findRichText: true),
              ).evaluate().length,
              notSent: inSheetThread(
                find.textContaining('Not sent'),
              ).evaluate().length,
            ),
            (boxes: 0, reply: 1, notSent: 0),
          );
        },
      );

      testWidgets(
        'when "It keeps nothing." is written in its box and sent, and the server then takes it, '
        "then your reply stands once under tvaldez's comment in the sheet, the server taking the one Comment.",
        (tester) async {
          await openGitHubThreadOnPhone(
            tester,
            backend,
            overrides: builds(backend, app: 1300, server: 1300),
          );

          await sendIn(tester, _gitHubs, 'It keeps nothing.');
          takes.complete();
          await letPageSettle(tester);

          expect(
            inPending(
              sheetGitHubThread,
              find.textContaining('It keeps nothing.', findRichText: true),
            ),
            findsOneWidget,
          );
          expect(backend.reviewComments, [
            (ReviewPage.id, 501, 'It keeps nothing.'),
          ]);
        },
      );
    },
  );
}
