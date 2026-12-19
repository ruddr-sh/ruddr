import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show reviewPageViewOf;

import '../shell/review_agent_notes_test.dart' show countIn, onLines42To43;
import '../support/captures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_agent_notes_test.dart' show sheetThread;

// Captures of its agent's own note on a review's lines on the phone (S333;
// A231), for the coordinator to hold to review.md: the review's sheet on
// its thread, the agent's words with Design pages' face and its dot, and
// the box to answer them.

/// The review on the phone, its sheet on Design pages' agent's own note on
/// lines 42 to 43, which you hadn't read.
Future<void> showAgentNoteOnPhone(WidgetTester tester) async {
  await openReviewOnPhone(
    tester,
    ReviewPage.backend(
      view: reviewPageViewOf(ReviewPage.id, [onLines42To43()], unread: ['n2']),
    ),
  );
  await tester.tap(threadsKey);
  await letPageSettle(tester);
  await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given the review on the phone, its sheet on Design pages' agent's own note on lines 42 to 43, in the light theme, "
    'when the window is captured, '
    "then the capture shows the sheet on its thread, the agent's words in it.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentNoteOnPhone(tester);

      await captureWindow(tester, 'review-agent-note-phone.light');

      expect(
        countIn(
          sheetThread,
          find.text(
            'A second pick of the same model keeps it again.',
            findRichText: true,
          ),
        ),
        1,
      );
    },
  );

  testWidgets(
    "Given the review on the phone, its sheet on Design pages' agent's own note on lines 42 to 43, in the dark theme, "
    'when the window is captured, '
    "then the capture shows the sheet on its thread, the agent's words in it.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAgentNoteOnPhone(tester);

      await captureWindow(tester, 'review-agent-note-phone.dark');

      expect(
        countIn(
          sheetThread,
          find.text(
            'A second pick of the same model keeps it again.',
            findRichText: true,
          ),
        ),
        1,
      );
    },
  );
}
