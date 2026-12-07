import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/answered.dart';
import '../support/answered_fixtures.dart';
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures for design page 62's check (review-threads/p2 B; its *Where its
// agent answered*, state b): Design pages' chat as the app reopens it once
// its agent answered your note on its review and replied in your note's
// thread on the decisions page, neither read, the bar over its box naming
// each, at the desktop's size. The words, titles and paths are the
// fixtures' own, made up.

void main() {
  testWidgets(
    "Given Design pages' agent answered your note on its review at 13:55, then replied in your note's thread on the decisions page at 14:03, neither read, in the light theme, "
    'when the app opens on Design pages and the window is captured, '
    'then the bar over its box names picker.dart 42–43, then Decisions page.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      var at = DateTime(2026, 11, 6, 13, 55);
      final backend = AnsweredChat.backend(clock: Clock(() => at));
      backend.replyInPageNote(ReviewPage.id, 'n1', AnsweredChat.reviewReply);
      at = DateTime(2026, 11, 6, 14, 3);
      backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);

      await startWithReview(tester, backend);
      await captureWindow(tester, 'answered-bar.light');

      expect(chipsOf(tester), ['picker.dart 42–43', 'Decisions page']);
    },
  );

  testWidgets(
    "Given Design pages' agent answered your note on its review at 13:55, then replied in your note's thread on the decisions page at 14:03, neither read, in the dark theme, "
    'when the app opens on Design pages and the window is captured, '
    'then the bar over its box names picker.dart 42–43, then Decisions page.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      var at = DateTime(2026, 11, 6, 13, 55);
      final backend = AnsweredChat.backend(clock: Clock(() => at));
      backend.replyInPageNote(ReviewPage.id, 'n1', AnsweredChat.reviewReply);
      at = DateTime(2026, 11, 6, 14, 3);
      backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);

      await startWithReview(tester, backend);
      await captureWindow(tester, 'answered-bar.dark');

      expect(chipsOf(tester), ['picker.dart 42–43', 'Decisions page']);
    },
  );
}
