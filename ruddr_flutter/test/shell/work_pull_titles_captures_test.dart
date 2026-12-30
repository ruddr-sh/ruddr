import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../phone/work_pull_titles_test.dart' show openOwnCodeOnPhone;
import '../support/captures.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/pull_rows.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor;
import 'project_code_test.dart' show openCode;

// A PR's row led by its title (L758), captured for the coordinator: a chat's
// own Code with two PRs that wait on you, and a project's Work with them among
// other chats' rows, on the desktop and the phone, light and dark.

/// Both PRs, the first titled longer than its row has room for beside whose it
/// is and where it stands, the second in a few words.
FakeBackend _work() => TwoPulls.backend(
  first:
      'fix: Keep the `tide` tables after a restart, whichever harbor they '
      'were read for, and however long ago',
  second: 'docs: Free berths',
  others: [CodeWork.teamWork, CodeWork.optimizerWork, CodeWork.briefWork],
);

void main() {
  testWidgets(
    "Given kestrel's work: Design pages' reviews of two PRs, whose notes its agent answered, its team's work, Optimizer's and Brief's, on the desktop, in the light theme, "
    "when Design pages' own Code opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrel(tester, _work());

      await openCodeDoor(tester, CodeWork.designPages.id);
      final size = await captureWindow(tester, 'work-pull-titles.chat');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's work: Design pages' reviews of two PRs, whose notes its agent answered, its team's work, Optimizer's and Brief's, on the desktop, in the dark theme, "
    "when Design pages' own Code opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrel(tester, _work());

      await openCodeDoor(tester, CodeWork.designPages.id);
      final size = await captureWindow(tester, 'work-pull-titles.chat.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's work: Design pages' reviews of two PRs, whose notes its agent answered, its team's work, Optimizer's and Brief's, on the desktop, in the light theme, "
    "when kestrel's Code opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrel(tester, _work());

      await openCode(tester);
      final size = await captureWindow(tester, 'work-pull-titles');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's work: Design pages' reviews of two PRs, whose notes its agent answered, its team's work, Optimizer's and Brief's, on the desktop, in the dark theme, "
    "when kestrel's Code opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrel(tester, _work());

      await openCode(tester);
      final size = await captureWindow(tester, 'work-pull-titles.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's work: Design pages' reviews of two PRs, whose notes its agent answered, its team's work, Optimizer's and Brief's, on the phone, in the light theme, "
    "when Design pages' own Code opens and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrelPhone(tester, _work());

      await openOwnCodeOnPhone(tester, CodeWork.designPages.id);
      final size = await captureWindow(tester, 'work-pull-titles-phone.chat');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given kestrel's work: Design pages' reviews of two PRs, whose notes its agent answered, its team's work, Optimizer's and Brief's, on the phone, in the dark theme, "
    "when Design pages' own Code opens and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrelPhone(tester, _work());

      await openOwnCodeOnPhone(tester, CodeWork.designPages.id);
      final size = await captureWindow(
        tester,
        'work-pull-titles-phone.chat.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given kestrel's work: Design pages' reviews of two PRs, whose notes its agent answered, its team's work, Optimizer's and Brief's, on the phone, in the light theme, "
    "when kestrel's Code opens and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrelPhone(tester, _work());

      await openCode(tester);
      final size = await captureWindow(tester, 'work-pull-titles-phone');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given kestrel's work: Design pages' reviews of two PRs, whose notes its agent answered, its team's work, Optimizer's and Brief's, on the phone, in the dark theme, "
    "when kestrel's Code opens and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrelPhone(tester, _work());

      await openCode(tester);
      final size = await captureWindow(tester, 'work-pull-titles-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
