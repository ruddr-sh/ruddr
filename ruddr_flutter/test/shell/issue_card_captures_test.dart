import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/issue_card.dart';
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/phone_issues.dart';
import '../support/pull_asks.dart' show HarborAsk;
import '../support/system.dart';

// An issue's card in its chat beside a review's, captured (A688), on the
// desktop and the phone, light and dark: Release notes, which has a PR's
// review, then was started on #6021 with words of yours, for the coordinator
// to hold the one card to the other.

/// Release notes' chat with both cards.
FakeBackend _both() => backendTalking([
  PageCard(
    id: 'page:9',
    at: HarborIssues.ago(const Duration(hours: 2)),
    page: HarborAsk.page,
  ),
  AgentMessage(
    id: 'm1',
    at: HarborIssues.ago(const Duration(minutes: 90)),
    text: 'I left three notes on its lines.',
  ),
  cliFlagCard(ago: const Duration(hours: 1)),
  YourMessage(
    id: 'm2',
    at: HarborIssues.ago(const Duration(minutes: 59)),
    text: 'Start at the flag parser.',
  ),
]);

Future<void> _openOnDesktop(WidgetTester tester) async {
  await startOnIssues(tester, _both());
  await showChat(tester, HarborAsk.releaseNotes.id);
  await settle(tester);
}

Future<void> _openOnPhone(WidgetTester tester) async {
  await startOnIssuesPhone(tester, _both(), page: null);
  await showChat(tester, HarborAsk.releaseNotes.id);
  await settle(tester);
}

void main() {
  testWidgets(
    "Given Release notes with a review's card and #6021's, and the light theme, "
    'when it opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _openOnDesktop(tester);

      final size = await captureWindow(tester, 'issue-card');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Release notes with a review's card and #6021's, and the dark theme, "
    'when it opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _openOnDesktop(tester);

      final size = await captureWindow(tester, 'issue-card.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Release notes on the phone with a review's card and #6021's, and the light theme, "
    'when it opens and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _openOnPhone(tester);

      final size = await captureWindow(tester, 'issue-card-phone');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Release notes on the phone with a review's card and #6021's, and the dark theme, "
    'when it opens and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _openOnPhone(tester);

      final size = await captureWindow(tester, 'issue-card-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
