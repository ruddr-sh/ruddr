import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';

import '../support/captures.dart';
import '../support/pages.dart' show wideWindow;
import '../support/pull_requests.dart';
import '../support/system.dart';

// An issue opened in the PRs' place captured (A432; design page 106's
// `#issue`, its states `a`, `reply` and `draft`), harbor's #3410 with its
// post and comments, at the page's 1280 × 800, light and dark, for the
// coordinator to hold to the page: opened, and at its foot, as it opens
// once you've seen it all, with your reply waiting, and with Docs pass's
// draft of it; opened, in a wide window too (L612). Its glance is
// project_prs_captures_test's.

/// [issue] as you left it, your place at its last comment, so that it
/// opens at its foot, your reply's card in view.
IssueGlance seenWhole(IssueGlance issue) => issue.seenTo(issue.comments.last);

void main() {
  testWidgets(
    "Given harbor's PRs in page 98's shapes, #3410 read with its post and comments, and the light theme, "
    "when #3410 opens in the PRs' place from its glance and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(
        tester,
        HarborPulls.backend(
          HarborPulls.all,
          issues: [HarborPulls.glances[3410]!],
        ),
      );
      await clickBadge(tester, 3410);
      await clickInPlace(tester);

      final size = await captureWindow(tester, 'issue-opened');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs in page 98's shapes, #3410 read with its post and comments, and the dark theme, "
    "when #3410 opens in the PRs' place from its glance and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(
        tester,
        HarborPulls.backend(
          HarborPulls.all,
          issues: [HarborPulls.glances[3410]!],
        ),
      );
      await clickBadge(tester, 3410);
      await clickInPlace(tester);

      final size = await captureWindow(tester, 'issue-opened.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs in page 98's shapes in a window 1920 wide, #3410 read with its post and comments, and the light theme, "
    "when #3410 opens in the PRs' place from its glance and the window is captured, "
    'then the capture is as wide as that window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(
        tester,
        HarborPulls.backend(
          HarborPulls.all,
          issues: [HarborPulls.glances[3410]!],
        ),
        window: wideWindow,
      );
      await clickBadge(tester, 3410);
      await clickInPlace(tester);

      final size = await captureWindow(tester, 'issue-opened-wide');

      expect(size, wideWindow);
    },
  );

  testWidgets(
    "Given harbor's PRs in page 98's shapes in a window 1920 wide, #3410 read with its post and comments, and the dark theme, "
    "when #3410 opens in the PRs' place from its glance and the window is captured, "
    'then the capture is as wide as that window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(
        tester,
        HarborPulls.backend(
          HarborPulls.all,
          issues: [HarborPulls.glances[3410]!],
        ),
        window: wideWindow,
      );
      await clickBadge(tester, 3410);
      await clickInPlace(tester);

      final size = await captureWindow(tester, 'issue-opened-wide.dark');

      expect(size, wideWindow);
    },
  );

  testWidgets(
    "Given harbor's PRs in page 98's shapes, your reply to #3410 waiting for Post, your place at its last comment, and the light theme, "
    "when #3410 opens in the PRs' place from its glance and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(
        tester,
        HarborPulls.backend(
          HarborPulls.all,
          issues: [seenWhole(HarborPulls.glances[3410]!.replied(yourReply))],
        ),
      );
      await clickBadge(tester, 3410);
      await clickInPlace(tester);

      final size = await captureWindow(tester, 'issue-opened-reply');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs in page 98's shapes, your reply to #3410 waiting for Post, your place at its last comment, and the dark theme, "
    "when #3410 opens in the PRs' place from its glance and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(
        tester,
        HarborPulls.backend(
          HarborPulls.all,
          issues: [seenWhole(HarborPulls.glances[3410]!.replied(yourReply))],
        ),
      );
      await clickBadge(tester, 3410);
      await clickInPlace(tester);

      final size = await captureWindow(tester, 'issue-opened-reply.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs in page 98's shapes, Docs pass's draft of your reply to #3410 waiting, your place at its last comment, and the light theme, "
    "when #3410 opens in the PRs' place from its glance and the window is captured, "
    'then the capture is the size of a desktop drawing (n33).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(
        tester,
        HarborPulls.backend(
          HarborPulls.all,
          issues: [
            seenWhole(HarborPulls.glances[3410]!.replied(docsPassDraft)),
          ],
        ),
      );
      await clickBadge(tester, 3410);
      await clickInPlace(tester);

      final size = await captureWindow(tester, 'issue-opened-draft');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs in page 98's shapes, Docs pass's draft of your reply to #3410 waiting, your place at its last comment, and the dark theme, "
    "when #3410 opens in the PRs' place from its glance and the window is captured, "
    'then the capture is the size of a desktop drawing (n33).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(
        tester,
        HarborPulls.backend(
          HarborPulls.all,
          issues: [
            seenWhole(HarborPulls.glances[3410]!.replied(docsPassDraft)),
          ],
        ),
      );
      await clickBadge(tester, 3410);
      await clickInPlace(tester);

      final size = await captureWindow(tester, 'issue-opened-draft.dark');

      expect(size, desktopDrawing);
    },
  );
}
