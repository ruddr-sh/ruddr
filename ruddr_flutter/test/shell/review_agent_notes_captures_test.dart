import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show reviewPageViewOf;
import 'package:ruddr_flutter/src/model/page.dart';

import 'package:ruddr_flutter/src/widgets/unread_dot.dart';

import '../support/captures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_agent_notes_test.dart'
    show answerInCard, card, countIn, folded, onLines42To43, openFolded;

// Captures of its agent's own note on a review's lines (S333; A231), for
// the coordinator to hold to review.md: given the window, folded under
// lines 42 to 43 with Design pages' face and its dot, unread; then open,
// your words and the agent's reply after its note. The phone's are in
// test/phone/review_agent_notes_captures_test.dart.

/// The review given the window, its notes going at once, with Design
/// pages' agent's own note on lines 42 to 43, which you haven't read; and
/// the backend it shows.
Future<FakeBackend> showAgentNote(WidgetTester tester) async {
  final backend = ReviewPage.backend(
    row: ReviewPage.row.copyWith(notes: PageNotes.atOnce),
    view: reviewPageViewOf(ReviewPage.id, [onLines42To43()], unread: ['n2']),
  );
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  return backend;
}

/// The same, its card open, your words sent in it and its agent's reply
/// after them.
Future<void> showAgentNoteAnswered(WidgetTester tester) async {
  final backend = await showAgentNote(tester);
  await openFolded(tester);
  await answerInCard(tester, 'Keep it once, then.');
  backend.replyInPageNote(ReviewPage.id, 'n2', 'Kept once, in v2.');
  // The reply opens in, then the card grows to hold it.
  await letPageSettle(tester);
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    "Given the review given the window, Design pages' agent's own note on lines 42 to 43 folded, which you haven't read, in the light theme, "
    'when the window is captured, '
    "then the capture shows the agent's note folded under its lines, with its dot.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentNote(tester);

      await captureWindow(tester, 'review-agent-note.light');

      expect(
        (
          folded: folded.evaluate().length,
          dots: countIn(folded, find.byType(UnreadDot)),
        ),
        (folded: 1, dots: 1),
      );
    },
  );

  testWidgets(
    "Given the review given the window, Design pages' agent's own note on lines 42 to 43 folded, which you haven't read, in the dark theme, "
    'when the window is captured, '
    "then the capture shows the agent's note folded under its lines, with its dot.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAgentNote(tester);

      await captureWindow(tester, 'review-agent-note.dark');

      expect(
        (
          folded: folded.evaluate().length,
          dots: countIn(folded, find.byType(UnreadDot)),
        ),
        (folded: 1, dots: 1),
      );
    },
  );

  testWidgets(
    "Given the review given the window, Design pages' agent's own note on lines 42 to 43 open, your words and its agent's reply after it, in the light theme, "
    'when the window is captured, '
    "then the capture shows its card with the agent's note, your words and its reply.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentNoteAnswered(tester);

      await captureWindow(tester, 'review-agent-note-answered.light');

      expect(
        [
          for (final words in const [
            'A second pick of the same model keeps it again.',
            'Keep it once, then.',
            'Kept once, in v2.',
          ])
            countIn(card, find.text(words, findRichText: true)),
        ],
        [1, 1, 1],
      );
    },
  );

  testWidgets(
    "Given the review given the window, Design pages' agent's own note on lines 42 to 43 open, your words and its agent's reply after it, in the dark theme, "
    'when the window is captured, '
    "then the capture shows its card with the agent's note, your words and its reply.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAgentNoteAnswered(tester);

      await captureWindow(tester, 'review-agent-note-answered.dark');

      expect(
        [
          for (final words in const [
            'A second pick of the same model keeps it again.',
            'Keep it once, then.',
            'Kept once, in v2.',
          ])
            countIn(card, find.text(words, findRichText: true)),
        ],
        [1, 1, 1],
      );
    },
  );
}
