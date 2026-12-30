import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/review_github_threads_captures_test.dart'
    show answered, outdatedOnGitHub, talkedOver, yourReply, yourReplyPending;
import '../support/captures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/thread_cards.dart' show gitHubCardIn, writeIn;
import 'review_github_threads_test.dart' show sheetGitHubThread;

// A capture of a PR's thread on GitHub on the phone, for the coordinator to hold
// to page 154's phone (A786; thread-apart/p1 A): tvaldez's thread in the page's
// sheet as its two cards, GitHub's with the reply its agent drafted, and your
// talk's under it; tvaldez's thread outdated, quoting its lines as they were
// (A223); your reply written in the box of GitHub's card, and in your review,
// Pending under tvaldez's comment (A339). The desktop's are in
// test/shell/review_github_threads_captures_test.dart.

void main() {
  readsSemantics();

  testWidgets(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub with your talk and a draft, in the light theme, "
    "when its list's Threads and the thread's row are tapped and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, talkedOver());
      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
      await letPageSettle(tester);

      final size = await captureWindow(
        tester,
        'review-github-thread-phone.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub outdated, in the light theme, "
    "when its list's Threads and the thread's row are tapped and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, outdatedOnGitHub());
      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Lines 12–13  picker.dart')));
      await letPageSettle(tester);

      final size = await captureWindow(
        tester,
        'review-github-outdated-phone.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub with your talk, in the light theme, "
    "when its list's Threads and the thread's row are tapped, your reply written in the box of GitHub's card, and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, answered());
      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
      await letPageSettle(tester);
      await writeIn(tester, gitHubCardIn(sheetGitHubThread), yourReply);

      final size = await captureWindow(
        tester,
        'review-github-comment-phone.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub with your talk and your reply in your review, Pending, in the light theme, "
    "when its list's Threads and the thread's row are tapped and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, yourReplyPending());
      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
      await letPageSettle(tester);

      final size = await captureWindow(
        tester,
        'review-github-pending-phone.light',
      );

      expect(size, phoneDrawing);
    },
  );
}
