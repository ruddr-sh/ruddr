import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../phone/work_pull_titles_test.dart' show openOwnCodeOnPhone;
import '../support/app.dart' show showChat;
import '../support/captures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show phoneDrawing;
import '../support/pull_says.dart';
import '../support/pull_says_fixtures.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor;
import 'project_code_test.dart' show openCode, openReviewed;

// Design page 158's four PRs, captured for the coordinator (A796): their cards
// in the chat; their rows in the chat's own Code, its Reviewed folded and open,
// and in the project's Code, among work with no PR; on the desktop and the
// phone, light and dark.

/// The four PRs in Work, the chat's own work and its review of a branch with no
/// PR beside them.
FakeBackend _itsWork() => SaidPull.backend(
  FourPulls.all,
  others: [CodeWork.designPagesWork, CodeWork.branchReview('feat/tide-alarms')],
);

/// All of [_itsWork], with other chats' work: two folders to check, a team's, and
/// what isn't committed.
FakeBackend _everyWork() => SaidPull.backend(
  FourPulls.all,
  others: [
    CodeWork.designPagesWork,
    CodeWork.branchReview('feat/tide-alarms'),
    CodeWork.optimizerWork,
    CodeWork.teamCounting(inFlight: 3, landedToday: 2),
    CodeWork.briefWork,
  ],
);

void main() {
  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, on the desktop, in the light theme, "
    "when the chat shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrel(tester, SaidPull.backend(FourPulls.all));

      await showChat(tester, CodeWork.designPages.id);
      await letPageSettle(tester);
      final size = await captureWindow(tester, 'review-card');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, on the desktop, in the dark theme, "
    "when the chat shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrel(tester, SaidPull.backend(FourPulls.all));

      await showChat(tester, CodeWork.designPages.id);
      await letPageSettle(tester);
      final size = await captureWindow(tester, 'review-card.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, its own work, and its review of a branch, on the desktop, in the light theme, "
    "when the chat's own Code opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrel(tester, _itsWork());

      await openCodeDoor(tester, CodeWork.designPages.id);
      final size = await captureWindow(tester, 'work-pulls');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, its own work, and its review of a branch, on the desktop, in the dark theme, "
    "when the chat's own Code opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrel(tester, _itsWork());

      await openCodeDoor(tester, CodeWork.designPages.id);
      final size = await captureWindow(tester, 'work-pulls.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, its own work, and its review of a branch, on the desktop, in the light theme, "
    "when the chat's own Code opens, then its Reviewed, and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrel(tester, _itsWork());

      await openCodeDoor(tester, CodeWork.designPages.id);
      await openReviewed(tester);
      final size = await captureWindow(tester, 'work-pulls-reviewed');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, its own work, and its review of a branch, on the desktop, in the dark theme, "
    "when the chat's own Code opens, then its Reviewed, and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrel(tester, _itsWork());

      await openCodeDoor(tester, CodeWork.designPages.id);
      await openReviewed(tester);
      final size = await captureWindow(tester, 'work-pulls-reviewed.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, its own work, its review of a branch, and other chats' work, on the desktop, in the light theme, "
    "when the project's Code opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrel(tester, _everyWork());

      await openCode(tester);
      final size = await captureWindow(tester, 'work-pulls-project');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, its own work, its review of a branch, and other chats' work, on the desktop, in the dark theme, "
    "when the project's Code opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrel(tester, _everyWork());

      await openCode(tester);
      final size = await captureWindow(tester, 'work-pulls-project.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, on the phone, in the light theme, "
    "when the chat shows and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrelPhone(tester, SaidPull.backend(FourPulls.all));

      await showChat(tester, CodeWork.designPages.id);
      await letPageSettle(tester);
      final size = await captureWindow(tester, 'review-card-phone');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, on the phone, in the dark theme, "
    "when the chat shows and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrelPhone(tester, SaidPull.backend(FourPulls.all));

      await showChat(tester, CodeWork.designPages.id);
      await letPageSettle(tester);
      final size = await captureWindow(tester, 'review-card-phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, its own work, and its review of a branch, on the phone, in the light theme, "
    "when the chat's own Code opens and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrelPhone(tester, _itsWork());

      await openOwnCodeOnPhone(tester, CodeWork.designPages.id);
      final size = await captureWindow(tester, 'work-pulls-phone');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, its own work, and its review of a branch, on the phone, in the dark theme, "
    "when the chat's own Code opens and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrelPhone(tester, _itsWork());

      await openOwnCodeOnPhone(tester, CodeWork.designPages.id);
      final size = await captureWindow(tester, 'work-pulls-phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, its own work, and its review of a branch, on the phone, in the light theme, "
    "when the chat's own Code opens, then its Reviewed, and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrelPhone(tester, _itsWork());

      await openOwnCodeOnPhone(tester, CodeWork.designPages.id);
      await openReviewed(tester);
      final size = await captureWindow(tester, 'work-pulls-reviewed-phone');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, its own work, and its review of a branch, on the phone, in the dark theme, "
    "when the chat's own Code opens, then its Reviewed, and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrelPhone(tester, _itsWork());

      await openOwnCodeOnPhone(tester, CodeWork.designPages.id);
      await openReviewed(tester);
      final size = await captureWindow(
        tester,
        'work-pulls-reviewed-phone.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, its own work, its review of a branch, and other chats' work, on the phone, in the light theme, "
    "when the project's Code opens and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrelPhone(tester, _everyWork());

      await openCode(tester);
      final size = await captureWindow(tester, 'work-pulls-project-phone');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a chat's reviews of harbor's four PRs, #470 merged, #476 approved, #479 with changes requested of you and #481 a draft, its own work, its review of a branch, and other chats' work, on the phone, in the dark theme, "
    "when the project's Code opens and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrelPhone(tester, _everyWork());

      await openCode(tester);
      final size = await captureWindow(tester, 'work-pulls-project-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
