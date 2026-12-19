import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';

import '../shell/review_github_threads_captures_test.dart'
    show onComment, outdatedOnGitHub, talkedOver, yourReply, yourReplyPending;
import '../support/captures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// A capture of a PR's thread on GitHub on the phone (A197), for the
// coordinator to hold to round 2's pthread: tvaldez's thread in the page's
// sheet, your talk and the reply its agent drafted under its comment, and
// Draft comment under its box; tvaldez's thread outdated, quoting its
// lines as they were (A223); and for page 88 (A339), the sheet's box on
// Comment with your reply written in it, and your reply in your review
// standing Pending under tvaldez's comment. The desktop's are in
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
    "Given PR #212's review open on the phone, its box on Comment, tvaldez's thread on GitHub with your talk, in the light theme, "
    "when its list's Threads and the thread's row are tapped, your reply written in the sheet's box, and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, await onComment());
      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
      await letPageSettle(tester);
      await tester.enterText(
        inReviewSheet(find.byType(EditableText)),
        yourReply,
      );
      await letPageSettle(tester);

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
