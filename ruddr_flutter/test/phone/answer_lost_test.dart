import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';

import '../shell/answer_lost_test.dart' show builds, loseNextAnswer;
import '../shell/page_notes_test.dart' show drawnAt;
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/reviews.dart';
import 'review_github_threads_test.dart' show inSheetThread;

// A note whose answer is lost on the phone (A338): your words in a PR's
// thread on GitHub, in the review's sheet, stay on their way, dimmed, and
// show once as the server takes them, as on the desktop.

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

/// Writes [words] in the sheet's thread's box and sends them, and waits
/// out what that moves.
Future<void> sendInSheetThread(WidgetTester tester, String words) async {
  await tester.enterText(inSheetThread(find.byType(EditableText)), words);
  // Send glides in beside the box's switch as words come (A339).
  await letPageSettle(tester);
  await tester.tap(inSheetThread(find.bySemanticsLabel('Send')));
  await letPageSettle(tester);
}

void main() {
  group(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub in its sheet, no words of yours in it, the server at the app's build, and the server's answer to the next words lost past the app's wait,",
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

        await sendInSheetThread(tester, 'Say it keeps nothing');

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

          await sendInSheetThread(tester, 'Say it keeps nothing');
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
}
