import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show AgentMessage;
import 'package:ruddr_flutter/src/shell/github_door.dart' show GitHubDoor;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageBar;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;

import '../fidelity/pages_test.dart' show decodeStill;
import '../support/app.dart' show FakeFrame;
import '../support/captures.dart';
import '../support/glances.dart';
import '../support/issue_beside.dart' show startOnReleaseNotes;
import '../support/issues.dart';
import '../support/keys.dart' show findTip;
import '../support/pages.dart';
import '../support/pull_asks.dart' show HarborAsk, openPullFromRow;
import '../support/pull_closes.dart' show closingBackend;
import '../support/pull_requests.dart' show HarborPulls, startOnHarbor;
import '../support/reviews.dart' show inReview;
import '../support/semantics.dart' show readsSemantics;
import '../support/system.dart';
import 'review_github_threads_test.dart' show restOn;
import 'site_clicks_test.dart' show glanceBox;

// What Shift+click opens at a glance (A808; live.md, *A Glance*), for the
// coordinator to hold to page 50's `.gl`: GitHub's page of a pull request over
// its review, a site and an issue over the chat, light and dark, and the tip of
// a door marked ↗.

final _tables = Uri.parse('https://tides.example/tables');
final _berths = Uri.parse('https://github.com/harbor-dev/harbor/issues/6150');

/// The door to GitHub in the review's bar.
Finder get _door => inReview(
  find.descendant(
    of: find.byType(PageBar),
    matching: findTip(GitHubDoor.label),
  ),
);

/// Draws harbor's PR #5602's review beside the PRs in [brightness].
Future<void> _drawReview(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startOnHarbor(
    tester,
    closingBackend(closes: [HarborPulls.issues[4007]!]),
    overrides: [pageWebProvider.overrideWithValue(siteWeb())],
    frame: FakeFrame(),
  );
  await openPullFromRow(tester, 5602);
}

/// Draws Release notes in [brightness], its agent's last message linking a tide
/// table and harbor's #6150, and [link] of it Shift+clicked.
Future<void> _glanceOverChat(
  WidgetTester tester,
  Brightness brightness, {
  required String link,
}) async {
  setSystemBrightness(tester, brightness);
  await startOnReleaseNotes(
    tester,
    HarborIssues.backend(
      threads: {
        HarborAsk.releaseNotes.id: [
          for (var line = 1; line <= 12; line++)
            AgentMessage(
              id: 'line$line',
              at: HarborIssues.ago(Duration(hours: 40 - line)),
              text: 'Berth $line has its tide, read from the harbor wall.',
            ),
          AgentMessage(
            id: 'links',
            at: HarborIssues.ago(const Duration(hours: 1)),
            text: 'See [the tables]($_tables) and [the berth path]($_berths).',
          ),
        ],
      },
    ),
    overrides: [pageWebProvider.overrideWithValue(siteWeb())],
  );
  await shiftClickLink(tester, link);
  await decodeStill(tester, within: glanceBox);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given GitHub's page of PR #5602 at a glance over its review, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _drawReview(tester, Brightness.light);
      await shiftClick(tester, _door);
      await decodeStill(tester, within: glanceBox);

      final size = await captureWindow(tester, 'glance-over-review.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given GitHub's page of PR #5602 at a glance over its review, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _drawReview(tester, Brightness.dark);
      await shiftClick(tester, _door);
      await decodeStill(tester, within: glanceBox);

      final size = await captureWindow(tester, 'glance-over-review.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a tide table at a glance over the chat whose agent linked it, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _glanceOverChat(tester, Brightness.light, link: 'the tables');

      final size = await captureWindow(tester, 'glance-over-chat.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a tide table at a glance over the chat whose agent linked it, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _glanceOverChat(tester, Brightness.dark, link: 'the tables');

      final size = await captureWindow(tester, 'glance-over-chat.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 at a glance over the chat whose agent linked it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _glanceOverChat(tester, Brightness.light, link: 'the berth path');

      final size = await captureWindow(tester, 'glance-issue-over-chat.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 at a glance over the chat whose agent linked it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _glanceOverChat(tester, Brightness.dark, link: 'the berth path');

      final size = await captureWindow(tester, 'glance-issue-over-chat.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #5602's review, the pointer resting on Open on GitHub in its bar, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _drawReview(tester, Brightness.light);
      await restOn(tester, _door);

      final size = await captureWindow(tester, 'glance-door-tip.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #5602's review, the pointer resting on Open on GitHub in its bar, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _drawReview(tester, Brightness.dark);
      await restOn(tester, _door);

      final size = await captureWindow(tester, 'glance-door-tip.dark');

      expect(size, desktopDrawing);
    },
  );
}
