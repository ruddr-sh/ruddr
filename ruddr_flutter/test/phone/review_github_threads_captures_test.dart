import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/review_github_threads_captures_test.dart' show talkedOver;
import '../support/captures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/reviews.dart';
import '../support/system.dart';

// A capture of a PR's thread on GitHub on the phone (A197), for the
// coordinator to hold to round 2's pthread: tvaldez's thread in the page's
// sheet, your talk and the reply its agent drafted under its comment, and
// Draft comment under its box. The desktop's are in
// test/shell/review_github_threads_captures_test.dart.

void main() {
  testWidgets(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub with your talk and a draft, in the light theme, "
    "when its list's Threads and the thread's row are tapped and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, talkedOver());
      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('Lines 42–43  picker.dart')));
      await letPageSettle(tester);

      final size = await captureWindow(
        tester,
        'review-github-thread-phone.light',
      );

      expect(size, phoneDrawing);
    },
  );
}
